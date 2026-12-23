import SwiftUI

// Cine cameras and camcorders are drawn from the side, lens to the left, because that is the view people know them by.

extension ArtPen {
    func reel8() {
        let stone = ArtInk(0xC2B8A3), tan = ArtInk(0x8A5A3A)
        ground(226, 288, 66)
        let grip = artShape([(180, 158), (250, 158), (272, 286), (202, 286)], 14)
        shell(grip, ArtInk(0x3A3532), .matte, bevel: 2.6)
        leather(artShape([(191, 172), (243, 172), (261, 276), (209, 276)], 9), ArtInk(0x39332F))
        shell(artShape([(164, 176), (186, 176), (192, 210), (176, 206)], 5), ArtInk(0xC4472F), .satin)

        barrel(artBox(306, 72, 46, 34, 5), ArtInk(0x38363A))
        barrel(artBox(348, 66, 17, 46, 6), ArtInk(0x2F2D31), ribs: 4)
        barrel(artBox(66, 86, 62, 74, 4), .chrome)
        barrel(artBox(40, 78, 42, 90, 5), ArtInk(0x35343A), ribs: 4)
        barrel(artBox(28, 74, 15, 98, 5), ArtInk(0x3D3C42))
        sideGlass(30, 123, 44, .amber)

        shell(artBox(134, 42, 168, 34, 9), stone.dim(0.12), .satin)
        window(139, 44, 26, 16, tint: ArtInk(0x5C7078))
        let body = artBox(112, 60, 200, 116, 20)
        shell(body, stone, .satin, bevel: 3)
        leather(artBox(126, 98, 172, 66, 9), tan)
        plate("Reel 8", 160, 83, 16, ArtInk(0x4C3A2C), weight: .bold, design: .serif, italic: true)
        let gate = artBox(216, 72, 50, 18, 5)
        fill(gate, ArtInk(0x26262A).color)
        recess(gate, 1.4)
        fill(artBox(220, 76, 28, 10, 2), ArtInk(0xD9CBA8).color)
        fill(artBox(238, 76, 3, 10), ArtInk(0xC4472F).color)
        cineReel(212, 131, 27, ArtInk(0xCFC8BA), holes: 5)
        button(286, 81, 8, ArtInk(0xC4472F))
    }

    func reel16() {
        let moss = ArtInk(0x5F7466)
        ground(214, 266, 130)
        let handle = Path { path in
            path.move(to: CGPoint(x: 146, y: 70))
            path.addCurve(to: CGPoint(x: 286, y: 70), control1: CGPoint(x: 158, y: 18), control2: CGPoint(x: 274, y: 18))
        }
        stroke(handle, ArtInk(0x3C2B22).color, 16, cap: .round)
        stroke(handle, ArtInk(0x7A5238).color, 11, cap: .round)
        stroke(handle, ArtInk(0xB98A62).alpha(0.6), 2.4, cap: .round)
        shell(artBox(134, 58, 24, 22, 4), .chrome, .metal)
        shell(artBox(274, 58, 24, 22, 4), .chrome, .metal)

        barrel(artBox(300, 80, 60, 26, 4), ArtInk(0x3A3C3E))
        barrel(artBox(352, 72, 16, 42, 6), ArtInk(0x2E2F31), ribs: 4)
        barrel(artBox(40, 90, 76, 46, 4), ArtInk(0x3E4042), ribs: 0)
        barrel(artBox(58, 88, 24, 50, 3), .chrome, ribs: 4)
        barrel(artBox(30, 84, 18, 58, 5), ArtInk(0x35373A))
        sideGlass(32, 113, 25, .teal)
        barrel(artBox(64, 176, 50, 40, 4), .chrome, ribs: 4)
        barrel(artBox(54, 171, 16, 50, 4), ArtInk(0x35373A))
        sideGlass(56, 196, 21, .violet)
        barrel(artBox(104, 78, 22, 150, 7), .chrome)

        shell(artBox(150, 254, 130, 12, 3), ArtInk(0x3A3C3E), .metal)
        let body = Path { path in
            path.addRoundedRect(in: CGRect(x: 120, y: 70, width: 206, height: 188), cornerSize: CGSize(width: 58, height: 58), style: .continuous)
        }.union(artBox(120, 70, 100, 188, 12))
        shell(body, moss, .satin, bevel: 3)
        texture(body, .hammer, 0.38)
        let door = artBox(136, 86, 176, 156, 44)
        seam(door, 1.4)

        plate("Reel 16", 178, 106, 18, ArtInk(0xE7DFC9), weight: .bold, design: .serif)
        let hub = artCircle(228, 172, 50)
        cast(hub, 4)
        shell(hub, .chrome, .metal)
        ring(228, 172, 40, ArtInk(0x9FA2A2))
        stroke(artCircle(228, 172, 40), .black.opacity(0.4), 1)
        let crank = turned(-32, around: 228, 172)
        let arm = artBox(216, 160, 112, 24, 12)
        crank.cast(arm, 5)
        crank.shell(arm, .chrome, .metal, bevel: 2)
        button(228, 172, 9, ArtInk(0x4A4C4E))
        shell(artCircle(314, 118, 15), ArtInk(0x6B3A25), .gloss)
        for (x, y) in [(150.0, 230.0), (294, 228)] { screw(x, y, 4) }
    }

