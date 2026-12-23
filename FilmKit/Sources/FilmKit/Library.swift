import Foundation

/// The cameras and films that ship with the app, read from JSON.
///
/// A file only lists what differs from the defaults in `Film` and `Camera`.
/// Unknown keys are an error, so a typo fails a test instead of being ignored.
public struct FilmLibrary: Sendable {
    public let cameras: [Camera]
    public let films: [Film]
    private let cameraIndex: [String: Camera]
    private let filmIndex: [String: Film]

    public static let shared: FilmLibrary = {
        do {
            return try FilmLibrary(folder: Bundle.module.resourceURL!.appending(path: "Library"))
        } catch {
            fatalError("The bundled film library is broken: \(error)")
        }
    }()

    public enum Problem: Error, CustomStringConvertible {
        case unknownKey(file: String, key: String)
        case missingFilm(camera: String, film: String)
        case notAnObject(file: String)

        public var description: String {
            switch self {
            case .unknownKey(let file, let key): "\(file): unknown key \(key)"
            case .missingFilm(let camera, let film): "\(camera) wants film \(film), which does not exist"
            case .notAnObject(let file): "\(file) is not a JSON object"
            }
        }
    }

    public init(folder: URL) throws {
        films = try Self.load(Film(), from: folder.appending(path: "Films"))
        cameras = try Self.load(Camera(), from: folder.appending(path: "Cameras"))
        filmIndex = Dictionary(uniqueKeysWithValues: films.map { ($0.id, $0) })
        cameraIndex = Dictionary(uniqueKeysWithValues: cameras.map { ($0.id, $0) })
        for camera in cameras {
            for film in camera.films where filmIndex[film] == nil {
                throw Problem.missingFilm(camera: camera.id, film: film)
            }
        }
    }

    public func camera(_ id: String) -> Camera { cameraIndex[id] ?? cameras[0] }
    public func film(_ id: String) -> Film { filmIndex[id] ?? films[0] }

    /// Files are named `10-weekender.json`: the number sets the order and the
    /// rest becomes the id.
    private static func load<T: Codable>(_ defaults: T, from folder: URL) throws -> [T] {
        let base = try JSONSerialization.jsonObject(with: JSONEncoder().encode(defaults))
        return try FileManager.default
            .contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { url in
                let file = url.lastPathComponent
                guard
                    let base = base as? [String: Any],
                    let own = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
                else { throw Problem.notAnObject(file: file) }
                var merged = try merge(own, over: base, file: file, path: "")
                merged["id"] = url.deletingPathExtension().lastPathComponent
                    .drop { $0.isNumber }.dropFirst().description
                return try JSONDecoder().decode(T.self, from: JSONSerialization.data(withJSONObject: merged))
            }
    }

    private static func merge(
        _ own: [String: Any], over base: [String: Any], file: String, path: String
    ) throws -> [String: Any] {
        var out = base
        for (key, value) in own {
            guard let old = base[key] else { throw Problem.unknownKey(file: file, key: path + key) }
            if let old = old as? [String: Any], let value = value as? [String: Any] {
                out[key] = try merge(value, over: old, file: file, path: path + key + ".")
            } else {
                out[key] = value
            }
        }
        return out
    }
}
