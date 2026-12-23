import SwiftUI

/// The film, cartridge, card or tape a camera is loaded with.
struct CanisterArt: View {
    private let name: String
    private let iso: Int
    private let kind: String
    private let inks: [ArtInk]

    init(name: String, iso: Int, kind: String, label: [String]) {
        self.name = name
        self.iso = iso
        self.kind = kind
        let parsed = label.compactMap(ArtInk.init(hex:))
        inks = parsed.isEmpty ? [ArtInk(0xD8CFBB), ArtInk(0x4A4742)] : parsed
    }

    var body: some View {
        Canvas { context, size in
            let pen = ArtPen(context, size: size, design: CGSize(width: 300, height: 400))
            let sticker = ArtSticker(name: name, iso: iso, inks: inks)
            switch kind {
            case "instant": pen.instantPack(sticker)
            case "sensor": pen.memoryCard(sticker)
            case "tape": pen.tapeCassette(sticker)
            case "slide": pen.canister(sticker, layout: .slide)
            case "mono": pen.canister(sticker, layout: .mono)
            default: pen.canister(sticker, layout: .negative)
            }
        }
        .aspectRatio(3 / 4, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

private struct ArtSticker {
    let title: String
    let speed: String
    let base, second, third: ArtInk

    init(name: String, iso: Int, inks: [ArtInk]) {
        speed = String(iso)
        title = name.hasSuffix(" \(iso)") ? String(name.dropLast(speed.count + 1)) : name
        base = inks[0]
        second = inks.count > 1 ? inks[1] : inks[0].dim(0.5)
        third = inks.count > 2 ? inks[2] : base.mix(second, 0.45)
    }

    /// Whichever label colour reads best on the given one, or a neutral when none does.
    func text(on ink: ArtInk) -> ArtInk {
        let best = [base, second, third].max { abs($0.luminance - ink.luminance) < abs($1.luminance - ink.luminance) }
        if let best, abs(best.luminance - ink.luminance) > 0.4 { return best }
        return ink.luminance > 0.45 ? ArtInk(0x221F1E) : .paper
    }
}

private enum CanisterLayout {
    case negative, slide, mono
}

extension ArtPen {
    fileprivate func canister(_ sticker: ArtSticker, layout: CanisterLayout) {
        ground(140, 368, 116)
        filmTongue(layout == .mono ? ArtInk(0x6B6A6C) : ArtInk(0x7A4A2C))

        let coal = ArtInk(0x3A3A3E)
        barrel(artBox(118, 18, 44, 40, 5), coal, upright: true, ribs: 5)
        fill(artOval(140, 22, 15, 3), .black.opacity(0.5))
        barrel(artBox(44, 48, 192, 26, 6), ArtInk(0xA9ABAD), upright: true)
        barrel(artBox(44, 344, 192, 24, 6), ArtInk(0xA9ABAD), upright: true)

        let label = artBox(50, 68, 180, 282, 2)
        let wrap = clipped(to: label)
        fill(label, sticker.base.color)
        switch layout {
        case .negative: wrap.bandedLabel(sticker)
        case .slide: wrap.framedLabel(sticker)
        case .mono: wrap.splitLabel(sticker)
        }
        roundness(label)
        fill(artBox(44, 72, 192, 2.4), .black.opacity(0.35))
        fill(artBox(44, 344, 192, 2.4), .black.opacity(0.35))
    }

    private func filmTongue(_ ink: ArtInk) {
        let lip = artBox(222, 62, 24, 292, 4)
        let film = artShape([(234, 84), (290, 84), (290, 210), (278, 226), (278, 334), (234, 334)], 7)
        fade(film, [
            .init(color: ink.dim(0.6).color, location: 0),
            .init(color: ink.lit(0.18).color, location: 0.6),
            .init(color: ink.color, location: 1),
        ], from: .leading, to: .trailing)
        let holes = Path { path in
            for column in 0..<3 {
                path.addPath(artBox(248 + CGFloat(column) * 14, 91, 7, 10, 2))
                if column < 2 { path.addPath(artBox(248 + CGFloat(column) * 14, 317, 7, 10, 2)) }
            }
        }
        fill(holes, Color(white: 0.06))
        bevel(film, 1)
        barrel(lip, ArtInk(0x47474B), upright: true)
    }

    private func roundness(_ path: Path) {
        fade(path, [
            .init(color: .black.opacity(0.42), location: 0),
            .init(color: .black.opacity(0.04), location: 0.14),
            .init(color: .white.opacity(0.34), location: 0.25),
            .init(color: .white.opacity(0.05), location: 0.38),
            .init(color: .black.opacity(0.02), location: 0.56),
            .init(color: .black.opacity(0.52), location: 1),
        ], from: .leading, to: .trailing)
    }

    private func bandedLabel(_ sticker: ArtSticker) {
        fill(artBox(50, 236, 180, 114), sticker.second.color)
        fill(artBox(50, 222, 180, 14), sticker.third.color)
        label(sticker.title, 140, 110, 29, sticker.text(on: sticker.base).color, weight: .heavy, design: .rounded, width: 146)
        fill(artBox(67, 134, 146, 2.6), sticker.text(on: sticker.base).alpha(0.7))
        fogMark(140, 180, 26, sticker.second, sticker.base)
        label(sticker.speed, 140, 293, 68, sticker.text(on: sticker.second).color, weight: .black, design: .rounded, width: 142)
    }

    private func framedLabel(_ sticker: ArtSticker) {
        fill(artBox(50, 68, 180, 52), sticker.second.color)
        label(sticker.title, 140, 94, 28, sticker.text(on: sticker.second).color, weight: .bold, design: .serif, width: 146)
        let mount = artBox(78, 142, 124, 124, 8)
        cast(mount, 2)
        shell(mount, .paper, .card, bevel: 1)
        let picture = artBox(92, 168, 96, 66, 5)
        fade(picture, [
            .init(color: sticker.second.lit(0.25).color, location: 0),
            .init(color: sticker.base.lit(0.35).color, location: 0.62),
            .init(color: sticker.second.dim(0.35).color, location: 0.63),
            .init(color: sticker.second.dim(0.6).color, location: 1),
        ])
        fill(artCircle(162, 196, 9), ArtInk(0xFFF1CB).color)
        recess(picture, 1.6)
        fill(artBox(50, 288, 180, 5), sticker.third.color)
        label(sticker.speed, 140, 321, 44, sticker.text(on: sticker.base).color, weight: .bold, design: .serif, width: 142)
    }

    private func splitLabel(_ sticker: ArtSticker) {
        fill(artShape([(50, 268), (230, 176), (230, 350), (50, 350)]), sticker.second.color)
        for step in 0..<4 {
            let y = 256 - CGFloat(step) * 13
            stroke(artLine([(50, y), (230, y - 92)]), sticker.second.alpha(0.75 - Double(step) * 0.17), 5 - CGFloat(step))
        }
        label(sticker.title, 66, 104, 34, sticker.text(on: sticker.base).color, weight: .black, width: 146, anchor: .leading)
        label(sticker.speed, 216, 304, 58, sticker.text(on: sticker.second).color, weight: .black, width: 142, anchor: .trailing)
    }

    /// A sun going into a fog bank, the mark on every Fogbox label.
    private func fogMark(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ ink: ArtInk, _ paper: ArtInk) {
        clipped(to: artBox(x - r, y - r, r * 2, r * 1.1)).fill(artCircle(x, y, r), ink.color)
        for row in 0..<3 {
            let reach = r * (1 - CGFloat(row) * 0.22)
            fill(artBox(x - reach, y + r * (0.24 + CGFloat(row) * 0.3), reach * 2, r * 0.15, r * 0.08), ink.color)
        }
    }

    fileprivate func instantPack(_ sticker: ArtSticker) {
        ground(150, 372, 126)
        shell(artBox(116, 10, 68, 60, 5), ArtInk(0x2E2E32), .matte)
        shell(artBox(30, 34, 240, 336, 12), ArtInk(0x3A3A3E), .matte, bevel: 3)
        for y: CGFloat in [62, 318] {
            shell(artBox(24, y, 8, 26, 2), ArtInk(0x3A3A3E), .matte)
            shell(artBox(268, y, 8, 26, 2), ArtInk(0x3A3A3E), .matte)
        }
        let sheet = artBox(48, 54, 204, 296, 4)
        cast(sheet, 2)
        shell(sheet, sticker.base, .card, bevel: 1.2)
        let picture = artBox(64, 70, 172, 172, 3)
        fill(picture, sticker.second.color)
        let inside = clipped(to: picture)
        inside.fill(artCircle(150, 176, 50), sticker.base.lit(0.2).color)
        for row in 0..<4 {
            inside.fill(artBox(60, 180 + CGFloat(row) * 17, 180, 9 + CGFloat(row) * 2), sticker.third.color)
        }
        fade(picture, [.init(color: .white.opacity(0.22), location: 0), .init(color: .clear, location: 0.5)], from: .topLeading, to: .bottomTrailing)
        recess(picture, 1.6)
        let text = sticker.text(on: sticker.base).color
        label(sticker.title, 66, 284, 38, text, weight: .heavy, design: .rounded, width: 168, anchor: .leading)
        label(sticker.speed, 66, 322, 24, text, weight: .semibold, design: .rounded, anchor: .leading)
    }

    fileprivate func memoryCard(_ sticker: ArtSticker) {
        ground(150, 366, 112)
        let card = artShape([(44, 40), (208, 40), (256, 88), (256, 362), (44, 362)], 12)
        shell(card, ArtInk(0x3B3E45), .matte, bevel: 3)
        for column in 0..<7 {
            let contact = artBox(62 + CGFloat(column) * 20, 52, 13, 40, 3)
            shell(contact, ArtInk(0xD3A94F), .satin, bevel: 1)
        }
        let label = artBox(58, 112, 184, 232, 9)
        fill(label, sticker.base.color)
        let inside = clipped(to: label)
        inside.fill(artBox(58, 276, 184, 70), sticker.second.color)
        inside.pixelFog(sticker)
        fade(label, [.init(color: .white.opacity(0.24), location: 0), .init(color: .black.opacity(0.2), location: 1)], from: .topLeading, to: .bottomTrailing)
        recess(label, 1.4)
        self.label(sticker.title, 74, 144, 32, sticker.text(on: sticker.base).color, weight: .heavy, width: 152, anchor: .leading)
        self.label(sticker.speed, 226, 311, 42, sticker.text(on: sticker.second).color, weight: .bold, design: .monospaced, anchor: .trailing)
        shell(artBox(38, 150, 9, 38, 3), sticker.second, .satin)
    }

    private func pixelFog(_ sticker: ArtSticker) {
        var noise = ArtNoise(seed: UInt64(sticker.title.unicodeScalars.reduce(7) { $0 + Int($1.value) }))
        for row in 0..<6 {
            for column in 0..<11 where noise.next() < Double(row + 1) / 6.5 {
                let cell = artBox(58 + CGFloat(column) * 16.8, 175 + CGFloat(row) * 16.9, 17, 17)
                fill(cell, sticker.base.mix(sticker.second, 0.25 + noise.next() * 0.65).color)
            }
        }
    }

    fileprivate func tapeCassette(_ sticker: ArtSticker) {
        ground(150, 356, 130)
        let body = artBox(20, 58, 260, 294, 14)
        shell(body, ArtInk(0x3C3D43), .matte, bevel: 3)
        let shutter = artBox(32, 48, 236, 40, 6)
        cast(shutter, 2)
        shell(shutter, .chrome, .metal)
        fill(artShape([(140, 72), (160, 72), (150, 58)], 2), .black.opacity(0.45))

        let view = artBox(38, 104, 224, 92, 14)
        fill(view, ArtInk(0x17171B).color)
        let inside = clipped(to: view)
        for (x, wound) in [(94.0, 42.0), (206, 27)] {
            inside.fill(artCircle(x, 150, wound), ArtInk(0x54403A).color)
            inside.stroke(artCircle(x, 150, wound - 5), .white.opacity(0.08), 3)
            fill(artCircle(x, 150, 17), ArtInk(0xEDEAE2).color)
            for spoke in 0..<6 {
                turned(Double(spoke) * 60, around: x, 150).fill(artBox(x - 2.2, 134, 4.4, 8), ArtInk(0x17171B).color)
            }
            fill(artCircle(x, 150, 8), ArtInk(0x17171B).color)
        }
        inside.fill(artShape([(110, 100), (156, 100), (116, 200), (70, 200)]), .white.opacity(0.12))
        recess(view, 2)

        let label = artBox(38, 212, 224, 122, 6)
        fill(label, sticker.base.color)
        let printed = clipped(to: label)
        for (row, ink) in [sticker.second, sticker.third, sticker.second.lit(0.35)].enumerated() {
            printed.fill(artBox(38, 294 + CGFloat(row) * 14, 224, 10), ink.color)
        }
        texture(label, .card, 0.4)
        recess(label, 1.2)
        let text = sticker.text(on: sticker.base).color
        self.label(sticker.title, 52, 248, 34, text, weight: .black, width: 130, anchor: .leading)
        self.label(sticker.speed, 248, 250, 22, text, weight: .semibold, design: .monospaced, anchor: .trailing)
        for (x, y) in [(30.0, 204.0), (270, 204), (30, 343), (270, 343)] { screw(x, y, 4) }
    }
}
