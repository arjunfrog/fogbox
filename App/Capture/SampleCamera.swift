import AVFoundation
import FilmKit
import Metal
import UIKit

/// Stands in for the camera in the simulator: pans slowly over bundled photos.
/// "Flip" moves on to the next one.
final class SampleCamera: Feed, @unchecked Sendable {
    var onFrame: (@Sendable (FeedFrame) -> Void)?
    var onSound: (@Sendable (CMSampleBuffer) -> Void)?
    var onLimits: (@Sendable (FeedLimits) -> Void)?
    var onInterruption: (@Sendable (Bool) -> Void)?

    private let queue = DispatchQueue(label: "fogbox.samples", qos: .userInteractive)
    private let photos: [(data: Data, texture: MTLTexture)]
    private var index = 0
    private var timer: DispatchSourceTimer?
    private var fps = 30
    private var focal: Float = 35

    init(darkroom: Darkroom) {
        photos = Samples.all.compactMap { sample in
            guard let image = Darkroom.read(sample.url, maxEdge: 1920).flatMap(Self.upright),
                  let data = UIImage(cgImage: image).jpegData(compressionQuality: 0.95),
                  let texture = try? darkroom.load(image) else { return nil }
            return (data, texture)
        }
    }

    /// Cuts the 3:4 picture a phone held upright would see.
    private static func upright(_ image: CGImage) -> CGImage? {
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let width = min(w, h * 3 / 4), height = width * 4 / 3
        return image.cropping(to: CGRect(x: (w - width) / 2, y: (h - height) / 2, width: width, height: height))
    }

    func start() async throws {
        guard !photos.isEmpty else { throw FeedProblem.noCamera }
        queue.async {
            self.run()
            var limits = FeedLimits()
            limits.hasFlash = true
            self.onLimits?(limits)
        }
    }

    func stop() {
        queue.async {
            self.timer?.cancel()
            self.timer = nil
        }
    }

    private func run() {
        timer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: 1 / Double(fps))
        timer.setEventHandler { [weak self] in self?.tick() }
        timer.resume()
        self.timer = timer
    }

    private var zoom: Float { max(focal / 28, 1) }

    private func tick() {
        let now = CMClockGetTime(CMClockGetHostTimeClock())
        let drift = Float(sin(now.seconds * 0.4)) * 0.03 + 1.04
        onFrame?(FeedFrame(negative: Negative(texture: photos[index].texture, zoom: zoom * drift), time: now))
    }

    func flip() { queue.async { self.index = (self.index + 1) % self.photos.count } }

    func setVideo(_ on: Bool, fps: Int, sound: Bool) {
        queue.async {
            self.fps = on ? fps : 30
            if self.timer != nil { self.run() }
        }
    }

    func setFocal(_ millimetres: Double) { queue.async { self.focal = Float(millimetres) } }
    func setBias(_ stops: Float) {}
    func setManual(iso: Float?, shutter: Double?) {}
    func setWhiteBalance(kelvin: Float?) {}
    func setSteady(_ on: Bool) {}
    func setQuality(_ quality: PhotoQuality) {}
    func setTorch(_ on: Bool) {}
    func focus(at point: CGPoint, lock: Bool) {}
    func unlock() {}

    func take(_ settings: ShutterSettings) async throws -> Exposure {
        await withCheckedContinuation { done in
            queue.async { done.resume(returning: Exposure(source: .file(self.photos[self.index].data, isRaw: false), zoom: self.zoom)) }
        }
    }
}

struct Sample: Identifiable, Sendable {
    var name: String
    var url: URL
    var id: String { name }
}

/// Bundled CC0 photos. Also used for the "see samples" page of each camera.
enum Samples {
    static let all: [Sample] = (Bundle.main.urls(forResourcesWithExtension: "jpg", subdirectory: "Samples") ?? [])
        .sorted { $0.lastPathComponent < $1.lastPathComponent }
        .map { Sample(name: $0.deletingPathExtension().lastPathComponent, url: $0) }
}