    func balcony() {
        let midnight = ArtInk(0x1F4A58), brass = ArtInk.brass
        ground(208, 276, 160)
        shell(artBox(190, 236, 84, 38, 4), ArtInk(0x35373A), .satin)
        for y: CGFloat in [246, 258] {
            barrel(artBox(46, y, 300, 6, 3), .chrome)
        }
        barrel(artBox(318, 146, 52, 30, 5), ArtInk(0x35373A))
        barrel(artBox(360, 138, 16, 46, 7), ArtInk(0x2D2E31), ribs: 4)

        let magazine = artCircle(190, 78, 62).union(artCircle(296, 84, 54)).union(artBox(150, 90, 180, 62, 10))
        shell(magazine, midnight.dim(0.1), .satin, bevel: 3)
        for (x, y, r) in [(190.0, 78.0, 46.0), (296, 84, 39)] {
            shell(artCircle(x, y, r), midnight.lit(0.08), .satin, bevel: 1.6)
            seam(artCircle(x, y, r), 1.2)
            cineReel(x, y, r * 0.62, brass, holes: 6)
        }

        barrel(artBox(92, 160, 66, 68, 4), ArtInk(0x3A3B3F), ribs: 0)
        barrel(artBox(108, 156, 20, 76, 3), brass, ribs: 4)
        barrel(artBox(134, 158, 14, 72, 3), ArtInk(0x2E2F33), ribs: 4)
        let box = artShape([(24, 124), (90, 146), (90, 238), (24, 260)], 5)
        shell(box, ArtInk(0x3B3C41), .matte, bevel: 3)
        for x: CGFloat in [42, 58, 74] {
            let inset = (x - 24) * 0.33
            seam(artLine([(x, 126 + inset), (x, 258 - inset)]), 2)
        }
        shell(artShape([(16, 92), (21, 87), (94, 141), (88, 149)], 2), ArtInk(0x3B3C41), .satin)

        let body = artBox(148, 136, 178, 108, 12)
        cast(body, 3)
        shell(body, midnight, .satin, bevel: 3)
        leather(artBox(158, 178, 158, 56, 6), ArtInk(0x2B2F33))
        plate("Balcony", 210, 160, 19, ArtInk(0xEBCF93), weight: .medium, design: .serif, italic: true)
        button(272, 159, 9, brass)
        button(299, 159, 9, brass)
        lamp(172, 206, 6, ArtInk(0xE04B32))
        window(256, 192, 48, 28, tint: ArtInk(0x7A5A2C))
    }

