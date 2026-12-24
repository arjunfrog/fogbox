import AVFoundation
import FilmKit
import SwiftUI

struct SettingsView: View {
    let kit: Kit
    @Environment(\.dismiss) private var dismiss

    private var qualities: [PhotoQuality] {
        // The chosen one stays listed on cameras that cannot do it, like video.
        PhotoQuality.allCases.filter { kit.limits.qualities.contains($0) || $0 == kit.preferences.quality }
    }

    private var isSilenced: Bool {
        [.denied, .restricted].contains(AVCaptureDevice.authorizationStatus(for: .audio))
    }

    var body: some View {
        @Bindable var p = kit.preferences
        NavigationStack {
            Form {
                Section {
                    Picker("Capture as", selection: $p.quality) {
                        ForEach(qualities) { Text($0.title).tag($0) }
                    }
                    if p.quality != .standard {
                        Picker("RAW decoder", selection: $p.decoder) {
                            ForEach(RawDecoder.available) { Text($0.title).tag($0) }
                        }
                    }
                    Toggle("Keep negatives", isOn: $p.keepNegatives)
                } header: {
                    Text("Negatives")
                } footer: {
                    Text("RAW skips the phone's sharpening and tone mapping. Kept negatives can be developed again in the darkroom, and take up more space.")
                }
                Section("Prints") {
                    Toggle("Copy to Photos", isOn: $p.saveToPhotos)
                    if PhotoLibrary.isDenied { RefusedNote(text: "Fogbox is not allowed to add to Photos.") }
                    Toggle("Add location to the copy", isOn: $p.location).disabled(!p.saveToPhotos)
                    if p.geotagCopies, kit.whereabouts.isDenied { RefusedNote(text: "Fogbox is not allowed to use your location.") }
                }
                Section("Viewfinder") {
                    Picker("Grid", selection: $p.grid) {
                        ForEach(Preferences.Grid.allCases) { Text($0.title).tag($0) }
                    }
                    Toggle("Level", isOn: $p.level)
                    Toggle("Haptics", isOn: $p.haptics)
                }
                Section {
                    Toggle("Record sound", isOn: $p.sound)
                    if p.sound, isSilenced { RefusedNote(text: "Fogbox is not allowed to use the microphone, so clips are silent.") }
                    Toggle("Steady the picture", isOn: $p.steady)
                } header: {
                    Text("Clips")
                } footer: {
                    Text("Reel 8 and Lantern never record sound.")
                }
                Section {
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                    LabeledContent("Licence", value: "MPL 2.0")
                } header: {
                    Text("About")
                } footer: {
                    Text("Fogbox has no accounts, no ads and no tracking. It never connects to the internet.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.chassis)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .tint(.vermilionInk)
        .onChange(of: p.geotagCopies) { _, on in kit.whereabouts.isOn = on }
        .onDisappear { Task { await kit.applySettings() } }
    }
}
