import SwiftUI

// Compacts, disposables and toys.

extension ArtPen {
    func weekender() {
        let denim = ArtInk(0x44668C)
        ground(200, 257, 165)
        shell(artBox(150, 62, 176, 60, 18), denim.dim(0.12), .satin)
        shell(artBox(84, 74, 46, 24, 9), ArtInk(0xE3A93B), .satin)
        let body = artBox(46, 82, 308, 172, 32)
        shell(body, denim, .matte, bevel: 3)

        let grip = artBox(58, 94, 62, 148, 24)
        shell(grip, denim.dim(0.22), .matte)
        for row in 0..<7 where fine {
            seam(artLine([(72, 130 + CGFloat(row) * 13), (106, 130 + CGFloat(row) * 13)]), 2)
        }

        let visor = artBox(134, 76, 206, 58, 16)
        cast(visor, 3)
        shell(visor, ArtInk(0x25272C), .gloss)
        window(148, 86, 50, 34, tint: ArtInk(0x4C6A72))
        lamp(216, 94, 5, ArtInk(0x7A2A2A))
        lamp(216, 112, 4, ArtInk(0x4B5560))
        flash(236, 84, 92, 40, r: 8)

        lens(214, 184, 58, rim: ArtInk(0xEDE3CE), tube: ArtInk(0x33353B), coating: .teal, front: 0.44, knurl: false)
        plate("Weekender", 304, 236, 12, .paper, weight: .bold, design: .rounded, width: 62)
    }

    func paloma() {
        let rose = ArtInk(0xB5766F)
        ground(200, 256, 170)
        dial(72, 82, 30, 18, .champagne)
        artButtonStem(112, 86)
        dial(304, 86, 34, 16, .champagne, ribs: 3)
        let top = artShape([(46, 136), (46, 98), (126, 98), (136, 78), (286, 78), (296, 98), (354, 98), (354, 136)], 9)
        shell(top, .champagne, .metal)
        shell(artBox(46, 220, 308, 34, top: 0, bottom: 12), .champagne, .metal)
        leather(artBox(46, 132, 308, 92), rose)

        window(238, 90, 48, 30, tint: ArtInk(0x50737A))
        fade(artBox(188, 94, 38, 20, 3), [
            .init(color: ArtInk(0xFBF6EA).color, location: 0), .init(color: ArtInk(0xB9B3A6).color, location: 1),
        ])
        recess(artBox(188, 94, 38, 20, 3), 1.4)
        window(148, 95, 22, 18, tint: ArtInk(0x8A6A3C))
        plate("Paloma", 86, 118, 15, ArtInk(0x4A3B34), weight: .medium, design: .serif, italic: true)

        lens(200, 180, 58, rim: .champagne, tube: ArtInk(0x8E857A), coating: .magenta, front: 0.46)
        button(82, 156, 7, .champagne)
        artStrapLug(44, 112, .champagne)
        artStrapLug(356, 112, .champagne)
    }

