import AVKit
import SwiftUI

@main
struct FogboxApp: App {
    @State private var kit = Result { try Kit(preferences: Preferences(), roll: Roll()) }

    var body: some Scene {
        WindowGroup {
            switch kit {
            case .success(let kit): RootView(kit: kit)
            case .failure: ContentUnavailableView("Fogbox needs Metal", systemImage: "camera", description: Text("This device cannot develop pictures."))
            }
        }
    }
}

private struct RootView: View {
    let kit: Kit
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ShootView(kit: kit)
            .onCameraCapture { kit.press() }
            .task(id: scenePhase) {
                switch scenePhase {
                case .active: await kit.wake()
                case .background: await kit.sleep()
                default: break
                }
            }
            .onChange(of: kit.posture.turns) { kit.turn($1) }
            .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
                kit.turn(UIDevice.current.orientation)
            }
    }
}

private extension View {
    /// Volume buttons and the Camera Control button work as the shutter.
    @ViewBuilder func onCameraCapture(_ action: @escaping () -> Void) -> some View {
        if #available(iOS 18, *) {
            onCameraCaptureEvent { if $0.phase == .ended { action() } }
        } else {
            self
        }
    }
}
