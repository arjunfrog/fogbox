import SwiftUI

extension ArtPen {
    func pip() {
        let tomato = ArtInk(0xCF4B3A), cream = ArtInk(0xF1E6D2)
        ground(200, 278, 96)
        instantPrint(150, 12, 100, 90)
        let body = artBox(112, 64, 176, 212, 44)
        shell(body, tomato, .satin, bevel: 3)
        fill(artBox(138, 68, 124, 6, 3), .black.opacity(0.6))

        let visor = artBox(130, 88, 140, 40, 18)
        shell(visor, ArtInk(0x2B2929), .gloss)
        flash(138, 94, 82, 28, r: 12)
        window(228, 95, 32, 26, tint: ArtInk(0x5C6468), r: 9)
        lens(200, 190, 56, rim: cream, tube: ArtInk(0x3A3636), coating: .violet, front: 0.46, knurl: false)
        button(258, 142, 9, cream)
        plate("Pip", 200, 260, 16, cream, weight: .heavy, design: .rounded)
    }

    func pipSquare() {
        let sky = ArtInk(0x7FA6BD), cream = ArtInk(0xF1E6D2), tomato = ArtInk(0xCF4B3A)
        ground(200, 274, 136)
        instantPrint(132, 14, 136, 110)
        let body = artBox(74, 76, 252, 196, 46)
        shell(body, sky, .satin, bevel: 3)
        fill(artBox(118, 80, 164, 6, 3), .black.opacity(0.6))
        shell(artBox(86, 104, 32, 140, 16), sky.dim(0.16), .matte)
        for row in 0..<6 where fine {
            seam(artLine([(95, 142 + CGFloat(row) * 13), (109, 142 + CGFloat(row) * 13)]), 2)
        }
        lens(194, 180, 66, rim: cream, tube: ArtInk(0x353A3F), coating: .teal, front: 0.46, knurl: false)
        flash(272, 98, 38, 38, r: 19)
        window(272, 146, 38, 28, tint: ArtInk(0x5C6468), r: 9)
        button(291, 206, 15, tomato)
        plate("Pip Square", 280, 249, 12, cream, weight: .heavy, design: .rounded, width: 56)
    }

    func attic() {
        let cocoa = ArtInk(0x584336), oat = ArtInk(0xCDB48A), rust = ArtInk(0xB3582B)
        ground(200, 266, 168)
        let cube = artBox(236, 30, 50, 46, 5)
        shell(artBox(228, 68, 66, 16, 4), ArtInk(0x38302B))
        shell(cube, ArtInk(0xAFC0C6), .gloss)
        for (x, y) in [(243.0, 37.0), (262, 37), (243, 55), (262, 55)] {
            fade(artBox(x, y, 17, 15, 3), [
                .init(color: .white.opacity(0.95), location: 0), .init(color: ArtInk(0x6F858E).color, location: 1),
            ], from: .topLeading, to: .bottomTrailing)
        }
        shell(artShape([(108, 90), (114, 62), (160, 62), (166, 90)], 5), rust, .satin)

        let tower = artShape([(96, 78), (304, 78), (326, 204), (74, 204)], 14)
        shell(tower, oat, .matte, bevel: 3)
        let hood = artShape([(108, 90), (292, 90), (308, 196), (92, 196)], 9)
        clipped(to: hood).fade(artBox(90, 88, 220, 110), [
            .init(color: ArtInk(0x9A6A41).color, location: 0), .init(color: ArtInk(0x6A4229).color, location: 1),
        ], from: .topLeading, to: .bottomTrailing)
        texture(hood, .wood, 0.42)
        recess(hood, 1.6)

        window(242, 102, 44, 32, tint: ArtInk(0x5E5A48), r: 5)
        lens(170, 146, 48, rim: oat, tube: ArtInk(0x3B322C), coating: .amber, front: 0.46, knurl: false)
        button(264, 166, 16, rust)
        stroke(artLine([(264, 154), (264, 162)]), oat.color, 2.6, cap: .round)

        let print = artShape([(120, 240), (280, 240), (290, 284), (110, 284)], 3)
        cast(print, 3)
        shell(print, ArtInk(0xEFE2C2), .card, bevel: 1.2)
        fade(artShape([(130, 240), (270, 240), (276, 268), (124, 268)], 1), [
            .init(color: ArtInk(0x5B3E2B).color, location: 0), .init(color: ArtInk(0xC58A4E).color, location: 1),
        ])
        let base = artShape([(66, 198), (334, 198), (350, 256), (50, 256)], 12)
        shell(base, cocoa, .matte, bevel: 3)
        for (row, ink) in [rust, ArtInk(0xD79A3C)].enumerated() {
            clipped(to: base).fill(artBox(50, 210 + CGFloat(row) * 7, 300, 4), ink.color)
        }
        bevel(base, 3)
        plate("Attic", 200, 239, 17, oat, weight: .bold, design: .serif)
    }

    private func instantPrint(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        let sheet = artBox(x, y, w, h, 4)
        shell(sheet, ArtInk(0xF5F0E4), .matte, bevel: 1.2)
        let picture = artBox(x + 9, y + 10, w - 18, h, 2)
        fade(picture, [
            .init(color: ArtInk(0x7FB0BE).color, location: 0),
            .init(color: ArtInk(0xF0CDA0).color, location: 0.5),
            .init(color: ArtInk(0xC97F63).color, location: 1),
        ])
        clipped(to: picture).fill(artCircle(x + w * 0.66, y + 32, 9), ArtInk(0xFFF3D2).color)
        recess(picture, 1)
    }
}
