import CoreGraphics
import Foundation

/// Draws date stamps as a white-on-black mask. The digits are drawn from
/// segments and dots here, so there is no font to license.
enum Stamp {
    struct Text: Hashable {
        var style: Camera.Stamp.Style
        var lines: [String]
        /// The picture is upright but the camera was held sideways, so the
        /// stamp runs up the side, as it does on a real print.
        var sideways: Bool
    }

    static func text(for camera: Camera, recipe: Recipe, portrait: Bool, date: Date) -> Text? {
        guard recipe.stamp, camera.stamp.style != .none else { return nil }
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let (y, m, d) = (c.year! % 100, c.month!, c.day!)
        func two(_ v: Int) -> String { v < 10 ? "0\(v)" : "\(v)" }
        switch camera.stamp.style {
        case .none:
            return nil
        case .segment:
            return Text(style: .segment, lines: ["'\(two(y)) \(pad(m)) \(pad(d))"], sideways: portrait)
        case .dots:
            return Text(style: .dots, lines: ["\(c.year!).\(two(m)).\(two(d))"], sideways: false)
        case .osd:
            let months = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
            let hour = c.hour! % 12 == 0 ? 12 : c.hour! % 12
            let clock = "\(hour):\(two(c.minute!)) \(c.hour! < 12 ? "AM" : "PM")"
            return Text(style: .osd, lines: [clock, "\(two(d)) \(months[m - 1]) \(c.year!)"], sideways: false)
        }
    }

    private static func pad(_ v: Int) -> String { v < 10 ? " \(v)" : "\(v)" }

