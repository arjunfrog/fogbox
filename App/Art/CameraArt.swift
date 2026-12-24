import SwiftUI

struct CameraArt: View {
    let id: String

    var body: some View {
        Image("Camera-\(id)")
            .resizable()
            .scaledToFit()
            .shadow(color: .black.opacity(0.22), radius: 2, y: 2)
            .accessibilityHidden(true)
    }
}
