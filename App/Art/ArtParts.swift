import SwiftUI

enum ArtFinish {
    case matte, satin, gloss, metal, card
}

/// The colours a coated front element throws back.
struct ArtCoating {
    let body, cool, warm: ArtInk

    static let violet = ArtCoating(body: ArtInk(0x3A2C78), cool: ArtInk(0x7C6BE8), warm: ArtInk(0xD9669A))
    static let amber = ArtCoating(body: ArtInk(0x6B3412), cool: ArtInk(0xF0A244), warm: ArtInk(0x7E5BD0))
    static let teal = ArtCoating(body: ArtInk(0x0F4A56), cool: ArtInk(0x45BFC0), warm: ArtInk(0xC777B8))
    static let green = ArtCoating(body: ArtInk(0x1B4A34), cool: ArtInk(0x6CC98A), warm: ArtInk(0xD98A52))
    static let magenta = ArtCoating(body: ArtInk(0x5A1B4C), cool: ArtInk(0xD65BB0), warm: ArtInk(0x5C9BE0))
    static let blue = ArtCoating(body: ArtInk(0x17396E), cool: ArtInk(0x5A9BEB), warm: ArtInk(0xB06CC8))
    static let plain = ArtCoating(body: ArtInk(0x3B4248), cool: ArtInk(0x9FB1BB), warm: ArtInk(0x8C8379))
}

// MARK: - Surfaces

extension ArtPen {
    func shell(_ path: Path, _ ink: ArtInk, _ finish: ArtFinish = .matte, bevel width: CGFloat = 2) {
        switch finish {
        case .matte:
            fade(path, [
                .init(color: ink.lit(0.17).color, location: 0),
                .init(color: ink.color, location: 0.42),
                .init(color: ink.dim(0.34).color, location: 1),
            ], from: .topLeading, to: .bottomTrailing)
        case .satin, .gloss:
            fade(path, [
                .init(color: ink.lit(0.4).color, location: 0),
                .init(color: ink.lit(0.1).color, location: 0.2),
                .init(color: ink.color, location: 0.5),
                .init(color: ink.dim(0.4).color, location: 1),
            ], from: .top, to: lean(path))
        case .metal:
            fade(path, [
                .init(color: ink.lit(0.6).color, location: 0),
                .init(color: ink.lit(0.18).color, location: 0.22),
                .init(color: ink.dim(0.08).color, location: 0.5),
                .init(color: ink.lit(0.2).color, location: 0.72),
                .init(color: ink.dim(0.34).color, location: 1),
            ], from: .top, to: lean(path))
            texture(path, .brushed, 0.36)
        case .card:
            fade(path, [
                .init(color: ink.lit(0.12).color, location: 0),
                .init(color: ink.color, location: 0.5),
                .init(color: ink.dim(0.18).color, location: 1),
            ], from: .topLeading, to: .bottomTrailing)
            texture(path, .card, 0.8)
        }
        if finish == .gloss { sheen(path) }
        bevel(path, width)
    }

    /// Tips a vertical gradient slightly to the right. Long thin plates get less, or the bands run off diagonally.
    private func lean(_ path: Path) -> UnitPoint {
        let box = path.boundingRect
        let aspect = box.height / max(box.width, 1)
        return UnitPoint(x: 0.5 + aspect * min(0.16, aspect * 0.3), y: 1)
    }

    /// Lit edge towards the light, shaded edge away from it.
    func bevel(_ path: Path, _ width: CGFloat = 2, strength: Double = 1) {
        let edge = linear([
            .init(color: .white.opacity(0.6 * strength), location: 0),
            .init(color: .white.opacity(0.14 * strength), location: 0.36),
            .init(color: .black.opacity(0.12 * strength), location: 0.6),
            .init(color: .black.opacity(0.5 * strength), location: 1),
        ], in: path.boundingRect, from: .topLeading, to: .bottomTrailing)
        clipped(to: path).context.stroke(path, with: edge, lineWidth: width * 2)
    }

