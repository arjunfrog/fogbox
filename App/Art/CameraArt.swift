import SwiftUI

/// Front view of the camera with the given library id, on a transparent background.
struct CameraArt: View {
    private let id: String

    init(id: String) {
        self.id = id
    }

    var body: some View {
        Canvas { context, size in
            ArtPen(context, size: size, design: CGSize(width: 400, height: 300)).camera(id)
        }
        .aspectRatio(4 / 3, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

extension ArtPen {
    func camera(_ id: String) {
        switch id {
        case "plain": plain()
        case "weekender": weekender()
        case "paloma": paloma()
        case "greenhouse": greenhouse()
        case "sundial": sundial()
        case "magpie": magpie()
        case "twosome": twosome()
        case "quartet": quartet()
        case "longview": longview()
        case "lamplight": lamplight()
        case "windowsill": windowsill()
        case "inkwell": inkwell()
        case "detour": detour()
        case "rocker": rocker()
        case "pip": pip()
        case "pip-square": pipSquare()
        case "attic": attic()
        case "skyline-5": skyline5()
        case "afterparty": afterparty()
        case "flipper": flipper()
        case "reel-8": reel8()
        case "reel-16": reel16()
        case "balcony": balcony()
        case "cassette": cassette()
        case "handout": handout()
        case "lantern": lantern()
        default: boxCamera()
        }
    }

    private func boxCamera() {
        ground(200, 262, 130)
        stroke(artArc(200, 74, 44, 190, 350), ArtInk(0x4A3A2C).color, 12)
        stroke(artArc(200, 74, 46, 195, 320), ArtInk(0x9A7450).alpha(0.7), 2.4, cap: .round)
        let body = artBox(98, 66, 204, 194, 10)
        shell(body, ArtInk(0x3A3C41))
        leather(artBox(108, 76, 184, 174, 5), ArtInk(0x33353A))
        window(126, 90, 34, 26)
        window(240, 90, 34, 26)
        lens(200, 176, 54, rim: .brass, coating: .plain, front: 0.42, knurl: false, marks: false)
    }
}
