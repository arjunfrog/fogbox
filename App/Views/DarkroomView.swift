import FilmKit
import SwiftUI

/// Print settings copied from one frame, ready to paste on another.
@MainActor @Observable
final class PrintClipboard {
    static let shared = PrintClipboard()
    var copied: (film: String, print: Recipe.Print)?
}

/// Develops a kept negative again. Lit by a single red safelight.
struct DarkroomView: View {
    let kit: Kit
    let frame: Frame
    @Environment(\.dismiss) private var dismiss
    @State private var recipe: Recipe
    @State private var proof: CGImage?
    @State private var tray = Tray.film
    @State private var isPrinting = false
    @State private var showsOriginal = false
    @State private var problem: String?
    @State private var presetName = ""
    @State private var namesPreset = false
    @ScaledMetric private var trayHeight = 252.0

    enum Tray: String, CaseIterable, Identifiable {
        case film, light, colour, curves, hues
        var id: Self { self }
        var title: LocalizedStringKey {
            switch self {
            case .film: "Film"
            case .light: "Light"
            case .colour: "Colour"
            case .curves: "Curves"
            case .hues: "Hues"
            }
        }
    }

    init(kit: Kit, frame: Frame) {
        self.kit = kit
        self.frame = frame
        _recipe = State(initialValue: frame.recipe)
    }

    private var camera: Camera { kit.library.camera(frame.recipe.camera) }