    /// The reverse of a bevel, for anything set into a surface.
    func recess(_ path: Path, _ width: CGFloat = 2, strength: Double = 1) {
        let edge = linear([
            .init(color: .black.opacity(0.7 * strength), location: 0),
            .init(color: .black.opacity(0.3 * strength), location: 0.45),
            .init(color: .white.opacity(0.1 * strength), location: 0.7),
            .init(color: .white.opacity(0.4 * strength), location: 1),
        ], in: path.boundingRect, from: .topLeading, to: .bottomTrailing)
        clipped(to: path).context.stroke(path, with: edge, lineWidth: width * 2)
    }

    private func sheen(_ path: Path) {
        let box = path.boundingRect
        let curve = Path { sweep in
            sweep.move(to: CGPoint(x: box.minX, y: box.minY))
            sweep.addLine(to: CGPoint(x: box.maxX, y: box.minY))
            sweep.addLine(to: CGPoint(x: box.maxX, y: box.minY + box.height * 0.16))
            sweep.addQuadCurve(
                to: CGPoint(x: box.minX, y: box.minY + box.height * 0.5),
                control: CGPoint(x: box.minX + box.width * 0.45, y: box.minY + box.height * 0.2)
            )
        }
        clipped(to: path).fade(curve, [
            .init(color: .white.opacity(0.3), location: 0),
            .init(color: .white.opacity(0.07), location: 1),
        ])
    }

    /// Stacked outlines stand in for a blurred shadow.
    func cast(_ path: Path, _ height: CGFloat = 4, _ strength: Double = 1) {
        var copy = context
        copy.translateBy(x: height * 0.5, y: height * 0.9)
        for step in 1...6 {
            let spread = height * 0.34 * CGFloat(step)
            copy.stroke(path, with: .color(.black.opacity(0.07 * strength)), style: StrokeStyle(lineWidth: spread, lineJoin: .round))
        }
        copy.fill(path, with: .color(.black.opacity(0.25 * strength)))
    }

    /// Round parts are common enough to get a smooth shadow from a single gradient.
    func castDisc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ height: CGFloat) {
        let reach = r + height
        glow(x + height * 0.5, y + height * 0.75, reach, [
            .init(color: .black.opacity(0.6), location: 0),
            .init(color: .black.opacity(0.6), location: (r - height * 0.6) / reach),
            .init(color: .black.opacity(0.26), location: (r + height * 0.25) / reach),
            .init(color: .black.opacity(0), location: 1),
        ])
    }

    func ground(_ x: CGFloat, _ y: CGFloat, _ halfWidth: CGFloat) {
        var copy = context
        copy.translateBy(x: x, y: y)
        copy.scaleBy(x: 1, y: 0.055)
        let shading = GraphicsContext.Shading.radialGradient(
            Gradient(stops: [
                .init(color: .black.opacity(0.6), location: 0),
                .init(color: .black.opacity(0.45), location: 0.7),
                .init(color: .black.opacity(0), location: 1),
            ]),
            center: .zero, startRadius: 0, endRadius: halfWidth
        )
        copy.fill(artCircle(0, 0, halfWidth), with: shading)
    }

    func leather(_ path: Path, _ ink: ArtInk, _ strength: Double = 0.55) {
        fade(path, [
            .init(color: ink.lit(0.1).color, location: 0),
            .init(color: ink.color, location: 0.4),
            .init(color: ink.dim(0.34).color, location: 1),
        ], from: .topLeading, to: .bottomTrailing)
        texture(path, .leather, strength)
        recess(path, 1.2, strength: 0.8)
    }

    /// A round bar seen from the side. The axis runs along x unless upright.
    func barrel(_ path: Path, _ ink: ArtInk, upright: Bool = false, ribs: CGFloat = 0) {
        let stops: [Gradient.Stop] = [
            .init(color: ink.dim(0.25).color, location: 0),
            .init(color: ink.lit(0.42).color, location: 0.2),
            .init(color: ink.color, location: 0.46),
            .init(color: ink.dim(0.5).color, location: 0.88),
            .init(color: ink.dim(0.3).color, location: 1),
        ]
        fade(path, stops, from: upright ? .leading : .top, to: upright ? .trailing : .bottom)
        guard ribs > 0, fine else { return }
        let box = path.boundingRect
        let grooves = Path { path in
            if upright {
                for step in 1..<max(Int(box.width / ribs), 2) {
                    let turn = Double(step) / Double(Int(box.width / ribs)) * .pi
                    path.addRect(CGRect(x: box.midX - cos(turn) * box.width / 2, y: box.minY, width: 1.1, height: box.height))
                }
            } else {
                for x in stride(from: box.minX + ribs, to: box.maxX, by: ribs) {
                    path.addRect(CGRect(x: x, y: box.minY, width: 1.1, height: box.height))
                }
            }
        }
        clipped(to: path).fill(grooves, .black.opacity(0.34))
    }

    func ring(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ ink: ArtInk, shine: Double = 0.55) {
        let shading = GraphicsContext.Shading.conicGradient(
            Gradient(colors: [
                ink.dim(0.3).color, ink.dim(0.42).color, ink.color, ink.lit(0.16).color,
                ink.lit(shine).color, ink.lit(0.12).color, ink.dim(0.12).color, ink.dim(0.3).color,
            ]),
            center: CGPoint(x: x, y: y)
        )
        context.fill(artCircle(x, y, r), with: shading)
    }
}

