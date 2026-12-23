import AVFoundation
import FilmKit
import Metal

/// One frame on its way to the finder.
struct FeedFrame: @unchecked Sendable {
    var negative: Negative
    var time: CMTime
    /// Keeps the pixel buffer behind the texture alive until the GPU is done.
    var backing: AnyObject?
}

/// An undeveloped still.
struct Exposure: Sendable {
    enum Source: Sendable {
        /// HEIC, JPEG or DNG data as it came from the camera.
        case file(Data, isRaw: Bool)
        /// A frame lifted from the live feed.
        case frame(FeedFrame)
    }
    var source: Source
    /// Clockwise quarter turns needed to make the frame upright, if not in the file.
    var turns = 0
    var zoom: Float = 1
}

struct ShutterSettings: Sendable {
    var flash = false
    var quality = PhotoQuality.standard
    var date = Date.now
}

enum PhotoQuality: String, CaseIterable, Identifiable, Sendable {
    case standard, proRaw, raw
    var id: Self { self }
    var title: String {
        switch self {
        case .standard: "HEIC"
        case .proRaw: "ProRAW"
        case .raw: "RAW"
        }
    }
}

enum FeedProblem: LocalizedError {
    case denied, noCamera, captureFailed, clipFailed, interrupted

    var errorDescription: String? {
        switch self {
        case .denied: String(localized: "Fogbox needs the camera to take pictures. You can allow it in Settings.")
        case .noCamera: String(localized: "No camera is available.")
        case .interrupted: String(localized: "Another app is using the camera.")
        case .captureFailed: String(localized: "That picture could not be taken. Try again.")
        case .clipFailed: String(localized: "None of its frames could be written.")
        }
    }
}

/// What the current lens and sensor can do. Drives which dials are shown.
struct FeedLimits: Equatable, Sendable {
    var iso: ClosedRange<Float> = 50...3200
    /// Seconds.
    var shutter: ClosedRange<Double> = 1.0 / 8000...1.0 / 3
    /// 35mm equivalents.
    var focal: ClosedRange<Double> = 24...120
    var hasFlash = false
    /// Whether sensitivity, shutter speed and white balance can be set by hand.
    var hasManual = true
    var qualities: [PhotoQuality] = [.standard]
}

/// Where pictures come from: the phone's camera, or sample photos in the simulator.
protocol Feed: AnyObject, Sendable {
    /// Called on the feed's own queue.
    var onFrame: (@Sendable (FeedFrame) -> Void)? { get set }
    var onSound: (@Sendable (CMSampleBuffer) -> Void)? { get set }
    var onLimits: (@Sendable (FeedLimits) -> Void)? { get set }
    /// `true` when something else takes the camera away, `false` when it is back.
    var onInterruption: (@Sendable (Bool) -> Void)? { get set }

    func start() async throws
    func stop()
    func flip()
    func setVideo(_ on: Bool, fps: Int, sound: Bool)
    func setFocal(_ millimetres: Double)
    func setBias(_ stops: Float)
    /// `nil` means automatic. With one of the two set, the other follows the light.
    func setManual(iso: Float?, shutter: Double?)
    func setWhiteBalance(kelvin: Float?)
    func setSteady(_ on: Bool)
    func setQuality(_ quality: PhotoQuality)
    func setTorch(_ on: Bool)
    /// Point in the upright picture, 0...1.
    func focus(at point: CGPoint, lock: Bool)
    /// Back to following the middle of the picture.
    func unlock()
    func take(_ settings: ShutterSettings) async throws -> Exposure
}