    var body: some View {
        VStack(spacing: 0) {
            header
            easel
            Picker("Tray", selection: $tray) {
                ForEach(Tray.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            ScrollView { controls.padding(.horizontal, 16).padding(.bottom, 20) }
                .frame(height: min(trayHeight, 340))
        }
        .foregroundStyle(Color.safelight)
        .tint(.safelight)
        .background(Color.gloom.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task(id: Job(recipe: showsOriginal ? frame.recipe : recipe)) { await develop() }
        .onDisappear { Task { await kit.lab.close() } }
        .alert(problem ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) { Button("OK") {} }
        .alert("Name this preset", isPresented: $namesPreset) {
            TextField("Name", text: $presetName)
            Button("Save") {
                let name = presetName.trimmingCharacters(in: .whitespaces)
                kit.preferences.presets.append(Preset(name: name.isEmpty ? kit.library.film(recipe.film).name : name, film: recipe.film, print: recipe.print))
                presetName = ""
            }
            Button("Cancel", role: .cancel) {}
        }
        .interactiveDismissDisabled()
    }

    private struct Job: Equatable { var recipe: Recipe }

    private func develop() async {
        do {
            let image = try await kit.lab.proof(frame, recipe: showsOriginal ? frame.recipe : recipe, longEdge: 1400, decoder: kit.preferences.decoder)
            if !Task.isCancelled { proof = image }
        } catch {
            problem = error.localizedDescription
        }
    }

    private func finish() {
        isPrinting = true
        Task {
            do {
                let fresh = try await kit.lab.reprint(frame, recipe: recipe, decoder: kit.preferences.decoder)
                kit.roll.update(fresh)
                dismiss()
                await kit.copyToPhotos(fresh)
            } catch {
                problem = error.localizedDescription
                isPrinting = false
            }
        }
    }

    // MARK: Parts

    private var header: some View {
        HStack {
            Button("Cancel") { dismiss() }
            Spacer()
            Menu {
                Button("Copy settings", systemImage: "doc.on.doc") { PrintClipboard.shared.copied = (recipe.film, recipe.print) }
                if let copied = PrintClipboard.shared.copied {
                    Button("Paste settings", systemImage: "doc.on.clipboard") { apply(film: copied.film, copied.print) }
                }
                Button("Start over", systemImage: "arrow.counterclockwise") {
                    recipe.print = Recipe(camera: camera).print
                }
                Section("Presets") {
                    ForEach(kit.preferences.presets) { preset in
                        Button(preset.name) { apply(film: preset.film, preset.print) }
                    }
                    Button("Save as preset", systemImage: "plus") { namesPreset = true }
                    if !kit.preferences.presets.isEmpty {
                        Menu("Delete preset") {
                            ForEach(kit.preferences.presets) { preset in
                                Button(preset.name, role: .destructive) { kit.preferences.presets.removeAll { $0.id == preset.id } }
                            }
                        }
                    }
                }
            } label: {
                Label("More", systemImage: "ellipsis.circle").labelStyle(.iconOnly).frame(width: 44, height: 44)
            }
            Spacer()
            if isPrinting {
                ProgressView().tint(.safelight).frame(width: 54)
            } else {
                Button("Print") { finish() }
                    .fontWeight(.bold)
                    .disabled(recipe == frame.recipe)
                    .opacity(recipe == frame.recipe ? 0.4 : 1)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 50)
    }

    private func apply(film: String, _ print: Recipe.Print) {
        // A preset can come from another camera. Keep the film that is loaded
        // if this one does not take it.
        if camera.films.contains(film) { recipe.film = film }
        recipe.print = print
    }

    private var easel: some View {
        ZStack {
            if let proof {
                Image(decorative: proof, scale: 1).resizable().scaledToFit()
            } else {
                ProgressView().tint(.safelight)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(10)
        .overlay(alignment: .topLeading) {
            if showsOriginal { Text("Before").font(.reading).padding(8).background(Color.gloom.opacity(0.8), in: .capsule).padding(16) }
        }
        .contentShape(.rect)
        .onLongPressGesture(minimumDuration: 0.15) {} onPressingChanged: { showsOriginal = $0 }
        .accessibilityLabel("Proof")
        .accessibilityHint("Touch and hold to see the print as it was")
    }

    @ViewBuilder private var controls: some View {
        switch tray {
        case .film:
            VStack(alignment: .leading, spacing: 14) {
                FilmStrip(films: camera.films.map(kit.library.film), selection: $recipe.film, tint: .safelight, ink: .safelightInk)
                    .padding(.horizontal, -16)
                if camera.stamp.style != .none { Toggle("Date stamp", isOn: $recipe.stamp) }
                if camera.frame.style != .none, camera.exposures == 1 { Toggle("Border", isOn: $recipe.frame) }
                if camera.leaks.chance > 0 {
                    Toggle("Leave light leaks to chance", isOn: Binding(get: { recipe.leak == nil }, set: { recipe.leak = $0 ? nil : 0.6 }))
                }
                if recipe.leak != nil || camera.leaks.chance == 0 {
                    Fader("Light leak", value: Binding(get: { recipe.leak ?? 0 }, set: { recipe.leak = $0 }), in: 0...1)
                }
                Button(camera.group == .digital ? "Shuffle the noise" : "Shuffle grain, dust and leaks", systemImage: "dice") {
                    recipe.seed = .random(in: 1 ... .max)
                }
            }
        case .light:
            VStack(spacing: 12) {
                Fader("Exposure", value: $recipe.exposure, in: -3...3)
                Fader("Contrast", value: $recipe.contrast)
                Fader("Highlights", value: $recipe.highlights)
                Fader("Shadows", value: $recipe.shadows)
                Fader("Fade", value: $recipe.fade, in: 0...1)
                Fader("Sharpness", value: $recipe.sharpness)
                Fader("Grain", value: $recipe.grain, in: 0...2, rest: 1)
            }
        case .colour:
            VStack(spacing: 12) {
                Fader("Warmth", value: $recipe.warmth, in: -100...100)
                Fader("Tint", value: $recipe.tint)
                Fader("Saturation", value: $recipe.saturation)
            }
        case .curves:
            CurvesPanel(curves: $recipe.curves)
        case .hues:
            HuesPanel(hues: $recipe.hues)
        }
    }
}

/// A slider that rests at a middle value and says so.
struct Fader: View {
    let title: LocalizedStringKey
    @Binding var value: Float
    let range: ClosedRange<Float>
    let rest: Float
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .footnote) private var readingWidth = 40.0

    init(_ title: LocalizedStringKey, value: Binding<Float>, in range: ClosedRange<Float> = -1...1, rest: Float = 0) {
        self.title = title
        _value = value
        self.range = range
        self.rest = rest
    }

    private var reading: String {
        let span = range.upperBound - range.lowerBound
        return span > 5 && span <= 6 ? (abs(value) < 0.05 ? "0" : String(format: "%+.1f", value)) : "\(Int((span > 6 ? value : (value - rest) * 100).rounded()))"
    }

    var body: some View {
        // Large text gets a line of its own above the track.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            Text(title).font(.subheadline)
                .frame(width: typeSize.isAccessibilitySize ? nil : 92, alignment: .leading)
                .lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 12) {
                GeometryReader { geo in
                    let w = geo.size.width
                    let at = { (v: Float) in CGFloat((v - range.lowerBound) / (range.upperBound - range.lowerBound)) * w }
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.gloomRaised).frame(height: 5)
                        Capsule().fill(Color.safelight).frame(width: abs(at(value) - at(rest)), height: 5).offset(x: min(at(value), at(rest)))
                        Rectangle().fill(Color.safelightDim).frame(width: 2, height: 13).offset(x: at(rest) - 1)
                        RoundedRectangle(cornerRadius: 4).fill(Color.safelight).frame(width: 14, height: 26).offset(x: at(value) - 7)
                    }
                    .frame(maxHeight: .infinity)
                    .contentShape(.rect)
                    .gesture(DragGesture(minimumDistance: 6).onChanged { g in
                        guard abs(g.translation.width) > abs(g.translation.height) || value != rest else { return }
                        let raw = range.lowerBound + Float(min(max(g.location.x / w, 0), 1)) * (range.upperBound - range.lowerBound)
                        value = abs(at(raw) - at(rest)) < 6 ? rest : raw
                    })
                }
                .frame(height: 34)
                Text(reading).font(.reading).frame(width: readingWidth, alignment: .trailing)
            }
        }
        .onTapGesture(count: 2) { value = rest }
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityValue(reading)
        .accessibilityAdjustableAction { direction in
            let step = (range.upperBound - range.lowerBound) / 20
            value = min(max(value + (direction == .increment ? step : -step), range.lowerBound), range.upperBound)
        }
    }
}

private struct CurvesPanel: View {
    @Binding var curves: ToneCurves
    @State private var channel = \ToneCurves.master
    @State private var held: Int?

