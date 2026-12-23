import AVFoundation
import FilmKit
import Metal
import QuartzCore
import SwiftUI
import os

/// Develops the live feed and shows it, and copies it to a clip while recording.
final class Finder: @unchecked Sendable {
    /// What the finder should look like right now. Written from the main actor.
    struct Look: Sendable {
        var camera: Camera
        var film: Film
        var recipe: Recipe
        /// Quarter turns the phone has been rotated clockwise from portrait.
        var turns = 0
    }

    let layer = CAMetalLayer()
    private let darkroom: Darkroom
    private let busy = DispatchSemaphore(value: 2)
    private let state: OSAllocatedUnfairLock<State>
    private var started: CMTime?

    private struct State: @unchecked Sendable {
        var look: Look
        var drawable = CGSize.zero
        var recorder: ClipRecorder?
        /// The first half of a double exposure.
        var ghost: Negative?
        var taken: [Negative] = []
        var latest: FeedFrame?
        var failures = 0
    }

    init(darkroom: Darkroom, look: Look) {
        self.darkroom = darkroom
        state = OSAllocatedUnfairLock(uncheckedState: State(look: look))
        layer.device = darkroom.device
        layer.pixelFormat = .bgra8Unorm
        layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        layer.framebufferOnly = true
        layer.isOpaque = false
        layer.maximumDrawableCount = 3
    }

    var look: Look {
        get { state.withLock { $0.look } }
        set { state.withLock { $0.look = newValue } }
    }

    var latest: FeedFrame? { state.withLock { $0.latest } }

    func setGhost(_ negative: Negative?) { state.withLock { $0.ghost = negative } }

    /// Pictures already on a multi-exposure print. Shown in their own cells.
    func setTaken(_ negatives: [Negative]) { state.withLock { $0.taken = negatives } }

    @MainActor func resize(_ size: CGSize, scale: CGFloat) {
        let pixels = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        guard pixels.width > 0, pixels.height > 0 else { return }
        layer.drawableSize = pixels
        state.withLock { $0.drawable = pixels }
    }

    // MARK: Recording

    func startRecording(sound: Bool, onFailure: @escaping @Sendable () -> Void) throws {
        let (look, latest) = state.withLock { ($0.look, $0.latest) }
        guard let latest else { throw FeedProblem.captureFailed }
        let negative = turned(latest.negative, look.turns)
        let aspect = Darkroom.aspect(of: negative, camera: look.camera, recipe: look.recipe)
        let size = Darkroom.printSize(aspect: aspect, camera: look.camera, recipe: look.recipe, longEdge: 1920)
        let recorder = try ClipRecorder(width: size.width, height: size.height, fps: look.camera.motion.fps, sound: sound, device: darkroom.device, onFailure: onFailure)
        state.withLock { $0.recorder = recorder }
    }

    func stopRecording() async throws -> URL? {
        let recorder = state.withLock { s in
            defer { s.recorder = nil }
            return s.recorder
        }
        return try await recorder?.finish()
    }

    func hear(_ sample: CMSampleBuffer) {
        state.withLock { $0.recorder }?.append(sound: sample)
    }

    // MARK: Drawing

    /// The feed is upright when the phone is. With the phone turned clockwise the
    /// scene lies the other way in it, so the picture needs the same turn again.
    private func turned(_ n: Negative, _ turns: Int) -> Negative {
        var n = n
        n.turns = (n.turns + turns) % 4
        return n
    }

