import AVKit
import FilmKit
import SwiftUI

struct ThumbView: View {
    let frame: Frame
    var fills = true
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.recess
            if let image {
                if fills { Image(uiImage: image).resizable().scaledToFill() } else { Image(uiImage: image).resizable().scaledToFit() }
            }
        }
        .task(id: "\(frame.id)-\(frame.version)") {
            let url = frame.thumbURL
            image = await Task.detached { UIImage(contentsOfFile: url.path)?.preparingForDisplay() }.value
        }
    }
}

/// Everything taken with Fogbox, newest first.
struct RollView: View {
    let kit: Kit
    @Environment(\.dismiss) private var dismiss
    @State private var camera: String?
    @State private var onlyFavourites = false
    @State private var isSelecting = false
    @State private var selection: Set<Frame.ID> = []
    @State private var opened: Frame.ID?
    @State private var asksToDelete = false
    @State private var deletionFailed = false

    private var frames: [Frame] {
        kit.roll.frames.filter { (camera == nil || $0.recipe.camera == camera) && (!onlyFavourites || $0.isFavourite) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if kit.roll.frames.isEmpty {
                    ContentUnavailableView("Nothing on the roll yet", systemImage: "film", description: Text("Pictures and clips you take show up here."))
                } else if frames.isEmpty {
                    ContentUnavailableView("No matches", systemImage: "line.3.horizontal.decrease", description: Text("Nothing on the roll fits this filter."))
                } else {
                    grid
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.chassis)
            .navigationTitle(isSelecting ? "\(selection.count) selected" : "Roll")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { bar }
            .alert("Could not delete all selected items", isPresented: $deletionFailed) {
                Button("OK") {}
            } message: {
                Text("The items still selected could not be deleted.")
            }
            .navigationDestination(item: $opened) { FramePager(kit: kit, frames: frames.map(\.id), current: $0) }
        }
        .tint(.vermilionInk)
    }

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 3)], spacing: 3) {
                ForEach(frames) { frame in
                    let isPicked = selection.contains(frame.id)
                    Button {
                        if isSelecting { selection.formSymmetricDifference([frame.id]) } else { opened = frame.id }
                    } label: {
                        Color.recess
                            .aspectRatio(1, contentMode: .fit)
                            .overlay { ThumbView(frame: frame) }
                            .clipped()
                            .overlay(alignment: .bottomLeading) { badge(frame) }
                            .overlay(alignment: .topTrailing) {
                                if isSelecting {
                                    Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                                        .symbolRenderingMode(.palette)
                                        .foregroundStyle(.white, isPicked ? Color.vermilion : .clear)
                                        .font(.title3).shadow(radius: 2).padding(6)
                                }
                            }
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(kit.library.camera(frame.recipe.camera).name), \(frame.date.formatted(date: .abbreviated, time: .shortened))")
                    .accessibilityValue(traits(frame))
                    .accessibilityAddTraits(isPicked ? .isSelected : [])
                }
            }
        }
    }

    private func traits(_ frame: Frame) -> String {
        var out: [String] = []
        switch frame.kind {
        case .photo: break
        case .clip: out.append(String(localized: "Clip"))
        case .wiggle: out.append(String(localized: "Moving picture"))
        }
        if frame.isFavourite { out.append(String(localized: "Favourite")) }
        return out.formatted(.list(type: .and, width: .narrow))
    }

    @ViewBuilder private func badge(_ frame: Frame) -> some View {
        HStack(spacing: 4) {
            if frame.kind == .clip { Image(systemName: "video.fill") }
            if frame.kind == .wiggle { Image(systemName: "arrow.left.arrow.right") }
            if frame.isFavourite { Image(systemName: "heart.fill") }
        }
        .font(.caption2).foregroundStyle(.white).shadow(radius: 2).padding(6)
    }

    @ToolbarContentBuilder private var bar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            if isSelecting {
                Button("Cancel") { isSelecting = false; selection = [] }
            } else {
                Button("Close") { dismiss() }
            }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            if isSelecting {
                ShareLink(items: frames.filter { selection.contains($0.id) }.map(\.printURL)).disabled(selection.isEmpty)
                Button("Delete", systemImage: "trash", role: .destructive) { asksToDelete = true }
                    .disabled(selection.isEmpty)
                    .confirmationDialog("Delete \(selection.count) from the roll?", isPresented: $asksToDelete, titleVisibility: .visible) {
                        Button("Delete", role: .destructive) {
                            selection = kit.roll.delete(selection)
                            isSelecting = !selection.isEmpty
                            deletionFailed = !selection.isEmpty
                        }
                    } message: { Text("This deletes the prints and their negatives. Copies in Photos stay.") }
            } else {
                Menu("Filter", systemImage: camera == nil && !onlyFavourites ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill") {
                    Toggle("Favourites", systemImage: "heart", isOn: $onlyFavourites)
                    Picker("Camera", selection: $camera) {
                        Text("All cameras").tag(String?.none)
                        let used = Set(kit.roll.frames.map(\.recipe.camera))
                        ForEach(kit.library.cameras.filter { used.contains($0.id) }) { Text($0.name).tag(String?.some($0.id)) }
                    }
                }
                .accessibilityValue(camera == nil && !onlyFavourites ? "Off" : "On")
                Button("Select") { isSelecting = true }.disabled(frames.isEmpty)
            }
        }
    }
}

