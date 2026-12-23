import Foundation

/// A camera body: its lens, its film gate, and everything that goes wrong
/// between the shutter and the print.
public struct Camera: Codable, Hashable, Identifiable, Sendable {
    public enum Group: String, Codable, Sendable, CaseIterable {
        case film, instant, digital, video
    }
    public enum Medium: String, Codable, Sendable {
        case photo, video
        /// A short looping clip that rocks between viewpoints.
        case wiggle
    }

    public var id = ""
    public var name = ""
    public var blurb = ""
    public var group = Group.film
    public var medium = Medium.photo
    /// Film ids this body accepts. The first one is loaded by default.
    public var films: [String] = []
    /// Width over height, in landscape. The first one is the default.
    public var aspects: [Aspect] = [Aspect(3, 2), Aspect(4, 3), Aspect(1, 1)]
    /// Long edge of the exposed frame in millimetres. Sets how large grain looks.
    public var gate: Float = 36
    /// 35mm equivalent focal lengths offered as presets.
    public var focals: [Int] = [28, 35, 50]
    public var acceptsImport = true
    public var keepsNegative = true

    public var lens = Lens()
    public var leaks = Leaks()
    public var debris = Debris()
    public var stamp = Stamp()
    public var frame = Frame()
    public var signal = Signal()
    public var motion = Motion()
    /// Exposures collected on one print: 1, 2 (half frame) or 4 (sampler).
    public var exposures = 1
    /// Seconds between exposures when they fire by themselves. 0 waits for the shutter.
    public var interval: Float = 0

    public init() {}

    public struct Aspect: Codable, Hashable, Sendable {
        public var w: Float, h: Float
        public init(_ w: Float, _ h: Float) { (self.w, self.h) = (w, h) }
        public init(from decoder: Decoder) throws {
            var c = try decoder.unkeyedContainer()
            self.init(try c.decode(Float.self), try c.decode(Float.self))
        }
        public func encode(to encoder: Encoder) throws {
            var c = encoder.unkeyedContainer()
            try c.encode(w)
            try c.encode(h)
        }
        public var ratio: Float { w / h }
        public var title: String { "\(Self.trim(w)):\(Self.trim(h))" }
        private static func trim(_ v: Float) -> String {
            v == v.rounded() ? String(Int(v)) : String(v)
        }
    }

    public struct Lens: Codable, Hashable, Sendable {
        /// Blur across the whole frame, in thousandths of the short edge.
        public var softness: Float = 0.6
        /// Extra blur that builds up towards the corners, same unit.
        public var edgeSoftness: Float = 0.6
        /// Light lost in the corners, in stops.
        public var vignette: Float = 0.5
        /// How late the falloff starts. Higher keeps the middle clean.
        public var vignetteShape: Float = 2.4
        /// More light lost past four fifths of the way to the corner, in stops at
        /// the corner. For lenses that barely cover the frame.
        public var cornerShade: Float = 0
        /// Lateral colour fringing, in thousandths of the short edge at the corner.
        public var fringing: Float = 0.4
        /// Positive is barrel distortion.
        public var distortion: Float = 0
        /// Neutral glow around highlights.
        public var bloom: Float = 0.06
        /// Exposure bias in stops, for lenses that run dark or bright.
        public var bias: Float = 0
        /// Extra falloff when the flash fires, in stops.
        public var flashFalloff: Float = 1.1
        public init() {}
    }

    public struct Leaks: Codable, Hashable, Sendable {
        /// Probability that a frame gets one.
        public var chance: Float = 0
        public var strength: Float = 1
        /// -1 is magenta red, 0 is orange, 1 is yellow green.
        public var hue: Float = 0
        public init() {}
    }

    public struct Debris: Codable, Hashable, Sendable {
        public var dust: Float = 0
        public var hairs: Float = 0
        public var scratches: Float = 0
        public init() {}
    }

    public struct Stamp: Codable, Hashable, Sendable {
        public enum Style: String, Codable, Sendable, CaseIterable {
            case none
            /// Seven segment LEDs shone through the film base.
            case segment
            /// Dot matrix, also exposed onto the film.
            case dots
            /// Two line camcorder overlay with the time.
            case osd
        }
        public var style = Style.none
        public var onByDefault = false
        public var color: RGB = [1, 0.36, 0.06]
        /// Digit height as a fraction of the short edge.
        public var size: Float = 0.032
        public init() {}
    }

    public struct Frame: Codable, Hashable, Sendable {
        public enum Style: String, Codable, Sendable {
            case none, instant, gate, mount
        }
        public var style = Style.none
        /// Borders as fractions of the picture's long edge: top, right, bottom, left.
        public var border: [Float] = [0, 0, 0, 0]
        /// Corner radius as a fraction of the picture's short edge.
        public var corner: Float = 0
        /// How uneven the gate edge is.
        public var wobble: Float = 0
        public var color: RGB = [0.95, 0.945, 0.93]
        /// Draws a perforation beside the frame.
        public var perforation = false
        /// Gap between exposures on a multi-exposure print.
        public var gap: Float = 0.02
        public init() {}
    }

    /// What electronics do to the picture after the lens.
    public struct Signal: Codable, Hashable, Sendable {
        public enum Style: String, Codable, Sendable {
            case none, sensor, tape
        }
        public var style = Style.none
        /// Vertical resolution. 0 keeps the full resolution.
        public var lines: Float = 0
        /// Edge halo from in-camera sharpening or tape peaking.
        public var sharpen: Float = 0
        /// Blotchy colour noise.
        public var chromaNoise: Float = 0
        /// Vertical streaks from bright lights on a CCD.
        public var smear: Float = 0
        /// Sideways colour bleed, as a fraction of picture width.
        public var bleed: Float = 0
        /// Line jitter, head switching and dropouts.
        public var wear: Float = 0
        /// Visible scan lines.
        public var scan: Float = 0
        public init() {}
    }

    public struct Motion: Codable, Hashable, Sendable {
        public var fps: Int = 30
        /// Frame-to-frame wander, in thousandths of the short edge.
        public var weave: Float = 0
        /// Exposure flicker, in stops.
        public var flicker: Float = 0
        public var silent = false
        public init() {}
    }

    public var isVideo: Bool { medium == .video }
}