    func greenhouse() {
        let kraft = ArtInk(0xC99F6B), leaf = ArtInk(0x3F7A4E)
        ground(200, 260, 158)
        dial(270, 74, 46, 20, ArtInk(0x35373B), ribs: 3)
        shell(artBox(86, 77, 34, 16, 4), leaf.lit(0.1), .satin)
        shell(artBox(60, 82, 280, 172, 8), ArtInk(0x303236))
        let card = artBox(52, 88, 296, 170, 5)
        shell(card, kraft, .card, bevel: 1.4)

        let house = artShape([(70, 246), (70, 162), (200, 92), (330, 162), (330, 246)], 3)
        fade(house, [
            .init(color: ArtInk(0xDCE6C2).color, location: 0), .init(color: ArtInk(0x9FC08D).color, location: 1),
        ])
        let panes = clipped(to: house)
        for (x, height, lean) in [(86.0, 58.0, 9.0), (108, 78, -6), (132, 46, 8), (268, 50, -8), (294, 80, 6), (316, 56, -7)] {
            panes.artLeafStem(x, 248, height, lean, leaf)
        }
        texture(house, .card, 0.45)
        for x in stride(from: 113.0, through: 287, by: 43.5) {
            panes.stroke(artLine([(x, 90), (x, 250)]), leaf.dim(0.15).color, 2.6)
        }
        panes.stroke(artLine([(60, 162), (340, 162)]), leaf.dim(0.15).color, 3)
        panes.stroke(artLine([(60, 206), (340, 206)]), leaf.dim(0.15).color, 2.6)
        stroke(house, leaf.dim(0.2).color, 5)

        window(180, 108, 40, 26, tint: ArtInk(0x5A757A))
        flash(284, 97, 52, 31, r: 6)
        shell(artCircle(200, 190, 47), ArtInk(0x2F6040), .satin)
        lens(200, 190, 38, rim: ArtInk(0x2B2D31), coating: .plain, front: 0.42, knurl: false, marks: false)
        plate("Greenhouse", 108, 108, 13, ArtInk(0x2F5A3B), weight: .heavy, design: .rounded, width: 74)
        seam(artLine([(60, 89), (60, 257)]), 0.8)
        seam(artLine([(340, 89), (340, 257)]), 0.8)
    }

