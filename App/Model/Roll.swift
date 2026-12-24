import FilmKit
import Foundation
import Observation

/// One entry in the roll. Lives in its own folder as `frame.json` next to the
/// negatives and the print, so the whole roll can be read without the app.
struct Frame: Codable, Identifiable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable { case photo, clip, wiggle }

    struct Stored: Codable, Hashable, Sendable {
        var file: String
        var isRaw = false
        var turns = 0
        var zoom: Float = 1
    }

    var id = UUID()
    var date = Date.now
    var kind = Kind.photo
    var recipe: Recipe
    var negatives: [Stored] = []
    var second: Stored?
    var width = 0
    var height = 0
    var isFavourite = false
    /// Bumped with every new print so that cached thumbnails refresh.
    var version = 0

    var folder: URL { Roll.folder.appending(path: id.uuidString) }
    var thumbURL: URL { folder.appending(path: "thumb.jpg") }
    /// What gets shared: the print, or the clip.
    var printURL: URL { folder.appending(path: kind == .photo ? "print.heic" : "clip.mov") }
    var canDevelop: Bool { !negatives.isEmpty }
    /// Saved, but the app was closed before there was a print.
    var isUndeveloped: Bool { width == 0 }
    var ratio: CGFloat { height > 0 ? CGFloat(width) / CGFloat(height) : 1 }
}

@MainActor @Observable
final class Roll {
    nonisolated static let folder = URL.applicationSupportDirectory.appending(path: "Roll")

    /// Newest first.
    private(set) var frames: [Frame] = []
    /// Negatives left over from the last time, waiting for the developer.
    @ObservationIgnored private(set) var undeveloped: [Frame] = []

    init() {
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        let all = Self.read()
        frames = all.filter { !$0.isUndeveloped }
        undeveloped = all.filter(\.isUndeveloped)
    }

    func takeUndeveloped() -> [Frame] {
        defer { undeveloped = [] }
        return undeveloped
    }

    private static func read() -> [Frame] {
        let folders = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return folders.compactMap(saved).sorted { $0.date > $1.date }
    }

    /// The frame as it is on disk.
    nonisolated static func saved(in folder: URL) -> Frame? {
        (try? Data(contentsOf: folder.appending(path: "frame.json"))).flatMap { try? JSONDecoder().decode(Frame.self, from: $0) }
    }

    func add(_ frame: Frame) {
        // Pictures can finish out of order.
        frames.insert(frame, at: frames.firstIndex { $0.date <= frame.date } ?? frames.endIndex)
    }

    func update(_ frame: Frame) {
        guard let i = frames.firstIndex(where: { $0.id == frame.id }) else { return }
        frames[i] = frame
        try? Self.save(frame)
    }

    func delete(_ ids: Set<Frame.ID>) -> Set<Frame.ID> {
        var failed: Set<Frame.ID> = []
        frames.removeAll { frame in
            guard ids.contains(frame.id) else { return false }
            // Move the whole frame first so interrupted cleanup cannot leave a broken print on the roll.
            let discarded = URL.temporaryDirectory.appending(path: frame.id.uuidString)
            do {
                try FileManager.default.moveItem(at: frame.folder, to: discarded)
                try? FileManager.default.removeItem(at: discarded)
                return true
            } catch CocoaError.fileNoSuchFile where !FileManager.default.fileExists(atPath: frame.folder.path) {
                return true
            } catch {
                failed.insert(frame.id)
                return false
            }
        }
        return failed
    }

    nonisolated static func save(_ frame: Frame) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(frame).write(to: frame.folder.appending(path: "frame.json"), options: .atomic)
    }
}
