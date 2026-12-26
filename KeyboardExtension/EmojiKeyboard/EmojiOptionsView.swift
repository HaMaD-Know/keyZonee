import UIKit

/// Shown by a long press on an emoji: skin tones for one or two people, and the favourite toggle.
final class EmojiOptionsView: UIView {
    var onChoose: ((String) -> Void)?
    var onToggleFavourite: (() -> Void)?
    var onDismiss: (() -> Void)?

    private let scrim = UIControl()
    private let card = UIView()
    private let titleLabel = UILabel()
    private let favouriteButton = UIButton(type: .system)
    private let scrollView = UIScrollView()
    private var optionButtons: [UIButton] = []
    private var columns = 6

    override init(frame: CGRect) {
        super.init(frame: frame)
        scrim.addAction(UIAction { [weak self] _ in self?.onDismiss?() }, for: .touchUpInside)
        scrim.isAccessibilityElement = true
        scrim.accessibilityLabel = "Close"
        scrim.accessibilityTraits = .button
        card.layer.cornerCurve = .continuous
        card.layer.cornerRadius = 18
        card.clipsToBounds = true
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.7
        favouriteButton.accessibilityIdentifier = "toggle-favourite"
        favouriteButton.addAction(UIAction { [weak self] _ in self?.onToggleFavourite?() }, for: .touchUpInside)
        scrollView.showsVerticalScrollIndicator = false
        [scrim, card].forEach(addSubview)
        [titleLabel, favouriteButton, scrollView].forEach(card.addSubview)
        accessibilityViewIsModal = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("EmojiOptionsView is created in code") }

    func show(emoji: String, item: EmojiItem?, isFavourite: Bool, theme: ResolvedTheme) {
        scrim.backgroundColor = theme.opaqueBackground.withAlpha(0.6).uiColor
        card.backgroundColor = theme.palette.key.composited(over: theme.opaqueBackground).uiColor
        titleLabel.text = item?.name.capitalizingFirstLetter() ?? "Emoji"
        titleLabel.font = KeyAppearance.rounded(15, weight: .semibold)
        titleLabel.textColor = theme.palette.text.uiColor
        setFavourite(isFavourite, theme: theme)

        optionButtons.forEach { $0.removeFromSuperview() }
        let base = item?.emoji ?? emoji
        let variants = item?.variants ?? []
        // Pairs come as five rows of five; single people as one row with the plain emoji first.
        columns = variants.count > 5 ? 5 : max(1, variants.count + 1)
        let options = variants.isEmpty ? [emoji] : [base] + variants
        optionButtons = options.enumerated().map { index, option in
            let button = UIButton(type: .system)
            button.setTitle(option, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 31)
            button.titleLabel?.adjustsFontSizeToFitWidth = true
            button.accessibilityLabel = Self.toneDescription(of: option)
            button.accessibilityIdentifier = "variant-\(index)"
            button.addAction(UIAction { [weak self] _ in self?.onChoose?(option) }, for: .touchUpInside)
            scrollView.addSubview(button)
            return button
        }
        setNeedsLayout()
        alpha = 0
        card.transform = UIAccessibility.isReduceMotionEnabled ? .identity : CGAffineTransform(scaleX: 0.9, y: 0.9)
        UIView.animate(withDuration: 0.22, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0) {
            self.alpha = 1
            self.card.transform = .identity
        }
        UIAccessibility.post(notification: .screenChanged, argument: titleLabel)
    }

    func setFavourite(_ isFavourite: Bool, theme: ResolvedTheme) {
        let configuration = UIImage.SymbolConfiguration(pointSize: 19, weight: .medium)
        favouriteButton.setImage(UIImage(systemName: isFavourite ? "star.fill" : "star", withConfiguration: configuration), for: .normal)
        favouriteButton.tintColor = theme.palette.accent.readable(
            on: theme.palette.key.composited(over: theme.opaqueBackground), minimumContrast: 2.5).uiColor
        favouriteButton.accessibilityLabel = isFavourite ? "Remove from favourites" : "Add to favourites"
    }

    private static func toneDescription(of emoji: String) -> String {
        let tones = emoji.unicodeScalars.filter(EmojiText.isSkinTone).compactMap { scalar in
            SkinTone.allCases.first { $0.modifier == scalar }?.name
        }
        return tones.isEmpty ? emoji : tones.joined(separator: ", ") + " skin tone"
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        scrim.frame = bounds
        let header: CGFloat = 42, cell: CGFloat = 46, padding: CGFloat = 10
        let isPair = optionButtons.count > 6
        // For pairs the plain emoji gets its own first row, so the tones form a square.
        let rows = isPair ? 1 + (optionButtons.count - 1 + columns - 1) / columns : 1
        let width = min(max(CGFloat(columns) * cell + padding * 2, 230), bounds.width - 16)
        let contentHeight = CGFloat(rows) * cell
        let height = min(header + contentHeight + padding, bounds.height - 8)
        card.bounds = CGRect(x: 0, y: 0, width: width, height: height)
        card.center = CGPoint(x: bounds.midX, y: bounds.midY)
        titleLabel.frame = CGRect(x: 16, y: 0, width: width - 16 - header - 4, height: header)
        favouriteButton.frame = CGRect(x: width - header - 4, y: 0, width: header, height: header)
        scrollView.frame = CGRect(x: 0, y: header, width: width, height: height - header)
        scrollView.contentSize = CGSize(width: width, height: contentHeight + padding)
        let gridStart = (width - CGFloat(columns) * cell) / 2
        for (index, button) in optionButtons.enumerated() {
            if isPair {
                let position = index - 1
                button.frame = index == 0
                    ? CGRect(x: (width - cell) / 2, y: 0, width: cell, height: cell)
                    : CGRect(x: gridStart + CGFloat(position % columns) * cell,
                             y: CGFloat(position / columns + 1) * cell, width: cell, height: cell)
            } else {
                button.frame = CGRect(x: gridStart + CGFloat(index) * cell, y: 0, width: cell, height: cell)
            }
        }
    }
}
