import simd

/// Three floats that read and write as a plain JSON array.
public struct RGB: Codable, Hashable, Sendable, ExpressibleByArrayLiteral {
    public var r: Float, g: Float, b: Float

    public static let zero = RGB(0, 0, 0)
    public static let one = RGB(1, 1, 1)

    public init(_ r: Float, _ g: Float, _ b: Float) {
        (self.r, self.g, self.b) = (r, g, b)
    }

    public init(arrayLiteral e: Float...) {
        precondition(e.count == 3, "RGB needs exactly three values")
        self.init(e[0], e[1], e[2])
    }

    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        self.init(try c.decode(Float.self), try c.decode(Float.self), try c.decode(Float.self))
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.unkeyedContainer()
        try c.encode(r)
        try c.encode(g)
        try c.encode(b)
    }

    public var simd: SIMD3<Float> { [r, g, b] }
    func packed(_ w: Float = 0) -> SIMD4<Float> { [r, g, b, w] }
}