// MARK: - Glass

extension ArtPen {
    /// `front` is the share of the radius taken by the front element.
    func lens(
        _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, rim: ArtInk = .chrome, tube: ArtInk = .rubber,
        coating: ArtCoating = .violet, front: CGFloat = 0.56, knurl: Bool = true, marks: Bool = true,
        accent: ArtInk? = nil
    ) {
        castDisc(x, y, r, min(r * 0.2, 11))
        ring(x, y, r, rim)
        stroke(artCircle(x, y, r - 0.6), .black.opacity(0.3), 1.2)
        ring(x, y, r * 0.91, tube, shine: 0.3)
        if knurl, fine {
            let pitch = r * 0.865 * 2 * .pi / 84
            stroke(artCircle(x, y, r * 0.865), .black.opacity(0.42), r * 0.09, dash: [pitch * 0.5, pitch * 0.5])
        }
        let face = r * 0.8
        fill(artCircle(x, y, face + 0.8), .black.opacity(0.5))
        ring(x, y, face, tube.dim(0.2), shine: 0.22)
        if let accent { stroke(artCircle(x, y, face - r * 0.03), accent.color, r * 0.035) }
        if marks, fine {
            let middle = (face + r * front) / 2
            for angle in stride(from: 200.0, through: 340, by: 14) {
                let tick = artArc(x, y, middle, angle - 0.9, angle + 0.9)
                stroke(tick, .white.opacity(angle == 270 ? 0.95 : 0.5), r * 0.05)
            }
        }
        fill(artCircle(x, y, r * front + r * 0.05), Color(white: 0.02))
        glass(x, y, r * front, coating)
    }

    func glass(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ coating: ArtCoating) {
        let disc = artCircle(x, y, r)
        glow(x, y, r, [
            .init(color: ArtInk(0x050509).color, location: 0),
            .init(color: coating.body.dim(0.75).color, location: 0.36),
            .init(color: coating.body.color, location: 0.76),
            .init(color: coating.body.dim(0.55).color, location: 0.93),
            .init(color: ArtInk(0x060608).color, location: 1),
        ])
        let inside = clipped(to: disc)
        inside.crescent(x, y, r * 0.97, shift: r * 0.17, coating.cool, 0.6, from: .topLeading)
        inside.crescent(x, y, r * 0.93, shift: -r * 0.13, coating.warm, 0.5, from: .bottomTrailing)
        inside.glow(x + r * 0.05, y + r * 0.06, r * 0.62, [
            .init(color: ArtInk(0x08080B).color, location: 0),
            .init(color: coating.body.dim(0.72).color, location: 0.72),
            .init(color: coating.body.dim(0.2).color, location: 0.9),
            .init(color: coating.cool.alpha(0.45), location: 0.96),
            .init(color: coating.cool.alpha(0), location: 1),
        ])
        inside.iris(x + r * 0.07, y + r * 0.08, r * 0.33, coating)
        inside.softbox(x, y, r)
        inside.stroke(artArc(x, y, r * 0.8, 28, 66), coating.warm.lit(0.55).alpha(0.4), r * 0.07, cap: .round)
        inside.stroke(artArc(x + r * 0.05, y + r * 0.06, r * 0.5, 20, 72), coating.cool.lit(0.4).alpha(0.32), r * 0.05, cap: .round)
        recess(disc, max(r * 0.03, 0.8), strength: 0.8)
    }

