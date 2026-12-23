import SwiftUI
import UIKit

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { UIColor(rgb: $0.userInterfaceStyle == .dark ? dark : light) })
    }

    /// The camera body: pale fog by day, near black at night so it does not
    /// light up your face.
    static let chassis = Color(light: 0xD5D7D0, dark: 0x1B1C1A)
    static let raised = Color(light: 0xE6E8E2, dark: 0x2A2B28)
    static let recess = Color(light: 0xC2C5BC, dark: 0x111210)
    static let ink = Color(light: 0x21231F, dark: 0xE6E8E0)
    static let faded = Color(light: 0x5B5E56, dark: 0x9A9D93)
    static let well = Color(light: 0x141513, dark: 0x0B0C0B)
    static let vermilion = Color(light: 0xCF3F1C, dark: 0xF0603A)
    /// Vermilion for lettering, dark enough to read on the pale body.
    static let vermilionInk = Color(light: 0x932A0F, dark: 0xF0603A)

    /// The darkroom only has one lamp.
    static let safelight = Color(uiColor: UIColor(rgb: 0xFF4B33))
    static let safelightDim = Color(uiColor: UIColor(rgb: 0xB53A2A))
    static let safelightInk = Color(uiColor: UIColor(rgb: 0xE05A45))
    static let gloom = Color(uiColor: UIColor(rgb: 0x150503))
    static let gloomRaised = Color(uiColor: UIColor(rgb: 0x2A0B07))
}

extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(
            red: CGFloat(rgb >> 16 & 0xFF) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255, alpha: 1
        )
    }
}

extension Font {
    /// Engraved lettering on the body.
    static let engraved = Font.system(.caption, weight: .semibold).width(.expanded)
    static let reading = Font.system(.footnote, weight: .medium).width(.condensed).monospacedDigit()
}

/// Says that a permission was refused, with the way to change it.
struct RefusedNote: View {
    let text: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text).font(.footnote).foregroundStyle(Color.faded)
            Button("Open Settings") { UIApplication.shared.openFogboxSettings() }.font(.footnote.weight(.semibold))
        }
    }
}

extension UIApplication {
    func openFogboxSettings() {
        if let url = URL(string: Self.openSettingsURLString) { open(url) }
    }
}

/// Fades a menu label when its menu is off, as `KeyStyle` does for buttons.
struct DimsWhenDisabled: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    func body(content: Content) -> some View { content.opacity(isEnabled ? 1 : 0.3) }
}

/// A moulded key on the camera body.
struct KeyStyle: ButtonStyle {
    var isOn = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isOn ? Color.vermilion : .ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(.rect)
            .opacity(isEnabled ? (configuration.isPressed ? 0.5 : 1) : 0.3)
    }
}
