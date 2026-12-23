import SwiftUI

/// A colour that can be mixed, so every surface derives its lit and shaded sides from one hex value.
struct ArtInk: Sendable {
    var red, green, blue: Double

    init(_ hex: UInt32) {
        red = Double(hex >> 16 & 0xFF) / 255
        green = Double(hex >> 8 & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    init?(hex: String) {
        let digits = hex.hasPrefix("#") ? hex.dropFirst() : hex[...]
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        self.init(value)
    }

    static let white = ArtInk(0xFFFFFF)
    static let black = ArtInk(0x000000)
    static let rubber = ArtInk(0x2E2F33)
    static let chrome = ArtInk(0xB9BBBD)
    static let champagne = ArtInk(0xC8BFB1)
    static let brass = ArtInk(0xC29A55)
    static let paper = ArtInk(0xF3ECDD)

    var color: Color { alpha(1) }
    var luminance: Double { 0.21 * red + 0.72 * green + 0.07 * blue }

    func alpha(_ opacity: Double) -> Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }

    func mix(_ other: ArtInk, _ amount: Double) -> ArtInk {
        var ink = self
        ink.red += (other.red - red) * amount
        ink.green += (other.green - green) * amount
        ink.blue += (other.blue - blue) * amount
        return ink
    }

    func lit(_ amount: Double) -> ArtInk { mix(ArtInk(0xFFF6E8), amount) }
    func dim(_ amount: Double) -> ArtInk { mix(ArtInk(0x0C0A12), amount) }
}