    /// Stopped-down blades, so the middle of the lens reads as an aperture.
    private func iris(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ coating: ArtCoating) {
        func corners(_ reach: CGFloat) -> [(CGFloat, CGFloat)] {
            (0..<7).map { blade in
                let turn = Double(blade) / 7 * 2 * .pi - 1.2
                return (x + cos(turn) * reach, y + sin(turn) * reach)
            }
        }
        let outer = corners(r * 1.5), inner = corners(r)
        fill(artShape(outer, r * 0.2), coating.body.mix(ArtInk(0x3A3C42), 0.55).dim(0.45).color)
        if fine {
            for blade in 0..<7 {
                stroke(artLine([inner[blade], outer[(blade + 1) % 7]]), .white.opacity(0.13), r * 0.05)
            }
        }
        fill(artShape(inner, r * 0.06), ArtInk(0x040406).color)
    }

    /// The reflection of a tall window, bent by the curve of the glass.
    private func softbox(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        func point(_ angle: Double, _ reach: CGFloat) -> CGPoint {
            CGPoint(x: x + cos(angle * .pi / 180) * r * reach, y: y + sin(angle * .pi / 180) * r * reach)
        }
        let pane = Path { path in
            path.move(to: point(190, 0.84))
            path.addQuadCurve(to: point(250, 0.84), control: point(220, 1))
            path.addLine(to: point(247, 0.38))
            path.addQuadCurve(to: point(193, 0.38), control: point(220, 0.46))
            path.closeSubpath()
        }
        fade(pane, [
            .init(color: .white.opacity(0.78), location: 0),
            .init(color: .white.opacity(0.3), location: 0.5),
            .init(color: .white.opacity(0.04), location: 1),
        ], from: .topLeading, to: .bottomTrailing)
    }

    private func crescent(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, shift: CGFloat, _ ink: ArtInk, _ strength: Double, from start: UnitPoint) {
        let moon = artCircle(x, y, r).subtracting(artCircle(x + shift, y + shift, r))
        let end = UnitPoint(x: 1 - start.x, y: 1 - start.y)
        context.fill(moon, with: linear([
            .init(color: ink.lit(0.25).alpha(strength), location: 0),
            .init(color: ink.alpha(strength * 0.7), location: 0.25),
            .init(color: ink.alpha(0), location: 0.62),
        ], in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), from: start, to: end))
    }

    func window(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, tint: ArtInk = ArtInk(0x3D5560), frame: ArtInk = ArtInk(0x1C1D20), r: CGFloat = 4) {
        let outer = artBox(x, y, w, h, r)
        fill(outer, frame.color)
        recess(outer, 1.4)
        let inset = min(w, h) * 0.13
        let pane = artBox(x + inset, y + inset, w - inset * 2, h - inset * 2, max(r - inset * 0.7, 1))
        fade(pane, [
            .init(color: tint.lit(0.4).color, location: 0),
            .init(color: tint.color, location: 0.35),
            .init(color: tint.dim(0.75).color, location: 1),
        ], from: .topLeading, to: .bottomTrailing)
        let slant = h * 0.45
        clipped(to: pane).fill(
            artShape([(x + w * 0.2, y), (x + w * 0.48, y), (x + w * 0.48 - slant, y + h), (x + w * 0.2 - slant, y + h)]),
            .white.opacity(0.34)
        )
    }

    func flash(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, r: CGFloat = 5, frame: ArtInk = ArtInk(0x232428)) {
        let outer = artBox(x, y, w, h, r)
        fill(outer, frame.color)
        recess(outer, 1.6)
        let inset: CGFloat = 3.5
        let pane = artBox(x + inset, y + inset, w - inset * 2, h - inset * 2, max(r - 2, 1))
        fade(pane, [
            .init(color: ArtInk(0xFFFDF4).color, location: 0),
            .init(color: ArtInk(0xD5DADB).color, location: 0.55),
            .init(color: ArtInk(0x9CA4A8).color, location: 1),
        ], from: .topLeading, to: .bottomTrailing)
        let inside = clipped(to: pane)
        inside.fade(artBox(x + inset, y + h * 0.4, w - inset * 2, h * 0.2), [
            .init(color: .white.opacity(0), location: 0),
            .init(color: .white.opacity(0.9), location: 0.5),
            .init(color: .white.opacity(0), location: 1),
        ])
        guard fine else { return }
        let prisms = Path { path in
            for column in stride(from: x + inset + 3, to: x + w - inset, by: 3) {
                path.addRect(CGRect(x: column, y: y + inset, width: 0.8, height: h - inset * 2))
            }
        }
        inside.fill(prisms, ArtInk(0x5C6A72).alpha(0.28))
    }
}

