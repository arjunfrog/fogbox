import FilmKit
import Foundation
import Testing
@testable import Fogbox

@MainActor @Suite struct RollTests {
    @Test func deletingKeepsOnlyFailedItemsForRetry() throws {
        let roll = Roll()
        let recipe = Recipe(camera: FilmLibrary.shared.camera("weekender"), seed: 1)
        let first = Frame(recipe: recipe, width: 20)
        let blocked = Frame(recipe: recipe, width: 20)
        let missing = Frame(recipe: recipe, width: 20)
        let files = FileManager.default
        // An occupied destination makes just one move fail.
        let obstacle = URL.temporaryDirectory.appending(path: blocked.id.uuidString)
        defer {
            for url in [first.folder, blocked.folder, obstacle] { try? files.removeItem(at: url) }
        }
        try Data().write(to: obstacle)
        for frame in [first, blocked] {
            try files.createDirectory(at: frame.folder, withIntermediateDirectories: true)
            try Roll.save(frame)
            roll.add(frame)
        }
        roll.add(missing)

        let failed = roll.delete([first.id, blocked.id, missing.id])
        #expect(failed == [blocked.id])
        #expect(!roll.frames.contains(first))
        #expect(!roll.frames.contains(missing))
        #expect(roll.frames.contains(blocked))
        #expect(!files.fileExists(atPath: first.folder.path))
        #expect(Roll.saved(in: blocked.folder) == blocked)

        try files.removeItem(at: obstacle)
        #expect(roll.delete(failed).isEmpty)
        #expect(!files.fileExists(atPath: blocked.folder.path))
    }

    @Test func locationRequiresBothSettings() {
        let settings = Preferences()
        let copy = settings.saveToPhotos
        let location = settings.location
        defer {
            settings.saveToPhotos = copy
            settings.location = location
        }
        settings.saveToPhotos = true
        settings.location = true
        #expect(settings.geotagCopies)
        settings.saveToPhotos = false
        #expect(!settings.geotagCopies)
        settings.saveToPhotos = true
        #expect(settings.geotagCopies)
        settings.location = false
        #expect(!settings.geotagCopies)
    }
}
