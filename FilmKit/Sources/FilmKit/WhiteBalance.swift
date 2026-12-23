import Foundation
import simd

public enum WhiteBalance {
    /// Linear sRGB gains that shift the picture by `mired` along the daylight
    /// locus (positive is warmer) and by `tint` across it (positive is magenta).
    /// The gains keep luminance constant.
    public static func gains(mired: Float, tint: Float) -> SIMD3<Float> {
        let base = 1_000_000 / Float(6504)
        let from = white(kelvin: 1_000_000 / base)
        let to = white(kelvin: 1_000_000 / min(max(base + mired, 60), 480))
        var gain = to / from
        gain.y *= exp2(-tint * 0.35)
        gain.x *= exp2(tint * 0.1)
        gain.z *= exp2(tint * 0.1)
        return gain / simd_dot(gain, [0.2126, 0.7152, 0.0722])
    }

    /// Mired shift that makes a daylight balanced picture look as if it had
    /// been shot with the white balance fixed at `kelvin`.
    public static func mired(for kelvin: Float) -> Float {
        1_000_000 / 6504 - 1_000_000 / kelvin
    }

    /// Linear sRGB colour of a black body, using the cubic fit by Kim et al.
    static func white(kelvin: Float) -> SIMD3<Float> {
        let t = Double(min(max(kelvin, 1700), 25000))
        let i = 1000 / t
        let x = t <= 4000
            ? -0.2661239 * i * i * i - 0.2343589 * i * i + 0.8776956 * i + 0.179910
            : -3.0258469 * i * i * i + 2.1070379 * i * i + 0.2226347 * i + 0.240390
        let y: Double
        if t <= 2222 {
            y = -1.1063814 * x * x * x - 1.34811020 * x * x + 2.18555832 * x - 0.20219683
        } else if t <= 4000 {
            y = -0.9549476 * x * x * x - 1.37418593 * x * x + 2.09137015 * x - 0.16748867
        } else {
            y = 3.0817580 * x * x * x - 5.87338670 * x * x + 3.75112997 * x - 0.37001483
        }
        let X = x / y, Z = (1 - x - y) / y
        let r = 3.2406 * X - 1.5372 - 0.4986 * Z
        let g = -0.9689 * X + 1.8758 + 0.0415 * Z
        let b = 0.0557 * X - 0.2040 + 1.0570 * Z
        return [Float(max(r, 0.01)), Float(max(g, 0.01)), Float(max(b, 0.01))]
    }
}
