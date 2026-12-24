import AVFoundation
import CoreLocation
import FilmKit
import Metal
import Observation
import SwiftUI
import UIKit

/// The camera in your hands: which body, how it is set, and what happens when
/// the shutter goes.
@MainActor @Observable
final class Kit {
    enum Timer: Int, CaseIterable {
        case off = 0, three = 3, ten = 10
        /// Keeps taking a picture every few seconds until stopped.
        case interval = -1
    }

    enum Dial: CaseIterable, Identifiable {
        case exposure, focal, balance, iso, shutter
        var id: Self { self }
    }

    enum Phase: Equatable {
        case starting, ready, counting(Int), exposing, recording(since: Date), repeating
        case failed(String, isDenied: Bool)
    }

    /// Something the user has to know about.
    struct Notice: Equatable {
        var text: String
        var opensSettings = false
    }

    static let intervalSeconds = 4
    static let gels: [(name: String, color: RGB)] = [
        ("Ruby", [1, 0.05, 0.03]), ("Amber", [1, 0.42, 0.04]), ("Lime", [0.35, 1, 0.12]),
        ("Lagoon", [0.03, 0.62, 1]), ("Violet", [0.48, 0.1, 1]), ("Fuchsia", [1, 0.08, 0.55]),
    ]

    let library = FilmLibrary.shared
    let preferences: Preferences
    let roll: Roll
    let lab: Lab
    let finder: Finder
    let whereabouts = Whereabouts()
    let posture = Posture()
    private let feed: Feed
    private let darkroom: Darkroom

    private(set) var camera: Camera
    private(set) var phase = Phase.starting {
        didSet {
            // On a tripod nobody touches the screen, and a locked phone stops the camera.
            UIApplication.shared.isIdleTimerDisabled = switch phase {
            case .recording, .counting, .repeating: true
            case .exposing: timer == .interval
            default: false
            }
        }
    }
    private(set) var limits = FeedLimits()
    /// Prints still in the developer.
    private(set) var developing = 0
    /// Shots waiting for company: half frames, and the first of a double exposure.
    private(set) var pending: [Exposure] = []
    private(set) var turns = 0
    private(set) var isLocked = false
    var notice: Notice?

    var loadout: Preferences.Loadout {
        didSet {
            preferences.loadouts[camera.id] = loadout
            if loadout.focal != oldValue.focal { feed.setFocal(loadout.focal) }
            refresh()
        }
    }
    var exposure: Float = 0 { didSet { feed.setBias(exposure); refresh() } }
    var iso: Float? { didSet { feed.setManual(iso: iso, shutter: shutter) } }
    var shutter: Double? { didSet { feed.setManual(iso: iso, shutter: shutter) } }
    var kelvin: Float? { didSet { feed.setWhiteBalance(kelvin: kelvin); refresh() } }
    var flash = false { didSet { refresh() } }
    var gel: Int? { didSet { refresh() } }
    var timer = Timer.off
    var attachment = Recipe.Attachment.none { didSet { refresh() } }
    var isDouble = false { didSet { if !isDouble { dropPending() } } }

    /// Finder-sized copies of `pending`, for the print in progress.
    @ObservationIgnored private var taken: [Negative] = []
    @ObservationIgnored private var seed = UInt32.random(in: 1 ... .max)
    @ObservationIgnored private var countdown: Task<Void, Never>?
    /// Goes up whenever the camera comes or goes, so that work started before
    /// then does not touch `phase` afterwards.
    @ObservationIgnored private var shift = 0
    @ObservationIgnored private var isAwake = false
    @ObservationIgnored private var isInterrupted = false
    @ObservationIgnored private var recording: Allowance?
    @ObservationIgnored private let tap = UIImpactFeedbackGenerator(style: .rigid)
    @ObservationIgnored private let tick = UISelectionFeedbackGenerator()

    var film: Film { library.film(loadout.film) }
    var isSimulated: Bool { feed is SampleCamera }
    /// The simulator has no exposure control, so the renderer stands in for it.
    private var digitalExposure: Float { isSimulated ? exposure : 0 }

