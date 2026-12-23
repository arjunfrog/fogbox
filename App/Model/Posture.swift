import CoreMotion
import Observation

/// Which way up the phone is, from gravity. Unlike the interface orientation
/// this keeps working when rotation is locked in Control Center.
@MainActor @Observable
final class Posture {
    /// Degrees clockwise from upright.
    private(set) var roll = 0.0
    /// Quarter turns clockwise from upright.
    private(set) var turns = 0

    @ObservationIgnored private let motion = CMMotionManager()
    var isAvailable: Bool { motion.isDeviceMotionAvailable }

    func start() {
        guard isAvailable, !motion.isDeviceMotionActive else { return }
        motion.deviceMotionUpdateInterval = 1 / 30
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let g = data?.gravity else { return }
            MainActor.assumeIsolated { self?.update(x: g.x, y: g.y, z: g.z) }
        }
    }

    func stop() { motion.stopDeviceMotionUpdates() }

    private func update(x: Double, y: Double, z: Double) {
        // Lying flat there is no telling, so keep what was there before.
        guard abs(z) < 0.85 else { return }
        roll = atan2(x, -y) * 180 / .pi
        // Past the diagonal by a little, so it does not flicker around 45 degrees.
        if abs(Self.wrap(roll - Double(turns) * 90)) > 55 {
            let next = (Int((roll / 90).rounded()) + 4) % 4
            if next != turns { turns = next }
        }
    }

    /// To -180...180.
    static func wrap(_ degrees: Double) -> Double {
        (degrees + 540).truncatingRemainder(dividingBy: 360) - 180
    }
}