    func cassette() {
        let putty = ArtInk(0x9FA3A4), coal = ArtInk(0x35373C), red = ArtInk(0xC23B34)
        ground(214, 254, 150)
        let pad = Path { path in
            path.move(to: CGPoint(x: 206, y: 214))
            path.addLine(to: CGPoint(x: 356, y: 214))
            path.addLine(to: CGPoint(x: 356, y: 258))
            path.addQuadCurve(to: CGPoint(x: 206, y: 240), control: CGPoint(x: 290, y: 206))
            path.closeSubpath()
        }
        shell(pad, ArtInk(0x2D2E32), .matte, bevel: 2.4)

        shell(artBox(196, 62, 14, 40, 4), coal)
        shell(artBox(310, 62, 14, 40, 4), coal)
        barrel(artBox(182, 52, 156, 22, 11), coal)
        barrel(artBox(66, 48, 78, 34, 8), coal)
        barrel(artBox(138, 42, 22, 46, 9), ArtInk(0x2B2C30), ribs: 4)
        shell(artBox(96, 80, 26, 26, 3), coal)
        barrel(artBox(20, 72, 78, 22, 11), ArtInk(0x55575C))
        dots(28, 77, columns: 14, rows: 3, gap: 5, r: 1.2)

        barrel(artBox(46, 116, 50, 82, 4), coal, ribs: 5)
        shell(artShape([(14, 104), (50, 114), (50, 200), (14, 210)], 5), ArtInk(0x2D2E32), .matte, bevel: 2.6)
        sideGlass(17, 157, 42, .violet)

        let body = artBox(84, 98, 270, 126, 13)
        shell(body, putty, .satin, bevel: 3)
        shell(artBox(340, 104, 38, 114, 7), coal, .matte)
        clipped(to: body).fill(artBox(84, 206, 254, 4), red.color)

        let door = artBox(154, 112, 170, 86, 9)
        cast(door, 2)
        shell(door, putty.lit(0.08), .satin, bevel: 1.8)
        let view = artBox(168, 124, 142, 50, 7)
        fill(view, ArtInk(0x1B1B20).color)
        for (x, wound) in [(202.0, 21.0), (276, 15)] {
            fill(artCircle(x, 149, wound), ArtInk(0x4C3A32).color)
            fill(artCircle(x, 149, 9.5), ArtInk(0xE4E0D6).color)
            for spoke in 0..<6 {
                turned(Double(spoke) * 60, around: x, 149).fill(artBox(x - 1.4, 140, 2.8, 5), ArtInk(0x1B1B20).color)
            }
            fill(artCircle(x, 149, 4), ArtInk(0x1B1B20).color)
        }
        clipped(to: view).fill(artShape([(196, 120), (232, 120), (206, 178), (170, 178)]), .white.opacity(0.13))
        recess(view, 1.8)
        plate("Cassette", 239, 186, 13, ArtInk(0x2B2D31), weight: .heavy, tracking: 0.6)

        button(118, 124, 11, red)
        slots(104, 148, 30, 4.4, count: 4, gap: 10)
        dots(346, 194, columns: 5, rows: 3, gap: 5.4, r: 1.3)
    }

    func handout() {
        let silver = ArtInk(0xC3C6CC), navy = ArtInk(0x2F4468)
        ground(160, 276, 92)
        let strap = Path { path in
            path.move(to: CGPoint(x: 78, y: 98))
            path.addCurve(to: CGPoint(x: 82, y: 240), control1: CGPoint(x: 22, y: 112), control2: CGPoint(x: 24, y: 226))
        }
        stroke(strap, ArtInk(0x1F2126).color, 21, cap: .round)
        stroke(strap, ArtInk(0x45484F).color, 14, cap: .round)
        stroke(strap, .white.opacity(0.2), 1.4, dash: [4, 4])

        shell(artBox(84, 20, 90, 44, 14), ArtInk(0x3A3D45), .satin)
        flash(94, 24, 70, 20, r: 8)
        barrel(artBox(180, 104, 26, 84, 6), ArtInk(0x55585F), upright: true)
        let body = artBox(62, 44, 134, 230, 48)
        shell(body, silver, .satin, bevel: 3)
        let cheek = artBox(76, 178, 106, 84, 34)
        shell(cheek, navy, .satin)
        dots(108, 236, columns: 8, rows: 3, gap: 6, r: 1.6)
        plate("Handout", 129, 212, 15, .paper, weight: .bold, design: .rounded)
        lens(129, 114, 55, tube: ArtInk(0x3B3E45), coating: .violet, front: 0.5)

        let lid = artBox(205, 78, 178, 136, 13)
        cast(lid, 4)
        shell(lid, silver, .satin, bevel: 3)
        shell(artBox(213, 86, 162, 120, 8), ArtInk(0x24262B), .gloss, bevel: 1.2)
        beach(artBox(222, 94, 144, 96, 4))
        for column in 0..<4 {
            fill(artBox(267 + CGFloat(column) * 15, 196, 9, 4, 2), .white.opacity(0.32))
        }
        lamp(229, 198, 3, ArtInk(0xE0452F))
    }

