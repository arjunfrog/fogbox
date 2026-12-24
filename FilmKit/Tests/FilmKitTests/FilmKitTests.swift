import CoreGraphics
import Foundation
import Testing
@testable import FilmKit

@Suite struct LibraryTests {
    let library = FilmLibrary.shared

    @Test func everyFileLoads() {
        #expect(library.cameras.count == 26)
        #expect(library.films.count == 31)
    }

    @Test func matricesKeepGreyNeutral() {
        for film in library.films {
            for matrix in [film.separation, film.couplers] {
                #expect(matrix.count == 9, "\(film.id)")
                for row in 0..<3 {
                    let sum = matrix[row * 3..<row * 3 + 3].reduce(0, +)
                    #expect(abs(sum - 1) < 0.011, "\(film.id) row \(row) sums to \(sum)")
                }
            }
        }
    }

    @Test func curvesAreInOrder() {
        for film in library.films {
            let c = film.curve
            for (black, grey, white) in [(c.black.r, c.grey.r, c.white.r), (c.black.g, c.grey.g, c.white.g), (c.black.b, c.grey.b, c.white.b)] {
                #expect(black < grey && grey < white, "\(film.id)")
            }
        }
    }

    @Test func camerasAreUsable() {
        for camera in library.cameras {
            #expect(!camera.films.isEmpty && !camera.focals.isEmpty && !camera.aspects.isEmpty, "\(camera.id)")
            #expect(!camera.name.isEmpty && !camera.blurb.isEmpty, "\(camera.id)")
            #expect([1, 2, 4].contains(camera.exposures), "\(camera.id)")
        }
    }

    @Test func typosAreRejected() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        for sub in ["Films", "Cameras"] {
            try FileManager.default.createDirectory(at: folder.appending(path: sub), withIntermediateDirectories: true)
        }
        try Data(#"{ "name": "Test", "grain": { "ammount": 1 } }"#.utf8).write(to: folder.appending(path: "Films/010-test.json"))
        #expect(throws: FilmLibrary.Problem.self) { try FilmLibrary(folder: folder) }
    }
}

