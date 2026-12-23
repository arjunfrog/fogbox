import SwiftUI

/// Draws in a fixed design space with the light at the top left.
struct ArtPen {
    let context: GraphicsContext
    /// False for thumbnails, where grain and engraving would only turn to noise.
    let fine: Bool
    private let scale: CGFloat

    init(_ context: GraphicsContext, size: CGSize, design: CGSize) {
        var scaled = context
        scale = min(size.width / design.width, size.height / design.height)
        scaled.translateBy(
            x: (size.width - design.width * scale) / 2,
            y: (size.height - design.height * scale) / 2
        )
        scaled.scaleBy(x: scale, y: scale)
        self.context = scaled
        fine = size.width >= 100
    }

    private init(_ context: GraphicsContext, like pen: ArtPen) {
        self.context = context
        fine = pen.fine
        scale = pen.scale
    }

    func clipped(to path: Path) -> ArtPen {
        var copy = context
        copy.clip(to: path)
        return ArtPen(copy, like: self)
    }

    func turned(_ degrees: Double, around x: CGFloat, _ y: CGFloat) -> ArtPen {
        var copy = context
        copy.translateBy(x: x, y: y)
        copy.rotate(by: .degrees(degrees))
        copy.translateBy(x: -x, y: -y)
        return ArtPen(copy, like: self)
    }

    func faded(_ opacity: Double) -> ArtPen {
        var copy = context
        copy.opacity = opacity
        return ArtPen(copy, like: self)
    }
}

// MARK: - Shapes

func artBox(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat = 0) -> Path {
    Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: min(r, w / 2, h / 2), style: .continuous)
}

func artBox(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, top: CGFloat, bottom: CGFloat) -> Path {
    UnevenRoundedRectangle(
        topLeadingRadius: top, bottomLeadingRadius: bottom,
        bottomTrailingRadius: bottom, topTrailingRadius: top
    ).path(in: CGRect(x: x, y: y, width: w, height: h))
}

func artCircle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
    artOval(x, y, r, r)
}

func artOval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
}

func artLine(_ points: [(CGFloat, CGFloat)]) -> Path {
    Path { path in
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
    }
}

func artShape(_ points: [(CGFloat, CGFloat)], _ r: CGFloat = 0) -> Path {
    let corners = points.map { CGPoint(x: $0.0, y: $0.1) }
    guard let first = corners.first, let last = corners.last else { return Path() }
    return Path { path in
        path.move(to: CGPoint(x: (first.x + last.x) / 2, y: (first.y + last.y) / 2))
        for (index, corner) in corners.enumerated() {
            path.addArc(tangent1End: corner, tangent2End: corners[(index + 1) % corners.count], radius: r)
        }
        path.closeSubpath()
    }
}

/// Angles in degrees, clockwise from three o'clock.
func artArc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ from: Double, _ to: Double) -> Path {
    Path { path in
        path.addArc(center: CGPoint(x: x, y: y), radius: r, startAngle: .degrees(from), endAngle: .degrees(to), clockwise: false)
    }
}

// MARK: - Marks

extension ArtPen {
    func fill(_ path: Path, _ color: Color) {
        context.fill(path, with: .color(color))
    }

    func stroke(_ path: Path, _ color: Color, _ width: CGFloat, cap: CGLineCap = .butt, dash: [CGFloat] = []) {
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: cap, lineJoin: .round, dash: dash))
    }

    /// Runs across the bounds of the path, from one unit point to another.
    func fade(_ path: Path, _ stops: [Gradient.Stop], from start: UnitPoint = .top, to end: UnitPoint = .bottom) {
        context.fill(path, with: linear(stops, in: path.boundingRect, from: start, to: end))
    }

    func glow(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ stops: [Gradient.Stop]) {
        let shading = GraphicsContext.Shading.radialGradient(
            Gradient(stops: stops), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r
        )
        context.fill(artCircle(x, y, r), with: shading)
    }

    func linear(_ stops: [Gradient.Stop], in rect: CGRect, from start: UnitPoint, to end: UnitPoint) -> GraphicsContext.Shading {
        .linearGradient(
            Gradient(stops: stops),
            startPoint: CGPoint(x: rect.minX + rect.width * start.x, y: rect.minY + rect.height * start.y),
            endPoint: CGPoint(x: rect.minX + rect.width * end.x, y: rect.minY + rect.height * end.y)
        )
    }

    func texture(_ path: Path, _ texture: ArtTexture, _ strength: Double) {
        guard fine else { return }
        var copy = context
        copy.opacity = strength
        copy.fill(path, with: .tiledImage(texture.image, scale: ArtTexture.scale))
    }

    func label(
        _ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: Color,
        weight: Font.Weight = .semibold, design: Font.Design = .default,
        tracking: CGFloat = 0, italic: Bool = false, width: CGFloat? = nil, anchor: UnitPoint = .center
    ) {
        guard size * scale > 3.6 else { return }
        var font = Font.system(size: size, weight: weight, design: design)
        if italic { font = font.italic() }
        let resolved = context.resolve(Text(text).font(font).tracking(tracking).foregroundColor(color))
        let natural = resolved.measure(in: CGSize(width: 2000, height: 200))
        var copy = context
        copy.translateBy(x: x, y: y)
        if let width, natural.width > width {
            copy.scaleBy(x: width / natural.width, y: width / natural.width)
        }
        copy.draw(resolved, at: .zero, anchor: anchor)
    }
}
