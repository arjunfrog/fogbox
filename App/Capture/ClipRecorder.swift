import AVFoundation
import CoreVideo
import FilmKit
import Metal
import os

/// Writes developed frames and sound to a movie file.
///
/// A frame is claimed with `page(at:)` when it is sent to the GPU and handed
/// back with `append` or `skip` when the GPU is done. `finish` waits for every
/// claimed page and all sound, so stopping never cuts off the end.
final class ClipRecorder: @unchecked Sendable {
    let width: Int
    let height: Int

    private let url: URL
    private let writer: AVAssetWriter
    private let video: AVAssetWriterInput
    private let audio: AVAssetWriterInput?
    private let adaptor: AVAssetWriterInputPixelBufferAdaptor
    private let cache: CVMetalTextureCache
    private let queue = DispatchQueue(label: "fogbox.recorder")
    /// Pages and sound on their way to the file.
    private let underway = DispatchGroup()
    private let claims = OSAllocatedUnfairLock(uncheckedState: Claims())
    private let onFailure: (@Sendable () -> Void)?
    // Confined to `queue`.
    private var frames = 0
    private var hasFailed = false

    private struct Claims {
        var start: CMTime?
        var last: CMTime?
        var isClosed = false
        /// Sound that got here before the first frame did.
        var early: [CMSampleBuffer] = []
    }

    /// - Parameter live: Drop frames rather than wait when the encoder falls behind.
    /// - Parameter onFailure: Called once if the file cannot be written any further.
    init(width: Int, height: Int, fps: Int, sound: Bool, live: Bool = true, device: MTLDevice, onFailure: (@Sendable () -> Void)? = nil) throws {
        self.width = width
        self.height = height
        self.onFailure = onFailure
        url = .temporaryDirectory.appending(path: "\(UUID().uuidString).mov")
        writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
            ],
            // Grain is expensive to encode. Too low a rate turns it to mush.
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: width * height * fps / 3,
                AVVideoExpectedSourceFrameRateKey: fps,
            ],
        ])
        video.expectsMediaDataInRealTime = live
        adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ])
        if sound {
            let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 96_000,
            ])
            input.expectsMediaDataInRealTime = true
            audio = input
        } else {
            audio = nil
        }
        var cache: CVMetalTextureCache?
        CVMetalTextureCacheCreate(nil, nil, device, nil, &cache)
        guard let cache else { throw Darkroom.Problem.noMemory }
        self.cache = cache
        writer.add(video)
        if let audio { writer.add(audio) }
        guard writer.startWriting() else { throw writer.error ?? FeedProblem.clipFailed }
    }

    struct Page: @unchecked Sendable {
        var pixels: CVPixelBuffer
        var texture: MTLTexture
        var backing: CVMetalTexture
        var time: CMTime
    }

    /// Claims a blank page to draw the frame for `time` on.
    func page(at time: CMTime) -> Page? {
        let isClaimed = claims.withLock { c in
            guard !c.isClosed, writer.status == .writing else { return false }
            if let last = c.last, time <= last { return false }
            c.last = time
            underway.enter()
            if c.start == nil {
                // Sound is let in from here on, before the first frame is drawn.
                c.start = time
                writer.startSession(atSourceTime: time)
                c.early.forEach { write(sound: $0, from: time) }
                c.early = []
            }
            return true
        }
        guard isClaimed else {
            queue.async { self.checkForFailure() }
            return nil
        }
        guard let page = blank(time) else {
            underway.leave()
            return nil
        }
        return page
    }

    private func blank(_ time: CMTime) -> Page? {
        guard let pool = adaptor.pixelBufferPool else { return nil }
        var pixels: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pixels)
        guard let pixels else { return nil }
        // The renderer writes sRGB. Saying so lets the writer convert it to the
        // video curve instead of only relabelling it.
        for (key, value) in [
            (kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2),
            (kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_sRGB),
            (kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2),
        ] { CVBufferSetAttachment(pixels, key, value, .shouldPropagate) }
        var backing: CVMetalTexture?
        CVMetalTextureCacheCreateTextureFromImage(
            nil, cache, pixels, [kCVMetalTextureUsage: MTLTextureUsage.renderTarget.rawValue] as CFDictionary,
            .bgra8Unorm, width, height, 0, &backing
        )
        guard let backing, let texture = CVMetalTextureGetTexture(backing) else { return nil }
        return Page(pixels: pixels, texture: texture, backing: backing, time: time)
    }

    /// Hands back a drawn page. Frames must come back in the order they were claimed.
    func append(_ page: Page) {
        queue.async { [self] in
            defer { underway.leave() }
            guard writer.status == .writing, video.isReadyForMoreMediaData else { return checkForFailure() }
            write(page)
        }
    }

    /// The same, but waits for the encoder instead of dropping the frame.
    func appendWaiting(_ page: Page) async throws {
        defer { underway.leave() }
        while !video.isReadyForMoreMediaData {
            guard writer.status == .writing else { throw writer.error ?? FeedProblem.clipFailed }
            try await Task.sleep(for: .milliseconds(4))
        }
        await withCheckedContinuation { done in
            queue.async { [self] in
                write(page)
                done.resume()
            }
        }
    }

    /// Hands back a page that could not be drawn.
    func skip(_ page: Page) { underway.leave() }

    private func write(_ page: Page) {
        if adaptor.append(page.pixels, withPresentationTime: page.time) { frames += 1 } else { checkForFailure() }
    }

    private func checkForFailure() {
        guard writer.status == .failed, !hasFailed else { return }
        hasFailed = true
        onFailure?()
    }

    func append(sound sample: CMSampleBuffer) {
        guard audio != nil else { return }
        claims.withLockUnchecked { c in
            guard !c.isClosed else { return }
            if let start = c.start {
                write(sound: sample, from: start)
            } else {
                c.early.append(sample)
                // The first frame is never more than a moment away.
                if c.early.count > 40 { c.early.removeFirst() }
            }
        }
    }

    /// Called with the claims locked, so nothing can slip in behind `finish`.
    private func write(sound sample: CMSampleBuffer, from start: CMTime) {
        // The writer trims a sample that began just before the first frame.
        guard sample.presentationTimeStamp + sample.duration > start else { return }
        nonisolated(unsafe) let sample = sample
        underway.enter()
        queue.async { [self] in
            defer { underway.leave() }
            guard let audio, writer.status == .writing, audio.isReadyForMoreMediaData else { return checkForFailure() }
            audio.append(sample)
        }
    }

    /// Closes the file. Returns `nil` if it was stopped before the first frame.
    func finish() async throws -> URL? {
        let hasBegun = claims.withLock { c in
            c.isClosed = true
            c.early = []
            return c.start != nil
        }
        let hasFrames = await withCheckedContinuation { done in
            underway.notify(queue: queue) { [self] in
                if frames > 0, writer.status == .writing {
                    video.markAsFinished()
                    audio?.markAsFinished()
                }
                done.resume(returning: frames > 0)
            }
        }
        if writer.status == .failed { throw writer.error ?? FeedProblem.clipFailed }
        guard hasFrames else {
            writer.cancelWriting()
            if hasBegun { throw FeedProblem.clipFailed }
            return nil
        }
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? FeedProblem.clipFailed }
        return url
    }
}
