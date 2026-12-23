import AVFoundation
import CoreGraphics
import CoreImage
import FilmKit
import Foundation
import ImageIO
import Metal
import UniformTypeIdentifiers
import Vision

enum LabProblem: LocalizedError {
    /// The picture is on disk, but it could not be printed.
    case unprinted
    /// The app was closed before the clip was in place.
    case lost

    var errorDescription: String? {
        switch self {
        case .unprinted: String(localized: "That picture could not be developed. Its negative is safe, and Fogbox tries again the next time it starts.")
        case .lost: String(localized: "Fogbox was closed before the last clip was saved, and it could not be recovered.")
        }
    }
}

/// Develops and files pictures away from the main thread. Work is done one
/// piece at a time, so taking pictures quickly cannot run out of memory.
actor Lab {
    static let printEdge = 4032

    private let darkroom: Darkroom
    private let library = FilmLibrary.shared
    /// The last negatives that were opened, so that dragging a slider in the
    /// darkroom does not read the file again for every step.
    private var open: (id: UUID, edge: Int, negatives: [Negative], second: Negative?)?

    init(darkroom: Darkroom) { self.darkroom = darkroom }

    // MARK: New pictures

    /// Stores a fresh picture on the roll and develops it.
    ///
    /// The negative goes to disk first, so the picture survives if the app is
    /// closed or the print fails. Calling this again with the same frame is safe.
    func file(_ frame: Frame, _ exposures: [Exposure], second: Exposure? = nil, keepNegative: Bool, decoder: RawDecoder) throws -> Frame {
        if let saved = Roll.saved(in: frame.folder) { return try finish(saved, keepNegative: keepNegative, decoder: decoder) }
        var frame = frame
        frame.negatives = []
        try FileManager.default.createDirectory(at: frame.folder, withIntermediateDirectories: true)
        do {
            for (i, exposure) in exposures.enumerated() {
                frame.negatives.append(try store(exposure, name: "negative-\(i + 1)", in: frame.folder))
            }
            if let second { frame.second = try store(second, name: "second", in: frame.folder) }
            try Roll.save(frame)
        } catch {
            try? FileManager.default.removeItem(at: frame.folder)
            throw error
        }
        defer { darkroom.tidy() }
        let edge = negativeEdge(library.camera(frame.recipe.camera))
        let negatives = try exposures.map { try negative(from: $0, maxEdge: edge, decoder: decoder) }
        let other = try second.map { try negative(from: $0, maxEdge: edge, decoder: decoder) }
        return try firstPrint(frame, negatives, other, keepNegative: keepNegative)
    }

    /// Finishes a frame that was saved but never printed.
    func rescue(_ frame: Frame, keepNegative: Bool, decoder: RawDecoder) async throws -> Frame {
        if frame.kind == .photo { return try finish(frame, keepNegative: keepNegative, decoder: decoder) }
        guard FileManager.default.fileExists(atPath: frame.printURL.path) else {
            try? FileManager.default.removeItem(at: frame.folder)
            throw LabProblem.lost
        }
        return try await label(frame)
    }

    private func finish(_ frame: Frame, keepNegative: Bool, decoder: RawDecoder) throws -> Frame {
        defer { close() }
        let (negatives, second) = try load(frame, maxEdge: negativeEdge(library.camera(frame.recipe.camera)), decoder: decoder)
        return try firstPrint(frame, negatives, second, keepNegative: keepNegative)
    }

    private func firstPrint(_ frame: Frame, _ negatives: [Negative], _ second: Negative?, keepNegative: Bool) throws -> Frame {
        var frame = frame
        let camera = library.camera(frame.recipe.camera)
        do {
            let image = try darkroom.print(
                negatives, second: second, camera: camera, film: library.film(frame.recipe.film),
                recipe: frame.recipe, longEdge: printEdge(negatives, camera, frame.recipe)
            )
            try write(image, for: &frame)
            let spent = keepNegative && camera.keepsNegative ? [] : frame.negatives + [frame.second].compactMap(\.self)
            if !spent.isEmpty { (frame.negatives, frame.second) = ([], nil) }
            try Roll.save(frame)
            for s in spent { try? FileManager.default.removeItem(at: frame.folder.appending(path: s.file)) }
            return frame
        } catch let error as MTLCommandBufferError {
            throw error
        } catch {
            throw LabProblem.unprinted
        }
    }

    /// Several pictures on one print each need fewer pixels.
    private func negativeEdge(_ camera: Camera) -> Int {
        switch camera.exposures {
        case 1: Self.printEdge
        case 2: 2800
        default: 2048
        }
    }

    /// Small negatives are not blown up beyond their own detail.
    private func printEdge(_ negatives: [Negative], _ camera: Camera, _ recipe: Recipe) -> Int {
        let n = negatives[0]
        let aspect = Darkroom.aspect(of: n, camera: camera, recipe: recipe)
        let size = n.uprightSize
        let have = Float(size.width / size.height)
        let long = aspect >= 1
            ? Float(size.width) * min(aspect / have, 1)
            : Float(size.height) * min(have / aspect, 1)
        let columns: Float = camera.exposures > 1 ? 2 : 1
        let wanted = long / n.zoom * columns * (camera.frame.style == .none || !recipe.frame ? 1 : 1.25)
        return min(max(Int(wanted), 1600), Self.printEdge)
    }

    private func negative(from exposure: Exposure, maxEdge: Int, decoder: RawDecoder) throws -> Negative {
        switch exposure.source {
        case .frame(let frame):
            var n = frame.negative
            n.turns = (n.turns + exposure.turns) % 4
            return n
        case .file(let data, let isRaw):
            return try negative(data, isRaw: isRaw, turns: exposure.turns, zoom: exposure.zoom, maxEdge: maxEdge, decoder: decoder)
        }
    }

    private func negative(_ data: Data, isRaw: Bool, turns: Int, zoom: Float, maxEdge: Int, decoder: RawDecoder) throws -> Negative {
        if isRaw {
            let texture = try darkroom.load(raw: data, maxEdge: maxEdge, decoder: decoder.version)
            return Negative(texture: texture, turns: turns, isSceneLinear: true, zoom: zoom)
        }
        guard let image = Darkroom.read(data, maxEdge: maxEdge) else { throw Darkroom.Problem.unreadable }
        return Negative(texture: try darkroom.load(image), turns: turns, zoom: zoom)
    }

    private func store(_ exposure: Exposure, name: String, in folder: URL) throws -> Frame.Stored {
        switch exposure.source {
        case .file(let data, let isRaw):
            let type = isRaw ? "dng" : CGImageSourceCreateWithData(data as CFData, nil)
                .flatMap { CGImageSourceGetType($0) }
                .flatMap { UTType($0 as String)?.preferredFilenameExtension } ?? "heic"
            let file = "\(name).\(type)"
            try data.write(to: folder.appending(path: file))
            return .init(file: file, isRaw: isRaw, turns: exposure.turns, zoom: exposure.zoom)
        case .frame(let frame):
            let file = "\(name).heic"
            var negative = frame.negative
            negative.turns = (negative.turns + exposure.turns) % 4
            try Self.write(try darkroom.image(from: negative.texture), to: folder.appending(path: file), type: .heic)
            return .init(file: file, turns: negative.turns, zoom: negative.zoom)
        }
    }

    // MARK: The darkroom

    /// Develops a frame from the roll again, without saving it.
    func proof(_ frame: Frame, recipe: Recipe, longEdge: Int, decoder: RawDecoder) throws -> CGImage {
        let (negatives, second) = try load(frame, maxEdge: longEdge <= 1600 ? 2016 : Self.printEdge, decoder: decoder)
        return try darkroom.print(
            negatives, second: second, camera: library.camera(recipe.camera), film: library.film(recipe.film),
            recipe: recipe, longEdge: longEdge
        )
    }

    /// Replaces the print of a frame.
    func reprint(_ frame: Frame, recipe: Recipe, decoder: RawDecoder) throws -> Frame {
        let camera = library.camera(recipe.camera)
        let (negatives, second) = try load(frame, maxEdge: negativeEdge(camera), decoder: decoder)
        let image = try darkroom.print(
            negatives, second: second, camera: camera, film: library.film(recipe.film),
            recipe: recipe, longEdge: printEdge(negatives, camera, recipe)
        )
        var frame = frame
        frame.recipe = recipe
        frame.version += 1
        try write(image, for: &frame)
        try Roll.save(frame)
        close()
        return frame
    }

    /// Lets go of the negatives held for the darkroom.
    func close() {
        open = nil
        darkroom.tidy()
    }

    private func load(_ frame: Frame, maxEdge: Int, decoder: RawDecoder) throws -> ([Negative], Negative?) {
        if let open, open.id == frame.id, open.edge >= maxEdge { return (open.negatives, open.second) }
        open = nil
        func read(_ s: Frame.Stored) throws -> Negative {
            let data = try Data(contentsOf: frame.folder.appending(path: s.file))
            return try negative(data, isRaw: s.isRaw, turns: s.turns, zoom: s.zoom, maxEdge: maxEdge, decoder: decoder)
        }
        let negatives = try frame.negatives.map(read)
        guard !negatives.isEmpty else { throw Darkroom.Problem.unreadable }
        let second = try frame.second.map(read)
        open = (frame.id, maxEdge, negatives, second)
        return (negatives, second)
    }

    // MARK: Samples

    func sample(_ url: URL, camera: Camera, film: Film, longEdge: Int) throws -> CGImage {
        guard let image = Darkroom.read(url, maxEdge: 1400) else { throw Darkroom.Problem.unreadable }
        let negative = Negative(texture: try darkroom.load(image))
        // A fixed seed and date, so samples do not change between visits.
        let recipe = Recipe(camera: camera, film: film, seed: 41, date: Date(timeIntervalSince1970: 1_091_880_000))
        return try darkroom.print(
            Array(repeating: negative, count: camera.exposures), camera: camera, film: film,
            recipe: recipe, longEdge: longEdge, time: 2
        )
    }

    // MARK: Clips

    func file(_ frame: Frame, clip url: URL) async throws -> Frame {
        if !FileManager.default.fileExists(atPath: frame.printURL.path) {
            try FileManager.default.createDirectory(at: frame.folder, withIntermediateDirectories: true)
            do {
                // Without this next to it, the clip could not be found again.
                try Roll.save(frame)
                try FileManager.default.moveItem(at: url, to: frame.printURL)
            } catch {
                try? FileManager.default.removeItem(at: frame.folder)
                throw error
            }
        }
        return try await label(frame)
    }

    /// Adds the size and the thumbnail of a clip that is already in place.
    private func label(_ frame: Frame) async throws -> Frame {
        var frame = frame
        let asset = AVURLAsset(url: frame.printURL)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw Darkroom.Problem.unreadable }
        let size = try await track.load(.naturalSize)
        frame.width = Int(size.width)
        frame.height = Int(size.height)
        // A clip that plays belongs on the roll, with or without a thumbnail.
        if let image = try? await AVAssetImageGenerator(asset: asset).image(at: CMTime(value: 1, timescale: 10)).image {
            try? Self.writeThumb(image, to: frame.thumbURL)
        }
        try Roll.save(frame)
        return frame
    }

    /// Lines up a short burst on its centre and rocks through it, so whatever
    /// is in the middle stays put while the background swings.
    func wiggle(_ frame: Frame, _ burst: [Negative]) async throws -> Frame {
        let recipe = frame.recipe
        guard burst.count > 1 else { throw FeedProblem.captureFailed }
        let camera = library.camera(recipe.camera), film = library.film(recipe.film)
        let images = try burst.map { try darkroom.image(from: $0.texture) }
        let shifts = Self.align(images)
        // Zoom in just enough that no shifted frame shows its edge.
        let reach = shifts.map { max(abs($0.x), abs($0.y)) }.max() ?? 0
        let margin = 1 + min(reach, 0.12) * 2
        var prints: [CGImage] = []
        for (image, shift) in zip(images, shifts) {
            let w = CGFloat(image.width), h = CGFloat(image.height)
            let size = CGSize(width: w / margin, height: h / margin)
            let limit = CGPoint(x: (w - size.width) / 2, y: (h - size.height) / 2)
            let dx = min(max(shift.x * w, -limit.x), limit.x), dy = min(max(shift.y * h, -limit.y), limit.y)
            let crop = CGRect(x: limit.x + dx, y: limit.y + dy, width: size.width, height: size.height).integral
            guard let cropped = image.cropping(to: crop) else { continue }
            var n = Negative(texture: try darkroom.load(cropped))
            n.turns = burst[0].turns
            n.zoom = burst[0].zoom
            var r = recipe
            r.seed = recipe.seed &+ UInt32(prints.count)
            // One leak for the whole clip, not a new one per frame.
            r.leak = recipe.leak ?? 0
            prints.append(try darkroom.print([n], camera: camera, film: film, recipe: r, longEdge: 1440))
        }
        guard let first = prints.first, prints.count > 1 else { throw FeedProblem.captureFailed }
        let order = Array(prints.indices) + prints.indices.dropFirst().dropLast().reversed()
        let sheets = try prints.map(darkroom.load)
        let recorder = try ClipRecorder(width: first.width, height: first.height, fps: 12, sound: false, live: false, device: darkroom.device)
        for i in 0..<(order.count * 6) {
            guard let page = recorder.page(at: CMTime(value: CMTimeValue(i), timescale: 12)) else { throw Darkroom.Problem.noMemory }
            do {
                try paint(sheets[order[i % order.count]], on: page)
            } catch {
                recorder.skip(page)
                throw error
            }
            try await recorder.appendWaiting(page)
        }
        guard let url = try await recorder.finish() else { throw FeedProblem.captureFailed }
        defer { darkroom.tidy() }
        return try await file(frame, clip: url)
    }

    private func paint(_ sheet: MTLTexture, on page: ClipRecorder.Page) throws {
        // `load` gives an sRGB texture, so draw into an sRGB view to match.
        guard let view = page.texture.makeTextureView(pixelFormat: .bgra8Unorm_srgb),
              let buffer = darkroom.queue.makeCommandBuffer() else { throw Darkroom.Problem.noMemory }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = view
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        try darkroom.draw(sheet, pass: pass, format: .bgra8Unorm_srgb, in: buffer)
        buffer.commit()
        buffer.waitUntilCompleted()
        if let error = buffer.error { throw error }
    }

    /// Offsets of each image against the middle one, as fractions of its size.
    private static func align(_ images: [CGImage]) -> [CGPoint] {
        let middle = images[images.count / 2]
        let (w, h) = (CGFloat(middle.width), CGFloat(middle.height))
        // Compare the middle of the frame only: that is where the subject is.
        let core = CGRect(x: w * 0.3, y: h * 0.25, width: w * 0.4, height: h * 0.5).integral
        guard let target = middle.cropping(to: core) else { return images.map { _ in .zero } }
        return images.map { image in
            guard let piece = image.cropping(to: core) else { return .zero }
            let request = VNTranslationalImageRegistrationRequest(targetedCGImage: target)
            try? VNImageRequestHandler(cgImage: piece).perform([request])
            guard let t = request.results?.first?.alignmentTransform else { return .zero }
            // Vision moves the image onto the target with its y axis up; the
            // crop moves the other way with y down.
            return CGPoint(x: -t.tx / w, y: t.ty / h)
        }
    }

    // MARK: Files

    private func write(_ image: CGImage, for frame: inout Frame) throws {
        frame.width = image.width
        frame.height = image.height
        let camera = library.camera(frame.recipe.camera), film = library.film(frame.recipe.film)
        let fresh = frame.folder.appending(path: "new-print.heic"), freshThumb = frame.folder.appending(path: "new-thumb.jpg")
        do {
            try Self.write(image, to: fresh, type: .heic, properties: [
                kCGImagePropertyExifDictionary: [
                    kCGImagePropertyExifDateTimeOriginal: Self.exifDate(frame.date),
                    kCGImagePropertyExifUserComment: "\(camera.name), \(film.name)",
                ],
                kCGImagePropertyTIFFDictionary: [
                    kCGImagePropertyTIFFSoftware: "Fogbox",
                    kCGImagePropertyTIFFDateTime: Self.exifDate(frame.date),
                ],
            ])
            try Self.writeThumb(image, to: freshThumb)
        } catch {
            try? FileManager.default.removeItem(at: fresh)
            try? FileManager.default.removeItem(at: freshThumb)
            throw error
        }
        // Both are complete, so an old print is only touched now.
        try Self.swap(fresh, into: frame.printURL)
        try Self.swap(freshThumb, into: frame.thumbURL)
    }

    private static func swap(_ fresh: URL, into url: URL) throws {
        if FileManager.default.fileExists(atPath: url.path) {
            _ = try FileManager.default.replaceItemAt(url, withItemAt: fresh)
        } else {
            try FileManager.default.moveItem(at: fresh, to: url)
        }
    }

    private static func exifDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return f.string(from: date)
    }

    private static func writeThumb(_ image: CGImage, to url: URL) throws {
        let k = min(600 / CGFloat(max(image.width, image.height)), 1)
        let (w, h) = (Int(CGFloat(image.width) * k), Int(CGFloat(image.height) * k))
        guard let g = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { throw Darkroom.Problem.noMemory }
        g.interpolationQuality = .high
        g.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let small = g.makeImage() else { throw Darkroom.Problem.noMemory }
        try write(small, to: url, type: .jpeg)
    }

    static func write(_ image: CGImage, to url: URL, type: UTType, properties: [CFString: Any] = [:]) throws {
        guard let d = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        var properties = properties
        properties[kCGImageDestinationLossyCompressionQuality] = 0.93
        CGImageDestinationAddImage(d, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(d) else { throw CocoaError(.fileWriteUnknown) }
    }
}

/// Which of Apple's RAW decoders to use.
enum RawDecoder: String, CaseIterable, Identifiable, Sendable {
    case automatic, nine, eight
    var id: Self { self }

    var title: String {
        switch self {
        case .automatic: String(localized: "Newest")
        case .nine: "RAW 9"
        case .eight: "RAW 8"
        }
    }

    var version: CIRAWDecoderVersion? {
        switch self {
        case .automatic: nil
        case .nine: if #available(iOS 27, *) { .version9DNG } else { nil }
        case .eight: .version8DNG
        }
    }

    static var available: [RawDecoder] {
        if #available(iOS 27, *) { allCases } else { [.automatic, .eight] }
    }
}
