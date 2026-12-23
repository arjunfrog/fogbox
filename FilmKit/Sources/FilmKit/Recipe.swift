import Foundation

/// Everything needed to turn one negative into one print, apart from the
/// negative itself. Saved next to the original so a frame can be developed again.
public struct Recipe: Codable, Hashable, Sendable {
    public enum Attachment: String, Codable, Sendable, CaseIterable {
        case none
        /// Fisheye that fills the frame.
        case fisheye
        /// Fisheye that shows its whole image circle.
        case porthole
        case star, prism, nd
    }

    public var camera: String
    public var film: String
    /// Drives grain, dust and leaks. The same seed always gives the same print.
    public var seed: UInt32

    // Taken with the shot.
    public var date: Date
    public var attachment = Attachment.none
    /// Colour of the gel over the flash. `nil` means no gel.
    public var gel: RGB?
    public var flashFired = false
    /// Width over height in the orientation the picture was taken.
    public var aspect: Float?

    // Printing.
    public var exposure: Float = 0
    /// Mired shift. Positive is warmer.
    public var warmth: Float = 0
    /// Positive is magenta, negative is green.
    public var tint: Float = 0
    public var contrast: Float = 0
    public var highlights: Float = 0
    public var shadows: Float = 0
    public var saturation: Float = 0
    public var fade: Float = 0
    public var sharpness: Float = 0
    public var grain: Float = 1
    public var curves = ToneCurves()
    public var hues: [HueShift] = Array(repeating: HueShift(), count: 6)

    /// 0 to 1. `nil` leaves it to the camera's odds.
    public var leak: Float?
    public var stamp = false
    public var frame = true

    public init(camera: Camera, film: Film? = nil, seed: UInt32 = .random(in: 1 ... .max), date: Date = .now) {
        self.camera = camera.id
        self.film = film?.id ?? camera.films.first ?? ""
        self.seed = seed
        self.date = date
        self.stamp = camera.stamp.onByDefault
    }

    /// The part of the recipe that can be copied from one frame to another.
    public struct Print: Codable, Hashable, Sendable {
        public var exposure: Float
        public var warmth: Float
        public var tint: Float
        public var contrast: Float
        public var highlights: Float
        public var shadows: Float
        public var saturation: Float
        public var fade: Float
        public var sharpness: Float
        public var grain: Float
        public var curves: ToneCurves
        public var hues: [HueShift]
    }

    public var print: Print {
        get {
            Print(
                exposure: exposure, warmth: warmth, tint: tint, contrast: contrast,
                highlights: highlights, shadows: shadows, saturation: saturation, fade: fade,
                sharpness: sharpness, grain: grain, curves: curves, hues: hues
            )
        }
        set {
            exposure = newValue.exposure
            warmth = newValue.warmth
            tint = newValue.tint
            contrast = newValue.contrast
            highlights = newValue.highlights
            shadows = newValue.shadows
            saturation = newValue.saturation
            fade = newValue.fade
            sharpness = newValue.sharpness
            grain = newValue.grain
            curves = newValue.curves
            hues = newValue.hues
        }
    }
}

/// Master and per-channel curves. Points are in 0...1 and sorted by x.
public struct ToneCurves: Codable, Hashable, Sendable {
    public struct Point: Codable, Hashable, Sendable {
        public var x: Float, y: Float
        public init(_ x: Float, _ y: Float) { (self.x, self.y) = (x, y) }
    }
    public static let straight = [Point(0, 0), Point(1, 1)]

    public var master = straight
    public var red = straight
    public var green = straight
    public var blue = straight

    public init() {}

    public var isStraight: Bool { self == ToneCurves() }

    /// Monotone cubic interpolation (Fritsch and Carlson), so the curve never
    /// overshoots between points.
    public static func sample(_ points: [Point], count: Int) -> [Float] {
        let p = points.sorted { $0.x < $1.x }
        guard p.count > 1 else { return (0..<count).map { Float($0) / Float(count - 1) } }
        let n = p.count
        var slope = [Float](repeating: 0, count: n - 1)
        for i in 0..<(n - 1) {
            slope[i] = (p[i + 1].y - p[i].y) / max(p[i + 1].x - p[i].x, 1e-5)
        }
        var m = [Float](repeating: 0, count: n)
        m[0] = slope[0]
        m[n - 1] = slope[n - 2]
        for i in 1..<max(n - 1, 1) where n > 2 {
            m[i] = slope[i - 1] * slope[i] <= 0 ? 0 : (slope[i - 1] + slope[i]) / 2
        }
        for i in 0..<(n - 1) {
            if slope[i] == 0 {
                m[i] = 0
                m[i + 1] = 0
                continue
            }
            let a = m[i] / slope[i], b = m[i + 1] / slope[i]
            let s = a * a + b * b
            if s > 9 {
                let t = 3 / s.squareRoot()
                m[i] = t * a * slope[i]
                m[i + 1] = t * b * slope[i]
            }
        }
        var k = 0
        return (0..<count).map { i in
            let x = Float(i) / Float(count - 1)
            if x <= p[0].x { return p[0].y }
            if x >= p[n - 1].x { return p[n - 1].y }
            while k < n - 2, x > p[k + 1].x { k += 1 }
            let h = max(p[k + 1].x - p[k].x, 1e-5)
            let t = (x - p[k].x) / h
            let t2 = t * t, t3 = t2 * t
            let y = (2 * t3 - 3 * t2 + 1) * p[k].y + (t3 - 2 * t2 + t) * h * m[k]
                + (3 * t2 - 2 * t3) * p[k + 1].y + (t3 - t2) * h * m[k + 1]
            return min(max(y, 0), 1)
        }
    }
}