    init(preferences: Preferences, roll: Roll) throws {
        self.preferences = preferences
        self.roll = roll
        darkroom = try Darkroom()
        lab = Lab(darkroom: try Darkroom())
        let camera = library.camera(preferences.camera)
        let loadout = preferences.loadout(for: camera)
        self.camera = camera
        self.loadout = loadout
        finder = Finder(darkroom: darkroom, look: .init(camera: camera, film: library.film(loadout.film), recipe: Recipe(camera: camera)))
        #if targetEnvironment(simulator)
        feed = SampleCamera(darkroom: darkroom)
        #else
        feed = PhoneCamera(device: darkroom.device)
        #endif
        let finder = finder
        feed.onFrame = { finder.show($0) }
        feed.onSound = { finder.hear($0) }
        feed.onLimits = { [weak self] limits in
            Task { @MainActor in self?.limits = limits }
        }
        feed.onInterruption = { [weak self] isAway in
            Task { @MainActor in await self?.interrupt(isAway) }
        }
        refresh()
    }

    // MARK: Life cycle

    func wake() async {
        // Control Center and alerts come and go without the camera stopping.
        if isAwake, !hasFailed { return }
        isAwake = true
        isInterrupted = false
        shift += 1
        let mine = shift
        phase = .starting
        whereabouts.isOn = preferences.geotagCopies
        posture.start()
        if !posture.isAvailable { UIDevice.current.beginGeneratingDeviceOrientationNotifications() }
        rescue()
        do {
            if camera.isVideo { await askForSound() }
            configureFeed()
            guard mine == shift else { return }
            try await feed.start()
            if mine == shift { ready() }
        } catch {
            guard mine == shift else { return }
            isInterrupted = (error as? FeedProblem) == .interrupted
            phase = .failed(error.localizedDescription, isDenied: (error as? FeedProblem) == .denied)
        }
    }

    func sleep() async {
        isAwake = false
        isInterrupted = false
        shift += 1
        let mine = shift
        countdown?.cancel()
        posture.stop()
        await stopRecording()
        guard mine == shift else { return }
        feed.stop()
        phase = .starting
    }

    private func interrupt(_ isAway: Bool) async {
        guard isAwake, isAway != isInterrupted else { return }
        isInterrupted = isAway
        shift += 1
        let mine = shift
        if isAway {
            countdown?.cancel()
            await stopRecording()
            guard mine == shift else { return }
            phase = .failed(FeedProblem.interrupted.localizedDescription, isDenied: false)
        } else {
            ready()
        }
    }

    private func ready() {
        phase = .ready
        // Turns are ignored while recording.
        if posture.isAvailable { turn(posture.turns) }
    }

    private var hasFailed: Bool { if case .failed = phase { true } else { false } }

    func applySettings() async {
        whereabouts.isOn = preferences.geotagCopies
        if camera.isVideo { await askForSound() }
        configureFeed()
    }

    /// Only for devices without motion sensors, and the simulator.
    func turn(_ orientation: UIDeviceOrientation) {
        guard !posture.isAvailable else { return }
        switch orientation {
        case .portrait: turn(0)
        case .landscapeLeft: turn(3)
        case .landscapeRight: turn(1)
        case .portraitUpsideDown: turn(2)
        default: break
        }
    }

    /// Quarter turns clockwise. A clip keeps the shape it started with.
    func turn(_ next: Int) {
        guard next != turns, !isRecording else { return }
        turns = next
        refresh()
    }

    // MARK: Choosing

    func pick(_ next: Camera) {
        guard next.id != camera.id, !isBusy else { return }
        dropPending()
        isDouble = false
        unlock()
        if next.isVideo {
            gel = nil
            if timer == .interval { timer = .off }
        }
        let wasVideo = camera.isVideo, oldFPS = camera.motion.fps, wasSilent = camera.motion.silent
        camera = next
        preferences.camera = next.id
        seed = .random(in: 1 ... .max)
        loadout = preferences.loadout(for: next)
        feed.setFocal(loadout.focal)
        if wasVideo != next.isVideo || (next.isVideo && (oldFPS != next.motion.fps || wasSilent != next.motion.silent)) {
            Task {
                if next.isVideo { await askForSound() }
                configureFeed()
            }
        }
        refresh()
    }