    func sundial() {
        let sand = ArtInk(0xEBCB8B), coral = ArtInk(0xD9825A)
        ground(200, 258, 160)
        dial(96, 71, 44, 20, ArtInk(0x55504A), ribs: 3)
        shell(artBox(236, 72, 36, 18, 4), coral.dim(0.1), .satin)
        let body = Path { path in
            path.move(to: CGPoint(x: 56, y: 84))
            path.addLine(to: CGPoint(x: 268, y: 81))
            path.addArc(center: CGPoint(x: 268, y: 169), radius: 87, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
            path.addLine(to: CGPoint(x: 52, y: 255))
            path.closeSubpath()
        }
        shell(body, sand, .card, bevel: 1.6)

        let printed = clipped(to: body)
        for step in 0..<18 {
            let start = Double(step) * 20 - 6, reach = 320.0
            let ray = Path { path in
                path.move(to: CGPoint(x: 210, y: 176))
                for angle in [start, start + 10] {
                    let turn = angle * .pi / 180
                    path.addLine(to: CGPoint(x: 210 + cos(turn) * reach, y: 176 + sin(turn) * reach))
                }
                path.closeSubpath()
            }
            printed.fill(ray, coral.alpha(0.72))
        }
        fade(body, [
            .init(color: ArtInk(0xB4552F).alpha(0.3), location: 0),
            .init(color: ArtInk(0xFFF6DD).alpha(0.05), location: 0.35),
            .init(color: ArtInk(0xFFF6DD).alpha(0.62), location: 1),
        ], from: .bottomLeading, to: .topTrailing)
        texture(body, .card, 0.6)

        let face = artCircle(210, 176, 68)
        cast(face, 2, 0.6)
        shell(face, ArtInk(0xF4E6C4), .card, bevel: 1.4)
        for hour in 0..<12 {
            let angle = Double(hour) * 30
            let long = hour % 3 == 0
            stroke(artArc(210, 176, long ? 57 : 59, angle - 1.6, angle + 1.6), ArtInk(0x7A4A32).color, long ? 13 : 8)
        }
        fill(artShape([(190, 196), (226, 160), (262, 219)], 2), ArtInk(0x5A3826).alpha(0.38))
        lens(210, 176, 40, rim: ArtInk(0x4A4541), tube: ArtInk(0x3A3734), coating: .amber, front: 0.42, knurl: false, marks: false)
        window(74, 100, 46, 30, tint: ArtInk(0x7A6A4C), frame: ArtInk(0x3D3833))
        plate("Sundial", 96, 234, 17, ArtInk(0x8A4629), weight: .bold, design: .serif)
    }

    func magpie() {
        let night = ArtInk(0x2F3238), chalk = ArtInk(0xE9E6DE), petrol = ArtInk(0x1E7390)
        ground(200, 262, 150)
        shell(artBox(84, 78, 44, 28, 8), petrol, .gloss)
        shell(artBox(272, 86, 36, 18, 5), night, .gloss)
        shell(artBox(146, 40, 108, 74, 14), night, .gloss)
        shell(artBox(176, 32, 48, 11, 2), .chrome, .metal)
        let body = artShape([(70, 94), (330, 94), (344, 258), (56, 258)], 20)
        shell(body, night, .gloss, bevel: 3)
        let bib = artShape([(92, 130), (308, 130), (322, 246), (78, 246)], 16)
        cast(bib, 2)
        shell(bib, chalk, .gloss)
        window(168, 54, 64, 40, tint: ArtInk(0x3F6B78), r: 7)

        shell(artBox(262, 128, 18, 34, 6), petrol, .satin)
        lens(200, 180, 74, rim: petrol, tube: night, coating: .plain, front: 0.36, knurl: false, marks: false, accent: chalk)
        ringRibs(200, 180, 70, 6, count: 48)
        plate("Magpie", 110, 233, 13, night, weight: .heavy, design: .rounded)
        artStrapLug(62, 122, petrol)
        artStrapLug(338, 122, petrol)
    }

    func twosome() {
        let ivory = ArtInk(0xE8DDC5), pine = ArtInk(0x2F5B4A)
        ground(200, 262, 122)
        dial(108, 58, 40, 18)
        artButtonStem(170, 60)
        dial(244, 54, 42, 22, ribs: 3)
        let top = artBox(88, 72, 224, 60, top: 16, bottom: 0)
        shell(top, .chrome, .metal)
        let front = artBox(88, 104, 224, 154, top: 0, bottom: 18)
        clipped(to: artBox(80, 90, 120, 180)).leather(front, ivory, 0.45)
        clipped(to: artBox(200, 90, 120, 180)).leather(front, pine)
        bevel(front, 2)
        seam(artLine([(200, 104), (200, 256)]), 1.6)

        let tower = artBox(172, 64, 56, 84, 7)
        cast(tower, 3)
        shell(tower, .chrome, .metal)
        window(180, 71, 40, 68, tint: ArtInk(0x4F7480), r: 5)
        lens(200, 198, 48, tube: ArtInk(0x34363B), coating: .green, front: 0.5)
        fill(artCircle(268, 88, 8), ArtInk(0x202226).color)
        recess(artCircle(268, 88, 8), 1.4)
        fill(artCircle(264.5, 88, 2.4), ivory.color)
        fill(artCircle(271.5, 88, 2.4), pine.lit(0.3).color)
        plate("Twosome", 129, 245, 12.5, ArtInk(0x3C4A3F), weight: .semibold, design: .serif)
        artStrapLug(86, 96, .chrome)
        artStrapLug(314, 96, .chrome)
    }

    func quartet() {
        let saffron = ArtInk(0xE0A32E)
        ground(200, 270, 130)
        shell(artBox(96, 34, 42, 24, 8), ArtInk(0xB9402F), .satin)
        let body = artBox(82, 44, 236, 224, 30)
        shell(body, saffron, .gloss, bevel: 3)
        flash(112, 56, 122, 26, r: 7)
        window(246, 55, 44, 28, tint: ArtInk(0x6A6A48), r: 6)

        let panel = artBox(100, 90, 200, 166, 24)
        cast(panel, 2)
        shell(panel, ArtInk(0x2D2B2C), .matte)
        let coatings: [ArtCoating] = [.violet, .teal, .amber, .green]
        for (index, coating) in coatings.enumerated() {
            let x: CGFloat = index % 2 == 0 ? 151 : 249, y: CGFloat = index < 2 ? 133 : 213
            lens(x, y, 36, tube: ArtInk(0x3A3A3E), coating: coating, front: 0.58, knurl: false, marks: false)
        }
        lamp(200, 173, 5, ArtInk(0xE2432E))
    }

    func detour() {
        let teal = ArtInk(0x1F7F86), lime = ArtInk(0xC4D544), plum = ArtInk(0x6E2F72)
        ground(196, 258, 160)
        shell(artShape([(92, 92), (100, 66), (148, 66), (156, 92)], 6), ArtInk(0xEE6A2C), .satin)
        dial(214, 73, 48, 18, ArtInk(0x3A3B42), ribs: 3)
        let body = artShape([(48, 122), (84, 86), (292, 86), (354, 148), (354, 254), (48, 254)], 12)
        shell(body, teal, .satin, bevel: 3)
        let slab = artShape([(232, 80), (370, 80), (370, 262), (152, 262)])
        clipped(to: body).shell(slab, lime, .satin, bevel: 0.1)
        clipped(to: body).fill(artShape([(218, 80), (240, 80), (160, 262), (138, 262)]), plum.color)
        bevel(body, 3)

        window(92, 102, 52, 32, tint: ArtInk(0x3C5B4E), r: 5)
        let strobe = artShape([(262, 98), (288, 98), (326, 136), (246, 136)], 5)
        fill(strobe, ArtInk(0x26272B).color)
        let pane = artShape([(265, 102), (287, 102), (317, 132), (252, 132)], 3)
        fade(pane, [.init(color: ArtInk(0xFFFDF4).color, location: 0), .init(color: ArtInk(0x9FAAAA).color, location: 1)], from: .topLeading, to: .bottomTrailing)
        recess(strobe, 1.6)
        lens(200, 186, 60, rim: ArtInk(0xEE6A2C), tube: ArtInk(0x33303A), coating: .magenta, front: 0.52)
        plate("Detour", 92, 234, 17, lime, weight: .black, italic: true)
        for step in 0..<3 {
            let x = 300 + CGFloat(step) * 13
            stroke(artLine([(x, 230), (x + 8, 237), (x, 244)]), plum.color, 4.5)
        }
    }
}

// MARK: - Shared details

extension ArtPen {
    func artButtonStem(_ x: CGFloat, _ y: CGFloat) {
        dial(x - 11, y + 4, 22, 12, .chrome, ribs: 0)
        dial(x - 7, y - 3, 14, 8, .chrome, ribs: 0)
    }

