import CoreGraphics
import Foundation
import Metal
import MetalPerformanceShaders

/// One exposed frame, ready to be developed.
public struct Negative: @unchecked Sendable {
    public var texture: MTLTexture
    /// Clockwise quarter turns that make the texture upright.
    public var turns: Int
    public var mirrored: Bool
    /// Scene linear data (from RAW) already has its highlights intact.
    public var isSceneLinear: Bool
    /// 1 keeps the whole picture. 2 keeps the middle half.
    public var zoom: Float

    public init(texture: MTLTexture, turns: Int = 0, mirrored: Bool = false, isSceneLinear: Bool = false, zoom: Float = 1) {
        self.texture = texture
        self.turns = ((turns % 4) + 4) % 4
        self.mirrored = mirrored
        self.isSceneLinear = isSceneLinear
        self.zoom = zoom
    }

    public var uprightSize: CGSize {
        turns % 2 == 0
            ? CGSize(width: texture.width, height: texture.height)
            : CGSize(width: texture.height, height: texture.width)
    }
}

/// Renders negatives through a camera and a film.
///
/// Not thread safe: use one instance per queue. The live preview and the
/// print worker each keep their own so that they never wait for each other.
public final class Darkroom {
    public enum Problem: Error { case noMetal, noShaders, noMemory, unreadable }

    public let device: MTLDevice
    public let queue: MTLCommandQueue
    private let library: MTLLibrary
    private var kernels: [String: MTLComputePipelineState] = [:]
    private var screen: [UInt: MTLRenderPipelineState] = [:]
    private var textures: [String: MTLTexture] = [:]
    private var blurs: [Float: MPSImageGaussianBlur] = [:]
    private var stampKey: StampKey?
    private var stampTexture: MTLTexture?
    private var curveKey: ToneCurves?
    private var curveTexture: MTLTexture?
    private let black: MTLTexture

    private struct StampKey: Hashable {
        var text: Stamp.Text, size: Float, width: Int, height: Int
    }

