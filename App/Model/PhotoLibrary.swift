import CoreLocation
import Observation
import Photos

/// Copies prints to the Photos app. Only asks for permission to add.
enum PhotoLibrary {
    enum Problem: LocalizedError {
        case denied
        var errorDescription: String? {
            String(localized: "Fogbox is not allowed to add to Photos, so copying is now off. Your pictures are still on the roll.")
        }
    }

    static var isDenied: Bool {
        [.denied, .restricted].contains(PHPhotoLibrary.authorizationStatus(for: .addOnly))
    }

    static func save(_ frame: Frame, place: CLLocation?) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw Problem.denied }
        let url = frame.printURL, isPhoto = frame.kind == .photo, date = frame.date
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            request.addResource(with: isPhoto ? .photo : .video, fileURL: url, options: nil)
            request.creationDate = date
            request.location = place
        }
    }
}

/// Remembers roughly where pictures are taken, if the user turned that on.
@MainActor @Observable
final class Whereabouts: NSObject, CLLocationManagerDelegate {
    @ObservationIgnored private let manager = CLLocationManager()
    private(set) var isDenied = false
    private(set) var place: CLLocation?

    var isOn = false {
        didSet {
            guard isOn != oldValue else { return }
            if isOn {
                manager.delegate = self
                manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
                manager.requestWhenInUseAuthorization()
                manager.startUpdatingLocation()
            } else {
                manager.stopUpdatingLocation()
                place = nil
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let last = locations.last
        Task { @MainActor in if self.isOn { self.place = last } }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let isDenied = [.denied, .restricted].contains(manager.authorizationStatus)
        Task { @MainActor in self.isDenied = isDenied }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
