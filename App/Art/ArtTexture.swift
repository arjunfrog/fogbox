import SwiftUI

/// Small seamless relief tiles, computed once and laid over a base colour.
enum ArtTexture {
    case leather, card, brushed, hammer, wood

    static let side = 192
    static let scale = 0.5

    var image: Image {
        switch self {
        case .leather: Self.leatherTile
        case .card: Self.cardTile
        case .brushed: Self.brushedTile
        case .hammer: Self.hammerTile
        case .wood: Self.woodTile
        }
    }

    private static let leatherTile = tile(relief(cells: 32, seed: 7, gain: 2.2))
    private static let hammerTile = tile(relief(cells: 24, seed: 21, gain: 1.7))

    private static let cardTile: Image = {
        var noise = ArtNoise(seed: 3)
        var values = (0..<side * side).map { _ in noise.next() * 0.16 - 0.08 }
        for _ in 0..<150 {
            let x = noise.index(side), y = noise.index(side), length = 3 + noise.index(9)
            let tone = noise.next() > 0.45 ? -0.34 : 0.3
            let slope = noise.next() - 0.5
            for step in 0..<length {
                values[wrap(x + step, y + Int(Double(step) * slope))] += tone * noise.next()
            }
        }
        return tile(values)
    }()

    private static let brushedTile: Image = {
        var noise = ArtNoise(seed: 11)
        var values = [Double](repeating: 0, count: side * side)
        for y in 0..<side {
            let row = noise.next() - 0.5
            for _ in 0..<9 {
                let start = noise.index(side), length = 40 + noise.index(130), tone = noise.next() - 0.5
                for step in 0..<length {
                    let taper = sin(Double(step) / Double(length) * .pi)
                    values[wrap(start + step, y)] += tone * taper * 0.2
                }
            }
            for x in 0..<side { values[wrap(x, y)] += row * 0.26 }
        }
        return tile(values)
    }()

    private static let woodTile: Image = {
        var noise = ArtNoise(seed: 5)
        let turn = 2 * Double.pi / Double(side)
        var values = [Double](repeating: 0, count: side * side)
        for y in 0..<side {
            for x in 0..<side {
                let bend = sin(Double(x) * turn) * 4 + sin(Double(x) * turn * 2 + 1.3) * 2
                let v = (Double(y) + bend) * turn
                let rings = sin(v * 9) * 0.35 + sin(v * 23 + 0.6) * 0.3 + sin(v * 41 + 2) * 0.18
                values[wrap(x, y)] = rings * 0.8 + (noise.next() - 0.5) * 0.2
            }
        }
        return tile(values)
    }()

    private static func wrap(_ x: Int, _ y: Int) -> Int {
        ((y % side + side) % side) * side + (x % side + side) % side
    }

    /// Pebbles from a jittered cell grid, lit from the top left.
    private static func relief(cells: Int, seed: UInt64, gain: Double) -> [Double] {
        var noise = ArtNoise(seed: seed)
        let points = (0..<cells * cells).map { _ in CGPoint(x: noise.next(), y: noise.next()) }
        let pitch = Double(side) / Double(cells)
        var height = [Double](repeating: 0, count: side * side)
        for y in 0..<side {
            for x in 0..<side {
                let u = Double(x) / pitch, v = Double(y) / pitch
                var nearest = 9.0, second = 9.0
                for row in Int(v) - 1...Int(v) + 1 {
                    for column in Int(u) - 1...Int(u) + 1 {
                        let point = points[(row + cells) % cells * cells + (column + cells) % cells]
                        let distance = hypot(Double(column) + point.x - u, Double(row) + point.y - v)
                        if distance < nearest { (nearest, second) = (distance, nearest) }
                        else if distance < second { second = distance }
                    }
                }
                height[wrap(x, y)] = min(second - nearest, 0.5)
            }
        }
        return (0..<side * side).map { index in
            let x = index % side, y = index / side
            let slope = height[wrap(x + 1, y + 1)] - height[wrap(x - 1, y - 1)]
            let crease = height[index] < 0.1 ? -0.35 : 0
            return slope * gain * 0.6 + crease
        }
    }

    /// Negative values darken, positive values lighten.
    private static func tile(_ values: [Double]) -> Image {
        var bytes = [UInt8](repeating: 0, count: values.count * 4)
        for (index, value) in values.enumerated() {
            let alpha = UInt8(min(abs(value), 1) * 255)
            let level = value > 0 ? alpha : 0
            bytes[index * 4] = level
            bytes[index * 4 + 1] = level
            bytes[index * 4 + 2] = level
            bytes[index * 4 + 3] = alpha
        }
        let cgImage = bytes.withUnsafeMutableBytes { buffer in
            CGContext(
                data: buffer.baseAddress, width: side, height: side,
                bitsPerComponent: 8, bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )?.makeImage()
        }
        guard let cgImage else { return Image(systemName: "square") }
        return Image(decorative: cgImage, scale: 1)
    }
}

struct ArtNoise {
    private var state: UInt64

    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }

    mutating func next() -> Double {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return Double(state >> 11) / Double(1 << 53)
    }

    mutating func index(_ count: Int) -> Int { Int(next() * Double(count)) }
}
