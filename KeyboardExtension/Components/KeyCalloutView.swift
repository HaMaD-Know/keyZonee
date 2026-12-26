import UIKit

/// The bubble above a pressed key: a magnified character, or a row of alternatives.
final class KeyCalloutView: UIView {
    private let highlight = UIView()
    private var labels: [UILabel] = []
    private var options: [String] = []
    private var selectedIndex = 0
    private var theme: ResolvedTheme?

    var selection: String? { options.indices.contains(selectedIndex) ? options[selectedIndex] : nil }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isHidden = true
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        layer.cornerCurve = .continuous
        layer.shadowOffset = CGSize(width: 0, height: 3)
        layer.shadowRadius = 8
        layer.shadowOpacity = 0.25
        highlight.layer.cornerCurve = .continuous
        addSubview(highlight)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("KeyCalloutView is created in code") }

    /// Magnifies one character. `keyFrame` is in the superview's coordinates.
    func show(_ text: String, above keyFrame: CGRect, appearance: KeyAppearance) {
        present([text], above: keyFrame, appearance: appearance,
                cellWidth: max(keyFrame.width + 14, 46), isPicker: false)
    }

    /// Offers `alternatives`. The first one starts out selected, closest to the finger.
    func showPicker(_ alternatives: [String], above keyFrame: CGRect, appearance: KeyAppearance) {
        guard let superview else { return }
        let available = superview.bounds.width - 12
        let preferred: CGFloat = appearance.formFactor.isPad ? 52 : 40
        present(alternatives, above: keyFrame, appearance: appearance,
                cellWidth: min(preferred, available / CGFloat(max(alternatives.count, 1))), isPicker: true)
    }

    func hide() {
        isHidden = true
        options = []
    }

    /// Selects the option nearest to `point`, given in the superview's coordinates.
    func updateSelection(at point: CGPoint) {
        guard options.count > 1 else { return }
        let index = Int((point.x - frame.minX) / (bounds.width / CGFloat(options.count)))
        select(min(max(index, 0), options.count - 1))
    }

    private func present(_ items: [String], above keyFrame: CGRect, appearance: KeyAppearance, cellWidth: CGFloat, isPicker: Bool) {
        guard let superview, !items.isEmpty else { return }
        let theme = appearance.theme
        self.theme = theme
        let height = min(max(keyFrame.height * 1.15, 44), 60)
        let width = cellWidth * CGFloat(items.count)
        let limit = superview.bounds.width - 4

        // Keep the first option over the finger: grow rightwards from keys on the left half
        // and leftwards, in reverse order, from keys on the right half.
        let growsRight = keyFrame.midX < superview.bounds.midX || items.count == 1
        options = growsRight ? items : items.reversed()
        var x = growsRight ? keyFrame.midX - cellWidth / 2 : keyFrame.midX + cellWidth / 2 - width
        x = min(max(x, 4), max(limit - width, 4))
        let y = max(keyFrame.minY - height - 6, 1)
        frame = CGRect(x: x, y: y, width: width, height: height)

        // The bubble must be opaque even when keys are translucent.
        backgroundColor = theme.palette.key.composited(over: theme.opaqueBackground).uiColor
        layer.cornerRadius = min(CGFloat(theme.metrics.cornerRadius) + 4, height / 2)
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
        layer.borderWidth = 0.5
        layer.borderColor = theme.palette.text.withAlpha(0.15).cgColor
        highlight.backgroundColor = theme.palette.accent.uiColor
        highlight.layer.cornerRadius = max(layer.cornerRadius - 4, 4)
        highlight.isHidden = !isPicker

        while labels.count < options.count {
            let label = UILabel()
            label.textAlignment = .center
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.4
            addSubview(label)
            labels.append(label)
        }
        for (index, label) in labels.enumerated() {
            label.isHidden = index >= options.count
            guard index < options.count else { continue }
            label.text = options[index]
            label.font = appearance.letterFont(size: isPicker ? 23 : height * 0.62)
            label.textColor = theme.palette.text.uiColor
            label.frame = CGRect(x: CGFloat(index) * cellWidth, y: 0, width: cellWidth, height: height).insetBy(dx: 3, dy: 3)
        }
        selectedIndex = -1
        select(growsRight ? 0 : options.count - 1)
        isHidden = false
        superview.bringSubviewToFront(self)
    }

    private func select(_ index: Int) {
        guard index != selectedIndex, let theme else { return }
        selectedIndex = index
        guard !highlight.isHidden else { return }
        for (position, label) in labels.enumerated() where position < options.count {
            label.textColor = (position == index ? theme.palette.accentText : theme.palette.text).uiColor
        }
        let cell = bounds.width / CGFloat(options.count)
        highlight.frame = CGRect(x: CGFloat(index) * cell, y: 0, width: cell, height: bounds.height).insetBy(dx: 3, dy: 3)
    }
}
