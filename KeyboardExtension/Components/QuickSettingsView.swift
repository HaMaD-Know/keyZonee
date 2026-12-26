import UIKit

/// Settings that can be changed without leaving the keyboard. They are stored in the
/// keyboard's own sandbox, so they work even without Full Access or a shared container.
final class QuickSettingsView: UIView {
    var onChange: ((KeyboardSettings) -> Void)?
    var onSelectTheme: ((String) -> Void)?
    var onClose: (() -> Void)?

    private let titleLabel = UILabel()
    private let closeButton = UIButton(type: .system)
    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private let themeRow = UIStackView()
    private let noteLabel = UILabel()
    private var switches: [(row: UIView, label: UILabel, toggle: UISwitch, path: WritableKeyPath<KeyboardSettings, Bool>)] = []
    private var themeButtons: [UIButton] = []
    private var settings = KeyboardSettings()

    override init(frame: CGRect) {
        super.init(frame: frame)
        titleLabel.text = "Quick settings"
        titleLabel.accessibilityTraits = .header
        closeButton.setTitle("Done", for: .normal)
        closeButton.accessibilityIdentifier = "quick-settings-done"
        closeButton.addAction(UIAction { [weak self] _ in self?.onClose?() }, for: .touchUpInside)
        [titleLabel, closeButton, scrollView].forEach(addSubview)

        stack.axis = .vertical
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -10),
            stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -14),
            stack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -28)
        ])

        let themeScroll = UIScrollView()
        themeScroll.showsHorizontalScrollIndicator = false
        themeRow.spacing = 8
        themeRow.translatesAutoresizingMaskIntoConstraints = false
        themeScroll.addSubview(themeRow)
        NSLayoutConstraint.activate([
            themeRow.topAnchor.constraint(equalTo: themeScroll.contentLayoutGuide.topAnchor),
            themeRow.bottomAnchor.constraint(equalTo: themeScroll.contentLayoutGuide.bottomAnchor),
            themeRow.leadingAnchor.constraint(equalTo: themeScroll.contentLayoutGuide.leadingAnchor),
            themeRow.trailingAnchor.constraint(equalTo: themeScroll.contentLayoutGuide.trailingAnchor),
            themeRow.heightAnchor.constraint(equalTo: themeScroll.frameLayoutGuide.heightAnchor),
            themeScroll.heightAnchor.constraint(equalToConstant: 40)
        ])
        for theme in KeyboardTheme.all {
            let button = UIButton(type: .custom)
            button.setTitle(theme.name, for: .normal)
            button.contentEdgeInsets(horizontal: 14)
            button.layer.cornerRadius = 12
            button.layer.cornerCurve = .continuous
            button.accessibilityIdentifier = "theme-\(theme.id)"
            button.addAction(UIAction { [weak self] _ in self?.onSelectTheme?(theme.id) }, for: .touchUpInside)
            themeRow.addArrangedSubview(button)
            themeButtons.append(button)
        }
        stack.addArrangedSubview(themeScroll)

        addSwitch("Autocorrection", \.autocorrection)
        addSwitch("Predictive typing", \.predictions)
        addSwitch("Automatic capitalisation", \.autoCapitalization)
        addSwitch("Emoji suggestions", \.emojiSuggestions)
        addSwitch("Typing sounds", \.sounds)
        addSwitch("Haptic feedback", \.haptics)
        noteLabel.numberOfLines = 0
        stack.addArrangedSubview(noteLabel)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("QuickSettingsView is created in code") }

    private func addSwitch(_ title: String, _ path: WritableKeyPath<KeyboardSettings, Bool>) {
        let label = UILabel()
        label.text = title
        label.isAccessibilityElement = false
        let toggle = UISwitch()
        toggle.accessibilityLabel = title
        toggle.addAction(UIAction { [weak self, weak toggle] _ in
            guard let self, let toggle else { return }
            self.settings[keyPath: path] = toggle.isOn
            self.onChange?(self.settings)
        }, for: .valueChanged)
        let row = UIStackView(arrangedSubviews: [label, toggle])
        row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 5, leading: 14, bottom: 5, trailing: 14)
        row.layer.cornerRadius = 12
        row.layer.cornerCurve = .continuous
        stack.addArrangedSubview(row)
        switches.append((row, label, toggle, path))
    }

    func show(settings: KeyboardSettings, themes: ThemeSelection, appearance: KeyAppearance, hasFullAccess: Bool) {
        self.settings = settings
        let theme = appearance.theme
        titleLabel.font = KeyAppearance.rounded(17, weight: .semibold)
        titleLabel.textColor = theme.backgroundText.uiColor
        closeButton.titleLabel?.font = KeyAppearance.rounded(16, weight: .semibold)
        closeButton.tintColor = theme.backgroundAccent.uiColor

        for (button, builtIn) in zip(themeButtons, KeyboardTheme.all) {
            let sample = themes.resolved(builtIn, isDark: theme.isDark)
            button.backgroundColor = sample.palette.key.composited(over: sample.opaqueBackground).uiColor
            button.setTitleColor(sample.palette.text.uiColor, for: .normal)
            button.titleLabel?.font = KeyAppearance.rounded(15, weight: .medium)
            let isSelected = builtIn.id == themes.themeID
            button.layer.borderWidth = isSelected ? 2.5 : 0.5
            button.layer.borderColor = (isSelected ? theme.backgroundAccent : theme.backgroundText.withAlpha(0.25)).cgColor
            button.accessibilityTraits = isSelected ? [.button, .selected] : .button
        }
        for item in switches {
            item.toggle.isOn = settings[keyPath: item.path]
            item.toggle.onTintColor = theme.palette.accent.uiColor
            item.row.backgroundColor = theme.palette.key.uiColor
            item.label.textColor = theme.palette.text.uiColor
            item.label.font = KeyAppearance.rounded(16, weight: .regular)
        }
        noteLabel.font = KeyAppearance.rounded(13, weight: .regular)
        noteLabel.textColor = theme.backgroundText.withAlpha(0.75).uiColor
        noteLabel.text = hasFullAccess
            ? "Changes made here also appear in the KeyZonee app."
            : "Haptic feedback needs Full Access, which is optional. Without it, changes made here stay on the keyboard and do not appear in the KeyZonee app."
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let header: CGFloat = 40
        titleLabel.frame = CGRect(x: 16, y: 0, width: bounds.width - 100, height: header)
        closeButton.frame = CGRect(x: bounds.width - 72, y: 0, width: 64, height: header)
        scrollView.frame = CGRect(x: 0, y: header, width: bounds.width, height: bounds.height - header)
    }
}

private extension UIButton {
    func contentEdgeInsets(horizontal: CGFloat) {
        var configuration = UIButton.Configuration.plain()
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: horizontal, bottom: 0, trailing: horizontal)
        self.configuration = configuration
    }
}
