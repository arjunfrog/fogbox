import FilmKit
import SwiftUI

/// Every camera, grouped, standing on shelves.
struct ShelfView: View {
    let kit: Kit
    @Environment(\.dismiss) private var dismiss
    @State private var isTidying = false
    @State private var path: [String] = []

    private let columns = [GridItem(.adaptive(minimum: 98), spacing: 8)]

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 26) {
                        ForEach(Camera.Group.allCases, id: \.self) { group in
                            let cameras = cameras(in: group)
                            if !cameras.isEmpty {
                                Text(title(group)).font(.title3.weight(.semibold)).foregroundStyle(Color.ink)
                                    .accessibilityAddTraits(.isHeader)
                                LazyVGrid(columns: columns, spacing: 18) {
                                    ForEach(cameras) { cell($0).id($0.id) }
                                }
                                .padding(.top, -14)
                            }
                        }
                    }
                    .padding(16)
                }
                .onAppear { scroll.scrollTo(kit.camera.id, anchor: .center) }
            }
            .background(Color.chassis)
            .navigationTitle("Shelf")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(isTidying ? "Done" : "Tidy") { withAnimation { isTidying.toggle() } }
                }
                ToolbarItem(placement: .topBarTrailing) { Button("Close") { dismiss() } }
            }
            .navigationDestination(for: String.self) { id in
                CameraPage(camera: kit.library.camera(id), kit: kit) { dismiss() }
            }
        }
        .tint(.vermilionInk)
    }

    private func cameras(in group: Camera.Group) -> [Camera] {
        kit.library.cameras.filter { $0.group == group && (isTidying || !kit.preferences.hidden.contains($0.id)) }
    }

    private func title(_ group: Camera.Group) -> LocalizedStringKey {
        switch group {
        case .film: "Film"
        case .instant: "Instant"
        case .digital: "Digital"
        case .video: "Moving pictures"
        }
    }

    private func cell(_ camera: Camera) -> some View {
        let isCurrent = camera.id == kit.camera.id
        let isHidden = kit.preferences.hidden.contains(camera.id)
        return Button {
            if isTidying {
                guard !isCurrent else { return }
                kit.preferences.hidden.formSymmetricDifference([camera.id])
            } else {
                kit.pick(camera)
                dismiss()
            }
        } label: {
            VStack(spacing: 6) {
                CameraArt(id: camera.id)
                    .opacity(isHidden ? 0.3 : 1)
                    .overlay(alignment: .topTrailing) {
                        if isTidying, !isCurrent {
                            Image(systemName: isHidden ? "eye.slash" : "eye")
                                .font(.footnote).foregroundStyle(isHidden ? Color.faded : .vermilion)
                        }
                    }
                Text(camera.name)
                    .font(.footnote.weight(isCurrent ? .bold : .medium))
                    .foregroundStyle(isCurrent ? Color.vermilionInk : .ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(6)
            .background(isCurrent ? Color.raised : .clear, in: .rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("About this camera", systemImage: "info.circle") { path = [camera.id] }
            if !isCurrent {
                Button(isHidden ? "Put on the shelf" : "Put away", systemImage: isHidden ? "eye" : "eye.slash") {
                    kit.preferences.hidden.formSymmetricDifference([camera.id])
                }
            }
        }
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .accessibilityValue(isTidying ? (isHidden ? "Put away" : "On the shelf") : "")
        .accessibilityHint(isTidying ? "Shows or hides this camera" : camera.blurb)
    }
}

/// What a camera is like, with samples developed on the spot.
struct CameraPage: View {
    let camera: Camera
    let kit: Kit
    let onPick: () -> Void
    @State private var film: String

    init(camera: Camera, kit: Kit, onPick: @escaping () -> Void) {
        self.camera = camera
        self.kit = kit
        self.onPick = onPick
        _film = State(initialValue: kit.preferences.loadout(for: camera).film)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CameraArt(id: camera.id).frame(maxWidth: 220).frame(maxWidth: .infinity)
                Text(camera.blurb).font(.title3).foregroundStyle(Color.ink)
                FilmStrip(films: camera.films.map(kit.library.film), selection: $film)
                    .padding(.horizontal, -16)
                ForEach(Samples.all) { sample in
                    SamplePrint(sample: sample, camera: camera, film: kit.library.film(film), lab: kit.lab)
                }
            }
            .padding(16)
        }
        .background(Color.chassis)
        .navigationTitle(camera.name)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Use") {
                    kit.pick(camera)
                    kit.loadout.film = film
                    onPick()
                }
            }
        }
    }
}

private struct SamplePrint: View {
    let sample: Sample
    let camera: Camera
    let film: Film
    let lab: Lab
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFit()
            } else {
                Color.recess.aspectRatio(1.5, contentMode: .fit).overlay { ProgressView() }
            }
        }
        .accessibilityLabel("Sample picture")
        .task(id: film.id) { image = try? await lab.sample(sample.url, camera: camera, film: film, longEdge: 1100) }
    }
}
