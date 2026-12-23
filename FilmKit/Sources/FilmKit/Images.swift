import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import Metal
import UniformTypeIdentifiers

extension Darkroom {
    /// Uploads a picture as an sRGB texture with a mip chain, already upright.
    public func load(_ image: CGImage) throws -> MTLTexture {
        let (w, h) = (image.width, image.height)
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm_srgb, width: w, height: h, mipmapped: true)
        d.usage = [.shaderRead, .renderTarget]
        guard
            let t = device.makeTexture(descriptor: d),
            let g = CGContext(
                data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )
        else { throw Problem.noMemory }
        g.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let data = g.data, let buffer = queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() else {
            throw Problem.noMemory
        }
        t.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: data, bytesPerRow: g.bytesPerRow)
        blit.generateMipmaps(for: t)
        blit.endEncoding()
        buffer.commit()
        buffer.waitUntilCompleted()
        return t
    }

    /// Reads a file at up to `maxEdge` pixels, applying its orientation tag.
    public static func read(_ url: URL, maxEdge: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return thumbnail(source, maxEdge)
    }

    public static func read(_ data: Data, maxEdge: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return thumbnail(source, maxEdge)
    }

    private static func thumbnail(_ source: CGImageSource, _ maxEdge: Int) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxEdge,
        ] as CFDictionary)
    }

    /// Copies a developed texture back to the CPU. Waits for the GPU.
    public func image(from texture: MTLTexture) throws -> CGImage {
        let (w, h) = (texture.width, texture.height)
        let stride = w * 4
        let isBGRA = texture.pixelFormat == .bgra8Unorm_srgb || texture.pixelFormat == .bgra8Unorm
        guard
            let bytes = device.makeBuffer(length: stride * h, options: .storageModeShared),
            let buffer = queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder()
        else { throw Problem.noMemory }
        blit.copy(
            from: texture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(),
            sourceSize: MTLSize(width: w, height: h, depth: 1),
            to: bytes, destinationOffset: 0, destinationBytesPerRow: stride, destinationBytesPerImage: stride * h
        )
        blit.endEncoding()
        buffer.commit()
        buffer.waitUntilCompleted()
        if let error = buffer.error { throw error }
        let data = Data(bytes: bytes.contents(), count: stride * h)
        guard
            let provider = CGDataProvider(data: data as CFData),
            let image = CGImage(
                width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: stride,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: isBGRA
                    ? CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
                    : CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
            )
        else { throw Problem.noMemory }
        return image
    }

    /// Decodes a DNG to scene linear light, with every tone and sharpening step off.
    public func load(raw data: Data, maxEdge: Int, decoder: CIRAWDecoderVersion? = nil) throws -> MTLTexture {
        guard let filter = CIRAWFilter(imageData: data, identifierHint: "com.adobe.raw-image") else { throw Problem.unreadable }
        if let decoder, filter.supportedDecoderVersions.contains(decoder) { filter.decoderVersion = decoder }
        filter.boostAmount = 0
        // The boost curve also places the midtones. Without it they sit about a
        // stop low, measured on DNGs from an iPhone XS and an iPhone 12 Pro.
        filter.exposure += 0.9
        filter.boostShadowAmount = 0
        filter.isGamutMappingEnabled = false
        if filter.isSharpnessSupported { filter.sharpnessAmount = 0 }
        if filter.isDetailSupported { filter.detailAmount = 0 }
        if filter.isContrastSupported { filter.contrastAmount = 0 }
        if filter.isLocalToneMapSupported { filter.localToneMapAmount = 0 }
        let size = filter.nativeSize
        filter.scaleFactor = Float(min(1, CGFloat(maxEdge) / max(size.width, size.height, 1)))
        guard var image = filter.outputImage else { throw Problem.unreadable }
        image = image.transformed(by: CGAffineTransform(translationX: -image.extent.minX, y: -image.extent.minY))
        let (w, h) = (Int(image.extent.width), Int(image.extent.height))
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: w, height: h, mipmapped: true)
        d.usage = [.shaderRead, .shaderWrite, .renderTarget]
        guard w > 0, h > 0, let t = device.makeTexture(descriptor: d), let buffer = queue.makeCommandBuffer() else { throw Problem.noMemory }
        let context = CIContext(mtlCommandQueue: queue, options: [.cacheIntermediates: false])
        let target = CIRenderDestination(mtlTexture: t, commandBuffer: buffer)
        target.isFlipped = true
        target.colorSpace = CGColorSpace(name: CGColorSpace.extendedLinearSRGB)!
        try context.startTask(toRender: image, to: target)
        guard let blit = buffer.makeBlitCommandEncoder() else { throw Problem.noMemory }
        blit.generateMipmaps(for: t)
        blit.endEncoding()
        buffer.commit()
        buffer.waitUntilCompleted()
        if let error = buffer.error { throw error }
        return t
    }

    /// Copies a frame out of a capture buffer so the buffer can be reused.
    public func keep(_ negative: Negative) throws -> Negative {
        let source = negative.texture
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: source.pixelFormat, width: source.width, height: source.height, mipmapped: true)
        d.usage = [.shaderRead, .renderTarget]
        d.storageMode = .private
        guard let t = device.makeTexture(descriptor: d), let buffer = queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() else {
            throw Problem.noMemory
        }
        blit.copy(from: source, sourceSlice: 0, sourceLevel: 0, to: t, destinationSlice: 0, destinationLevel: 0, sliceCount: 1, levelCount: 1)
        blit.generateMipmaps(for: t)
        blit.endEncoding()
        buffer.commit()
        buffer.waitUntilCompleted()
        if let error = buffer.error { throw error }
        var kept = negative
        kept.texture = t
        return kept
    }

    /// Develops a still and waits for it.
    public func print(
        _ exposures: [Negative], second: Negative? = nil, camera: Camera, film: Film, recipe: Recipe,
        longEdge: Int, time: Double = 0
    ) throws -> CGImage {
        guard let buffer = queue.makeCommandBuffer() else { throw Problem.noMemory }
        let texture = try develop(
            exposures, second: second, camera: camera, film: film, recipe: recipe,
            longEdge: longEdge, time: time, in: buffer
        )
        buffer.commit()
        buffer.waitUntilCompleted()
        if let error = buffer.error { throw error }
        return try image(from: texture)
    }
}
