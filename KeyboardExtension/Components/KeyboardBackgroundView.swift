import UIKit

/// Draws the theme's backdrop behind the keys.
final class KeyboardBackgroundView: UIView {
    /// Set outside a keyboard extension, where no system keyboard material exists to show through.
    var imitatesSystemBackdrop = false

    private let gradient = CAGradientLayer()
    private let blur = UIVisualEffectView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        blur.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(blur)
        layer.addSublayer(gradient)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("KeyboardBackgroundView is created in code") }

    func apply(_ theme: ResolvedTheme) {
        let palette = theme.palette
        backgroundColor = palette.backdrop != .solid && imitatesSystemBackdrop
            ? ResolvedTheme.systemBackdrop(isDark: theme.isDark).uiColor : .clear
        blur.isHidden = palette.backdrop != .glass
        if palette.backdrop == .glass {
            blur.effect = UIBlurEffect(style: theme.isDark ? .systemUltraThinMaterialDark : .systemUltraThinMaterialLight)
        }
        gradient.isHidden = palette.backdrop == .system
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.colors = [palette.backgroundTop.cgColor, palette.backgroundBottom.cgColor]
        CATransaction.commit()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        blur.frame = bounds
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = bounds
        CATransaction.commit()
    }
}
