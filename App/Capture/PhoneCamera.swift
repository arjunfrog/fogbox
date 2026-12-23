import AVFoundation
import CoreVideo
import FilmKit
import Metal
import UIKit
import os

/// The phone's camera. All mutable state is confined to `queue`.
///
/// The back of most phones has several lenses behind one "virtual" camera that
/// zooms smoothly between them. That camera refuses manual exposure, manual
/// white balance and Bayer RAW, so those use one lens at a time instead.
final class PhoneCamera: NSObject, Feed, @unchecked Sendable {
    var onFrame: (@Sendable (FeedFrame) -> Void)?
    var onSound: (@Sendable (CMSampleBuffer) -> Void)?
    var onLimits: (@Sendable (FeedLimits) -> Void)?
    var onInterruption: (@Sendable (Bool) -> Void)?

    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "fogbox.camera", qos: .userInitiated)
    private let frames = DispatchQueue(label: "fogbox.frames", qos: .userInteractive)
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let audioOutput = AVCaptureAudioDataOutput()
    private var cache: CVMetalTextureCache?
    private var observers: [NSObjectProtocol] = []

    private var input: AVCaptureDeviceInput?
    private var microphone: AVCaptureDeviceInput?
    private var rotation: AVCaptureDevice.RotationCoordinator?
    /// Single lenses on the back, widest first.
    private var lenses: [AVCaptureDevice] = []
    private var shots: [Int64: Shot] = [:]
    private var isReady = false
    private var isWanted = false
    private var isInterrupted = false
    private var restarts = 0
    private var lastRestart = ContinuousClock.now
    /// Settings changed while a picture was being taken.
    private var isUnsettled = false

    private var position = AVCaptureDevice.Position.back
    private var isVideo = false
    private var wantsSound = false
    private var fps = 30
    private var wantsSteady = false
    private var quality = PhotoQuality.standard
    private var lacksBayer = false
    private var focal = 35.0
    private var bias: Float = 0
    private var manualISO: Float?
    private var manualShutter: Double?
    private var kelvin: Float?
    private var isLocked = false
    private var meter: DispatchSourceTimer?
    private var hold: DispatchWorkItem?
    /// Zoom that is left to the darkroom. Read on the frame queue.
    private let crop = OSAllocatedUnfairLock(initialState: Float(1))

    init(device: MTLDevice) {
        super.init()
        CVMetalTextureCacheCreate(nil, nil, device, nil, &cache)
    }

    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    // MARK: Session

    func start() async throws {
        let allowed: Bool = switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: .video)
        default: false
        }
        guard allowed else { throw FeedProblem.denied }
        queue.async {
            self.isWanted = true
            self.restarts = 0
        }
        // Coming back to the app, the system may need a moment to hand the camera over.
        for _ in 0..<10 {
            if try await run() { return }
            try? await Task.sleep(for: .milliseconds(100))
        }
        throw FeedProblem.interrupted
    }

    /// Returns `false` while something else has the camera.
    private func run() async throws -> Bool {
        try await withCheckedThrowingContinuation { done in
            queue.async {
                do {
                    guard self.isWanted else { throw FeedProblem.interrupted }
                    if !self.isReady { try self.build() }
                    if !self.session.isRunning { self.session.startRunning() }
                    if self.session.isRunning { self.isInterrupted = false }
                    guard self.session.isRunning || self.isInterrupted else { throw FeedProblem.noCamera }
                    done.resume(returning: self.session.isRunning)
                } catch {
                    done.resume(throwing: error)
                }
            }
        }
    }

    func stop() {
        queue.async {
            self.isWanted = false
            self.stopMetering()
            // A picture that is still being taken gets to finish first.
            if self.shots.isEmpty { self.session.stopRunning() }
        }
    }

    private func build() throws {
        lenses = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInUltraWideCamera, .builtInWideAngleCamera, .builtInTelephotoCamera], mediaType: .video, position: .back
        ).devices.sorted { baseFocal($0) < baseFocal($1) }
        guard let device = wantedDevice() else { throw FeedProblem.noCamera }

        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.automaticallyConfiguresCaptureDeviceForWideColor = false
        try use(device)
        videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: frames)
        audioOutput.setSampleBufferDelegate(self, queue: frames)
        for output in [videoOutput, photoOutput] where !session.outputs.contains(output) {
            guard session.canAddOutput(output) else { throw FeedProblem.noCamera }
            session.addOutput(output)
        }
        photoOutput.maxPhotoQualityPrioritization = .quality
        choosePreset()
        fitMicrophone()
        observe()
        isReady = true
        // The formats are only final once the changes above are committed.
        queue.async { self.configureOutputs() }
    }

    private func observe() {
        guard observers.isEmpty else { return }
        func on(_ name: Notification.Name, from object: AnyObject?, _ body: @escaping @Sendable (PhoneCamera, Notification) -> Void) {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: nil) { [weak self] note in
                nonisolated(unsafe) let note = note
                guard let self else { return }
                self.queue.async { body(self, note) }
            })
        }
        on(AVCaptureSession.runtimeErrorNotification, from: session) { camera, _ in
            guard !camera.session.isRunning else { return }
            camera.abandonShots()
            guard camera.isWanted else { return }
            if .now - camera.lastRestart > .seconds(10) { camera.restarts = 0 }
            camera.lastRestart = .now
            camera.restarts += 1
            if camera.restarts <= 3 { camera.session.startRunning() }
            camera.announce()
        }
        on(AVCaptureSession.wasInterruptedNotification, from: session) { camera, _ in
            camera.isInterrupted = true
            camera.announce()
        }
        on(AVCaptureSession.interruptionEndedNotification, from: session) { camera, _ in
            camera.isInterrupted = false
            guard camera.isWanted else { return }
            if !camera.session.isRunning { camera.session.startRunning() }
            camera.announce()
        }
        on(AVCaptureDevice.subjectAreaDidChangeNotification, from: nil) { camera, _ in
            if !camera.isLocked { camera.followMiddle() }
        }
    }

    private func announce() {
        if isWanted { onInterruption?(isInterrupted || !session.isRunning) }
    }

    // MARK: Choosing a lens

    private var wantsBayer: Bool { quality == .raw && !isVideo && position == .back && !lacksBayer }
    private var isManual: Bool { manualISO != nil || manualShutter != nil || kelvin != nil }

    private func wantedDevice() -> AVCaptureDevice? {
        if position == .front {
            return Self.first(of: [.builtInTrueDepthCamera, .builtInWideAngleCamera], at: .front)
        }
        if isManual || wantsBayer, !lenses.isEmpty {
            return lenses.last { baseFocal($0) <= focal * 1.02 } ?? lenses.first
        }
        return Self.first(of: [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera], at: .back)
    }

    private static func first(of types: [AVCaptureDevice.DeviceType], at position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        types.lazy.compactMap { AVCaptureDevice.default($0, for: .video, position: position) }.first
    }

    private func use(_ device: AVCaptureDevice) throws {
        let next = try AVCaptureDeviceInput(device: device)
        let previous = input
        if let previous { session.removeInput(previous) }
        guard session.canAddInput(next) else {
            if let previous { session.addInput(previous) }
            throw FeedProblem.noCamera
        }
        session.addInput(next)
        input = next
        rotation = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
    }

    /// Changes to the wanted lens, or stays with the current one if that is refused.
    private func changeLens() {
        guard let next = wantedDevice(), next != input?.device else { return }
        do {
            try use(next)
        } catch {
            Logger(subsystem: "app.fogbox", category: "camera").error("Could not change to \(next.localizedName): \(error)")
            if let device = input?.device { position = device.position }
        }
    }

    private func choosePreset() {
        let preset: AVCaptureSession.Preset = isVideo ? .hd1920x1080 : .photo
        if session.sessionPreset != preset, session.canSetSessionPreset(preset) { session.sessionPreset = preset }
    }

    /// Puts the right lens in place and applies every dial to it.
    private func settle() {
        guard isReady else { return }
        // Changing zoom or lens during a RAW capture is an error, and during any
        // other capture it spoils the picture.
        guard shots.isEmpty else {
            isUnsettled = true
            return
        }
        isUnsettled = false
        if let next = wantedDevice(), next != input?.device {
            session.beginConfiguration()
            changeLens()
            choosePreset()
            session.commitConfiguration()
            configureOutputs()
        } else {
            applyFocal()
            applyExposure()
            applyWhiteBalance()
        }
    }

    /// Everything that has to be set again after the device or the format changes.
    private func configureOutputs() {
        guard let device = input?.device else { return }
        if let c = videoOutput.connection(with: .video) {
            // The finder is always upright in portrait. Turning the phone is
            // handled when the picture is developed.
            if c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
            if c.isVideoMirroringSupported {
                c.automaticallyAdjustsVideoMirroring = false
                c.isVideoMirrored = device.position == .front
            }
            if c.isVideoStabilizationSupported {
                c.preferredVideoStabilizationMode = wantsSteady && isVideo ? .auto : .off
            }
        }
        // Prints are at most 4032 pixels long, which is 12 megapixels.
        let sizes = device.activeFormat.supportedMaxPhotoDimensions.sorted { $0.width < $1.width }
        if let size = sizes.last(where: { Int($0.width) * Int($0.height) <= 13_000_000 }) ?? sizes.first {
            photoOutput.maxPhotoDimensions = size
        }
        if photoOutput.isAppleProRAWSupported { photoOutput.isAppleProRAWEnabled = !isVideo }
        change(device) {
            if device.activeFormat.supportedColorSpaces.contains(.sRGB) { device.activeColorSpace = .sRGB }
            device.activeVideoMinFrameDuration = .invalid
            device.activeVideoMaxFrameDuration = .invalid
            let rate = Double(self.isVideo ? self.fps : 30)
            if device.activeFormat.videoSupportedFrameRateRanges.contains(where: { $0.minFrameRate <= rate && rate <= $0.maxFrameRate }) {
                let d = CMTime(value: 1, timescale: CMTimeScale(rate))
                device.activeVideoMinFrameDuration = d
                // Stills may slow down in the dark. Clips must keep time.
                if self.isVideo { device.activeVideoMaxFrameDuration = d }
            }
            device.isSubjectAreaChangeMonitoringEnabled = true
        }
        if wantsBayer, bayerFormat == nil {
            lacksBayer = true
            settle()
        } else {
            applyFocal()
            applyExposure()
            applyWhiteBalance()
        }
        reportLimits()
    }

    private func change(_ device: AVCaptureDevice, _ body: () -> Void) {
        do {
            try device.lockForConfiguration()
            body()
            device.unlockForConfiguration()
        } catch {
            // Another app holds the camera. The next change will try again.
        }
    }

    private func reportLimits() {
        guard let device = input?.device else { return }
        let format = device.activeFormat
        var limits = FeedLimits()
        limits.iso = format.minISO...max(format.maxISO, format.minISO + 1)
        let shortest = format.minExposureDuration.seconds
        limits.shutter = shortest...max(longestShutter(format), shortest * 2)
        // The same range whichever lens is in place, so the dial does not jump.
        let single = position == .back ? lenses : []
        let widest = single.first.map(baseFocal) ?? baseFocal(device), longest = single.last.map(baseFocal) ?? widest
        limits.focal = min(widest, baseFocal(device))...min(longest * 5, 240)
        limits.hasFlash = device.hasFlash || device.hasTorch
        limits.hasManual = position == .back ? !lenses.isEmpty : device.isExposureModeSupported(.custom)
        if photoOutput.isAppleProRAWEnabled { limits.qualities.append(.proRaw) }
        if position == .back, !lenses.isEmpty, !lacksBayer { limits.qualities.append(.raw) }
        onLimits?(limits)
    }

    /// 35mm equivalent of the device at a zoom factor of 1.
    private func baseFocal(_ device: AVCaptureDevice) -> Double {
        let fov = Double(device.activeFormat.videoFieldOfView)
        guard fov > 1 else { return 26 }
        return 18 / tan(fov * .pi / 360)
    }

    // MARK: Controls

    func flip() {
        queue.async {
            self.position = self.position == .back ? .front : .back
            self.isLocked = false
            self.settle()
        }
    }

    func setVideo(_ on: Bool, fps: Int, sound: Bool) {
        queue.async {
            self.fps = fps
            self.isVideo = on
            self.wantsSound = on && sound
            guard self.isReady else { return }
            if self.isLocked {
                self.isLocked = false
                self.followMiddle()
            }
            self.session.beginConfiguration()
            self.changeLens()
            self.choosePreset()
            self.fitMicrophone()
            self.session.commitConfiguration()
            self.configureOutputs()
        }
    }

    private func fitMicrophone() {
        if !wantsSound, let microphone {
            session.removeInput(microphone)
            session.removeOutput(audioOutput)
            self.microphone = nil
        }
        guard wantsSound, microphone == nil, AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
              let device = AVCaptureDevice.default(for: .audio), let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return }
        session.addInput(input)
        guard session.canAddOutput(audioOutput) else {
            session.removeInput(input)
            return
        }
        session.addOutput(audioOutput)
        microphone = input
    }

    func setQuality(_ quality: PhotoQuality) {
        queue.async {
            self.quality = quality
            self.settle()
        }
    }

    func setFocal(_ millimetres: Double) {
        queue.async {
            self.focal = millimetres
            self.settle()
        }
    }

    private func applyFocal() {
        guard let device = input?.device else { return }
        let factor = CGFloat(focal / baseFocal(device))
        // Bayer RAW is only allowed without zoom. The darkroom crops it instead.
        let zoom = wantsBayer ? 1 : min(max(factor, device.minAvailableVideoZoomFactor), device.maxAvailableVideoZoomFactor)
        crop.withLock { $0 = wantsBayer ? Float(max(factor, 1)) : 1 }
        guard zoom != device.videoZoomFactor else { return }
        change(device) { device.videoZoomFactor = zoom }
    }

    func setSteady(_ on: Bool) {
        queue.async {
            guard self.wantsSteady != on else { return }
            self.wantsSteady = on
            if self.isReady { self.configureOutputs() }
        }
    }

    func setTorch(_ on: Bool) {
        queue.async {
            guard let device = self.input?.device, device.hasTorch, device.isTorchModeSupported(.on) else { return }
            self.change(device) { device.torchMode = on ? .on : .off }
        }
    }

    // MARK: Exposure

    func setBias(_ stops: Float) {
        queue.async {
            self.bias = stops
            self.applyExposure()
        }
    }

    func setManual(iso: Float?, shutter: Double?) {
        queue.async {
            self.manualISO = iso
            self.manualShutter = shutter
            self.settle()
        }
    }

    /// Seconds. A clip cannot expose for longer than one of its frames.
    private func longestShutter(_ format: AVCaptureDevice.Format) -> Double {
        min(format.maxExposureDuration.seconds, isVideo ? 1 / Double(fps) : 1)
    }

    private func stopMetering() {
        meter?.cancel()
        meter = nil
        hold?.cancel()
        hold = nil
    }

    private func applyExposure() {
        guard let device = input?.device else { return }
        stopMetering()
        let isCustom = (manualISO != nil || manualShutter != nil) && device.isExposureModeSupported(.custom)
        let isPriority = isCustom && (manualISO == nil || manualShutter == nil)
        var isAutomatic = false
        change(device) {
            device.setExposureTargetBias(min(max(bias, device.minExposureTargetBias), device.maxExposureTargetBias))
            if isPriority, exposeAutomatically(device) {
                isAutomatic = true
            } else if isCustom {
                expose(device, iso: manualISO ?? device.iso, seconds: manualShutter ?? device.exposureDuration.seconds)
            } else if !isLocked, device.isExposureModeSupported(.continuousAutoExposure) {
                device.exposureMode = .continuousAutoExposure
            }
        }
        guard isPriority else { return }
        if isLocked {
            // Let it settle on the new point or compensation before it is held.
            let hold = DispatchWorkItem { [weak self] in self?.holdExposure() }
            queue.asyncAfter(deadline: .now() + 0.7, execute: hold)
            self.hold = hold
        }
        if isAutomatic { return }
        // Before iOS 27 there is no ISO or shutter priority. Nudge the free
        // setting towards the metered exposure instead.
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 0.1, repeating: 0.1)
        timer.setEventHandler { [weak self] in self?.followLight() }
        timer.resume()
        meter = timer
    }

    /// Fixes one setting and leaves the other to the phone, where it can do that.
    private func exposeAutomatically(_ device: AVCaptureDevice) -> Bool {
        guard #available(iOS 27, *) else { return false }
        let format = device.activeFormat
        let duration = manualShutter.map { duration($0, format) } ?? AVCaptureDevice.autoExposureDuration
        let iso = manualISO.map { min(max($0, format.minISO), format.maxISO) } ?? AVCaptureDevice.autoISO
        guard format.supportsExposureModeCustom(lensAperture: AVCaptureDevice.currentLensAperture, duration: duration, iso: iso) else { return false }
        device.setExposureModeCustom(duration: duration, iso: iso)
        return true
    }

    private func holdExposure() {
        guard let device = input?.device, device.exposureMode == .custom else { return }
        stopMetering()
        change(device) {
            device.setExposureModeCustom(duration: AVCaptureDevice.currentExposureDuration, iso: AVCaptureDevice.currentISO)
        }
    }

    private func followLight() {
        guard let device = input?.device, shots.isEmpty, device.exposureMode == .custom else { return }
        // Stops above the target, exposure compensation included.
        let off = device.exposureTargetOffset
        guard off.isFinite, abs(off) > 0.1 else { return }
        let step = exp2(-off * 0.5)
        change(device) {
            expose(
                device, iso: manualISO ?? device.iso * step,
                // Slower than this and a hand-held picture blurs.
                seconds: manualShutter ?? min(device.exposureDuration.seconds * Double(step), 1 / 15)
            )
        }
    }

    private func expose(_ device: AVCaptureDevice, iso: Float, seconds: Double) {
        let format = device.activeFormat
        device.setExposureModeCustom(duration: duration(seconds, format), iso: min(max(iso, format.minISO), format.maxISO))
    }

    private func duration(_ seconds: Double, _ format: AVCaptureDevice.Format) -> CMTime {
        let wanted = CMTime(seconds: min(seconds, longestShutter(format)), preferredTimescale: 1_000_000)
        return CMTimeMaximum(CMTimeMinimum(wanted, format.maxExposureDuration), format.minExposureDuration)
    }

    func setWhiteBalance(kelvin: Float?) {
        queue.async {
            self.kelvin = kelvin
            self.settle()
        }
    }

    private func applyWhiteBalance() {
        guard let device = input?.device else { return }
        change(device) {
            if let kelvin, device.isLockingWhiteBalanceWithCustomDeviceGainsSupported {
                var g = device.deviceWhiteBalanceGains(for: .init(temperature: kelvin, tint: 0))
                let top = device.maxWhiteBalanceGain
                g.redGain = min(max(g.redGain, 1), top)
                g.greenGain = min(max(g.greenGain, 1), top)
                g.blueGain = min(max(g.blueGain, 1), top)
                device.setWhiteBalanceModeLocked(with: g)
            } else if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                device.whiteBalanceMode = .continuousAutoWhiteBalance
            }
        }
    }

    // MARK: Focus

    func focus(at p: CGPoint, lock: Bool) {
        queue.async {
            self.isLocked = lock
            // Points of interest are given in the sensor's landscape orientation.
            let x = self.input?.device.position == .front ? 1 - p.x : p.x
            self.aim(at: CGPoint(x: p.y, y: 1 - x), focus: lock ? .autoFocus : .continuousAutoFocus, exposure: lock ? .autoExpose : .continuousAutoExposure)
        }
    }

    func unlock() {
        queue.async {
            self.isLocked = false
            self.followMiddle()
        }
    }

    private func followMiddle() {
        aim(at: CGPoint(x: 0.5, y: 0.5), focus: .continuousAutoFocus, exposure: .continuousAutoExposure)
    }

    private func aim(at point: CGPoint, focus: AVCaptureDevice.FocusMode, exposure: AVCaptureDevice.ExposureMode) {
        guard let device = input?.device else { return }
        change(device) {
            if device.isFocusPointOfInterestSupported { device.focusPointOfInterest = point }
            if device.isFocusModeSupported(focus) { device.focusMode = focus }
            if device.isExposurePointOfInterestSupported { device.exposurePointOfInterest = point }
            if manualISO == nil, manualShutter == nil, device.isExposureModeSupported(exposure) { device.exposureMode = exposure }
        }
        if manualISO != nil || manualShutter != nil { applyExposure() }
    }

    // MARK: Stills

    private final class Shot {
        let done: CheckedContinuation<Exposure, Error>
        let zoom: Float
        var exposure: Exposure?
        init(_ done: CheckedContinuation<Exposure, Error>, zoom: Float) { (self.done, self.zoom) = (done, zoom) }
    }

    func take(_ request: ShutterSettings) async throws -> Exposure {
        try await withCheckedThrowingContinuation { done in
            queue.async {
                guard self.session.isRunning, let device = self.input?.device,
                      let connection = self.photoOutput.connection(with: .video) else {
                    return done.resume(throwing: FeedProblem.captureFailed)
                }
                let angle = self.rotation?.videoRotationAngleForHorizonLevelCapture ?? 90
                if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
                if connection.isVideoMirroringSupported {
                    connection.automaticallyAdjustsVideoMirroring = false
                    connection.isVideoMirrored = device.position == .front
                }
                let settings = self.settings(for: request, on: device)
                settings.maxPhotoDimensions = self.photoOutput.maxPhotoDimensions
                if request.flash, self.photoOutput.supportedFlashModes.contains(.on) { settings.flashMode = .on }
                self.shots[settings.uniqueID] = Shot(done, zoom: self.crop.withLock { $0 })
                self.photoOutput.capturePhoto(with: settings, delegate: self)
                let id = settings.uniqueID
                self.queue.asyncAfter(deadline: .now() + 30) { self.close(id, error: nil) }
            }
        }
    }

    private var bayerFormat: OSType? {
        photoOutput.availableRawPhotoPixelFormatTypes.first(where: AVCapturePhotoOutput.isBayerRAWPixelFormat)
    }

    private func settings(for request: ShutterSettings, on device: AVCaptureDevice) -> AVCapturePhotoSettings {
        let raw: OSType? = switch request.quality {
        case .standard: nil
        case .proRaw: photoOutput.availableRawPhotoPixelFormatTypes.first(where: AVCapturePhotoOutput.isAppleProRAWPixelFormat)
        case .raw: device.videoZoomFactor == 1 ? bayerFormat : nil
        }
        // Slower settings merge several exposures and ignore a manual or locked one.
        let isManual = isLocked || manualISO != nil || manualShutter != nil || [.custom, .locked].contains(device.exposureMode)
        if let raw {
            let settings = AVCapturePhotoSettings(rawPixelFormatType: raw)
            settings.photoQualityPrioritization = isManual || AVCapturePhotoOutput.isBayerRAWPixelFormat(raw) ? .speed : .quality
            return settings
        }
        let settings = photoOutput.availablePhotoCodecTypes.contains(.hevc)
            ? AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
            : AVCapturePhotoSettings()
        settings.photoQualityPrioritization = isManual ? .speed : .balanced
        return settings
    }

    /// Hands over a picture, or gives up on it if the camera delivered nothing.
    private func close(_ id: Int64, error: Error?) {
        guard let shot = shots.removeValue(forKey: id) else { return }
        if let exposure = shot.exposure {
            shot.done.resume(returning: exposure)
        } else {
            shot.done.resume(throwing: error ?? FeedProblem.captureFailed)
        }
        guard shots.isEmpty else { return }
        if !isWanted { session.stopRunning() } else if isUnsettled { settle() }
    }

    private func abandonShots() {
        for id in Array(shots.keys) { close(id, error: nil) }
    }
}

