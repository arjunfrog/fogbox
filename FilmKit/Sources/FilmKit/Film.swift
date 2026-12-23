import Foundation

/// How a film (or sensor) turns light into colour.
///
/// Everything here is expressed the way a film datasheet would express it:
/// exposure is in stops from middle grey, grain is in microns and halation is
/// in millimetres on the negative. The renderer scales them to pixels, so a
/// preview and a full size export of the same frame look alike.
public struct Film: Codable, Hashable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case negative, slide, mono, instant, sensor, tape
    }

    public var id = ""
    public var name = ""
    public var note = ""
    public var iso = 400
    public var kind = Kind.negative
    /// Two or three colours for the canister label in the picker.
    public var label: [String] = ["#D8C7A0", "#3A3A3A"]

    public var curve = Curve()
    /// Per-channel exposure offset in stops, applied before the curve.
    public var balance: RGB = .zero
    /// Row-major 3x3 matrix in linear light, before the curve. Rows should sum
    /// to 1. Negative values push colours apart, and light below zero is cut
    /// off, so a range of vivid colours can end up as one.
    public var separation: [Float] = [1, 0, 0, 0, 1, 0, 0, 0, 1]
    /// Row-major 3x3 matrix in log exposure space. Rows should sum to 1 so that
    /// neutral greys stay neutral. This stands in for interlayer couplers.
    public var couplers: [Float] = [1, 0, 0, 0, 1, 0, 0, 0, 1]
    /// Channel weights for black and white films. Ignored for colour.
    public var monoMix: RGB = [0.3, 0.55, 0.15]
    public var saturation: Float = 1
    public var shadowTint: RGB = .zero
    public var highlightTint: RGB = .zero
    /// Adjustments for red, yellow, green, cyan, blue and magenta, in order.
    public var hues: [HueShift] = []
    public var grain = Grain()
    public var halation = Halation()

    public init() {}

    /// Characteristic curve, one value per channel. Output is display encoded.
    public struct Curve: Codable, Hashable, Sendable {
        /// Slope at middle grey, in output units per stop. sRGB itself is about 0.155.
        public var contrast: RGB = [0.17, 0.17, 0.17]
        public var grey: RGB = [0.46, 0.46, 0.46]
        public var black: RGB = [0.02, 0.02, 0.02]
        public var white: RGB = [0.98, 0.98, 0.98]
        /// Higher is harder: the curve stays straight for longer, then bends.
        public var toe: Float = 1.8
        public var shoulder: Float = 1.8
        public init() {}
    }

    public struct Grain: Codable, Hashable, Sendable {
        public var amount: Float = 0.04
        /// Clump size on the negative, in microns.
        public var size: Float = 18
        /// 0 is monochrome grain, 1 is fully independent per layer.
        public var chroma: Float = 0.35
        /// Pushes grain towards the shadows (1) or keeps it in the midtones (0).
        public var shadows: Float = 0.3
        public init() {}
    }

    /// Red glow from light bouncing off the film base.
    public struct Halation: Codable, Hashable, Sendable {
        public var amount: Float = 0.1
        /// Spread on the negative, in millimetres.
        public var radius: Float = 0.25
        public var tint: RGB = [1, 0.28, 0.08]
        public init() {}
    }
}

public struct HueShift: Codable, Hashable, Sendable {
    /// Degrees.
    public var hue: Float = 0
    /// Multiplier offset, -1 to 1.
    public var saturation: Float = 0
    /// Encoded brightness offset, -1 to 1.
    public var lightness: Float = 0
    public init(hue: Float = 0, saturation: Float = 0, lightness: Float = 0) {
        self.hue = hue
        self.saturation = saturation
        self.lightness = lightness
    }
}