    /// Single channel mask, top row first.
    static func mask(_ text: Text, size: CGFloat, width: Int, height: Int) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: width * height)
        bytes.withUnsafeMutableBytes { raw in
            guard let g = CGContext(
                data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return }
            g.setFillColor(gray: 1, alpha: 1)
            // Work in points from the top left, y down.
            g.translateBy(x: 0, y: CGFloat(height))
            g.scaleBy(x: 1, y: -1)
            var w = CGFloat(width), h = CGFloat(height)
            let digit = min(w, h) * size
            if text.sideways {
                g.translateBy(x: w, y: 0)
                g.rotate(by: .pi / 2)
                swap(&w, &h)
            }
            let advance = text.style == .segment ? digit * 0.72 : digit * 6 / 7
            let leading = digit * 1.45
            for (row, line) in text.lines.enumerated() {
                let length = CGFloat(line.count) * advance
                let margin = min(w, h) * 0.065
                let x = text.style == .osd ? margin * 1.2 : w - margin - length
                let y = h - margin - digit - CGFloat(text.lines.count - 1 - row) * leading
                for (i, ch) in line.enumerated() {
                    let origin = CGPoint(x: x + CGFloat(i) * advance, y: y)
                    if text.style == .segment {
                        segment(ch, at: origin, height: digit, in: g)
                    } else {
                        dots(ch, at: origin, height: digit, square: text.style == .osd, in: g)
                    }
                }
            }
        }
        return bytes
    }

    // Segments in the usual a...g order.
    private static let segments: [Character: [Int]] = [
        "0": [0, 1, 2, 3, 4, 5], "1": [1, 2], "2": [0, 1, 6, 4, 3], "3": [0, 1, 6, 2, 3],
        "4": [5, 6, 1, 2], "5": [0, 5, 6, 2, 3], "6": [0, 5, 4, 3, 2, 6], "7": [0, 1, 2],
        "8": [0, 1, 2, 3, 4, 5, 6], "9": [6, 5, 0, 1, 2, 3],
    ]

    private static func segment(_ ch: Character, at o: CGPoint, height h: CGFloat, in g: CGContext) {
        let w = h * 0.5, t = h * 0.11, gap = h * 0.02
        // Slight forward lean.
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: o.x + x + (h - y) * 0.09, y: o.y + y)
        }
        if ch == "'" {
            g.move(to: at(w * 0.72, 0))
            g.addLine(to: at(w * 0.98, 0))
            g.addLine(to: at(w * 0.72, h * 0.26))
            g.fillPath()
            return
        }
        func bar(_ a: CGPoint, _ b: CGPoint, horizontal: Bool) {
            let k = t / 2
            let points: [CGPoint] = horizontal
                ? [at(a.x + gap, a.y), at(a.x + gap + k, a.y - k), at(b.x - gap - k, b.y - k),
                   at(b.x - gap, b.y), at(b.x - gap - k, b.y + k), at(a.x + gap + k, a.y + k)]
                : [at(a.x, a.y + gap), at(a.x + k, a.y + gap + k), at(b.x + k, b.y - gap - k),
                   at(b.x, b.y - gap), at(b.x - k, b.y - gap - k), at(a.x - k, a.y + gap + k)]
            g.addLines(between: points)
            g.fillPath()
        }
        let k = t / 2
        let l = k, r = w - k, top = k, mid = h / 2, bottom = h - k
        for s in segments[ch] ?? [] {
            switch s {
            case 0: bar(CGPoint(x: l, y: top), CGPoint(x: r, y: top), horizontal: true)
            case 1: bar(CGPoint(x: r, y: top), CGPoint(x: r, y: mid), horizontal: false)
            case 2: bar(CGPoint(x: r, y: mid), CGPoint(x: r, y: bottom), horizontal: false)
            case 3: bar(CGPoint(x: l, y: bottom), CGPoint(x: r, y: bottom), horizontal: true)
            case 4: bar(CGPoint(x: l, y: mid), CGPoint(x: l, y: bottom), horizontal: false)
            case 5: bar(CGPoint(x: l, y: top), CGPoint(x: l, y: mid), horizontal: false)
            default: bar(CGPoint(x: l, y: mid), CGPoint(x: r, y: mid), horizontal: true)
            }
        }
    }

    /// 5x7 glyphs, one byte per row, most significant of five bits on the left.
    private static let glyphs: [Character: [UInt8]] = [
        "0": [14, 17, 19, 21, 25, 17, 14], "1": [4, 12, 4, 4, 4, 4, 14], "2": [14, 17, 1, 6, 8, 16, 31],
        "3": [14, 17, 1, 6, 1, 17, 14], "4": [2, 6, 10, 18, 31, 2, 2], "5": [31, 16, 30, 1, 1, 17, 14],
        "6": [6, 8, 16, 30, 17, 17, 14], "7": [31, 1, 2, 4, 8, 8, 8], "8": [14, 17, 17, 14, 17, 17, 14],
        "9": [14, 17, 17, 15, 1, 2, 12], ".": [0, 0, 0, 0, 0, 12, 12], ":": [0, 12, 12, 0, 12, 12, 0],
        "A": [14, 17, 17, 31, 17, 17, 17], "B": [30, 17, 17, 30, 17, 17, 30], "C": [14, 17, 16, 16, 16, 17, 14],
        "D": [30, 17, 17, 17, 17, 17, 30], "E": [31, 16, 16, 30, 16, 16, 31], "F": [31, 16, 16, 30, 16, 16, 16],
        "G": [14, 17, 16, 23, 17, 17, 14], "J": [7, 2, 2, 2, 2, 18, 12], "L": [16, 16, 16, 16, 16, 16, 31],
        "M": [17, 27, 21, 21, 17, 17, 17], "N": [17, 25, 21, 19, 17, 17, 17], "O": [14, 17, 17, 17, 17, 17, 14],
        "P": [30, 17, 17, 30, 16, 16, 16], "R": [30, 17, 17, 30, 20, 18, 17], "S": [15, 16, 16, 14, 1, 1, 30],
        "T": [31, 4, 4, 4, 4, 4, 4], "U": [17, 17, 17, 17, 17, 17, 14], "V": [17, 17, 17, 17, 17, 10, 4],
        "Y": [17, 17, 10, 4, 4, 4, 4],
    ]

    private static func dots(_ ch: Character, at o: CGPoint, height h: CGFloat, square: Bool, in g: CGContext) {
        guard let rows = glyphs[ch] else { return }
        let u = h / 7
        for (y, bits) in rows.enumerated() {
            for x in 0..<5 where bits & (16 >> x) != 0 {
                let r = CGRect(x: o.x + CGFloat(x) * u, y: o.y + CGFloat(y) * u, width: u, height: u)
                if square {
                    g.fill(r.insetBy(dx: -0.02 * u, dy: 0))
                } else {
                    g.fillEllipse(in: r.insetBy(dx: u * 0.08, dy: u * 0.08))
                }
            }
        }
    }
}