    private func configureFeed() {
        isLocked = false
        feed.setVideo(camera.isVideo, fps: camera.motion.fps, sound: preferences.sound && !camera.motion.silent)
        feed.setSteady(preferences.steady)
        feed.setQuality(preferences.quality)
        feed.setFocal(loadout.focal)
    }

    private func askForSound() async {
        guard preferences.sound, !camera.motion.silent, !isSimulated else { return }
        if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
            _ = await AVCaptureDevice.requestAccess(for: .audio)
        }
    }

    func flip() {
        guard !isBusy else { return }
        isLocked = false
        feed.flip()
        nudge()
    }

    /// Point on the print as shown, 0...1. Returns `false` on a border.
    func focus(at point: CGPoint, lock: Bool) -> Bool {
        guard let origin = finder.origin(of: point) else { return false }
        feed.focus(at: origin, lock: lock)
        isLocked = lock
        nudge()
        return true
    }

    func unlock() {
        guard isLocked else { return }
        isLocked = false
        feed.unlock()
    }

    private func recipe(date: Date = .now) -> Recipe {
        var r = Recipe(camera: camera, film: film, seed: seed, date: date)
        r.aspect = loadout.aspect
        r.stamp = loadout.stamp
        r.frame = loadout.frame
        r.leak = loadout.leak
        r.attachment = attachment
        r.flashFired = flash && !camera.isVideo
        r.gel = flash ? gel.map { Self.gels[$0].color } : nil
        r.exposure = digitalExposure
        if isSimulated, let kelvin { r.warmth = WhiteBalance.mired(for: kelvin) }
        return r
    }

    private func refresh() {
        var r = recipe()
        // The exposure is still to come: do not show the flash before it fires.
        r.flashFired = false
        r.gel = nil
        // Chance leaks are a surprise on stills. Clips show what they record.
        if !camera.isVideo, r.leak == nil { r.leak = 0 }
        finder.look = .init(camera: camera, film: film, recipe: r, turns: turns)
    }

    // MARK: Shutter

    var isRecording: Bool { if case .recording = phase { true } else { false } }
    /// Something is being taken. Not true without a camera: the rest of the app still works.
    var isBusy: Bool {
        switch phase {
        case .ready, .failed: false
        default: true
        }
    }
    /// With both set by hand there is nothing left for exposure compensation to change.
    var isExposureFixed: Bool { iso != nil && shutter != nil }
    /// Pictures that go on one print.
    var framesOnPrint: Int { isDouble && camera.exposures == 1 ? 2 : camera.exposures }
    var canImport: Bool { camera.acceptsImport && camera.medium == .photo }
    /// Width over height of the finished print, held upright.
    var printRatio: CGFloat {
        let r = finder.look.recipe
        let aspect = min(loadout.aspect, 1 / loadout.aspect)
        let size = Darkroom.printSize(aspect: aspect, camera: camera, recipe: r, longEdge: 1000)
        return CGFloat(size.width) / CGFloat(size.height)
    }
    /// How many exposures one press of the shutter works towards.
    var framesNeeded: Int { camera.interval > 0 ? 1 : camera.exposures }

    func press() {
        switch phase {
        case .recording:
            Task { await stopRecording() }
        case .counting, .repeating:
            countdown?.cancel()
        case .ready:
            // Taken here and not in the task, or a second press could slip in.
            phase = .exposing
            let mine = shift
            countdown = Task { await run(mine) }
        default:
            break
        }
    }

    private func run(_ mine: Int) async {
        guard mine == shift else { return }
        defer { if mine == shift, !isRecording { phase = .ready } }
        switch timer {
        case .off:
            break
        case .three, .ten:
            for n in stride(from: timer.rawValue, to: 0, by: -1) {
                phase = .counting(n)
                AccessibilityNotification.Announcement("\(n)").post()
                nudge()
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
            }
        case .interval where !camera.isVideo:
            while !Task.isCancelled {
                phase = .exposing
                await fire()
                if Task.isCancelled { return }
                phase = .repeating
                try? await Task.sleep(for: .seconds(Self.intervalSeconds))
            }
            return
        case .interval:
            break
        }
        if Task.isCancelled { return }
        if camera.isVideo {
            startRecording()
        } else {
            phase = .exposing
            await fire()
        }
    }

    private func fire() async {
        // Negatives are large. Let the developer catch up before taking more.
        while developing > (camera.medium == .wiggle ? 0 : 3) {
            try? await Task.sleep(for: .milliseconds(100))
            if Task.isCancelled { return }
        }
        if preferences.haptics { tap.impactOccurred() }
        let allowance = Allowance()
        defer { allowance.end() }
        do {
            if camera.medium == .wiggle {
                let burst = try await burst(count: 6, every: 0.09)
                let frame = Frame(kind: .wiggle, recipe: recipe())
                develop(place: whereabouts.place) { try await $0.wiggle(frame, burst) }
            } else if camera.interval > 0 {
                let burst = try await burst(count: camera.exposures, every: Double(camera.interval))
                finish(burst.map { Exposure(source: .frame(FeedFrame(negative: $0, time: .zero))) }, place: whereabouts.place)
            } else {
                var shot = ShutterSettings(flash: flash, quality: preferences.quality)
                if !limits.qualities.contains(shot.quality) { shot.quality = .standard }
                accept(try await feed.take(shot))
            }
        } catch is CancellationError {
            return
        } catch {
            notice = .init(text: error.localizedDescription)
        }
    }

    /// Lifts frames from the live feed, `every` seconds apart.
    private func burst(count: Int, every: Double) async throws -> [Negative] {
        var out: [Negative] = []
        // Whatever is in the finder now may be from before the shutter was pressed.
        var last = finder.latest?.time
        if flash { feed.setTorch(true) }
        defer { if flash { feed.setTorch(false) } }
        for i in 0..<count {
            if i > 0 {
                try await Task.sleep(for: .seconds(every))
                if preferences.haptics { tap.impactOccurred(intensity: 0.6) }
            }
            try await waitForFrame(after: last)
            last = finder.latest?.time
            guard let kept = try keepLatest() else { throw FeedProblem.captureFailed }
            out.append(kept)
        }
        return out
    }

    private func waitForFrame(after last: CMTime?) async throws {
        for _ in 0..<500 {
            if let time = finder.latest?.time, time != last { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        throw FeedProblem.captureFailed
    }

    /// A copy of the picture in the finder, turned upright.
    private func keepLatest() throws -> Negative? {
        guard let frame = finder.latest else { return nil }
        // The texture is only good for as long as the camera's buffer behind it.
        return try withExtendedLifetime(frame) {
            var kept = try darkroom.keep(frame.negative)
            kept.turns = (kept.turns + turns) % 4
            return kept
        }
    }

    /// Adds a still to the print in progress, and prints it once it is complete.
    private func accept(_ exposure: Exposure) {
        pending.append(exposure)
        let needed = isDouble && camera.exposures == 1 ? 2 : framesNeeded
        if pending.count < needed {
            if let kept = try? keepLatest() {
                if isDouble {
                    finder.setGhost(kept)
                } else {
                    taken.append(kept)
                    finder.setTaken(taken)
                }
            }
            AccessibilityNotification.Announcement(String(localized: "\(pending.count) of \(needed) taken")).post()
            return
        }
        let shots = pending
        dropPending()
        if isDouble, camera.exposures == 1 {
            finish([shots[0]], second: shots[1], place: whereabouts.place)
        } else {
            finish(shots, place: whereabouts.place)
        }
    }

    func dropPending() {
        pending = []
        taken = []
        finder.setGhost(nil)
        finder.setTaken([])
    }

    private func finish(_ exposures: [Exposure], second: Exposure? = nil, place: CLLocation? = nil) {
        let frame = Frame(recipe: recipe()), keep = preferences.keepNegatives, decoder = preferences.decoder
        develop(place: place) { try await $0.file(frame, exposures, second: second, keepNegative: keep, decoder: decoder) }
        // Every frame on the roll gets its own grain, dust and luck.
        seed = .random(in: 1 ... .max)
        refresh()
    }

    private func develop(place: CLLocation? = nil, _ work: @escaping @Sendable (Lab) async throws -> Frame) {
        developing += 1
        let lab = lab
        // Time to get the negative onto the disk if the app is closed right away.
        let allowance = Allowance()
        Task {
            defer {
                developing -= 1
                allowance.end()
            }
            do {
                let frame: Frame
                do {
                    frame = try await work(lab)
                } catch let error as MTLCommandBufferError where error.code == .notPermitted {
                    // The GPU is off limits in the background. Carry on after.
                    while UIApplication.shared.applicationState == .background { try await Task.sleep(for: .milliseconds(300)) }
                    frame = try await work(lab)
                }
                roll.add(frame)
                AccessibilityNotification.Announcement(String(localized: "Picture ready")).post()
                await copyToPhotos(frame, place: place)
            } catch {
                notice = .init(text: error.localizedDescription)
            }
        }
    }

    /// Develops what was still waiting when the app was last closed.
    private func rescue() {
        let keep = preferences.keepNegatives, decoder = preferences.decoder
        for frame in roll.takeUndeveloped() {
            develop { try await $0.rescue(frame, keepNegative: keep, decoder: decoder) }
        }
    }

    func copyToPhotos(_ frame: Frame, place: CLLocation? = nil) async {
        guard preferences.saveToPhotos, !isSimulated else { return }
        do {
            // The setting may have been turned off while this was developing.
            try await PhotoLibrary.save(frame, place: preferences.geotagCopies ? place : nil)
        } catch PhotoLibrary.Problem.denied {
            // Asking again after every picture would be a nuisance.
            preferences.saveToPhotos = false
            whereabouts.isOn = false
            notice = .init(text: PhotoLibrary.Problem.denied.localizedDescription, opensSettings: true)
        } catch {
            notice = .init(text: error.localizedDescription)
        }
    }

    // MARK: Clips

    private func startRecording() {
        do {
            if flash { feed.setTorch(true) }
            try finder.startRecording(sound: preferences.sound && !camera.motion.silent && !isSimulated
                && AVCaptureDevice.authorizationStatus(for: .audio) == .authorized) { [weak self] in
                    Task { @MainActor in await self?.stopRecording() }
                }
            // A file that is still open when the app is suspended is lost.
            recording = Allowance()
            phase = .recording(since: .now)
            if preferences.haptics { tap.impactOccurred() }
        } catch {
            if flash { feed.setTorch(false) }
            notice = .init(text: error.localizedDescription)
        }
    }

    private func stopRecording() async {
        guard isRecording else { return }
        let mine = shift, allowance = recording
        recording = nil
        defer { allowance?.end() }
        phase = .exposing
        if flash { feed.setTorch(false) }
        if preferences.haptics { tap.impactOccurred() }
        let frame = Frame(kind: .clip, recipe: recipe())
        do {
            if let url = try await finder.stopRecording() {
                develop(place: whereabouts.place) { try await $0.file(frame, clip: url) }
            } else {
                notice = .init(text: String(localized: "That clip was too short to keep."))
            }
        } catch {
            notice = .init(text: String(localized: "The clip could not be saved. \(error.localizedDescription)"))
        }
        if mine == shift { ready() }
    }

    // MARK: Import

    func bring(in pictures: [Data]) {
        guard canImport, !pictures.isEmpty else { return }
        dropPending()
        let shots = pictures.map { Exposure(source: .file($0, isRaw: false)) }
        for start in stride(from: 0, to: shots.count, by: framesOnPrint) {
            let group = Array(shots[start..<min(start + framesOnPrint, shots.count)])
            if camera.exposures > 1 {
                // Repeat pictures if there are not enough to fill the last print.
                finish((0..<camera.exposures).map { group[$0 % group.count] })
            } else {
                finish([group[0]], second: group.count > 1 ? group[1] : nil)
            }
        }
    }

    func nudge() { if preferences.haptics { tick.selectionChanged() } }
}

/// Asks the system not to suspend the app until something is finished.
@MainActor
private final class Allowance {
    private var id = UIBackgroundTaskIdentifier.invalid

    init() {
        id = UIApplication.shared.beginBackgroundTask { [weak self] in self?.end() }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}
