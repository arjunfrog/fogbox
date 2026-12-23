import SwiftUI

// Heavier film bodies with metal plates and leatherette.

extension ArtPen {
    func longview() {
        let olive = ArtInk(0x5C6440)
        ground(200, 244, 190)
        dial(36, 88, 46, 24, ribs: 3)
        artButtonStem(106, 100)
        dial(322, 86, 42, 26, ribs: 3)
        shell(artBox(12, 108, 376, 134, 24), .chrome, .metal, bevel: 2.5)
        leather(artBox(12, 140, 376, 80), olive)
        bevel(artBox(12, 108, 376, 134, 24), 2)

        let finder = artShape([(116, 128), (124, 68), (276, 68), (284, 128)], 9)
        cast(finder, 3)
        shell(finder, .chrome, .metal)
        window(134, 80, 132, 34, tint: ArtInk(0x4D7078), r: 6)
        let level = artBox(180, 60, 40, 11, 5.5)
        fade(level, [.init(color: ArtInk(0xDDE86A).color, location: 0), .init(color: ArtInk(0x7F8F2A).color, location: 1)])
        fill(artOval(200, 65, 6, 3.4), .white.opacity(0.85))
        for x: CGFloat in [191, 209] { stroke(artLine([(x, 60), (x, 71)]), ArtInk(0x3F4A16).color, 1.2) }
        recess(level, 1)

        lens(200, 182, 56, tube: ArtInk(0x3A3C40), coating: .green, front: 0.5)
        plate("Longview", 326, 127, 14, ArtInk(0x3A3D36), weight: .semibold, design: .serif, tracking: 0.5)
        screw(28, 126); screw(28, 232); screw(372, 232); screw(372, 126)
        button(52, 164, 7, .chrome)
    }

    func lamplight() {
        let paint = ArtInk(0x3A3735)
        ground(200, 262, 172)
        dial(64, 72, 46, 24, .brass, ribs: 3)
        artButtonStem(128, 84)
        dial(290, 74, 50, 22, paint, ribs: 3)
        let prism = artShape([(136, 108), (164, 44), (236, 44), (264, 108)], 10)
        shell(prism, paint, .satin, bevel: 2.6)
        let body = artBox(38, 92, 324, 168, 20)
        shell(body, paint, .satin, bevel: 2.6)
        leather(artBox(38, 124, 324, 106), ArtInk(0x4B2F27))
        bevel(body, 2)
        let front = artShape([(140, 112), (166, 50), (234, 50), (260, 112)], 8)
        shell(front, paint, .satin, bevel: 1.2)
        for wear in [artLine([(52, 94), (112, 93)]), artLine([(294, 93), (342, 94)]), artLine([(166, 52), (212, 50)])] {
            stroke(wear, ArtInk.brass.lit(0.2).alpha(0.85), 1.8, cap: .round)
        }
        plate("Lamplight", 200, 72, 14.5, ArtInk(0xE9C98A), weight: .medium, design: .serif, width: 62)
        lens(200, 176, 88, rim: paint, tube: ArtInk(0x393633), coating: .amber, front: 0.68, marks: false, accent: .brass)
        artStrapLug(36, 114, .brass)
        artStrapLug(364, 114, .brass)
        button(326, 150, 8, .brass)
    }

    func windowsill() {
        let slate = ArtInk(0x4F6473)
        ground(204, 260, 178)
        dial(58, 78, 38, 20)
        artButtonStem(116, 84)
        dial(284, 72, 52, 26, ribs: 3)
        shell(artShape([(126, 112), (134, 66), (152, 54), (228, 54), (246, 66), (254, 112)], 6), .chrome, .metal)
        let body = artBox(34, 94, 320, 164, 14)
        shell(body, .chrome, .metal, bevel: 2.5)
        leather(artBox(34, 130, 320, 100), slate)
        bevel(body, 2)
        shell(artShape([(138, 118), (146, 76), (156, 66), (224, 66), (234, 76), (242, 118)], 5), .chrome, .metal, bevel: 1.2)
        plate("Windowsill", 190, 86, 14, ArtInk(0x31404B), weight: .semibold, design: .serif, italic: true)
        lens(190, 180, 64, tube: ArtInk(0x34373C), coating: .violet, front: 0.54)
        button(66, 154, 8, .chrome)
        artStrapLug(32, 116, .chrome)
        artStrapLug(356, 116, .chrome)

        let tilted = turned(9, around: 320, 214)
        let mount = artBox(274, 168, 94, 94, 7)
        tilted.cast(mount, 5)
        tilted.shell(mount, .paper, .card, bevel: 1.2)
        let picture = artBox(286, 190, 70, 48, 5)
        tilted.fade(picture, [
            .init(color: ArtInk(0x2C5C8E).color, location: 0),
            .init(color: ArtInk(0xE79A5A).color, location: 0.55),
            .init(color: ArtInk(0xF3C577).color, location: 0.66),
            .init(color: ArtInk(0x243B4A).color, location: 0.67),
            .init(color: ArtInk(0x16242F).color, location: 1),
        ])
        let slide = tilted.clipped(to: picture)
        slide.fill(artCircle(332, 216, 7), ArtInk(0xFFF0C2).color)
        slide.fill(artShape([(280, 224), (302, 204), (326, 224)], 2), ArtInk(0x1B2F3C).color)
        tilted.recess(picture, 1.6)
        tilted.fill(artCircle(284, 250, 3.4), ArtInk(0xC8402F).color)
    }