    public init(device: MTLDevice? = MTLCreateSystemDefaultDevice()) throws {
        guard let device, let queue = device.makeCommandQueue() else { throw Problem.noMetal }
        self.device = device
        self.queue = queue
        if let library = try? device.makeDefaultLibrary(bundle: .module) {
            self.library = library
        } else if let url = Bundle.module.url(forResource: "Film", withExtension: "metal") {
            // `swift test` copies the shader source instead of compiling it.
            library = try device.makeLibrary(source: String(contentsOf: url, encoding: .utf8), options: nil)
        } else {
            throw Problem.noShaders
        }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 1, height: 1, mipmapped: false)
        d.usage = .shaderRead
        guard let black = device.makeTexture(descriptor: d) else { throw Problem.noMemory }
        black.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: [UInt8](repeating: 0, count: 4), bytesPerRow: 4)
        self.black = black
    }

    // MARK: Geometry

    /// Width over height of one exposure, before any border.
    public static func aspect(of negative: Negative, camera: Camera, recipe: Recipe) -> Float {
        let size = negative.uprightSize
        let portrait = size.height > size.width
        let base = recipe.aspect ?? camera.aspects.first?.ratio ?? 1.5
        let wide = max(base, 1 / base)
        // Half frame bodies hold two upright frames side by side.
        if camera.exposures == 2 { return portrait ? 1 / wide : wide }
        return portrait ? 1 / wide : wide
    }

    /// Follows a point on the finished print back through the border, the lens and
    /// the crop to the upright negative. Points run 0...1 from the top left.
    /// Returns `nil` on a border.
    public static func origin(of point: SIMD2<Float>, on negative: Negative, camera: Camera, recipe: Recipe) -> SIMD2<Float>? {
        let aspect = aspect(of: negative, camera: camera, recipe: recipe)
        let plan = Plan(camera: camera, recipe: recipe, aspect: aspect, longEdge: 1000)
        var p = point
        if !plan.isPlain {
            let at = point * SIMD2(Float(plan.width), Float(plan.height))
            guard let cell = plan.cells.first(where: {
                $0.z > 0 && at.x >= $0.x && at.y >= $0.y && at.x <= $0.x + $0.z && at.y <= $0.y + $0.w
            }) else { return nil }
            p = [(at.x - cell.x) / cell.z, (at.y - cell.y) / cell.w]
        }
        // The same bends as the `optics` kernel.
        var q = (p * 2 - 1) * SIMD2(aspect, 1)
        let length = max((q.x * q.x + q.y * q.y).squareRoot(), 1e-5)
        let corner = (aspect * aspect + 1).squareRoot()
        switch recipe.attachment {
        case .fisheye:
            q *= tan(length / corner * 1.15) / tan(1.15) * corner * 0.98 / length
        case .porthole:
            let short = min(aspect, 1)
            guard length < short * 1.1 else { return nil }
            q *= tan(length / (short * 1.1) * 1.25) / tan(1.25) * short * 0.98 / length
        default:
            let edge = length / corner, bend = camera.lens.distortion
            q *= (1 + bend * edge * edge) / (1 + max(bend, 0))
        }
        let size = negative.uprightSize
        let have = Float(size.width / size.height)
        let crop = SIMD2(min(aspect / have, 1), min(have / aspect, 1)) / negative.zoom
        var n = q / SIMD2(aspect, 1) * crop
        if negative.mirrored { n.x = -n.x }
        return n * 0.5 + 0.5
    }

    // MARK: Developing

    /// Develops and lays out a print, encoding into `buffer`.
    ///
    /// - Parameters:
    ///   - exposures: One per cell. Missing cells on a multi-exposure print stay dark.
    ///   - second: Blended into every exposure for a double exposure.
    ///   - longEdge: Size of the finished print, border included.
    ///   - time: Seconds since the clip started, for moving effects.
    /// - Returns: A display encoded sRGB texture. It is reused by the next call.
    public func develop(
        _ exposures: [Negative], second: Negative? = nil, camera: Camera, film: Film, recipe: Recipe,
        longEdge: Int, time: Double = 0, in buffer: MTLCommandBuffer
    ) throws -> MTLTexture {
        precondition(!exposures.isEmpty)
        let ratio = Self.aspect(of: exposures[0], camera: camera, recipe: recipe)
        let plan = Plan(camera: camera, recipe: recipe, aspect: ratio, longEdge: longEdge)
        var cells: [MTLTexture] = []
        for (i, negative) in exposures.prefix(4).enumerated() {
            cells.append(try expose(
                negative, second: second, camera: camera, film: film, recipe: recipe,
                width: plan.cellWidth, height: plan.cellHeight, slot: i, time: time, in: buffer
            ))
        }
        if plan.isPlain { return cells[0] }

        let out = try texture("print", plan.width, plan.height, .rgba8Unorm)
        var u = LayoutUniforms()
        u.canvas = [Float(plan.width), Float(plan.height), Float(cells.count), plan.style]
        let r = plan.cells
        u.cells = (r[0], r[1], r[2], r[3])
        u.color = (recipe.frame ? camera.frame.color : [0.012, 0.011, 0.01]).packed(plan.corner)
        u.detail = [plan.wobble, Float(bits: Int32(truncatingIfNeeded: recipe.seed)), camera.frame.perforation ? 1 : 0, ratio < 1 ? 1 : 0]
        while cells.count < 4 { cells.append(black) }
        try run("layout", cells + [out], &u, size: out, in: buffer)
        return out
    }

    /// Pixel size of a print without developing it.
    public static func printSize(aspect: Float, camera: Camera, recipe: Recipe, longEdge: Int) -> (width: Int, height: Int) {
        let plan = Plan(camera: camera, recipe: recipe, aspect: aspect, longEdge: longEdge)
        return (plan.width, plan.height)
    }

    private func expose(
        _ negative: Negative, second: Negative?, camera: Camera, film: Film, recipe: Recipe,
        width: Int, height: Int, slot: Int, time: Double, in buffer: MTLCommandBuffer
    ) throws -> MTLTexture {
        let w = Float(width), h = Float(height)
        let longEdge = max(w, h)
        let aspect = w / h
        let moving = camera.medium == .video
        let tick = Int32((time * Double(camera.motion.fps)).rounded())
        let seed = Int32(truncatingIfNeeded: recipe.seed &+ UInt32(slot) &* 7919)
        let frameSeed = moving ? seed &+ tick &* 131 : seed
        var dice = Dice(seed: UInt64(UInt32(bitPattern: frameSeed)))

        // 1. Optics
        var o = OpticsUniforms()
        (o.rotation, o.crop, o.levels.z) = Self.placement(of: negative, aspect: aspect, outputHeight: h)
        o.frame = [w, h, aspect, camera.lens.cornerShade]
        o.lens = [camera.lens.softness, camera.lens.edgeSoftness, camera.lens.fringing, camera.lens.distortion]
        var stops = recipe.exposure + camera.lens.bias
        if recipe.attachment == .nd { stops -= 2 }
        if moving, camera.motion.flicker > 0 { stops += dice.normal() * camera.motion.flicker }
        o.falloff = [camera.lens.vignette, camera.lens.vignetteShape, recipe.flashFired ? camera.lens.flashFalloff : 0, stops]
        let gain = WhiteBalance.gains(mired: recipe.warmth, tint: recipe.tint)
        o.gain = F4(gain, 3.2)
        if let gel = recipe.gel { o.gel = gel.packed(0.92) }
        let kind: Float = switch recipe.attachment {
        case .fisheye: 1
        case .porthole: 2
        case .prism: 4
        default: 0
        }
        o.attachment.x = kind
        if moving, camera.motion.weave > 0 {
            o.attachment.z = dice.normal() * camera.motion.weave * 0.0005
            o.attachment.w = dice.normal() * camera.motion.weave * 0.001
        }
        o.levels.y = negative.isSceneLinear ? 1 : 0
        if let second {
            // Two exposures on one frame, each a little under so the sum prints normally.
            (o.rotation2, o.crop2, o.levels.w) = Self.placement(of: second, aspect: aspect, outputHeight: h)
            o.levels.x = 0.62
            o.attachment.y = 0.62
        }
        let scene = try texture("scene", width, height, .rgba16Float)
        try run("optics", [negative.texture, second?.texture ?? black, scene], &o, size: scene, in: buffer)

        // 2. Spread. Quarter size is plenty for blurs this wide.
        let qw = max(width / 4, 8), qh = max(height / 4, 8)
        let bright = try texture("bright", qw, qh, .rgba16Float)
        let bloom = try texture("bloom", qw, qh, .rgba16Float)
        let halo = try texture("halo", qw, qh, .rgba16Float)
        try run("highlights", [scene, bright], size: bright, in: buffer)
        blur(max(longEdge * 0.009 / 4, 0.8), bright, bloom, in: buffer)
        let mm = longEdge / camera.gate
        blur(max(film.halation.radius * mm / 4, 0.8), bright, halo, in: buffer)
        var star = black
        if recipe.attachment == .star {
            star = try starburst(bright, soft: bloom, reach: longEdge / 4, in: buffer)
        }

        // 3. Emulsion
        var e = EmulsionUniforms()
        let c = film.curve
        e.frame = [w, h, aspect, Float(bits: frameSeed)]
        e.contrast = c.contrast.packed(c.toe)
        e.grey = c.grey.packed(c.shoulder)
        e.black = c.black.packed(max(film.saturation * (1 + recipe.saturation), 0))
        e.white = c.white.packed(recipe.fade)
        e.balance = film.balance.packed(film.kind == .mono ? 1 : 0)
        let mix = film.separation
        e.separation0 = [mix[0], mix[1], mix[2], 0]
        e.separation1 = [mix[3], mix[4], mix[5], 0]
        e.separation2 = [mix[6], mix[7], mix[8], 0]
        let m = film.couplers
        e.couplers0 = [m[0], m[1], m[2], 0]
        e.couplers1 = [m[3], m[4], m[5], 0]
        e.couplers2 = [m[6], m[7], m[8], 0]
        e.mono = film.monoMix.packed()
        e.shadowTint = film.shadowTint.packed(recipe.contrast)
        e.highlightTint = film.highlightTint.packed(recipe.highlights)
        let cell = film.grain.size / 1000 * mm
        e.grain = [film.grain.amount * recipe.grain, cell, film.kind == .mono ? 0 : film.grain.chroma, film.grain.shadows]
        e.halation = film.halation.tint.packed(film.halation.amount)
        e.glow = [camera.lens.bloom, recipe.attachment == .star ? 1 : 0, recipe.shadows, recipe.sharpness]
        if let leak = leak(camera: camera, recipe: recipe, slot: slot) { e.leak = leak }
        e.debris = [camera.debris.dust, camera.debris.hairs, camera.debris.scratches, Float(bits: moving ? seed &+ tick : seed)]
        let hues = (film.hues + Array(repeating: HueShift(), count: 6)).prefix(6).enumerated().map { i, base in
            let own = recipe.hues.indices.contains(i) ? recipe.hues[i] : HueShift()
            return F4((base.hue + own.hue) / 360, base.saturation + own.saturation, base.lightness + own.lightness, 0)
        }
        e.hues = (hues[0], hues[1], hues[2], hues[3], hues[4], hues[5])
        var stamp = black
        // On a multi-exposure print only the last frame carries the date.
        if slot == camera.exposures - 1 || camera.exposures == 1,
           let text = Stamp.text(for: camera, recipe: recipe, portrait: aspect < 1, date: recipe.date) {
            stamp = try stampMask(text, size: camera.stamp.size, width: width, height: height, in: buffer)
            e.stamp = camera.stamp.color.packed(text.style == .osd ? 2 : 1)
        }
        let isElectronic = camera.signal.style != .none
        let needsMips = isElectronic || camera.frame.style != .none || camera.exposures > 1
        let picture = try texture("film\(slot)", width, height, .rgba8Unorm, mipmapped: needsMips)
        try run("emulsion", [scene, bloom, halo, star, stamp, toneCurve(recipe.curves), picture], &e, size: picture, in: buffer)
        guard isElectronic else {
            if needsMips { mipmap(picture, in: buffer) }
            return picture
        }

        // 4. Electronics
        mipmap(picture, in: buffer)
        var smear = black
        if camera.signal.smear > 0 { smear = try verticalSmear(bright, soft: bloom, in: buffer) }
        let g = camera.signal
        var s = SignalUniforms()
        s.frame = [w, h, g.style == .sensor ? 1 : 2, Float(time)]
        s.a = [g.lines, g.sharpen, g.chromaNoise, g.smear]
        s.b = [g.bleed, g.wear, g.scan, Float(bits: seed)]
        let out = try texture("signal\(slot)", width, height, .rgba8Unorm, mipmapped: camera.frame.style != .none)
        try run("electronics", [picture, smear, out], &s, size: out, in: buffer)
        if camera.frame.style != .none { mipmap(out, in: buffer) }
        return out
    }

    private func leak(camera: Camera, recipe: Recipe, slot: Int) -> F4? {
        var dice = Dice(seed: UInt64(recipe.seed) &* 31 &+ UInt64(slot) &+ 5)
        let roll = dice.unit()
        let size: Float
        if let chosen = recipe.leak {
            size = chosen
        } else {
            guard roll < camera.leaks.chance else { return nil }
            size = 0.5 + 0.5 * dice.unit()
        }
        guard size > 0 else { return nil }
        let kind = Float(Int(dice.unit() * 3))
        let hue = camera.leaks.hue + (dice.unit() - 0.5) * 0.5
        return [size * max(camera.leaks.strength, 0.4), hue, kind, Float(bits: Int32(truncatingIfNeeded: recipe.seed &+ UInt32(slot)))]
    }

    /// Centre crop to `aspect`, expressed in the stored orientation of the texture.
    static func placement(of n: Negative, aspect: Float, outputHeight: Float) -> (rotation: F4, crop: F4, scale: Float) {
        let size = n.uprightSize
        let have = Float(size.width / size.height)
        var cw: Float = 1, ch: Float = 1
        if have > aspect { cw = aspect / have } else { ch = have / aspect }
        cw /= n.zoom
        ch /= n.zoom
        let scale = ch * Float(size.height) / outputHeight
        let sideways = n.turns % 2 == 1
        let crop = sideways
            ? F4(0.5 - ch / 2, 0.5 - cw / 2, ch, cw)
            : F4(0.5 - cw / 2, 0.5 - ch / 2, cw, ch)
        // Rows of the matrix that takes an upright, centred position to a stored one.
        var r: F4 = switch n.turns {
        case 1: [0, 1, -1, 0]
        case 2: [-1, 0, 0, -1]
        case 3: [0, -1, 1, 0]
        default: [1, 0, 0, 1]
        }
        if n.mirrored {
            r.x = -r.x
            r.z = -r.z
        }
        return (r, crop, scale)
    }

    // MARK: Light effects

    private func starburst(_ bright: MTLTexture, soft: MTLTexture, reach: Float, in buffer: MTLCommandBuffer) throws -> MTLTexture {
        let (w, h) = (bright.width, bright.height)
        let points = try texture("points", w, h, .rgba16Float)
        let a = try texture("arm0", w, h, .rgba16Float), b = try texture("arm1", w, h, .rgba16Float)
        let sum = try texture("star", w, h, .rgba16Float)
        clear(sum, in: buffer)
        try run("sparkle", [bright, soft, points], size: points, in: buffer)
        // Reach scales with the picture so previews match exports.
        let fade = pow(0.5, 26 / max(reach, 1))
        for arm in 0..<6 {
            let angle = Float(arm) * .pi / 3 + 0.38
            var source = points
            for pass in 0..<4 {
                let target = pass % 2 == 0 ? a : b
                var u: F4 = [cos(angle), sin(angle), fade, Float(pass)]
                try run("streak", [source, target], &u, size: target, in: buffer)
                source = target
            }
            // Long axis brighter than the short ones, with a hint of dispersion.
            let k: Float = (arm % 3 == 0 ? 0.2 : 0.1) * 60 / max(reach, 60)
            var tint: F4 = [k, k * 0.94, k * 1.05, 0]
            try run("accumulate", [source, sum], &tint, size: sum, in: buffer)
        }
        return sum
    }

    private func verticalSmear(_ bright: MTLTexture, soft: MTLTexture, in buffer: MTLCommandBuffer) throws -> MTLTexture {
        let (w, h) = (bright.width, bright.height)
        let points = try texture("points", w, h, .rgba16Float)
        let a = try texture("arm0", w, h, .rgba16Float), b = try texture("arm1", w, h, .rgba16Float)
        let sum = try texture("star", w, h, .rgba16Float)
        clear(sum, in: buffer)
        try run("sparkle", [bright, soft, points], size: points, in: buffer)
        for direction in [Float(1), -1] {
            var source = points
            for pass in 0..<4 {
                let target = pass % 2 == 0 ? a : b
                var u: F4 = [0, direction, pow(0.5, 6 / Float(h)), Float(pass)]
                try run("streak", [source, target], &u, size: target, in: buffer)
                source = target
            }
            let k = 6 / Float(h)
            var tint: F4 = [k, k, k, 0]
            try run("accumulate", [source, sum], &tint, size: sum, in: buffer)
        }
        return sum
    }

    // MARK: Plumbing

    private func stampMask(_ text: Stamp.Text, size: Float, width: Int, height: Int, in buffer: MTLCommandBuffer) throws -> MTLTexture {
        let key = StampKey(text: text, size: size, width: width, height: height)
        if key == stampKey, let stampTexture { return stampTexture }
        // Never overwrite the old mask: a frame in flight may still be reading it.
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: width, height: height, mipmapped: true)
        d.usage = .shaderRead
        guard let t = device.makeTexture(descriptor: d) else { throw Problem.noMemory }
        let bytes = Stamp.mask(text, size: CGFloat(size), width: width, height: height)
        t.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: bytes, bytesPerRow: width)
        mipmap(t, in: buffer)
        stampKey = key
        stampTexture = t
        return t
    }

    private func toneCurve(_ curves: ToneCurves) throws -> MTLTexture {
        if curves == curveKey, let curveTexture { return curveTexture }
        let n = 256
        let master = ToneCurves.sample(curves.master, count: n)
        func through(_ points: [ToneCurves.Point]) -> [Float] {
            let own = ToneCurves.sample(points, count: n)
            return master.map { own[Int(($0 * Float(n - 1)).rounded())] }
        }
        let (r, g, b) = (through(curves.red), through(curves.green), through(curves.blue))
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Unorm, width: n, height: 1, mipmapped: false)
        d.usage = .shaderRead
        guard let t = device.makeTexture(descriptor: d) else { throw Problem.noMemory }
        let texels = (0..<n).flatMap { i in [r[i], g[i], b[i], 1].map { UInt16(($0 * 65535).rounded()) } }
        t.replace(region: MTLRegionMake2D(0, 0, n, 1), mipmapLevel: 0, withBytes: texels, bytesPerRow: n * 8)
        curveKey = curves
        curveTexture = t
        return t
    }

    private func texture(_ name: String, _ width: Int, _ height: Int, _ format: MTLPixelFormat, mipmapped: Bool = false) throws -> MTLTexture {
        if let t = textures[name], t.width == width, t.height == height, t.pixelFormat == format, (t.mipmapLevelCount > 1) == mipmapped {
            return t
        }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: width, height: height, mipmapped: mipmapped)
        d.usage = [.shaderRead, .shaderWrite, .renderTarget]
        d.storageMode = .private
        textures[name] = nil
        guard let t = device.makeTexture(descriptor: d) else { throw Problem.noMemory }
        t.label = name
        textures[name] = t
        return t
    }

    /// Drops cached textures. Call after a large export or on a memory warning.
    public func tidy() {
        textures.removeAll()
        stampKey = nil
        stampTexture = nil
    }

    private func kernel(_ name: String) throws -> MTLComputePipelineState {
        if let k = kernels[name] { return k }
        guard let f = library.makeFunction(name: name) else { throw Problem.noShaders }
        let k = try device.makeComputePipelineState(function: f)
        kernels[name] = k
        return k
    }

    private func run<U: BitwiseCopyable>(_ name: String, _ textures: [MTLTexture], _ uniforms: inout U, size: MTLTexture, in buffer: MTLCommandBuffer) throws {
        let k = try kernel(name)
        guard let e = buffer.makeComputeCommandEncoder() else { throw Problem.noMemory }
        e.label = name
        e.setBytes(&uniforms, length: MemoryLayout<U>.stride, index: 0)
        dispatch(k, textures, size, e)
    }

    private func run(_ name: String, _ textures: [MTLTexture], size: MTLTexture, in buffer: MTLCommandBuffer) throws {
        let k = try kernel(name)
        guard let e = buffer.makeComputeCommandEncoder() else { throw Problem.noMemory }
        e.label = name
        dispatch(k, textures, size, e)
    }

    private func dispatch(_ k: MTLComputePipelineState, _ textures: [MTLTexture], _ size: MTLTexture, _ e: MTLComputeCommandEncoder) {
        e.setComputePipelineState(k)
        e.setTextures(textures, range: 0..<textures.count)
        let w = k.threadExecutionWidth
        e.dispatchThreads(
            MTLSize(width: size.width, height: size.height, depth: 1),
            threadsPerThreadgroup: MTLSize(width: w, height: k.maxTotalThreadsPerThreadgroup / w, depth: 1)
        )
        e.endEncoding()
    }

    private func blur(_ sigma: Float, _ source: MTLTexture, _ target: MTLTexture, in buffer: MTLCommandBuffer) {
        let key = (sigma * 8).rounded() / 8
        let blur = blurs[key] ?? {
            let b = MPSImageGaussianBlur(device: device, sigma: key)
            b.edgeMode = .clamp
            blurs[key] = b
            return b
        }()
        blur.encode(commandBuffer: buffer, sourceTexture: source, destinationTexture: target)
    }

    private func mipmap(_ t: MTLTexture, in buffer: MTLCommandBuffer) {
        guard t.mipmapLevelCount > 1, let e = buffer.makeBlitCommandEncoder() else { return }
        e.generateMipmaps(for: t)
        e.endEncoding()
    }

    private func clear(_ t: MTLTexture, in buffer: MTLCommandBuffer) {
        let d = MTLRenderPassDescriptor()
        d.colorAttachments[0].texture = t
        d.colorAttachments[0].loadAction = .clear
        d.colorAttachments[0].storeAction = .store
        buffer.makeRenderCommandEncoder(descriptor: d)?.endEncoding()
    }

    // MARK: Screen

    /// Draws a developed texture into a render pass, scaled to `rect` in clip space
    /// (left, bottom, right, top) and turned clockwise by `turns` quarters.
    public func draw(
        _ texture: MTLTexture, rect: SIMD4<Float> = [-1, -1, 1, 1], turns: Int = 0,
        pass: MTLRenderPassDescriptor, format: MTLPixelFormat, in buffer: MTLCommandBuffer
    ) throws {
        let pipeline: MTLRenderPipelineState
        if let p = screen[format.rawValue] {
            pipeline = p
        } else {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: "quadVertex")
            d.fragmentFunction = library.makeFunction(name: "quadFragment")
            d.colorAttachments[0].pixelFormat = format
            pipeline = try device.makeRenderPipelineState(descriptor: d)
            screen[format.rawValue] = pipeline
        }
        guard let e = buffer.makeRenderCommandEncoder(descriptor: pass) else { throw Problem.noMemory }
        var rect = rect
        e.setRenderPipelineState(pipeline)
        var turns = Int32(turns)
        e.setVertexBytes(&rect, length: 16, index: 0)
        e.setVertexBytes(&turns, length: 4, index: 1)
        e.setFragmentTexture(texture, index: 0)
        e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        e.endEncoding()
    }
}

