import FilmKit
import Testing
import UIKit

@Suite struct ArtworkTests {
    @Test func everyCameraAndFilmHasArtwork() {
        let library = FilmLibrary.shared
        for camera in library.cameras {
            #expect(UIImage(named: "Camera-\(camera.id)") != nil)
        }
        for film in library.films {
            #expect(UIImage(named: "Film-\(film.id)") != nil)
        }
    }
}
