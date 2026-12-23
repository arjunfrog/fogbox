import FilmKit
import SwiftUI

/// One knurled wheel shared by five settings. The labels above pick which one
/// it turns, the way a single command dial does on a small camera.
struct DialDeck: View {
    let kit: Kit
    @Binding var dial: Kit.Dial

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                ForEach(Kit.Dial.allCases) { d in
                    Button { dial = d } label: {
                        VStack(spacing: 1) {
                            Text(name(d)).font(.system(.caption2, weight: .bold)).foregroundStyle(Color.faded)
                            Text(value(d)).font(.reading).foregroundStyle(isManual(d) ? Color.vermilionInk : .ink)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .overlay(alignment: .bottom) {
                            Capsule().fill(dial == d ? Color.vermilion : .clear).frame(width: 18, height: 3)
                        }
                        .contentShape(.rect)
                        .opacity(isUsable(d) ? 1 : 0.4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(spoken(d))
                    .accessibilityValue(value(d))
                    .accessibilityAddTraits(dial == d ? .isSelected : [])
                }
            }
            .padding(.horizontal, 10)
            Wheel(position: position, steps: steps.count, detents: detents) { kit.nudge() }
                .id(dial)
                .disabled(!isUsable(dial))
                .opacity(isUsable(dial) ? 1 : 0.4)
                .accessibilityLabel(spoken(dial))
                .accessibilityValue(value(dial))
                .accessibilityIdentifier("wheel")
                .overlay(alignment: .trailing) {
                    if isManual(dial) {
                        Button(resetTitle, systemImage: "arrow.counterclockwise") { reset() }
                            .labelStyle(.iconOnly)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Color.vermilion)
                            .frame(width: 52, height: 44)
                            .background(Color.recess, in: .capsule)
                            .transition(.opacity)
                    }
                }
                .animation(.snappy(duration: 0.15), value: isManual(dial))
                .padding(.horizontal, 16)
        }
        // Five labels have to share the width of the phone.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .sensoryFeedback(.selection, trigger: dial) { _, _ in kit.preferences.haptics }
    }

    private func name(_ d: Kit.Dial) -> LocalizedStringKey {
        switch d {
        case .exposure: "EV"
        case .focal: "MM"
        case .balance: "WB"
        case .iso: "ISO"
        case .shutter: "SEC"
        }
    }

    private func spoken(_ d: Kit.Dial) -> LocalizedStringKey {
        switch d {
        case .exposure: "Exposure compensation"
        case .focal: "Focal length"
        case .balance: "White balance"
        case .iso: "Sensitivity"
        case .shutter: "Shutter speed"
        }
    }

    private func isUsable(_ d: Kit.Dial) -> Bool {
        switch d {
        case .exposure: !kit.isExposureFixed
        case .focal: true
        case .balance, .iso, .shutter: kit.limits.hasManual
        }
    }

    private func value(_ d: Kit.Dial) -> String {
        let auto = String(localized: "Auto")
        if d == .exposure, kit.isExposureFixed { return String(localized: "Off") }
        switch d {
        case .exposure: return kit.exposure == 0 ? "0" : String(format: "%+.1f", kit.exposure)
        case .focal: return "\(Int(kit.loadout.focal.rounded()))"
        case .balance: return kit.kelvin.map { "\(Int($0))K" } ?? auto
        case .iso: return kit.iso.map { "\(Int($0))" } ?? auto
        case .shutter: return kit.shutter.map(Self.fraction) ?? auto
        }
    }

    static func fraction(_ s: Double) -> String {
        s >= 0.3 ? String(format: "%.1fs", s) : "1/\(Int((1 / s).rounded()))"
    }

    private func isManual(_ d: Kit.Dial) -> Bool {
        switch d {
        case .exposure: kit.exposure != 0
        case .focal: !kit.camera.focals.contains { abs(Double($0) - kit.loadout.focal) < 0.5 }
        case .balance: kit.kelvin != nil
        case .iso: kit.iso != nil
        case .shutter: kit.shutter != nil
        }
    }

    private var resetTitle: LocalizedStringKey { dial == .exposure || dial == .focal ? "Reset" : "Back to automatic" }

    private func reset() {
        switch dial {
        case .exposure: kit.exposure = 0
        case .focal: kit.loadout.focal = Preferences.Loadout(kit.camera).focal
        case .balance: kit.kelvin = nil
        case .iso: kit.iso = nil
        case .shutter: kit.shutter = nil
        }
        kit.nudge()
    }

    // MARK: Stops on the wheel

    private static let isoStops: [Double] = [25, 32, 40, 50, 64, 80, 100, 125, 160, 200, 250, 320, 400, 500, 640, 800, 1000, 1250, 1600, 2000, 2500, 3200, 4000, 5000, 6400, 8000, 10000, 12800]
    private static let shutterStops: [Double] = [
        1 / 8000, 1 / 4000, 1 / 2000, 1 / 1000, 1 / 500, 1 / 250, 1 / 125, 1 / 100, 1 / 60, 1 / 50, 1 / 30, 1 / 25, 1 / 15, 1 / 8, 1 / 7, 1 / 4, 1 / 3, 0.5, 1,
    ]

    private var steps: [Double] {
        switch dial {
        case .exposure: return stride(from: -3.0, through: 3.0, by: 0.1).map { ($0 * 10).rounded() / 10 }
        case .focal:
            let r = kit.limits.focal
            return Array(stride(from: r.lowerBound.rounded(), through: min(r.upperBound, 200), by: 1))
        case .balance: return Array(stride(from: 2500, through: 9000, by: 100))
        case .iso: return Self.isoStops.filter { kit.limits.iso.contains(Float($0)) }
        case .shutter: return Self.shutterStops.filter { kit.limits.shutter.contains($0) }
        }
    }

    /// Stops worth a longer mark: whole stops, the lens presets, common lights.
    private var detents: Set<Int> {
        let marks: [Double] = switch dial {
        case .exposure: [-3, -2, -1, 0, 1, 2, 3]
        case .focal: kit.camera.focals.map(Double.init)
        case .balance: [3200, 5500, 6500]
        case .iso: [50, 100, 200, 400, 800, 1600, 3200, 6400]
        case .shutter: [1 / 1000, 1 / 125, 1 / 60, 1 / 30, 1 / 15]
        }
        let steps = steps
        return Set(marks.compactMap { m in steps.firstIndex { abs($0 - m) < 1e-6 } })
    }

    private var position: Binding<Int> {
        Binding {
            let v: Double = switch dial {
            case .exposure: Double(kit.exposure)
            case .focal: kit.loadout.focal
            case .balance: Double(kit.kelvin ?? 5500)
            case .iso: Double(kit.iso ?? 200)
            case .shutter: kit.shutter ?? 1 / 60
            }
            return steps.indices.min { abs(steps[$0] - v) < abs(steps[$1] - v) } ?? 0
        } set: { i in
            guard steps.indices.contains(i) else { return }
            let v = steps[i]
            switch dial {
            case .exposure: kit.exposure = Float(v)
            case .focal: kit.loadout.focal = v
            case .balance: kit.kelvin = Float(v)
            case .iso: kit.iso = Float(v)
            case .shutter: kit.shutter = v
            }
        }
    }
}