extension PhoneCamera: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let id = photo.resolvedSettings.uniqueID, isRaw = photo.isRawPhoto
        let data = error == nil ? photo.fileDataRepresentation() : nil
        queue.async {
            guard let data, let shot = self.shots[id] else { return }
            shot.exposure = Exposure(source: .file(data, isRaw: isRaw), zoom: shot.zoom)
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor settings: AVCaptureResolvedPhotoSettings, error: Error?) {
        let id = settings.uniqueID
        queue.async { self.close(id, error: error) }
    }
}

extension PhoneCamera: AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate {
    private final class Backing {
        let texture: CVMetalTexture, pixels: CVPixelBuffer
        init(_ texture: CVMetalTexture, _ pixels: CVPixelBuffer) { (self.texture, self.pixels) = (texture, pixels) }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        if output === audioOutput {
            onSound?(sample)
            return
        }
        guard let cache, let pixels = sample.imageBuffer else { return }
        var texture: CVMetalTexture?
        CVMetalTextureCacheCreateTextureFromImage(
            nil, cache, pixels, nil, .bgra8Unorm_srgb,
            CVPixelBufferGetWidth(pixels), CVPixelBufferGetHeight(pixels), 0, &texture
        )
        guard let texture, let t = CVMetalTextureGetTexture(texture) else { return }
        onFrame?(FeedFrame(
            negative: Negative(texture: t, zoom: crop.withLock { $0 }),
            time: sample.presentationTimeStamp, backing: Backing(texture, pixels)
        ))
    }
}
