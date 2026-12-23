// Develops pictures on a Mac, for tuning films without a phone.
//
//   filmlab list
//   filmlab print <camera> <in.jpg> <out.jpg> [key=value ...]
//   filmlab sheet <in.jpg> <out.jpg> [key=value ...]     every camera on one page
//   filmlab films <camera> <in.jpg> <out.jpg>            every film in one camera
import CoreGraphics
import CoreText
import FilmKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func write(_ image: CGImage, to path: String) {
    let url = URL(fileURLWithPath: path)
    let type = UTType(filenameExtension: url.pathExtension) ?? .jpeg
    guard let d = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil) else { fail("cannot write \(path)") }
    CGImageDestinationAddImage(d, image, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
    if !CGImageDestinationFinalize(d) { fail("cannot write \(path)") }
}

let library = FilmLibrary.shared
let args = Array(CommandLine.arguments.dropFirst())
let options = Dictionary(args.compactMap { a -> (String, String)? in
    guard let i = a.firstIndex(of: "=") else { return nil }
    return (String(a[..<i]), String(a[a.index(after: i)...]))
}, uniquingKeysWith: { $1 })
let words = args.filter { !$0.contains("=") }
let size = Int(options["size"] ?? "") ?? 1600

func recipe(_ camera: Camera, film: String? = nil) -> Recipe {
    var r = Recipe(camera: camera, film: (film ?? options["film"]).map(library.film), seed: UInt32(options["seed"] ?? "") ?? 7)
    if camera.stamp.style != .none { r.stamp = options["stamp"].map { $0 == "1" } ?? r.stamp }
    r.frame = options["frame"] != "0"
    r.leak = options["leak"].flatMap(Float.init)
    r.exposure = options["ev"].flatMap(Float.init) ?? 0
    r.warmth = options["warmth"].flatMap(Float.init) ?? 0
    r.attachment = options["lens"].flatMap(Recipe.Attachment.init) ?? .none
    r.flashFired = options["flash"] == "1"
    if let gel = options["gel"]?.split(separator: ",").compactMap({ Float($0) }), gel.count == 3 { r.gel = RGB(gel[0], gel[1], gel[2]) }
    return r
}

func open(_ path: String, _ darkroom: Darkroom, maxEdge: Int = 4032) throws -> Negative {
    guard let image = Darkroom.read(URL(fileURLWithPath: path), maxEdge: maxEdge) else { fail("cannot read \(path)") }
    return Negative(texture: try darkroom.load(image))
}

func contactSheet(_ prints: [(String, CGImage)], to path: String) {
    let columns = Int(options["columns"] ?? "") ?? 6, cell = 420, gap = 14, caption = 26
    let rows = (prints.count + columns - 1) / columns
    let w = columns * (cell + gap) + gap, h = rows * (cell + caption + gap) + gap
    let g = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    g.setFillColor(gray: 0.12, alpha: 1)
    g.fill(CGRect(x: 0, y: 0, width: w, height: h))
    for (i, (name, image)) in prints.enumerated() {
        let x = gap + (i % columns) * (cell + gap)
        let y = h - (i / columns + 1) * (cell + caption + gap)
        let k = min(CGFloat(cell) / CGFloat(image.width), CGFloat(cell) / CGFloat(image.height))
        let s = CGSize(width: CGFloat(image.width) * k, height: CGFloat(image.height) * k)
        g.interpolationQuality = .high
        g.draw(image, in: CGRect(x: CGFloat(x) + (CGFloat(cell) - s.width) / 2, y: CGFloat(y + caption) + (CGFloat(cell) - s.height) / 2, width: s.width, height: s.height))
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: name, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Menlo" as CFString, 15, nil),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0.85, alpha: 1),
        ]))
        g.textPosition = CGPoint(x: x, y: y + 7)
        CTLineDraw(line, g)
    }
    write(g.makeImage()!, to: path)
}

do {
    switch words.first {
    case "list":
        for c in library.cameras { print("\(c.id.padding(toLength: 14, withPad: " ", startingAt: 0)) \(c.group.rawValue.padding(toLength: 9, withPad: " ", startingAt: 0)) \(c.films.joined(separator: ", "))") }
    case "print" where words.count == 4:
        let darkroom = try Darkroom()
        guard let camera = library.cameras.first(where: { $0.id == words[1] }) else { fail("no camera called \(words[1])") }
        let r = recipe(camera)
        let negative = try open(words[2], darkroom)
        let second = try options["second"].map { try open($0, darkroom) }
        let exposures = Array(repeating: negative, count: camera.exposures)
        let image = try darkroom.print(exposures, second: second, camera: camera, film: library.film(r.film), recipe: r, longEdge: size, time: Double(options["time"] ?? "") ?? 1)
        write(image, to: words[3])
    case "sheet" where words.count == 3, "films" where words.count == 4:
        let darkroom = try Darkroom()
        let negative = try open(words[words.count - 2], darkroom, maxEdge: 2400)
        let jobs: [(String, Camera, Recipe)] = words[0] == "sheet"
            ? library.cameras.map { ($0.name, $0, recipe($0)) }
            : library.films.map { f in
                guard let camera = library.cameras.first(where: { $0.id == words[1] }) else { fail("no camera called \(words[1])") }
                return (f.name, camera, recipe(camera, film: f.id))
            }
        contactSheet(try jobs.map { name, camera, r in
            (name, try darkroom.print(Array(repeating: negative, count: camera.exposures), camera: camera, film: library.film(r.film), recipe: r, longEdge: size, time: 1))
        }, to: words.last!)
    default:
        fail("usage: filmlab list | print <camera> <in> <out> | sheet <in> <out> | films <camera> <in> <out>")
    }
} catch {
    fail("\(error)")
}