/// Where the exposures sit on the finished print.
struct Plan {
    var width = 0, height = 0
    var cellWidth = 0, cellHeight = 0
    var cells = [F4](repeating: .zero, count: 4)
    var style: Float = 0
    var corner: Float = 0
    var wobble: Float = 0
    var isPlain = false

    init(camera: Camera, recipe: Recipe, aspect: Float, longEdge: Int) {
        let framed = recipe.frame && camera.frame.style != .none
        isPlain = !framed && camera.exposures == 1
        let columns: Int, rows: Int
        switch camera.exposures {
        case 2: (columns, rows) = aspect < 1 ? (2, 1) : (1, 2)
        case 4: (columns, rows) = (2, 2)
        default: (columns, rows) = (1, 1)
        }
        // Lay out with the cell's long edge as 1, then scale to pixels.
        let cw = aspect >= 1 ? 1 : aspect, ch = aspect >= 1 ? 1 / aspect : 1
        let gap = camera.exposures > 1 ? camera.frame.gap : 0
        var b: [Float] = framed ? camera.frame.border : [0, 0, 0, 0]
        if framed, camera.frame.style == .gate, aspect < 1 {
            // The film runs along the other side when the camera is turned.
            b = [b[3], b[0], b[1], b[2]]
        }
        let inner = SIMD2(cw * Float(columns) + gap * Float(columns - 1), ch * Float(rows) + gap * Float(rows - 1))
        let total = SIMD2(inner.x + b[1] + b[3], inner.y + b[0] + b[2])
        let scale = Float(longEdge) / max(total.x, total.y)
        func even(_ v: Float) -> Int { max(Int((v * scale / 2).rounded()) * 2, 2) }
        width = even(total.x)
        height = even(total.y)
        cellWidth = isPlain ? width : even(cw)
        cellHeight = isPlain ? height : even(ch)
        for i in 0..<min(columns * rows, 4) {
            let x = b[3] + Float(i % columns) * (cw + gap), y = b[0] + Float(i / columns) * (ch + gap)
            cells[i] = [(x * scale).rounded(), (y * scale).rounded(), Float(cellWidth), Float(cellHeight)]
        }
        if framed {
            style = switch camera.frame.style {
            case .instant: 1
            case .gate: 2
            case .mount: 3
            case .none: 0
            }
            corner = camera.frame.corner * Float(min(cellWidth, cellHeight))
            wobble = camera.frame.wobble * 0.001 * Float(min(cellWidth, cellHeight))
        }
    }
}

/// Small seeded generator (SplitMix64) so a recipe always prints the same way.
struct Dice {
    var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Float { Float(next() >> 40) / Float(1 << 24) }
    mutating func normal() -> Float {
        let u = max(unit(), 1e-6), v = unit()
        return (-2 * log(u)).squareRoot() * cos(2 * .pi * v)
    }
}
