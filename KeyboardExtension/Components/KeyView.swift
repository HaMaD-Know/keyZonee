import UIKit

/// Draws one key. Touches are handled by `KeyGridView`, never here.
final class KeyView: UIView {
    private(set) var key: KeyDefinition?
    private var appearance: KeyAppearance?
    private var face: KeyFace?

    private let label = UILabel()
    private let secondaryLabel = UILabel()
    private let icon = UIImageView()

    var isPressed = false {
        didSet {
            guard isPressed != oldValue else { return }
            updateColors()
            animatePress()
        }
    }

    /// Shows the secondary character while an iPad key is being flicked down.
    var isFlicked = false {
        didSet { if isFlicked != oldValue { updateFace() } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey

        layer.cornerCurve = .continuous
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowRadius = 0
        layer.shadowOpacity = 1

        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        label.baselineAdjustment = .alignCenters
        secondaryLabel.textAlignment = .center
        icon.contentMode = .center
        [secondaryLabel, label, icon].forEach(addSubview)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("KeyView is created in code") }

    func configure(key: KeyDefinition, appearance: KeyAppearance) {
        guard key != self.key || appearance != self.appearance else { return }
        let needsFonts = self.appearance?.theme != appearance.theme || self.appearance?.formFactor != appearance.formFactor
        self.key = key
        self.appearance = appearance
        accessibilityIdentifier = key.id
        if needsFonts {
            layer.borderWidth = appearance.theme.palette.border.alpha > 0 ? 1 / max(traitCollection.displayScale, 1) : 0
            layer.borderColor = appearance.theme.palette.border.cgColor
            layer.shadowColor = appearance.theme.palette.shadow.cgColor
        }
        updateFace()
        updateColors()
        setNeedsLayout()
    }

    private func updateFace() {
        guard let key, let appearance else { return }
        var face = KeyFace(key: key, appearance: appearance)
        if isFlicked, let secondary = face.secondary {
            face.title = secondary
            face.secondary = nil
        }
        self.face = face
        label.text = face.title
        label.isHidden = face.title == nil
        secondaryLabel.text = face.secondary
        secondaryLabel.isHidden = face.secondary == nil
        if let symbol = face.symbol {
            let size = appearance.formFactor.controlFontSize + (appearance.formFactor.isPad ? 2 : 3)
            icon.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(
                pointSize: size * min(appearance.theme.metrics.fontScale, 1.15), weight: .regular))
        }
        icon.isHidden = face.symbol == nil

        if key.action == .space {
            label.font = KeyAppearance.rounded(appearance.formFactor.controlFontSize - 3, weight: .medium)
        } else {
            label.font = face.usesControlFont ? appearance.controlFont : appearance.letterFont()
        }
        secondaryLabel.font = KeyAppearance.rounded(
            (appearance.formFactor.isPad ? 13 : 10) * appearance.theme.metrics.fontScale, weight: .medium)

        accessibilityLabel = face.accessibilityLabel
        var traits: UIAccessibilityTraits = .keyboardKey
        if key.action == .shift || key.action == .capsLock, appearance.shift != .off { traits.insert(.selected) }
        if key.action == .returnKey, !appearance.isReturnEnabled { traits.insert(.notEnabled) }
        accessibilityTraits = traits
        accessibilityHint = key.alternates.isEmpty ? nil : "Touch and hold for more characters"
    }

    private func updateColors() {
        guard let key, let appearance else { return }
        let theme = appearance.theme, palette = theme.palette
        var fill = palette.specialKey
        var text = theme.specialText
        switch key.action {
        case .text, .space:
            fill = palette.key
            text = palette.text
        case .returnKey where appearance.returnKey.isAction:
            fill = palette.accent
            text = palette.accentText
        case .shift where appearance.shift != .off, .capsLock where appearance.shift == .capsLock:
            fill = palette.accent
            text = palette.accentText
        default:
            break
        }
        if isPressed {
            let highlight = key.isCharacter || key.action == .space ? palette.accent : palette.key
            fill = fill.mixed(with: highlight.withAlpha(max(fill.alpha, 0.5)), amount: 0.45)
            text = text.readable(on: fill.composited(over: theme.opaqueBackground), minimumContrast: 3)
        }
        backgroundColor = fill.uiColor
        label.textColor = (key.action == .space ? text.withAlpha(0.55) : text).uiColor
        secondaryLabel.textColor = text.withAlpha(0.6).uiColor
        icon.tintColor = text.uiColor
        let isDisabled = key.action == .returnKey && !appearance.isReturnEnabled
        label.alpha = isDisabled ? 0.4 : 1
    }

    private func animatePress() {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let scale: CGFloat = isPressed ? 0.95 : 1
        UIView.animate(
            withDuration: isPressed ? 0.05 : 0.22, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0,
            options: [.allowUserInteraction, .beginFromCurrentState]
        ) {
            self.transform = CGAffineTransform(scaleX: scale, y: scale)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let appearance else { return }
        let radius = min(appearance.theme.metrics.cornerRadius, min(bounds.width, bounds.height) / 2)
        layer.cornerRadius = radius
        // A fixed path lets Core Animation skip an off-screen pass for every key.
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: radius).cgPath
        icon.frame = bounds
        let content = bounds.insetBy(dx: min(3, bounds.width * 0.1), dy: 0)
        if secondaryLabel.isHidden {
            label.frame = content
        } else {
            secondaryLabel.frame = CGRect(x: content.minX, y: bounds.height * 0.06, width: content.width, height: bounds.height * 0.32)
            label.frame = CGRect(x: content.minX, y: bounds.height * 0.3, width: content.width, height: bounds.height * 0.66)
        }
    }
}
