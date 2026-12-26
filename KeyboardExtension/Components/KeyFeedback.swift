import UIKit

/// Haptic feedback. iOS only lets a keyboard use the Taptic Engine with Full Access.
@MainActor
final class KeyFeedback {
    private var generator: UIImpactFeedbackGenerator?
    private var strength: KeyboardSettings.HapticStrength?

    func configure(settings: KeyboardSettings, isAllowed: Bool) {
        guard settings.haptics, isAllowed else {
            generator = nil
            strength = nil
            return
        }
        guard strength != settings.hapticStrength else { return }
        strength = settings.hapticStrength
        let style: UIImpactFeedbackGenerator.FeedbackStyle = switch settings.hapticStrength {
        case .light: .light
        case .medium: .medium
        case .strong: .heavy
        }
        generator = UIImpactFeedbackGenerator(style: style)
        generator?.prepare()
    }

    func play() {
        generator?.impactOccurred()
        generator?.prepare()
    }
}