// MARK: - Fittings

extension ArtPen {
    /// A dial or button seen edge on, sitting on the top plate.
    func dial(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ ink: ArtInk = .chrome, ribs: CGFloat = 4) {
        let path = artBox(x, y, w, h, top: 2.5, bottom: 0)
        barrel(path, ink, upright: true, ribs: ribs)
        fill(artBox(x + 1.5, y, w - 3, 1.6, 0.8), .white.opacity(0.4))
    }

    func button(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ ink: ArtInk) {
        let cap = artCircle(x, y, r)
        castDisc(x, y, r, r * 0.4)
        shell(cap, ink, .satin, bevel: r * 0.12)
        fade(artCircle(x, y, r * 0.66), [
            .init(color: ink.dim(0.22).color, location: 0),
            .init(color: ink.lit(0.22).color, location: 1),
        ], from: .topLeading, to: .bottomTrailing)
    }

    func screw(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat = 3, _ ink: ArtInk = .chrome) {
        guard fine else { return }
        ring(x, y, r, ink)
        stroke(artLine([(x - r * 0.6, y - r * 0.4), (x + r * 0.6, y + r * 0.4)]), .black.opacity(0.55), r * 0.3)
        stroke(artCircle(x, y, r), .black.opacity(0.35), 0.6)
    }

    func lamp(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ ink: ArtInk) {
        fill(artCircle(x, y, r * 1.35), .black.opacity(0.55))
        glow(x, y, r, [
            .init(color: ink.lit(0.7).color, location: 0),
            .init(color: ink.color, location: 0.6),
            .init(color: ink.dim(0.4).color, location: 1),
        ])
    }

    func seam(_ path: Path, _ width: CGFloat = 1.2) {
        var below = context
        below.translateBy(x: 0.6, y: 1)
        below.stroke(path, with: .color(.white.opacity(0.22)), lineWidth: width)
        stroke(path, .black.opacity(0.42), width)
    }

    func slots(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, count: Int, gap: CGFloat) {
        for row in 0..<count {
            let slot = artBox(x, y + CGFloat(row) * gap, w, h, h / 2)
            fill(slot, .black.opacity(0.62))
            recess(slot, 0.8)
        }
    }

    func dots(_ x: CGFloat, _ y: CGFloat, columns: Int, rows: Int, gap: CGFloat, r: CGFloat) {
        guard fine else { return }
        let holes = Path { path in
            for row in 0..<rows {
                for column in 0..<columns {
                    path.addPath(artCircle(x + CGFloat(column) * gap, y + CGFloat(row) * gap, r))
                }
            }
        }
        fill(holes, .black.opacity(0.6))
    }

    /// Raised or engraved lettering with a hairline of light under it.
    func plate(
        _ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ ink: ArtInk,
        weight: Font.Weight = .semibold, design: Font.Design = .default,
        tracking: CGFloat = 0, italic: Bool = false, width: CGFloat? = nil
    ) {
        let edge: Color = ink.luminance > 0.5 ? .black.opacity(0.45) : .white.opacity(0.35)
        label(text, x, y + 0.9, size, edge, weight: weight, design: design, tracking: tracking, italic: italic, width: width)
        label(text, x, y, size, ink.color, weight: weight, design: design, tracking: tracking, italic: italic, width: width)
    }
}
