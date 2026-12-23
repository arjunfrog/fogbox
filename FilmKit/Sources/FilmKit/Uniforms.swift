import simd

// Mirrors of the structs at the top of Film.metal. Only four-wide vectors, so
// the two compilers cannot disagree about padding.
typealias F4 = SIMD4<Float>

struct OpticsUniforms {
    var rotation = F4(1, 0, 0, 1)
    var crop = F4(0, 0, 1, 1)
    var rotation2 = F4(1, 0, 0, 1)
    var crop2 = F4(0, 0, 1, 1)
    var frame = F4.zero
    var lens = F4.zero
    var falloff = F4.zero
    var gain = F4.one
    var gel = F4.zero
    var attachment = F4.zero
    var levels = F4(1, 0, 1, 1)
}

struct EmulsionUniforms {
    var frame = F4.zero
    var contrast = F4.zero
    var grey = F4.zero
    var black = F4.zero
    var white = F4.zero
    var balance = F4.zero
    var separation0 = F4.zero
    var separation1 = F4.zero
    var separation2 = F4.zero
    var couplers0 = F4.zero
    var couplers1 = F4.zero
    var couplers2 = F4.zero
    var mono = F4.zero
    var shadowTint = F4.zero
    var highlightTint = F4.zero
    var grain = F4.zero
    var halation = F4.zero
    var glow = F4.zero
    var leak = F4.zero
    var debris = F4.zero
    var stamp = F4.zero
    var hues = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero)
}

struct SignalUniforms {
    var frame = F4.zero
    var a = F4.zero
    var b = F4.zero
}

struct LayoutUniforms {
    var canvas = F4.zero
    var cells = (F4.zero, F4.zero, F4.zero, F4.zero)
    var color = F4.zero
    var detail = F4.zero
}

extension Float {
    /// Carries an integer through a float slot without rounding it.
    init(bits: Int32) { self = Float(bitPattern: UInt32(bitPattern: bits)) }
}
