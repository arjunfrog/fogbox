import FilmKit
import PhotosUI
import SwiftUI

struct ShootView: View {
    @Bindable var kit: Kit
    @State private var sheet: Sheet?
    @State private var dial = Kit.Dial.exposure
    @State private var pictures: [PhotosPickerItem] = []
    @State private var isImporting = false
    @State private var showsRoll = false
    /// What to do once the user agrees to lose the unfinished print.
    @State private var afterDiscarding: (() -> Void)?

    enum Sheet: String, Identifiable {
        case shelf, film, settings
        var id: Self { self }
    }

    var body: some View {
        VStack(spacing: 0) {
            topKeys.padding(.horizontal, 6)
            FinderWell(kit: kit) { discardFirst {} }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
            DialDeck(kit: kit, dial: $dial)
                .padding(.top, 6)
            deck
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 6)
        }
        .frame(maxWidth: 620)
        .frame(maxWidth: .infinity)
        .background(Color.chassis.ignoresSafeArea())
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .shelf: ShelfView(kit: kit)
            case .film: FilmDoor(kit: kit).presentationDetents([.medium, .large])
            case .settings: SettingsView(kit: kit)
            }
        }
        .fullScreenCover(isPresented: $showsRoll) { RollView(kit: kit) }
        .photosPicker(isPresented: $isImporting, selection: $pictures, maxSelectionCount: 12, matching: .images)
        .onChange(of: pictures) { _, items in
            guard !items.isEmpty else { return }
            pictures = []
            Task {
                var data: [Data] = []
                for item in items {
                    if let d = try? await item.loadTransferable(type: Data.self) { data.append(d) }
                }
                if data.count < items.count { kit.notice = .init(text: String(localized: "Some pictures could not be opened.")) }
                kit.bring(in: data)
            }
        }
        .alert(
            kit.notice?.text ?? "",
            // A sheet on top would swallow the alert, so it waits until that is closed.
            isPresented: Binding(get: { kit.notice != nil && sheet == nil && !showsRoll }, set: { if !$0 { kit.notice = nil } })
        ) {
            if kit.notice?.opensSettings == true { Button("Open Settings") { UIApplication.shared.openFogboxSettings() } }
            Button("OK", role: .cancel) {}
        }
        .confirmationDialog(
            "Discard the unfinished print?",
            isPresented: Binding(get: { afterDiscarding != nil }, set: { if !$0 { afterDiscarding = nil } }),
            titleVisibility: .visible, presenting: afterDiscarding
        ) { action in
            Button("Discard", role: .destructive) {
                kit.dropPending()
                action()
            }
        } message: { _ in
            Text("It has \(kit.pending.count) of \(kit.framesOnPrint) pictures so far.")
        }
    }

    /// Runs `action`, but asks before it costs a picture that waits for its partner.
    private func discardFirst(_ action: @escaping () -> Void) {
        if kit.pending.isEmpty { action() } else { afterDiscarding = action }
    }

    // MARK: Top

    private var topKeys: some View {
        HStack(spacing: 0) {
            Menu {
                Picker("Flash", selection: flash) {
                    Label("Off", systemImage: "bolt.slash").tag(-2)
                    Label("On", systemImage: "bolt").tag(-1)
                    if !kit.camera.isVideo {
                        ForEach(Kit.gels.indices, id: \.self) { i in
                            Text("\(Kit.gels[i].name) gel").tag(i)
                        }
                    }
                }
            } label: {
                Image(systemName: kit.flash ? "bolt.fill" : "bolt.slash")
                    .foregroundStyle(kit.flash ? (kit.gel.map { Color(Kit.gels[$0].color) } ?? .vermilion) : .ink)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .modifier(DimsWhenDisabled())
            }
            .disabled(!kit.limits.hasFlash)
            .accessibilityLabel("Flash")
            .accessibilityValue(kit.flash ? (kit.gel.map { "\(Kit.gels[$0].name) gel" } ?? String(localized: "On")) : String(localized: "Off"))

            Menu {
                Picker("Timer", selection: $kit.timer) {
                    Text("No timer").tag(Kit.Timer.off)
                    Text("3 seconds").tag(Kit.Timer.three)
                    Text("10 seconds").tag(Kit.Timer.ten)
                    if !kit.camera.isVideo { Text("Every \(Kit.intervalSeconds) seconds").tag(Kit.Timer.interval) }
                }
            } label: {
                key(kit.timer == .interval ? "repeat" : "timer", isOn: kit.timer != .off, badge: kit.timer.rawValue > 0 ? "\(kit.timer.rawValue)" : nil)
            }
            .accessibilityLabel("Timer")
            .accessibilityValue(timerName)

            Button { discardFirst { kit.isDouble.toggle() } } label: { Image(systemName: "square.on.square") }
                .buttonStyle(KeyStyle(isOn: kit.isDouble))
                .disabled(kit.camera.medium != .photo || kit.camera.exposures > 1)
                .accessibilityLabel("Double exposure")
                .accessibilityAddTraits(kit.isDouble ? .isSelected : [])

            Menu {
                Picker("Lens attachment", selection: $kit.attachment) {
                    Label("Bare lens", systemImage: "circle").tag(Recipe.Attachment.none)
                    Label("Fisheye", systemImage: "circle.circle").tag(Recipe.Attachment.fisheye)
                    Label("Porthole fisheye", systemImage: "circle.inset.filled").tag(Recipe.Attachment.porthole)
                    Label("Star filter", systemImage: "sparkle").tag(Recipe.Attachment.star)
                    Label("Prism", systemImage: "triangle").tag(Recipe.Attachment.prism)
                    Label("ND filter, 2 stops", systemImage: "circle.lefthalf.filled").tag(Recipe.Attachment.nd)
                }
            } label: {
                key(attachmentIcon, isOn: kit.attachment != .none)
            }
            .accessibilityLabel("Lens attachment")
            .accessibilityValue(attachmentName)

            Button { discardFirst { isImporting = true } } label: { Image(systemName: "photo.badge.plus") }
                .buttonStyle(KeyStyle())
                .disabled(!kit.canImport)
                .accessibilityLabel("Develop a photo from your library")

            Button { sheet = .settings } label: { Image(systemName: "gearshape") }
                .buttonStyle(KeyStyle())
                .accessibilityLabel("Settings")
        }
        .font(.system(size: 18, weight: .medium))
        .symbolRenderingMode(.monochrome)
        .disabled(kit.isBusy)
    }

    private func key(_ icon: String, isOn: Bool, badge: String? = nil) -> some View {
        Image(systemName: icon)
            .foregroundStyle(isOn ? Color.vermilion : .ink)
            .overlay(alignment: .bottomTrailing) {
                if let badge {
                    Text(badge).font(.system(size: 10, weight: .bold)).foregroundStyle(Color.vermilion).offset(x: 9, y: 4)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .modifier(DimsWhenDisabled())
    }

    private var timerName: LocalizedStringKey {
        switch kit.timer {
        case .off: "Off"
        case .three: "3 seconds"
        case .ten: "10 seconds"
        case .interval: "Every \(Kit.intervalSeconds) seconds"
        }
    }

    private var attachmentName: LocalizedStringKey {
        switch kit.attachment {
        case .none: "Bare lens"
        case .fisheye: "Fisheye"
        case .porthole: "Porthole fisheye"
        case .star: "Star filter"
        case .prism: "Prism"
        case .nd: "ND filter, 2 stops"
        }
    }

    private var attachmentIcon: String {
        switch kit.attachment {
        case .none: "camera.filters"
        case .fisheye: "circle.circle"
        case .porthole: "circle.inset.filled"
        case .star: "sparkle"
        case .prism: "triangle"
        case .nd: "circle.lefthalf.filled"
        }
    }

    private var flash: Binding<Int> {
        Binding {
            kit.flash ? kit.gel ?? -1 : -2
        } set: { v in
            kit.gel = v >= 0 ? v : nil
            kit.flash = v > -2
        }
    }

    // MARK: Bottom

    private var deck: some View {
        HStack(spacing: 0) {
            HStack(spacing: 4) {
                Button { discardFirst { sheet = .shelf } } label: {
                    CameraArt(id: kit.camera.id).frame(width: 74)
                }
                .accessibilityLabel("Camera: \(kit.camera.name)")
                .accessibilityHint("Opens the shelf")
                Button { sheet = .film } label: {
                    CanisterArt(name: kit.film.name, iso: kit.film.iso, kind: kit.film.kind.rawValue, label: kit.film.label)
                        .frame(width: 33)
                        .frame(width: 44)
                        .contentShape(.rect)
                }
                .accessibilityLabel("Film: \(kit.film.name)")
            }
            .disabled(kit.isBusy)
            .opacity(kit.isBusy ? 0.4 : 1)
            .frame(maxWidth: .infinity, alignment: .leading)

            ShutterButton(kit: kit)

            HStack(spacing: 14) {
                Button { kit.flip() } label: {
                    Image(systemName: "arrow.triangle.2.circlepath.camera")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(Color.ink)
                        .frame(width: 44, height: 44)
                        .modifier(DimsWhenDisabled())
                }
                .disabled(kit.isBusy)
                .accessibilityLabel("Switch between front and back camera")
                LastPrint(kit: kit) { showsRoll = true }.disabled(kit.isBusy)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .buttonStyle(.plain)
        .frame(height: 92)
    }
}

extension Color {
    init(_ c: RGB) { self.init(.sRGB, red: Double(c.r), green: Double(c.g), blue: Double(c.b)) }
}

private struct ShutterButton: View {
    let kit: Kit

    var body: some View {
        Button { kit.press() } label: {
            ZStack {
                Circle().fill(Color.recess)
                Circle().fill(Color.raised).padding(5)
                    .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
                face
            }
            .frame(width: 82, height: 82)
        }
        .buttonStyle(Press())
        .disabled(isDisabled)
        .opacity(isFailed ? 0.4 : 1)
        .accessibilityLabel(label)
    }

    private var isFailed: Bool { if case .failed = kit.phase { true } else { false } }
    private var isDisabled: Bool { kit.phase == .starting || kit.phase == .exposing || isFailed }

    @ViewBuilder private var face: some View {
        if kit.isRecording {
            RoundedRectangle(cornerRadius: 5).fill(Color.vermilion).frame(width: 28, height: 28)
        } else if kit.camera.isVideo {
            Circle().fill(Color.vermilion).padding(20)
        } else if case .counting = kit.phase {
            Image(systemName: "xmark").font(.system(size: 22, weight: .bold)).foregroundStyle(Color.ink)
        } else if kit.phase == .repeating {
            Image(systemName: "stop.fill").font(.system(size: 22)).foregroundStyle(Color.vermilion)
        } else {
            // A thumb-sized dish, lit from the top left like the rest of the body.
            Circle()
                .fill(LinearGradient(colors: [.black.opacity(0.14), .white.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .padding(16)
        }
    }

    private var label: LocalizedStringKey {
        switch kit.phase {
        case .recording: "Stop recording"
        case .counting, .repeating: "Cancel"
        default: kit.camera.isVideo ? "Start recording" : "Take picture"
        }
    }

    private struct Press: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 0.94 : 1)
                .animation(.snappy(duration: 0.12), value: configuration.isPressed)
        }
    }
}

private struct LastPrint: View {
    let kit: Kit
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            ZStack {
                RoundedRectangle(cornerRadius: 4).fill(Color.recess)
                if let frame = kit.roll.frames.first {
                    ThumbView(frame: frame)
                        .frame(width: 48, height: 60)
                        .clipShape(.rect(cornerRadius: 4))
                        .id(frame.id)
                        .transition(.move(edge: .top).combined(with: .opacity))
                } else {
                    Image(systemName: "photo.stack").foregroundStyle(Color.faded)
                }
                if kit.developing > 0 {
                    RoundedRectangle(cornerRadius: 4).fill(.black.opacity(0.45))
                    ProgressView().tint(.white)
                }
            }
            .frame(width: 48, height: 60)
            .clipShape(.rect(cornerRadius: 4))
            .animation(.snappy, value: kit.roll.frames.first?.id)
        }
        .accessibilityLabel("Open the roll")
        .accessibilityValue(kit.developing > 0 ? String(localized: "Developing") : "\(kit.roll.frames.count)")
    }
}