/// A ribbed thumb wheel seen from the side: ribs bunch up towards the ends.
private struct Wheel: View {
    @Binding var position: Int
    let steps: Int
    let detents: Set<Int>
    let onStep: () -> Void

    @State private var drag: CGFloat = 0
    @State private var origin: Int?
    private let pitch: CGFloat = 11

    var body: some View {
        Canvas { g, size in
            let mid = size.width / 2, radius = size.width * 0.52
            let offset = CGFloat(position) * pitch - drag
            for i in 0..<steps {
                let along = CGFloat(i) * pitch - offset
                let angle = along / radius
                guard abs(angle) < .pi / 2 else { continue }
                let x = mid + sin(angle) * radius, fade = cos(angle)
                let isDetent = detents.contains(i)
                let height = size.height * (isDetent ? 0.62 : 0.36)
                let rib = CGRect(x: x - 1, y: (size.height - height) / 2, width: isDetent ? 2.5 : 1.5, height: height)
                g.fill(Path(roundedRect: rib, cornerRadius: 1), with: .color(Color.ink.opacity((isDetent ? 0.95 : 0.45) * fade)))
            }
            let mark = CGRect(x: mid - 1.5, y: 3, width: 3, height: size.height - 6)
            g.fill(Path(roundedRect: mark, cornerRadius: 1.5), with: .color(.vermilion))
        }
        .frame(height: 44)
        .background {
            Capsule().fill(LinearGradient(colors: [.recess, .raised, .recess], startPoint: .leading, endPoint: .trailing))
        }
        .clipShape(.capsule)
        .contentShape(.rect)
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { value in
                    let start = origin ?? position
                    origin = start
                    let travel = -value.translation.width / pitch
                    let next = min(max(start + Int(travel.rounded()), 0), steps - 1)
                    drag = -(travel - CGFloat(next - start)) * pitch
                    if start + Int(travel.rounded()) != next { drag *= 0.2 }
                    if next != position {
                        position = next
                        onStep()
                    }
                }
                .onEnded { _ in
                    origin = nil
                    withAnimation(.snappy(duration: 0.15)) { drag = 0 }
                }
        )
        .accessibilityElement()
        .accessibilityAdjustableAction { direction in
            let next = position + (direction == .increment ? 1 : -1)
            if (0..<steps).contains(next) { position = next }
        }
    }
}
