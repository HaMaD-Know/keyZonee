import UIKit

/// The row under the emoji: back to letters, category buttons, and delete.
final class EmojiCategoryBar: UIView {
    /// Narrow enough for every category to fit on current iPhones without scrolling.
    private static let minimumButtonWidth: CGFloat = 25

    var onSelect: ((EmojiCategory) -> Void)?
    var onLetters: (() -> Void)?
    /// Reports the first press as 0 and then counts up while the key is held.
    var onDelete: ((Int) -> Void)?

    let globeButton = UIButton(type: .system)
    var showsGlobe = false { didSet { if showsGlobe != oldValue { setNeedsLayout() } } }

    private let lettersButton = UIButton(type: .system)
    private let deleteButton = UIButton(type: .system)
    private let scrollView = UIScrollView()
    private let highlight = UIView()
    private var categoryButtons: [EmojiCategory: UIButton] = [:]
    private var selected: EmojiCategory?
    private var theme: ResolvedTheme?
    private var repeatTimer: Timer?
    private var repeatCount = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        scrollView.showsHorizontalScrollIndicator = false
        highlight.layer.cornerCurve = .continuous
        scrollView.addSubview(highlight)

        lettersButton.setTitle("ABC", for: .normal)
        lettersButton.accessibilityLabel = "Letters"
        lettersButton.accessibilityIdentifier = "emoji-letters"
        lettersButton.addAction(UIAction { [weak self] _ in self?.onLetters?() }, for: .touchUpInside)

        globeButton.accessibilityLabel = "Next keyboard"
        globeButton.accessibilityIdentifier = "emoji-globe"

        deleteButton.accessibilityLabel = "Delete"
        deleteButton.accessibilityIdentifier = "emoji-delete"
        deleteButton.addAction(UIAction { [weak self] _ in self?.beginDeleting() }, for: .touchDown)
        deleteButton.addAction(UIAction { [weak self] _ in self?.stopDeleting() },
                               for: [.touchUpInside, .touchUpOutside, .touchCancel])
        [scrollView, lettersButton, globeButton, deleteButton].forEach(addSubview)

        for category in EmojiCategory.allCases {
            let button = UIButton(type: .system)
            button.accessibilityLabel = category.title
            button.accessibilityIdentifier = "category-\(category.rawValue)"
            button.addAction(UIAction { [weak self] _ in self?.onSelect?(category) }, for: .touchUpInside)
            categoryButtons[category] = button
            scrollView.addSubview(button)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("EmojiCategoryBar is created in code") }

    func apply(_ theme: ResolvedTheme) {
        self.theme = theme
        let symbols = UIImage.SymbolConfiguration(pointSize: 17, weight: .medium)
        lettersButton.titleLabel?.font = KeyAppearance.rounded(16, weight: .semibold)
        deleteButton.setImage(UIImage(systemName: "delete.left", withConfiguration: symbols), for: .normal)
        globeButton.setImage(UIImage(systemName: "globe", withConfiguration: symbols), for: .normal)
        for (category, button) in categoryButtons {
            button.setImage(UIImage(systemName: category.symbolName), for: .normal)
        }
        for button in [lettersButton, deleteButton, globeButton] { button.tintColor = theme.backgroundText.uiColor }
        highlight.backgroundColor = theme.palette.accent.uiColor
        updateSelection(animated: false)
    }

    func select(_ category: EmojiCategory, animated: Bool) {
        guard category != selected else { return }
        selected = category
        updateSelection(animated: animated)
    }

    private func updateSelection(animated: Bool) {
        guard let theme else { return }
        for (category, button) in categoryButtons {
            let isSelected = category == selected
            button.tintColor = (isSelected ? theme.palette.accentText : theme.backgroundText.withAlpha(0.65)).uiColor
            button.accessibilityTraits = isSelected ? [.button, .selected] : .button
        }
        guard let selected, let button = categoryButtons[selected], button.frame.width > 0 else { return }
        let changes = {
            // A pill where there is room and a circle where there is not.
            let height = button.frame.height - 10
            let width = max(button.frame.width - 6, min(height, button.frame.width + 4))
            self.highlight.frame = CGRect(x: button.frame.midX - width / 2, y: 5, width: width, height: height)
            self.highlight.layer.cornerRadius = min(width, height) / 2
        }
        if animated, !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.28, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0,
                           options: [.allowUserInteraction, .beginFromCurrentState], animations: changes)
        } else {
            changes()
        }
        scrollView.scrollRectToVisible(button.frame.insetBy(dx: -24, dy: 0), animated: animated)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let side: CGFloat = bounds.width < 500 ? 46 : 52, height = bounds.height
        lettersButton.frame = CGRect(x: 0, y: 0, width: side, height: height)
        globeButton.isHidden = !showsGlobe
        globeButton.frame = CGRect(x: side, y: 0, width: showsGlobe ? 40 : 0, height: height)
        deleteButton.frame = CGRect(x: bounds.width - side, y: 0, width: side, height: height)
        let start = globeButton.frame.maxX
        scrollView.frame = CGRect(x: start, y: 0, width: max(0, deleteButton.frame.minX - start), height: height)
        let categories = EmojiCategory.allCases
        let width = max(Self.minimumButtonWidth, min(64, scrollView.bounds.width / CGFloat(categories.count)))
        let symbols = UIImage.SymbolConfiguration(pointSize: width < 32 ? 14 : 17, weight: .medium)
        let total = width * CGFloat(categories.count)
        let offset = max(0, (scrollView.bounds.width - total) / 2)
        for (index, category) in categories.enumerated() {
            categoryButtons[category]?.frame = CGRect(x: offset + CGFloat(index) * width, y: 0, width: width, height: height)
            categoryButtons[category]?.setPreferredSymbolConfiguration(symbols, forImageIn: .normal)
        }
        scrollView.contentSize = CGSize(width: max(total, scrollView.bounds.width), height: height)
        updateSelection(animated: false)
    }

    // MARK: Delete key

    private func beginDeleting() {
        repeatCount = 0
        onDelete?(0)
        repeatTimer?.invalidate()
        repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.42, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { [weak self] timer in
                    MainActor.assumeIsolated {
                        guard let self else { return timer.invalidate() }
                        self.repeatCount += 1
                        self.onDelete?(self.repeatCount)
                    }
                }
            }
        }
    }

    func stopDeleting() {
        repeatTimer?.invalidate()
        repeatTimer = nil
    }
}
