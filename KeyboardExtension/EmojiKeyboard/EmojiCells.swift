import UIKit

final class EmojiCell: UICollectionViewCell {
    static let reuseIdentifier = "emoji"
    private let label = UILabel()
    private let marker = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.25
        label.baselineAdjustment = .alignCenters
        marker.layer.cornerRadius = 2
        contentView.addSubview(label)
        contentView.addSubview(marker)
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
        layer.cornerCurve = .continuous
        layer.cornerRadius = 10
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("EmojiCell is created in code") }

    /// - Parameter showsMarker: a dot telling the user that a long press offers variations.
    func configure(emoji: String, name: String?, fontSize: CGFloat, showsMarker: Bool, theme: ResolvedTheme) {
        label.text = emoji
        label.font = .systemFont(ofSize: fontSize)
        marker.isHidden = !showsMarker
        marker.backgroundColor = theme.backgroundText.withAlpha(0.35).uiColor
        highlightColor = theme.palette.key.uiColor
        accessibilityLabel = name ?? emoji
        accessibilityIdentifier = "emoji-\(emoji)"
        accessibilityHint = "Touch and hold for options"
    }

    private var highlightColor = UIColor.clear

    override var isHighlighted: Bool {
        didSet {
            guard isHighlighted != oldValue else { return }
            backgroundColor = isHighlighted ? highlightColor : .clear
            guard !UIAccessibility.isReduceMotionEnabled else { return }
            UIView.animate(withDuration: 0.2, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0,
                           options: [.allowUserInteraction, .beginFromCurrentState]) {
                self.label.transform = self.isHighlighted ? CGAffineTransform(scaleX: 1.2, y: 1.2) : .identity
            }
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        label.transform = .identity
        backgroundColor = .clear
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.bounds = CGRect(origin: .zero, size: bounds.size)
        label.center = CGPoint(x: bounds.midX, y: bounds.midY)
        marker.frame = CGRect(x: bounds.maxX - 8, y: bounds.maxY - 8, width: 4, height: 4)
    }
}

/// One emoji ready for display, with the user's preferred variant already chosen.
struct DisplayedEmoji: Hashable {
    let emoji: String
    let name: String?
    let hasVariants: Bool
}

/// A full category as one page of the emoji keyboard. Pages are recycled while swiping.
final class EmojiPageCell: UICollectionViewCell, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    static let reuseIdentifier = "page"

    var onSelect: ((String) -> Void)?
    var onLongPress: ((DisplayedEmoji) -> Void)?

    private let grid: UICollectionView
    private let flowLayout = UICollectionViewFlowLayout()
    private let titleLabel = UILabel()
    private let emptyLabel = UILabel()
    private var items: [DisplayedEmoji] = []
    private var theme: ResolvedTheme?
    private var cellSize = CGSize(width: 44, height: 44)
    private(set) var category: EmojiCategory?

    override init(frame: CGRect) {
        flowLayout.minimumLineSpacing = 0
        flowLayout.minimumInteritemSpacing = 0
        grid = UICollectionView(frame: .zero, collectionViewLayout: flowLayout)
        super.init(frame: frame)
        grid.backgroundColor = .clear
        grid.alwaysBounceVertical = true
        grid.showsVerticalScrollIndicator = false
        grid.dataSource = self
        grid.delegate = self
        grid.register(EmojiCell.self, forCellWithReuseIdentifier: EmojiCell.reuseIdentifier)
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(longPressed))
        longPress.minimumPressDuration = 0.35
        grid.addGestureRecognizer(longPress)
        titleLabel.accessibilityTraits = .header
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        [grid, titleLabel, emptyLabel].forEach(contentView.addSubview)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("EmojiPageCell is created in code") }

    func configure(category: EmojiCategory, items: [DisplayedEmoji], cellSize: CGFloat, theme: ResolvedTheme) {
        self.category = category
        self.items = items
        self.theme = theme
        self.cellSize = CGSize(width: cellSize, height: cellSize)
        titleLabel.text = category.title
        titleLabel.font = KeyAppearance.rounded(13, weight: .semibold)
        titleLabel.textColor = theme.backgroundText.withAlpha(0.7).uiColor
        emptyLabel.isHidden = !items.isEmpty
        emptyLabel.font = KeyAppearance.rounded(15, weight: .regular)
        emptyLabel.textColor = theme.backgroundText.withAlpha(0.7).uiColor
        emptyLabel.text = switch category {
        case .recents: "Emoji you use will appear here."
        case .favourites: "Touch and hold any emoji to add it to your favourites."
        default: nil
        }
        grid.reloadData()
        grid.setContentOffset(.zero, animated: false)
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let titleHeight: CGFloat = 24
        titleLabel.frame = CGRect(x: 14, y: 0, width: bounds.width - 28, height: titleHeight)
        let area = CGRect(x: 6, y: titleHeight, width: bounds.width - 12, height: bounds.height - titleHeight)
        emptyLabel.frame = area.insetBy(dx: 24, dy: 0)
        guard grid.frame != area else { return }
        grid.frame = area
        flowLayout.invalidateLayout()
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { items.count }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: EmojiCell.reuseIdentifier, for: indexPath)
        if let cell = cell as? EmojiCell, let theme {
            let item = items[indexPath.item]
            cell.configure(emoji: item.emoji, name: item.name, fontSize: cellSize.width * 0.7,
                           showsMarker: item.hasVariants, theme: theme)
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        // Fill the width exactly with as many columns as fit.
        let columns = max(1, (collectionView.bounds.width / cellSize.width).rounded(.down))
        return CGSize(width: (collectionView.bounds.width / columns).rounded(.down), height: cellSize.height)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: false)
        onSelect?(items[indexPath.item].emoji)
    }

    @objc private func longPressed(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let path = grid.indexPathForItem(at: gesture.location(in: grid)) else { return }
        onLongPress?(items[path.item])
    }
}
