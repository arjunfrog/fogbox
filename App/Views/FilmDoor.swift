import FilmKit
import SwiftUI

/// Behind the film door: which film, which shape, and what gets printed on it.
struct FilmDoor: View {
    @Bindable var kit: Kit
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    FilmStrip(films: kit.camera.films.map(kit.library.film), selection: $kit.loadout.film)
                    VStack(alignment: .leading, spacing: 18) {
                        Text(kit.film.note).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
                        if kit.camera.aspects.count > 1 {
                            Picker("Shape", selection: $kit.loadout.aspect) {
                                ForEach(kit.camera.aspects, id: \.self) { Text($0.title).tag($0.ratio) }
                            }
                            .pickerStyle(.segmented)
                            .disabled(!kit.pending.isEmpty)
                            if !kit.pending.isEmpty {
                                Text("The shape is fixed until the print in progress is finished.").font(.footnote).foregroundStyle(Color.faded)
                            }
                        }
                        if kit.camera.stamp.style != .none { Toggle("Date stamp", isOn: $kit.loadout.stamp) }
                        if kit.camera.frame.style != .none, kit.camera.exposures == 1 { Toggle(frameTitle, isOn: $kit.loadout.frame) }
                        if kit.camera.leaks.chance > 0 { LeakControls(leak: $kit.loadout.leak) }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.vertical, 16)
            }
            .background(Color.chassis)
            .navigationTitle(kit.film.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .tint(.vermilionInk)
        .foregroundStyle(Color.ink)
    }

    private var frameTitle: LocalizedStringKey {
        switch kit.camera.frame.style {
        case .instant: "White border"
        case .mount: "Card mount"
        default: "Film gate"
        }
    }
}

private struct LeakControls: View {
    @Binding var leak: Float?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Leave light leaks to chance", isOn: Binding(get: { leak == nil }, set: { leak = $0 ? nil : 0.6 }))
            if let value = leak {
                HStack {
                    Text("Strength")
                    Slider(value: Binding(get: { value }, set: { leak = $0 }), in: 0...1)
                        .accessibilityLabel("Light leak strength")
                }
            }
        }
    }
}

struct FilmStrip: View {
    let films: [Film]
    @Binding var selection: String
    var tint = Color.vermilionInk
    var ink = Color.ink

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 6) {
                ForEach(films) { film in
                    let isOn = film.id == selection
                    Button { selection = film.id } label: {
                        VStack(spacing: 6) {
                            CanisterArt(name: film.name, iso: film.iso, kind: film.kind.rawValue, label: film.label)
                                .frame(width: 58)
                                .scaleEffect(isOn ? 1 : 0.86)
                            Text(film.name)
                                .font(.caption.weight(isOn ? .bold : .regular))
                                .foregroundStyle(isOn ? tint : ink)
                                .multilineTextAlignment(.center)
                        }
                        .frame(width: 92)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .padding(.horizontal, 10)
            .animation(.snappy(duration: 0.2), value: selection)
        }
    }
}