    func lantern() {
        let enamel = ArtInk(0xD9CDB2), clay = ArtInk(0xA8573A)
        ground(200, 280, 160)
        for x: CGFloat in [84, 284] {
            shell(artBox(x, 254, 32, 24, top: 0, bottom: 7), ArtInk(0x35322F), .matte)
        }
        for x: CGFloat in [118, 268] {
            shell(artBox(x, 72, 14, 48, 4), ArtInk(0x3A3937), .satin)
        }
        shell(artBox(110, 84, 180, 40, 8), ArtInk(0x3A3937), .satin, bevel: 2.4)

        glow(200, 52, 78, [
            .init(color: ArtInk(0xFFD98C).alpha(0.3), location: 0),
            .init(color: ArtInk(0xFFD98C).alpha(0), location: 1),
        ])
        let mount = artBox(150, 8, 100, 100, 6)
        shell(mount, .paper, .card, bevel: 1.2)
        beach(artBox(163, 24, 74, 52, 4))
        let gate = artBox(134, 90, 132, 34, 7)
        cast(gate, 2)
        shell(gate, ArtInk(0x45423F), .satin, bevel: 2)

        let body = artBox(44, 108, 312, 152, 26)
        cast(body, 2)
        shell(body, enamel, .satin, bevel: 3.4)
        let skirt = clipped(to: body)
        skirt.shell(artBox(44, 222, 312, 42), clay, .satin, bevel: 0.1)
        skirt.fill(artBox(44, 219, 312, 4), ArtInk.brass.color)
        bevel(body, 3)
        for x: CGFloat in [66, 290] {
            slots(x, 142, 44, 6, count: 5, gap: 13)
        }

        glow(200, 184, 132, [
            .init(color: ArtInk(0xFFE2A0).alpha(0.8), location: 0),
            .init(color: ArtInk(0xFFD27A).alpha(0.4), location: 0.5),
            .init(color: ArtInk(0xFFC45E).alpha(0.1), location: 0.8),
            .init(color: ArtInk(0xFFC45E).alpha(0), location: 1),
        ])
        lens(200, 184, 70, tube: ArtInk(0x3C3936), coating: .amber, front: 0.68, marks: false)
        glow(200, 184, 48, [
            .init(color: ArtInk(0xFFFDF0).color, location: 0),
            .init(color: ArtInk(0xFFE9A8).alpha(0.96), location: 0.45),
            .init(color: ArtInk(0xFFB84A).alpha(0.6), location: 0.8),
            .init(color: ArtInk(0xE8842A).alpha(0.1), location: 1),
        ])
        stroke(artArc(200, 184, 34, 198, 240), .white.opacity(0.85), 6, cap: .round)
        plate("Lantern", 308, 242, 17, .paper, weight: .medium, design: .serif, italic: true)
        button(82, 241, 9, .brass)
        button(108, 241, 6, ArtInk(0x4A3A30))
    }
}

// MARK: - Shared details

extension ArtPen {
    /// The bulge of a front element seen edge on, at the mouth of a barrel.
    private func sideGlass(_ x: CGFloat, _ y: CGFloat, _ height: CGFloat, _ coating: ArtCoating) {
        let mouth = artOval(x, y, height * 0.24, height)
        fill(mouth, ArtInk(0x0B0B0F).color)
        let pane = artOval(x, y, height * 0.18, height * 0.88)
        fade(pane, [
            .init(color: coating.cool.lit(0.25).color, location: 0),
            .init(color: coating.body.lit(0.12).color, location: 0.26),
            .init(color: coating.body.dim(0.6).color, location: 0.62),
            .init(color: coating.warm.dim(0.35).color, location: 1),
        ])
        fill(artOval(x - height * 0.04, y - height * 0.42, height * 0.05, height * 0.22), .white.opacity(0.75))
    }

    private func cineReel(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ ink: ArtInk, holes: Int) {
        let disc = artCircle(x, y, r)
        castDisc(x, y, r, r * 0.16)
        ring(x, y, r, ink)
        for hole in 0..<holes {
            let turn = Double(hole) / Double(holes) * 2 * .pi - .pi / 2
            let cut = artCircle(x + cos(turn) * r * 0.62, y + sin(turn) * r * 0.62, r * 0.21)
            fill(cut, ArtInk(0x1D1C1F).color)
            recess(cut, r * 0.04)
        }
        fill(artCircle(x, y, r * 0.16), ArtInk(0x1D1C1F).color)
        bevel(disc, r * 0.06)
    }
}