    func artStrapLug(_ x: CGFloat, _ y: CGFloat, _ ink: ArtInk) {
        stroke(artCircle(x, y, 7), ink.dim(0.35).color, 3.6)
        stroke(artArc(x, y, 7, 170, 300), ink.lit(0.4).color, 1.6)
    }

    func ringRibs(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ width: CGFloat, count: Int) {
        guard fine else { return }
        let pitch = r * 2 * .pi / CGFloat(count)
        stroke(artCircle(x, y, r), .black.opacity(0.24), width, dash: [pitch * 0.4, pitch * 0.6])
    }

    private func artLeafStem(_ x: Double, _ y: Double, _ height: Double, _ lean: Double, _ ink: ArtInk) {
        let stem = Path { path in
            path.move(to: CGPoint(x: x, y: y))
            path.addQuadCurve(to: CGPoint(x: x + lean, y: y - height), control: CGPoint(x: x, y: y - height * 0.6))
        }
        stroke(stem, ink.color, 2)
        for step in 1...4 {
            let t = Double(step) / 4
            let px = x + lean * t * t, py = y - height * t, length = 15 - t * 5
            for side in [-1.0, 1] {
                let leaf = Path { path in
                    path.move(to: CGPoint(x: px, y: py + 6))
                    path.addQuadCurve(to: CGPoint(x: px + side * length, y: py - 4), control: CGPoint(x: px + side * 3, y: py - 7))
                    path.addQuadCurve(to: CGPoint(x: px, y: py + 6), control: CGPoint(x: px + side * length * 0.8, y: py + 7))
                }
                fill(leaf, (side < 0 ? ink.lit(0.16) : ink).color)
            }
        }
    }
}