    func inkwell() {
        let ink = ArtInk(0x34373F)
        ground(200, 252, 168)
        dial(74, 82, 42, 20, ink.lit(0.08), ribs: 3)
        artButtonStem(134, 88)
        dial(284, 86, 36, 16, ink.lit(0.08), ribs: 3)
        shell(artBox(190, 84, 60, 16, 3), .chrome, .metal)
        barrel(artBox(194, 42, 52, 46, 10), .chrome, ribs: 0)
        window(201, 48, 38, 34, tint: ArtInk(0x3F5F86), r: 8)
        let body = artBox(38, 98, 324, 150, 62)
        shell(body, ink, .satin, bevel: 2.8)
        clipped(to: body).leather(artBox(30, 134, 340, 86), ink.dim(0.2), 0.8)
        bevel(body, 1.4)
        window(278, 106, 38, 22, tint: ArtInk(0x44607C))
        window(140, 108, 20, 17, tint: ArtInk(0x5C5344))
        plate("Inkwell", 98, 119, 14, ArtInk(0xE8E8E6), weight: .medium, design: .serif, tracking: 0.6)
        lens(220, 178, 54, rim: ink.lit(0.06), tube: ink.dim(0.1), coating: .blue, front: 0.46, accent: ArtInk(0xD9DADB))
        artStrapLug(37, 172, .chrome)
        artStrapLug(363, 172, .chrome)
        lamp(300, 160, 5, ArtInk(0x3E6FC4))
    }

    func rocker() {
        let wine = ArtInk(0x84303D), cream = ArtInk(0xE6D9BE)
        ground(200, 266, 120)
        dial(58, 70, 44, 24, ribs: 3)
        artButtonStem(132, 78)
        shell(artBox(292, 66, 62, 28, 8), wine, .satin)
        let body = Path { path in
            path.move(to: CGPoint(x: 44, y: 88))
            path.addLine(to: CGPoint(x: 356, y: 88))
            path.addQuadCurve(to: CGPoint(x: 380, y: 112), control: CGPoint(x: 380, y: 88))
            path.addLine(to: CGPoint(x: 380, y: 224))
            path.addQuadCurve(to: CGPoint(x: 364, y: 244), control: CGPoint(x: 380, y: 241))
            path.addQuadCurve(to: CGPoint(x: 36, y: 244), control: CGPoint(x: 200, y: 280))
            path.addQuadCurve(to: CGPoint(x: 20, y: 224), control: CGPoint(x: 20, y: 241))
            path.addLine(to: CGPoint(x: 20, y: 112))
            path.addQuadCurve(to: CGPoint(x: 44, y: 88), control: CGPoint(x: 20, y: 88))
        }
        shell(body, cream, .satin, bevel: 3)
        clipped(to: body).leather(artBox(16, 126, 368, 106), wine)
        bevel(body, 2)

        let panel = artBox(38, 116, 226, 128, 16)
        cast(panel, 3)
        shell(panel, ArtInk(0x35343A), .satin, bevel: 2)
        for x: CGFloat in [96, 206] {
            lens(x, 180, 50, tube: ArtInk(0x37363A), coating: .green, front: 0.56)
        }
        window(126, 94, 50, 26, tint: ArtInk(0x5A6E72))
        flash(284, 96, 78, 38, r: 7)
        plate("Rocker", 322, 160, 18, cream, weight: .bold, design: .serif, italic: true)

        let track = artBox(290, 186, 64, 24, 12)
        fill(track, ArtInk(0x26242A).color)
        recess(track, 1.6)
        shell(artBox(293, 189, 28, 18, 9), cream, .satin)
    }
}