    /// Follows a point on the screen, 0...1 across the print as it is shown, back to
    /// the same point in the feed. Returns `nil` on a border.
    func origin(of point: CGPoint) -> CGPoint? {
        let (look, latest) = state.withLock { ($0.look, $0.latest) }
        guard let latest else { return nil }
        func clockwise(_ p: SIMD2<Float>, _ quarters: Int) -> SIMD2<Float> {
            (0..<quarters % 4).reduce(p) { p, _ in [1 - p.y, p.x] }
        }
        let onPrint = clockwise([Float(point.x), Float(point.y)], look.turns)
        return Darkroom.origin(of: onPrint, on: turned(latest.negative, look.turns), camera: look.camera, recipe: look.recipe)
            .map { clockwise($0, 4 - look.turns) }
            .map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.y)) }
    }

    /// Called on the feed's queue for every frame.
    func show(_ frame: FeedFrame) {
        var (look, drawableSize, recorder, ghost, taken) = state.withLockUnchecked { s in
            s.latest = frame
            return (s.look, s.drawable, s.recorder, s.ghost, s.taken)
        }
        guard drawableSize.width > 0, busy.wait(timeout: .now()) == .success else { return }
        guard let buffer = darkroom.queue.makeCommandBuffer() else {
            busy.signal()
            return
        }
        let busy = busy
        buffer.addCompletedHandler { _ in
            _ = frame.backing
            busy.signal()
        }
        do {
            if started == nil { started = frame.time }
            let time = (frame.time - started!).seconds
            let negative = turned(frame.negative, look.turns)
            let edge = recorder.map { max($0.width, $0.height) } ?? min(Int(max(drawableSize.width, drawableSize.height)), 1600)
            // Clocks burned into a clip have to keep running.
            look.recipe.date = .now
            let exposures = taken + Array(repeating: negative, count: max(look.camera.exposures - taken.count, 1))
            let print = try darkroom.develop(
                exposures, second: ghost, camera: look.camera, film: look.film, recipe: look.recipe,
                longEdge: edge, time: time, in: buffer
            )
            if let recorder, let page = recorder.page(at: frame.time) {
                let pass = MTLRenderPassDescriptor()
                pass.colorAttachments[0].texture = page.texture
                pass.colorAttachments[0].loadAction = .dontCare
                pass.colorAttachments[0].storeAction = .store
                do {
                    try darkroom.draw(print, pass: pass, format: .bgra8Unorm, in: buffer)
                } catch {
                    recorder.skip(page)
                    throw error
                }
                buffer.addCompletedHandler { b in
                    if b.error == nil { recorder.append(page) } else { recorder.skip(page) }
                }
            }
            if let drawable = layer.nextDrawable() {
                let pass = MTLRenderPassDescriptor()
                pass.colorAttachments[0].texture = drawable.texture
                pass.colorAttachments[0].loadAction = .clear
                pass.colorAttachments[0].clearColor = MTLClearColor()
                pass.colorAttachments[0].storeAction = .store
                // Turn the print back so that it stays put on the screen.
                let turns = (4 - look.turns) % 4
                let sideways = turns % 2 == 1
                let shown = SIMD2(Float(sideways ? print.height : print.width), Float(sideways ? print.width : print.height))
                let view = SIMD2(Float(drawableSize.width), Float(drawableSize.height))
                let k = min(view.x / shown.x, view.y / shown.y)
                let half = shown * k / view
                try darkroom.draw(
                    print, rect: [-half.x, -half.y, half.x, half.y], turns: turns,
                    pass: pass, format: .bgra8Unorm, in: buffer
                )
                buffer.present(drawable)
            }
        } catch {
            Logger(subsystem: "app.fogbox", category: "finder").error("Frame dropped: \(error)")
        }
        buffer.commit()
    }
}

struct FinderView: UIViewRepresentable {
    let finder: Finder

    final class Host: UIView {
        var finder: Finder?
        override func layoutSubviews() {
            super.layoutSubviews()
            guard let finder else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            finder.layer.frame = bounds
            CATransaction.commit()
            finder.resize(bounds.size, scale: traitCollection.displayScale)
        }
    }

    func makeUIView(context: Context) -> Host {
        let view = Host()
        view.finder = finder
        view.isUserInteractionEnabled = false
        view.layer.addSublayer(finder.layer)
        return view
    }

    func updateUIView(_ view: Host, context: Context) {}
}