@Suite struct CurveTests {
    @Test func straightCurveIsIdentity() {
        let s = ToneCurves.sample(ToneCurves.straight, count: 11)
        for (i, v) in s.enumerated() { #expect(abs(v - Float(i) / 10) < 1e-5) }
    }

    @Test func neverOvershoots() {
        let s = ToneCurves.sample([.init(0, 0), .init(0.3, 0.8), .init(0.35, 0.82), .init(1, 1)], count: 256)
        for i in 1..<s.count { #expect(s[i] >= s[i - 1] - 1e-5) }
    }

    @Test func sliderStepsOfWarmthGoTheRightWay() {
        let warm = WhiteBalance.gains(mired: 50, tint: 0), cool = WhiteBalance.gains(mired: -50, tint: 0)
        #expect(warm.x > warm.z)
        #expect(cool.z > cool.x)
        let none = WhiteBalance.gains(mired: 0, tint: 0)
        #expect(abs(none.x - 1) < 1e-4 && abs(none.z - 1) < 1e-4)
        #expect(WhiteBalance.mired(for: 3200) < 0, "Tungsten balance makes daylight look blue")
    }
}

/// Renders small pictures on the GPU and looks at the result.
@Suite(.serialized) struct RenderTests {
    let library = FilmLibrary.shared
    let darkroom: Darkroom

    init() throws { darkroom = try Darkroom() }

    /// Four quarters: red and green on top, blue and white below.
    private func quarters(_ w: Int = 240, _ h: Int = 160) throws -> Negative {
        let g = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        let colors: [(CGFloat, CGFloat, CGFloat)] = [(0.7, 0.1, 0.1), (0.1, 0.7, 0.1), (0.1, 0.1, 0.7), (0.8, 0.8, 0.8)]
        for (i, c) in colors.enumerated() {
            g.setFillColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
            g.fill(CGRect(x: i % 2 * w / 2, y: i < 2 ? h / 2 : 0, width: w / 2, height: h / 2))
        }
        return Negative(texture: try darkroom.load(g.makeImage()!))
    }

    private func grey(_ v: CGFloat) throws -> Negative { try flat(v, v, v) }

    private func flat(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ w: Int = 240, _ h: Int = 160) throws -> Negative {
        let g = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        g.setFillColor(red: red, green: green, blue: blue, alpha: 1)
        g.fill(CGRect(x: 0, y: 0, width: w, height: h))
        return Negative(texture: try darkroom.load(g.makeImage()!))
    }

    private func pixel(_ image: CGImage, _ x: Double, _ y: Double) -> SIMD3<Int> {
        let data = image.dataProvider!.data! as Data
        let i = Int(y * Double(image.height)) * image.bytesPerRow + Int(x * Double(image.width)) * 4
        return [Int(data[i]), Int(data[i + 1]), Int(data[i + 2])]
    }

    private func plain(_ n: Negative, change: (inout Recipe) -> Void = { _ in }) throws -> CGImage {
        let camera = library.camera("plain")
        var r = Recipe(camera: camera, seed: 1)
        r.aspect = 1.5
        change(&r)
        return try darkroom.print([n], camera: camera, film: library.film("plain"), recipe: r, longEdge: 240)
    }

    @Test func middleGreyStaysPut() throws {
        let p = pixel(try plain(grey(118.0 / 255)), 0.5, 0.5)
        for c in 0..<3 { #expect(abs(p[c] - 118) <= 4, "\(p)") }
    }

    @Test func aStopIsAStop() throws {
        let base = pixel(try plain(grey(0.35)), 0.5, 0.5).x
        let up = pixel(try plain(grey(0.35)) { $0.exposure = 1 }, 0.5, 0.5).x
        // One stop over sRGB 0.35 is sRGB 0.49 in linear light.
        #expect(abs(up - base - 36) <= 6, "\(base) to \(up)")
    }

    @Test func vividColoursKeepTheirHue() throws {
        let p = pixel(try plain(flat(0.5, 1, 0)), 0.5, 0.5)
        #expect(abs(p.x - 128) <= 10, "\(p)")
    }

    /// Marlin 400 turns a range of vivid greens into one.
    @Test func separationGathersVividColours() throws {
        let camera = library.camera("plain"), film = library.film("marlin-400")
        var r = Recipe(camera: camera, film: film, seed: 1)
        r.grain = 0
        let greens = try [0, 0.25, 0.5].map { red in
            pixel(try darkroom.print([flat(red, 1, 0)], camera: camera, film: film, recipe: r, longEdge: 240), 0.5, 0.5)
        }
        for c in 0..<3 {
            let values = greens.map { $0[c] }
            #expect(values.max()! - values.min()! <= 10, "\(greens)")
        }
    }

    /// Selective colour must not split almost grey areas into patches.
    @Test func almostGreyStaysEven() throws {
        let nearly: [(CGFloat, CGFloat, CGFloat)] = [(122, 118, 114), (118, 122, 114), (114, 122, 118), (114, 118, 122), (122, 114, 118)]
        for film in library.films {
            let levels = try nearly.map { c in
                let camera = library.camera("plain")
                var r = Recipe(camera: camera, film: film, seed: 1)
                r.grain = 0
                let image = try darkroom.print([flat(c.0 / 255, c.1 / 255, c.2 / 255)], camera: camera, film: film, recipe: r, longEdge: 240)
                let p = pixel(image, 0.5, 0.5)
                return (p.x + p.y + p.z) / 3
            }
            #expect(levels.max()! - levels.min()! <= 12, "\(film.id): \(levels)")
        }
    }

    /// A stored picture that needs turning must come out upright.
    @Test(arguments: 0..<4) func turnsMakePicturesUpright(turns: Int) throws {
        var n = try quarters()
        n.turns = turns
        let image = try plain(n)
        #expect((image.width > image.height) == (turns % 2 == 0))
        // Corners of the source clockwise from the top left.
        let ring = ["red", "green", "white", "blue"]
        func name(_ p: SIMD3<Int>) -> String {
            if p.min() > 140 { return "white" }
            return p.x > p.y && p.x > p.z ? "red" : p.y > p.z ? "green" : "blue"
        }
        let corners = [(0.2, 0.2), (0.8, 0.2), (0.8, 0.8), (0.2, 0.8)].map { name(pixel(image, $0.0, $0.1)) }
        // Turning clockwise moves the bottom left corner to the top left.
        #expect(corners == (0..<4).map { ring[($0 - turns + 4) % 4] })
    }

    /// `origin` has to agree with the shader, or a tap focuses somewhere else.
    /// Finds a white dot on the print and follows it back to the negative.
    @Test(arguments: [
        ("plain", Recipe.Attachment.none, 0, Float(1)), ("plain", .fisheye, 0, 1), ("plain", .porthole, 0, 1),
        ("plain", .none, 1, 1.6), ("longview", .none, 0, 1), ("magpie", .none, 3, 1), ("pip", .none, 0, 1), ("reel-8", .none, 1, 1),
        ("twosome", .none, 0, 1), ("twosome", .none, 1, 1),
    ])
    func pointsLeadBackToTheNegative(id: String, attachment: Recipe.Attachment, turns: Int, zoom: Float) throws {
        let (w, h) = (480, 360), dot = CGPoint(x: 280, y: 160)
        let g = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        g.setFillColor(gray: 1, alpha: 1)
        g.fillEllipse(in: CGRect(x: dot.x - 9, y: CGFloat(h) - dot.y - 9, width: 18, height: 18))
        let n = Negative(texture: try darkroom.load(g.makeImage()!), turns: turns, zoom: zoom)
        let camera = library.camera(id)
        var r = Recipe(camera: camera, seed: 1)
        r.attachment = attachment
        r.stamp = false
        r.leak = 0
        let image = try darkroom.print([n], camera: camera, film: library.film("plain"), recipe: r, longEdge: 900)
        let data = image.dataProvider!.data! as Data
        // Only look inside the first picture: borders are bright too.
        var sum = SIMD2<Float>.zero, weight: Float = 0
        for y in stride(from: 0.5, to: Double(image.height), by: 3) {
            for x in stride(from: 0.5, to: Double(image.width), by: 3) {
                let p = SIMD2(Float(x) / Float(image.width), Float(y) / Float(image.height))
                guard Darkroom.origin(of: p, on: n, camera: camera, recipe: r) != nil,
                      data[Int(y) * image.bytesPerRow + Int(x) * 4..<Int(y) * image.bytesPerRow + Int(x) * 4 + 3].min()! > 150 else { continue }
                sum += p
                weight += 1
            }
        }
        #expect(weight > 0)
        let back = try #require(Darkroom.origin(of: sum / weight, on: n, camera: camera, recipe: r))
        var expected = SIMD2(Float(dot.x) / Float(w), Float(dot.y) / Float(h))
        for _ in 0..<turns { expected = [1 - expected.y, expected.x] }
        #expect(abs(back.x - expected.x) < 0.02 && abs(back.y - expected.y) < 0.02, "\(back) instead of \(expected)")
    }

    @Test func sameSeedSamePrint() throws {
        let camera = library.camera("weekender"), film = library.film("apricot-200")
        let n = try quarters()
        let date = Date(timeIntervalSince1970: 0)
        func data(_ seed: UInt32) throws -> Data {
            try darkroom.print([n], camera: camera, film: film, recipe: Recipe(camera: camera, seed: seed, date: date), longEdge: 240).dataProvider!.data! as Data
        }
        #expect(try data(5) == data(5))
        #expect(try data(5) != data(6))
    }

    @Test func monoFilmIsNeutral() throws {
        let camera = library.camera("inkwell")
        for film in camera.films {
            let image = try darkroom.print([quarters()], camera: camera, film: library.film(film), recipe: Recipe(camera: camera, seed: 2), longEdge: 240)
            let p = pixel(image, 0.25, 0.25)
            #expect(p.max() - p.min() <= 6, "\(film): \(p)")
        }
    }

    @Test func everyCameraPrintsWithEveryFilm() throws {
        let n = try quarters()
        for camera in library.cameras {
            for id in camera.films {
                for aspect in camera.aspects {
                    var r = Recipe(camera: camera, film: library.film(id), seed: 3)
                    r.aspect = aspect.ratio
                    let image = try darkroom.print(Array(repeating: n, count: camera.exposures), camera: camera, film: library.film(id), recipe: r, longEdge: 400)
                    #expect(max(image.width, image.height) == 400, "\(camera.id)")
                    let size = Darkroom.printSize(aspect: Darkroom.aspect(of: n, camera: camera, recipe: r), camera: camera, recipe: r, longEdge: 400)
                    #expect(size == (image.width, image.height), "\(camera.id)")
                }
            }
        }
    }

    /// Grain, frames and blur are sized relative to the picture, so a preview
    /// has to match the average colour of the full print.
    @Test func previewMatchesPrint() throws {
        let camera = library.camera("weekender")
        var r = Recipe(camera: camera, seed: 9)
        r.stamp = false
        r.leak = 0.7
        func mean(_ edge: Int) throws -> SIMD3<Double> {
            let image = try darkroom.print([quarters(1200, 800)], camera: camera, film: library.film(r.film), recipe: r, longEdge: edge)
            let d = image.dataProvider!.data! as Data
            var s = SIMD3<Double>.zero
            for i in stride(from: 0, to: d.count, by: 4) { s += [Double(d[i]), Double(d[i + 1]), Double(d[i + 2])] }
            return s / Double(d.count / 4)
        }
        let small = try mean(400), large = try mean(1600)
        for c in 0..<3 { #expect(abs(small[c] - large[c]) < 3, "\(small) \(large)") }
    }

    @Test func attachmentsAndGelsRender() throws {
        let camera = library.camera("greenhouse")
        for a in Recipe.Attachment.allCases {
            var r = Recipe(camera: camera, seed: 4)
            r.attachment = a
            r.flashFired = true
            r.gel = [1, 0.05, 0.03]
            let p = pixel(try darkroom.print([grey(0.6)], camera: camera, film: library.film(r.film), recipe: r, longEdge: 240), 0.5, 0.5)
            #expect(p.x > p.y + 40, "\(a) \(p)")
        }
    }
}
