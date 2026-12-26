import UIKit

/// The strip above the keys: a button for quick settings, then up to five suggestions.
final class SuggestionBarView: UIView {
    var onSelect: ((Suggestion) -> Void)?
    var onOpenSettings: (() -> Void)?

    private let settingsButton = UIButton(type: .system)
    private var buttons: [UIButton] = []
    private var separators: [UIView] = []
    private var suggestions: [Suggestion] = []
    private var appearance: KeyAppearance?

    override init(frame: CGRect) {
        super.init(frame: frame)
        settingsButton.accessibilityLabel = "Keyboard settings"
        settingsButton.accessibilityIdentifier = "quick-settings"
        settingsButton.addAction(UIAction { [weak self] _ in self?.onOpenSettings?() }, for: .touchUpInside)
        addSubview(settingsButton)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("SuggestionBarView is created in code") }

    func apply(_ appearance: KeyAppearance) {
        self.appearance = appearance
        settingsButton.setImage(UIImage(systemName: "slider.horizontal.3", withConfiguration: UIImage.SymbolConfiguration(
            pointSize: 17, weight: .medium)), for: .normal)
        settingsButton.tintColor = appearance.theme.backgroundAccent.uiColor
        refresh()
    }

    func show(_ suggestions: [Suggestion]) {
        guard suggestions != self.suggestions else { return }
        self.suggestions = suggestions
        refresh()
    }

    private func refresh() {
        guard let appearance else { return }
        let theme = appearance.theme
        while buttons.count < suggestions.count {
            let index = buttons.count
            let button = UIButton(type: .custom)
            button.titleLabel?.adjustsFontSizeToFitWidth = true
            button.titleLabel?.minimumScaleFactor = 0.6
            button.titleLabel?.lineBreakMode = .byTruncatingMiddle
            button.layer.cornerCurve = .continuous
            button.accessibilityIdentifier = "suggestion-\(index)"
            button.addAction(UIAction { [weak self] _ in
                guard let self, self.suggestions.indices.contains(index) else { return }
                self.onSelect?(self.suggestions[index])
            }, for: .touchUpInside)
            let separator = UIView()
            separator.isUserInteractionEnabled = false
            buttons.append(button)
            separators.append(separator)
            addSubview(separator)
            addSubview(button)
        }
        for (index, button) in buttons.enumerated() {
            button.isHidden = index >= suggestions.count
            separators[index].isHidden = index == 0 || index >= suggestions.count
            guard index < suggestions.count else { continue }
            let suggestion = suggestions[index]
            let isCorrection = suggestion.kind == .correction
            let title = suggestion.kind == .typed ? "“\(suggestion.text)”" : suggestion.text
            let color = isCorrection ? theme.palette.accentText : theme.backgroundText
            button.setTitle(title, for: .normal)
            button.setTitleColor(color.uiColor, for: .normal)
            button.setTitleColor(color.withAlpha(0.4).uiColor, for: .highlighted)
            button.titleLabel?.font = suggestion.kind == .emoji
                ? .systemFont(ofSize: 25)
                : KeyAppearance.rounded(appearance.formFactor.isPad ? 19 : 17, weight: isCorrection ? .semibold : .regular)
            button.backgroundColor = isCorrection ? theme.palette.accent.uiColor : .clear
            button.accessibilityLabel = suggestion.text
            button.accessibilityHint = switch suggestion.kind {
            case .typed: "Keeps what you typed"
            case .correction: "Applied when you type a space"
            default: nil
            }
            separators[index].backgroundColor = theme.backgroundText.withAlpha(0.2).uiColor
        }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let buttonWidth: CGFloat = 48
        settingsButton.frame = CGRect(x: 0, y: 0, width: buttonWidth, height: bounds.height)
        guard !suggestions.isEmpty else { return }
        let width = (bounds.width - buttonWidth - 8) / CGFloat(suggestions.count)
        for index in suggestions.indices {
            let cell = CGRect(x: buttonWidth + CGFloat(index) * width, y: 0, width: width, height: bounds.height)
            buttons[index].frame = cell.insetBy(dx: 3, dy: 5)
            buttons[index].layer.cornerRadius = 9
            separators[index].frame = CGRect(x: cell.minX, y: bounds.height * 0.3, width: 1, height: bounds.height * 0.4)
        }
    }
}
