import SwiftUI

extension ArtPen {
    func plain() {
        let putty = ArtInk(0xCDC6B8)
        ground(200, 286, 82)
        shell(artBox(270, 84, 7, 44, 3), .chrome, .metal)
        shell(artBox(123, 74, 7, 22, 3), .chrome, .metal)
        shell(artBox(123, 104, 7, 34, 3), .chrome, .metal)
        shell(artBox(127, 12, 146, 274, 30), ArtInk(0xA9A498), .metal, bevel: 2)
        let back = artBox(132, 17, 136, 264, 26)
        shell(back, putty, .matte, bevel: 1.4)
        let brow = clipped(to: back)
        brow.shell(artBox(132, 10, 136, 104), putty.dim(0.14), .satin, bevel: 0.1)
        brow.seam(artLine([(130, 114), (270, 114)]))
        lens(184, 66, 34, rim: ArtInk(0xB4AEA2), tube: ArtInk(0x3A3936), coating: .blue, front: 0.62, knurl: false, marks: false)
        fill(artCircle(242, 52, 9), ArtInk(0x4A4843).color)
        glow(242, 52, 7.4, [
            .init(color: ArtInk(0xFFFBEA).color, location: 0), .init(color: ArtInk(0xE8D7A4).color, location: 1),
        ])
        fill(artCircle(242, 78, 2.4), .black.opacity(0.65))
    }

    func skyline5() {
        let silver = ArtInk(0xBCC4CB), dusk = ArtInk(0x3A5A86)
        ground(206, 256, 162)
        let strap = Path { path in
            path.move(to: CGPoint(x: 58, y: 120))
            path.addCurve(to: CGPoint(x: 22, y: 238), control1: CGPoint(x: 16, y: 128), control2: CGPoint(x: 6, y: 200))
            path.addCurve(to: CGPoint(x: 54, y: 130), control1: CGPoint(x: 42, y: 272), control2: CGPoint(x: 52, y: 186))
        }
        stroke(strap, ArtInk(0x1E2A3C).color, 7, cap: .round)
        stroke(strap, dusk.lit(0.12).color, 4, cap: .round)
        shell(artBox(14, 176, 15, 24, 4), ArtInk(0x2A2C31), .satin)

        dial(258, 72, 52, 20, ArtInk(0x9AA2A9), ribs: 3)
        shell(artBox(76, 72, 40, 18, 7), .chrome, .satin)
        shell(artBox(56, 84, 300, 168, 22), silver, .metal, bevel: 3)
        let grip = artBox(50, 78, 88, 178, 30)
        cast(grip, 3)
        shell(grip, silver, .metal, bevel: 3)
        let skyline = artShape([
            (64, 230), (64, 196), (74, 196), (74, 172), (84, 172), (84, 186), (90, 186), (90, 146), (97, 138), (104, 146),
            (104, 178), (112, 178), (112, 160), (124, 160), (124, 230),
        ], 1.5)
        shell(skyline, ArtInk(0x3B434E), .matte, bevel: 1.4)
        for (x, y) in [(69.0, 204.0), (79, 182), (79, 194), (97, 156), (97, 168), (97, 192), (118, 170), (118, 182), (107, 200)] where fine {
            fill(artBox(x - 1.5, y, 3.2, 4.4), ArtInk(0xE9C987).alpha(0.75))
        }

        lens(230, 172, 66, tube: ArtInk(0x8D959C), coating: .blue, front: 0.42, knurl: false, accent: dusk)
        flash(296, 96, 46, 24, r: 6)
        window(212, 90, 34, 16, tint: ArtInk(0x4C5E6A))
        lamp(268, 98, 4, ArtInk(0xE0762E))
        plate("Skyline 5", 94, 110, 14, dusk.dim(0.2), weight: .bold, width: 66)
        dots(314, 224, columns: 5, rows: 3, gap: 6, r: 1.4)
    }

    func afterparty() {
        let fuchsia = ArtInk(0xBE4274), foil = ArtInk(0xF2C25B)
        ground(200, 252, 166)
        shell(artBox(84, 84, 62, 14, 6), .chrome, .metal)
        shell(artBox(160, 88, 22, 10, 4), .chrome, .metal)
        let body = artBox(42, 94, 316, 154, 26)
        shell(body, fuchsia, .gloss, bevel: 3)
        let band = Path { path in
            path.move(to: CGPoint(x: 206, y: 90))
            path.addQuadCurve(to: CGPoint(x: 150, y: 252), control: CGPoint(x: 140, y: 170))
            path.addLine(to: CGPoint(x: 370, y: 252))
            path.addLine(to: CGPoint(x: 370, y: 90))
            path.closeSubpath()
        }
        clipped(to: body).shell(band, ArtInk(0xE79A9C), .satin, bevel: 1.4)
        bevel(body, 3)

        lens(256, 172, 62, rim: ArtInk(0xD8D3D2), tube: ArtInk(0x8F898C), coating: .magenta, front: 0.4, knurl: false, marks: false)
        flash(62, 110, 62, 32, r: 10, frame: ArtInk(0x5A2A40))
        fill(artBox(66, 114, 54, 24, 7), ArtInk(0xFFFDF2).color)
        glow(93, 126, 74, [
            .init(color: .white.opacity(0.95), location: 0),
            .init(color: ArtInk(0xFFE9D2).alpha(0.5), location: 0.3),
            .init(color: ArtInk(0xFFC9B4).alpha(0.16), location: 0.62),
            .init(color: ArtInk(0xFFC9B4).alpha(0), location: 1),
        ])
        for (length, thickness, angle) in [(78.0, 2.6, 0.0), (52, 2.2, 90), (30, 1.8, 45), (30, 1.8, 135)] {
            let spike = artShape([(93 - length, 126), (93, 126 - thickness), (93 + length, 126), (93, 126 + thickness)])
            turned(angle, around: 93, 126).fill(spike, .white.opacity(0.85))
        }
        foilStar(76, 216, 14, foil, -12)
        foilStar(108, 224, 9, ArtInk(0x9FD3D6), 16)
        plate("Afterparty", 104, 184, 14, .paper, weight: .bold, italic: true, width: 74)
        lamp(332, 112, 4, ArtInk(0xE8622E))
    }