struct FramePager: View {
    let kit: Kit
    let frames: [Frame.ID]
    @State var current: Frame.ID
    @State private var isDeveloping = false
    @State private var asksToDelete = false
    @State private var deletionFailed = false
    @Environment(\.dismiss) private var dismiss

    init(kit: Kit, frames: [Frame.ID], current: Frame.ID) {
        self.kit = kit
        self.frames = frames
        _current = State(initialValue: current)
    }

    private var frame: Frame? { kit.roll.frames.first { $0.id == current } }

    var body: some View {
        TabView(selection: $current) {
            ForEach(frames, id: \.self) { id in
                if let frame = kit.roll.frames.first(where: { $0.id == id }) {
                    PrintView(frame: frame, isCurrent: id == current).padding(14).tag(id)
                }
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background(Color.chassis)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                if let frame {
                    VStack(spacing: 1) {
                        Text(kit.library.camera(frame.recipe.camera).name).font(.headline)
                        Text("\(kit.library.film(frame.recipe.film).name), \(frame.date.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption).foregroundStyle(Color.faded)
                    }
                }
            }
            ToolbarItemGroup(placement: .bottomBar) {
                if let frame {
                    ShareLink(item: frame.printURL)
                    Spacer()
                    Button("Favourite", systemImage: frame.isFavourite ? "heart.fill" : "heart") {
                        var f = frame
                        f.isFavourite.toggle()
                        kit.roll.update(f)
                    }
                    .accessibilityAddTraits(frame.isFavourite ? .isSelected : [])
                    Spacer()
                    if frame.canDevelop {
                        Button("Darkroom", systemImage: "slider.horizontal.3") { isDeveloping = true }
                        Spacer()
                    }
                    Button("Delete", systemImage: "trash", role: .destructive) { asksToDelete = true }
                        .confirmationDialog("Delete this from the roll?", isPresented: $asksToDelete, titleVisibility: .visible) {
                            Button("Delete", role: .destructive) {
                                let next = frames.firstIndex(of: current).flatMap { i in
                                    frames.dropFirst(i + 1).first ?? frames.prefix(i).last
                                }
                                guard kit.roll.delete([frame.id]).isEmpty else {
                                    deletionFailed = true
                                    return
                                }
                                if let next { current = next } else { dismiss() }
                            }
                        } message: { Text("This deletes the print and its negative. Copies in Photos stay.") }
                }
            }
        }
        .alert("Could not delete this item", isPresented: $deletionFailed) { Button("OK") {} }
        .fullScreenCover(isPresented: $isDeveloping) {
            if let frame { DarkroomView(kit: kit, frame: frame) }
        }
    }
}

private struct PrintView: View {
    let frame: Frame
    let isCurrent: Bool
    @State private var image: UIImage?
    @State private var scale: CGFloat = 1
    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        Group {
            if frame.kind == .photo {
                ZStack {
                    if let image { Image(uiImage: image).resizable().scaledToFit() } else { ThumbView(frame: frame, fills: false).aspectRatio(frame.ratio, contentMode: .fit) }
                }
                .scaleEffect(scale)
                .gesture(MagnifyGesture().onChanged { scale = min(max($0.magnification, 1), 6) }.onEnded { _ in withAnimation(.snappy) { scale = 1 } })
                .task(id: frame.version) {
                    let url = frame.printURL
                    image = await Task.detached { UIImage(contentsOfFile: url.path)?.preparingForDisplay() }.value
                }
                .accessibilityLabel("Print")
            } else {
                VideoPlayer(player: player)
                    .aspectRatio(frame.ratio, contentMode: .fit)
                    .onAppear { load() }
                    .onDisappear { player?.pause() }
                    .onChange(of: isCurrent) { _, on in if on, !reducesMotion { player?.play() } else { player?.pause() } }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func load() {
        guard player == nil else { return }
        let p = AVQueuePlayer()
        looper = AVPlayerLooper(player: p, templateItem: AVPlayerItem(url: frame.printURL))
        player = p
        if isCurrent, !reducesMotion { p.play() }
    }
}