    private static let channels: [(name: LocalizedStringKey, path: WritableKeyPath<ToneCurves, [ToneCurves.Point]> & Sendable, color: Color)] = [
        ("All", \.master, .safelight), ("Red", \.red, Color(red: 1, green: 0.35, blue: 0.3)),
        ("Green", \.green, Color(red: 0.4, green: 0.8, blue: 0.4)), ("Blue", \.blue, Color(red: 0.45, green: 0.6, blue: 1)),
    ]

    private var color: Color { Self.channels.first { $0.path == channel }?.color ?? .safelight }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            GeometryReader { geo in
                let s = geo.size
                Canvas { g, _ in
                    // Drawn past the plot so that the end points show whole.
                    g.translateBy(x: 10, y: 10)
                    let size = s
                    var grid = Path()
                    for i in 1...3 {
                        let t = CGFloat(i) / 4
                        grid.move(to: CGPoint(x: size.width * t, y: 0))
                        grid.addLine(to: CGPoint(x: size.width * t, y: size.height))
                        grid.move(to: CGPoint(x: 0, y: size.height * t))
                        grid.addLine(to: CGPoint(x: size.width, y: size.height * t))
                    }
                    g.stroke(grid, with: .color(.safelightDim.opacity(0.35)), lineWidth: 0.5)
                    var line = Path()
                    let samples = ToneCurves.sample(curves[keyPath: channel], count: 96)
                    line.addLines(samples.enumerated().map { CGPoint(x: size.width * CGFloat($0) / 95, y: size.height * CGFloat(1 - $1)) })
                    g.stroke(line, with: .color(color), lineWidth: 2)
                    for p in curves[keyPath: channel] {
                        let c = CGPoint(x: size.width * CGFloat(p.x), y: size.height * CGFloat(1 - p.y))
                        g.fill(Path(ellipseIn: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12)), with: .color(color))
                    }
                }
                .padding(-10)
                .contentShape(Rectangle().inset(by: -10))
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag(to: $0.location, from: $0.startLocation, in: s) }
                        .onEnded { _ in held = nil }
                )
            }
            .padding(10)
            .frame(width: 226, height: 226)
            .background(Color.gloomRaised)
            .clipShape(.rect(cornerRadius: 6))
            .accessibilityLabel("Tone curve")
            .accessibilityChildren {
                ForEach(curves[keyPath: channel].indices, id: \.self) { i in
                    let p = curves[keyPath: channel][i]
                    Slider(value: Binding(get: { p.y }, set: { curves[keyPath: channel][i].y = $0 }), in: 0...1, step: 0.02)
                        .accessibilityLabel("Input \(Int((p.x * 100).rounded())) percent")
                }
            }
            .accessibilityAction(named: "Add a point in the middle") {
                var points = curves[keyPath: channel]
                guard points.count < 8, !points.contains(where: { abs($0.x - 0.5) < 0.03 }) else { return }
                points.append(.init(0.5, ToneCurves.sample(points, count: 3)[1]))
                curves[keyPath: channel] = points.sorted { $0.x < $1.x }
            }
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Self.channels.indices, id: \.self) { i in
                    let c = Self.channels[i]
                    Button { channel = c.path } label: {
                        HStack {
                            Circle().fill(c.color).frame(width: 10, height: 10)
                            Text(c.name).fontWeight(channel == c.path ? .bold : .regular).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .frame(minHeight: 44)
                    }
                    .accessibilityAddTraits(channel == c.path ? .isSelected : [])
                }
                Button("Reset") { curves[keyPath: channel] = ToneCurves.straight }.frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .font(.subheadline)
            Spacer(minLength: 0)
        }
    }

    private func drag(to location: CGPoint, from start: CGPoint, in size: CGSize) {
        func point(_ p: CGPoint) -> ToneCurves.Point {
            .init(Float(min(max(p.x / size.width, 0), 1)), Float(1 - min(max(p.y / size.height, 0), 1)))
        }
        var points = curves[keyPath: channel]
        if held == nil {
            let s = point(start)
            if let near = points.indices.min(by: { abs(points[$0].x - s.x) < abs(points[$1].x - s.x) }), abs(points[near].x - s.x) < 0.08 {
                held = near
            } else if points.count < 8 {
                points.append(s)
                points.sort { $0.x < $1.x }
                held = points.firstIndex(of: s)
            }
        }
        guard let i = held else { return }
        var p = point(location)
        // End points only slide up and down. The rest stay between neighbours.
        if i == 0 { p.x = 0 } else if i == points.count - 1 { p.x = 1 } else {
            p.x = min(max(p.x, points[i - 1].x + 0.03), points[i + 1].x - 0.03)
        }
        points[i] = p
        curves[keyPath: channel] = points
    }
}

private struct HuesPanel: View {
    @Binding var hues: [HueShift]
    @State private var picked = 0

    private static let names: [LocalizedStringKey] = ["Reds", "Yellows", "Greens", "Cyans", "Blues", "Magentas"]

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 0) {
                ForEach(0..<6, id: \.self) { i in
                    Button { picked = i } label: {
                        Circle()
                            .fill(Color(hue: Double(i) / 6, saturation: 0.75, brightness: 0.9))
                            .frame(width: 28, height: 28)
                            .overlay { Circle().strokeBorder(.white, lineWidth: picked == i ? 3 : 0) }
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Self.names[i])
                    .accessibilityAddTraits(picked == i ? .isSelected : [])
                }
            }
            Fader("Hue", value: $hues[picked].hue, in: -30...30)
            Fader("Saturation", value: $hues[picked].saturation)
            Fader("Lightness", value: $hues[picked].lightness)
        }
    }
}
