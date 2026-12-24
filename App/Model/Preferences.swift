import FilmKit
import Foundation
import Observation

/// Settings and the state of the camera bag, kept in `UserDefaults`.
@MainActor @Observable
final class Preferences {
    /// How one camera was last set up.
    struct Loadout: Codable, Equatable {
        var film: String
        var aspect: Float
        var stamp: Bool
        var frame = true
        /// `nil` leaves leaks to chance.
        var leak: Float?
        var focal: Double

        init(_ camera: Camera) {
            film = camera.films[0]
            aspect = camera.aspects[0].ratio
            stamp = camera.stamp.onByDefault
            focal = Double(camera.focals.contains(35) ? 35 : camera.focals[0])
        }
    }

    enum Grid: String, CaseIterable, Identifiable {
        case off, thirds, square, centre
        var id: Self { self }
        var title: String {
            switch self {
            case .off: String(localized: "Off")
            case .thirds: String(localized: "Thirds")
            case .square: String(localized: "Square")
            case .centre: String(localized: "Centre cross")
            }
        }
    }

    private static let store = UserDefaults.standard

    var camera: String { didSet { Self.store.set(camera, forKey: "camera") } }
    var loadouts: [String: Loadout] { didSet { Self.write(loadouts, "loadouts") } }
    var hidden: Set<String> { didSet { Self.write(hidden, "hidden") } }
    var presets: [Preset] { didSet { Self.write(presets, "presets") } }

    var saveToPhotos: Bool { didSet { Self.store.set(saveToPhotos, forKey: "saveToPhotos") } }
    var keepNegatives: Bool { didSet { Self.store.set(keepNegatives, forKey: "keepNegatives") } }
    var haptics: Bool { didSet { Self.store.set(haptics, forKey: "haptics") } }
    var steady: Bool { didSet { Self.store.set(steady, forKey: "steady") } }
    var sound: Bool { didSet { Self.store.set(sound, forKey: "sound") } }
    var location: Bool { didSet { Self.store.set(location, forKey: "location") } }
    var geotagCopies: Bool { saveToPhotos && location }
    var level: Bool { didSet { Self.store.set(level, forKey: "level") } }
    var grid: Grid { didSet { Self.store.set(grid.rawValue, forKey: "grid") } }
    var quality: PhotoQuality { didSet { Self.store.set(quality.rawValue, forKey: "quality") } }
    var decoder: RawDecoder { didSet { Self.store.set(decoder.rawValue, forKey: "decoder") } }

    init() {
        let s = Self.store
        s.register(defaults: ["saveToPhotos": true, "keepNegatives": true, "haptics": true, "steady": true, "sound": true])
        camera = s.string(forKey: "camera") ?? "weekender"
        loadouts = Self.read("loadouts") ?? [:]
        hidden = Self.read("hidden") ?? []
        presets = Self.read("presets") ?? []
        saveToPhotos = s.bool(forKey: "saveToPhotos")
        keepNegatives = s.bool(forKey: "keepNegatives")
        haptics = s.bool(forKey: "haptics")
        steady = s.bool(forKey: "steady")
        sound = s.bool(forKey: "sound")
        location = s.bool(forKey: "location")
        level = s.bool(forKey: "level")
        grid = s.string(forKey: "grid").flatMap(Grid.init) ?? .off
        quality = s.string(forKey: "quality").flatMap(PhotoQuality.init) ?? .standard
        decoder = s.string(forKey: "decoder").flatMap(RawDecoder.init) ?? .automatic
    }

    /// The stored loadout, corrected if a film or shape no longer exists.
    func loadout(for camera: Camera) -> Loadout {
        guard var l = loadouts[camera.id] else { return Loadout(camera) }
        if !camera.films.contains(l.film) { l.film = camera.films[0] }
        if !camera.aspects.contains(where: { abs($0.ratio - l.aspect) < 0.001 }) { l.aspect = camera.aspects[0].ratio }
        return l
    }

    private static func write(_ value: some Encodable, _ key: String) {
        store.set(try? JSONEncoder().encode(value), forKey: key)
    }

    private static func read<T: Decodable>(_ key: String) -> T? {
        store.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
}

/// Print settings saved under a name.
struct Preset: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var film: String
    var print: Recipe.Print
}
