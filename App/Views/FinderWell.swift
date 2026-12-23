import FilmKit
import SwiftUI

/// The recessed viewfinder window and everything drawn over it.
struct FinderWell: View {
    let kit: Kit
    let discard: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var reticle: Reticle?
    @State private var pinchStart: Double?

    private struct Reticle: Equatable {
        var id = UUID()
        var point: CGPoint
        var isLocked: Bool
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14).fill(Color.well)
            GeometryReader { geo in
                let area = fit(kit.printRatio, in: geo.size)
                ZStack {
                    FinderView(finder: kit.finder)
                    overlays.frame(width: area.width, height: area.height)
                    if let reticle {
                        ReticleView(isLocked: reticle.isLocked, isStill: reducesMotion)
                            .position(reticle.point)
                            .id(reticle.id)
                            .allowsHitTesting(false)
                    }
                }
                .contentShape(.rect)
                .gesture(focusGesture(size: geo.size, area: area))
                .simultaneousGesture(zoomGesture)
            }
            .padding(8)
            message
        }
        .clipShape(.rect(cornerRadius: 14))
        .onChange(of: kit.isLocked) { _, isLocked in
            if !isLocked, reticle?.isLocked == true { reticle = nil }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Viewfinder, \(kit.camera.name)")
        .accessibilityAction(named: "Focus in the middle") { _ = kit.focus(at: CGPoint(x: 0.5, y: 0.5), lock: false) }
        .accessibilityAction(named: kit.isLocked ? "Unlock focus and exposure" : "Lock focus and exposure") {
            if kit.isLocked { kit.unlock() } else { _ = kit.focus(at: CGPoint(x: 0.5, y: 0.5), lock: true) }
        }
    }

    private func fit(_ ratio: CGFloat, in size: CGSize) -> CGSize {
        size.width / max(size.height, 1) > ratio
            ? CGSize(width: size.height * ratio, height: size.height)
            : CGSize(width: size.width, height: size.width / ratio)
    }

    // MARK: Gestures

    private func focusGesture(size: CGSize, area: CGSize) -> some Gesture {
        let locate = { (p: CGPoint, lock: Bool) in
            let x = (p.x - (size.width - area.width) / 2) / area.width
            let y = (p.y - (size.height - area.height) / 2) / area.height
            guard (0...1).contains(x), (0...1).contains(y), kit.focus(at: CGPoint(x: x, y: y), lock: lock) else { return }
            withAnimation(.snappy) { reticle = Reticle(point: p, isLocked: lock) }
            let shown = reticle?.id
            guard !lock else { return }
            Task {
                try? await Task.sleep(for: .seconds(1.4))
                if reticle?.id == shown { withAnimation { reticle = nil } }
            }
        }
        return LongPressGesture(minimumDuration: 0.5)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                if case .second(true, let drag?) = value, reticle?.isLocked != true || reticle?.point != drag.startLocation {
                    locate(drag.startLocation, true)
                }
            }
            .exclusively(before: SpatialTapGesture().onEnded { locate($0.location, false) })
    }

    private var zoomGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let start = pinchStart ?? kit.loadout.focal
                pinchStart = start
                let r = kit.limits.focal
                kit.loadout.focal = min(max(start * value.magnification, r.lowerBound), r.upperBound)
            }
            .onEnded { _ in pinchStart = nil }
    }

    // MARK: Overlays

    @ViewBuilder private var overlays: some View {
        ZStack {
            if kit.camera.exposures == 1 { GridLines(grid: kit.preferences.grid) }
            if kit.preferences.level { LevelLine(posture: kit.posture) }
            VStack {
                HStack {
                    if case .recording(let since) = kit.phase { RecordingBadge(since: since) }
                    Spacer()
                    if !kit.pending.isEmpty { pendingBadge }
                }
                Spacer()
                if kit.camera.medium == .wiggle, kit.phase == .ready {
                    Text("Slide the phone sideways while it shoots")
                        .font(.reading)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 30)
                        .background(.black.opacity(0.6), in: .capsule)
                        .allowsHitTesting(false)
                }
            }
            .padding(10)
            if case .counting(let n) = kit.phase {
                Text("\(n)")
                    .font(.system(size: 120, weight: .bold).width(.expanded).monospacedDigit())
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.5), radius: 12)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.snappy, value: n)
            }
        }
    }

    private var pendingBadge: some View {
        Button(action: discard) {
            HStack(spacing: 5) {
                Text("\(kit.pending.count) of \(kit.framesOnPrint)")
                Image(systemName: "xmark")
            }
            .font(.reading)
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .frame(minHeight: 32)
            .background(.black.opacity(0.6), in: .capsule)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(kit.pending.count) of \(kit.framesOnPrint) pictures taken")
        .accessibilityHint("Discards the unfinished print")
    }

    @ViewBuilder private var message: some View {
        switch kit.phase {
        case .failed(let text, let isDenied):
            VStack(spacing: 14) {
                Text(text).multilineTextAlignment(.center)
                if isDenied {
                    Button("Open Settings") { UIApplication.shared.openFogboxSettings() }
                        .buttonStyle(.borderedProminent)
                        .tint(.vermilion)
                }
            }
            .font(.callout)
            .foregroundStyle(.white)
            .padding(30)
        case .starting:
            ProgressView().tint(.white)
        default:
            EmptyView()
        }
    }
}