    func flipper() {
        let lilac = ArtInk(0xA5A3BE)
        ground(200, 288, 80)
        barrel(artBox(240, 2, 15, 26, 5), ArtInk(0x4A4A58), upright: true)
        let lid = artBox(134, 12, 132, 130, 24)
        shell(lid, lilac, .satin, bevel: 3)
        let glassPlate = artBox(144, 21, 112, 106, 14)
        shell(glassPlate, ArtInk(0x25262E), .gloss, bevel: 1.2)
        slots(188, 27, 24, 3, count: 1, gap: 0)
        let screen = artBox(153, 36, 94, 80, 4)
        beach(screen)

        let deck = artBox(134, 150, 132, 136, 26)
        shell(deck, lilac, .satin, bevel: 3)
        barrel(artBox(130, 132, 34, 27, 9), lilac)
        barrel(artBox(236, 132, 34, 27, 9), lilac)
        barrel(artBox(164, 130, 72, 31, 8), ArtInk(0x4A4A58))
        lens(200, 145.5, 14, tube: ArtInk(0x2B2C33), coating: .violet, front: 0.68, knurl: false, marks: false)

        let pad = artCircle(200, 188, 21)
        shell(pad, .chrome, .metal)
        shell(artCircle(200, 188, 10), lilac.lit(0.2), .satin)
        for (x, ink) in [(146.0, ArtInk(0x57A06B)), (228, ArtInk(0xC75449))] {
            shell(artBox(x, 178, 26, 13, 6), ArtInk(0x55556A), .satin, bevel: 1.2)
            fill(artBox(x + 8, 183, 10, 3, 1.5), ink.lit(0.2).color)
        }
        for row in 0..<4 {
            for column in 0..<3 {
                let key = artBox(148 + CGFloat(column) * 36, 214 + CGFloat(row) * 16, 32, 12, 6)
                shell(key, ArtInk(0xE1E0E8), .satin, bevel: 1.1)
            }
        }
    }

    /// The holiday every screen in the set is showing.
    func beach(_ screen: Path) {
        let box = screen.boundingRect
        func x(_ unit: CGFloat) -> CGFloat { box.minX + box.width * unit }
        func y(_ unit: CGFloat) -> CGFloat { box.minY + box.height * unit }
        fade(screen, [
            .init(color: ArtInk(0x4F8FBF).color, location: 0),
            .init(color: ArtInk(0xBFDCE0).color, location: 0.52),
            .init(color: ArtInk(0x2E7F95).color, location: 0.53),
            .init(color: ArtInk(0x58ABAE).color, location: 0.72),
            .init(color: ArtInk(0xE9CF9C).color, location: 0.76),
            .init(color: ArtInk(0xCFA56B).color, location: 1),
        ])
        let inside = clipped(to: screen)
        inside.fill(artShape([(x(0.55), y(0.53)), (x(0.74), y(0.33)), (x(1.1), y(0.53))], 3), ArtInk(0x3F6B5E).color)
        inside.fill(artCircle(x(0.24), y(0.2), box.height * 0.08), ArtInk(0xFFF4CF).color)
        inside.stroke(artLine([(x(0.36), y(0.9)), (x(0.31), y(0.56))]), ArtInk(0xF3EBDD).color, box.width * 0.016)
        let shade = Path { path in
            path.move(to: CGPoint(x: x(0.13), y: y(0.66)))
            path.addQuadCurve(to: CGPoint(x: x(0.49), y: y(0.6)), control: CGPoint(x: x(0.28), y: y(0.36)))
            path.closeSubpath()
        }
        inside.fill(shade, ArtInk(0xD8503C).color)
        inside.fill(artShape([(x(0), y(0)), (x(0.5), y(0)), (x(0.12), y(1)), (x(0), y(1))]), .white.opacity(0.1))
        recess(screen, 1.4)
    }

    private func foilStar(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ ink: ArtInk, _ angle: Double) {
        let points = (0..<10).map { step -> (CGFloat, CGFloat) in
            let turn = Double(step) * .pi / 5 - .pi / 2
            let reach = step % 2 == 0 ? r : r * 0.5
            return (x + cos(turn) * reach, y + sin(turn) * reach)
        }
        let pen = turned(angle, around: x, y)
        let star = artShape(points, r * 0.1)
        pen.cast(star, 1.6)
        pen.shell(star, ink, .satin, bevel: 0.8)
        pen.fill(artShape([points[0], points[1], (x, y), points[9]]), .white.opacity(0.3))
    }
}