private struct RecordingBadge: View {
    let since: Date

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(Color.vermilion).frame(width: 9, height: 9)
            Text(since, style: .timer)
        }
        .font(.reading)
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .frame(minHeight: 30)
        .background(.black.opacity(0.6), in: .capsule)
    }
}

private struct ReticleView: View {
    let isLocked: Bool
    let isStill: Bool
    @State private var isTight = false

    var body: some View {
        // Four corner brackets, like the focus marks etched on a ground glass.
        Canvas { g, size in
            let s = min(size.width, size.height), arm = s * 0.26
            var p = Path()
            for (x, y) in [(0.0, 0.0), (1, 0), (0, 1), (1, 1)] {
                let c = CGPoint(x: x * s, y: y * s), dx = x == 0 ? arm : -arm, dy = y == 0 ? arm : -arm
                p.move(to: CGPoint(x: c.x + dx, y: c.y))
                p.addLine(to: c)
                p.addLine(to: CGPoint(x: c.x, y: c.y + dy))
            }
            g.stroke(p, with: .color(isLocked ? .vermilion : .white), lineWidth: 3)
        }
        .frame(width: 66, height: 66)
        .overlay(alignment: .top) {
            if isLocked { Text("LOCK").font(.engraved).foregroundStyle(Color.vermilion).offset(y: -20) }
        }
        .shadow(color: .black.opacity(0.4), radius: 2)
        .scaleEffect(isTight || isStill ? 1 : 1.35)
        .onAppear { withAnimation(.snappy(duration: 0.25)) { isTight = true } }
    }
}

private struct GridLines: View {
    let grid: Preferences.Grid

    var body: some View {
        Canvas { g, size in
            var p = Path()
            func line(_ a: CGPoint, _ b: CGPoint) {
                p.move(to: a)
                p.addLine(to: b)
            }
            switch grid {
            case .off:
                return
            case .thirds:
                for i in 1...2 {
                    let x = size.width * CGFloat(i) / 3, y = size.height * CGFloat(i) / 3
                    line(CGPoint(x: x, y: 0), CGPoint(x: x, y: size.height))
                    line(CGPoint(x: 0, y: y), CGPoint(x: size.width, y: y))
                }
            case .square:
                let s = min(size.width, size.height)
                p.addRect(CGRect(x: (size.width - s) / 2, y: (size.height - s) / 2, width: s, height: s))
            case .centre:
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                line(CGPoint(x: c.x - 14, y: c.y), CGPoint(x: c.x + 14, y: c.y))
                line(CGPoint(x: c.x, y: c.y - 14), CGPoint(x: c.x, y: c.y + 14))
            }
            g.stroke(p, with: .color(.white.opacity(0.55)), lineWidth: 0.75)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct LevelLine: View {
    let posture: Posture

    var body: some View {
        let wrapped = Posture.wrap(posture.roll - Double(posture.turns) * 90)
        let isLevel = abs(wrapped) < 1
        Rectangle()
            .fill(isLevel ? Color.vermilion : .white.opacity(0.7))
            .frame(width: 120, height: isLevel ? 2 : 1)
            .rotationEffect(.degrees(posture.turns % 2 == 1 ? 90 - wrapped : -wrapped))
            .opacity(abs(wrapped) < 25 ? 1 : 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
