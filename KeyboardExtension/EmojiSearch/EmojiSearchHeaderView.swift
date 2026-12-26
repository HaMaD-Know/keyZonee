import UIKit

/// The search field drawn above the emoji, plus a strip of results while searching.
/// A keyboard cannot focus a real text field of its own, so the query is typed with
/// KeyZonee's own keys and shown here.
final class EmojiSearchHeaderView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    static let resultsHeight: CGFloat = 50

    var onActivate: (() -> Void)?
    var onCancel: (() -> Void)?
    var onChoose: ((String) -> Void)?

    private let field = UIControl()
    private let icon = UIImageView(image: UIImage(systemName: "magnifyingglass"))
    private let label = UILabel()
    private let caret = UIView()
    private let cancelButton = UIButton(type: .system)
    private let results: UICollectionView
    private let emptyLabel = UILabel()
    private var emoji: [String] = []
    private var theme: ResolvedTheme?
    private var query = ""
    private(set) var isSearching = false

    override init(frame: CGRect) {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        results = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: frame)
        results.backgroundColor = .clear
        results.showsHorizontalScrollIndicator = false
        results.alwaysBounceHorizontal = true
        results.dataSource = self
        results.delegate = self
        results.register(EmojiCell.self, forCellWithReuseIdentifier: EmojiCell.reuseIdentifier)
        field.layer.cornerCurve = .continuous
        field.layer.cornerRadius = 11
        field.isAccessibilityElement = true
        field.accessibilityTraits = .searchField
        field.accessibilityLabel = "Search emoji"
        field.accessibilityIdentifier = "emoji-search"
        field.addAction(UIAction { [weak self] _ in self?.onActivate?() }, for: .touchUpInside)
        icon.contentMode = .center
        caret.layer.cornerRadius = 1
        label.lineBreakMode = .byTruncatingHead
        cancelButton.setTitle("Done", for: .normal)
        cancelButton.accessibilityIdentifier = "emoji-search-done"
        cancelButton.addAction(UIAction { [weak self] _ in self?.onCancel?() }, for: .touchUpInside)
        emptyLabel.textAlignment = .center
        emptyLabel.text = "No matching emoji"
        [field, cancelButton, results, emptyLabel].forEach(addSubview)
        [icon, label, caret].forEach(field.addSubview)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("EmojiSearchHeaderView is created in code") }

    func apply(_ appearance: KeyAppearance) {
        let theme = appearance.theme
        self.theme = theme
        field.backgroundColor = theme.palette.key.uiColor
        icon.tintColor = theme.palette.secondaryText.uiColor
        caret.backgroundColor = theme.palette.accent.uiColor
        label.font = KeyAppearance.rounded(16, weight: .regular)
        cancelButton.titleLabel?.font = KeyAppearance.rounded(16, weight: .semibold)
        cancelButton.tintColor = theme.backgroundAccent.uiColor
        emptyLabel.font = KeyAppearance.rounded(14, weight: .regular)
        emptyLabel.textColor = theme.backgroundText.withAlpha(0.7).uiColor
        updateLabel()
        results.reloadData()
    }

    func setSearching(_ isSearching: Bool) {
        self.isSearching = isSearching
        caret.layer.removeAllAnimations()
        if isSearching, !UIAccessibility.isReduceMotionEnabled {
            let blink = CAKeyframeAnimation(keyPath: "opacity")
            blink.values = [1, 1, 0, 0]
            blink.keyTimes = [0, 0.5, 0.55, 1]
            blink.duration = 1.1
            blink.repeatCount = .infinity
            caret.layer.add(blink, forKey: "blink")
        }
        updateLabel()
        setNeedsLayout()
    }

    func show(query: String, results emoji: [String]) {
        self.query = query
        self.emoji = emoji
        updateLabel()
        results.reloadData()
        results.setContentOffset(.zero, animated: false)
        setNeedsLayout()
    }

    private func updateLabel() {
        guard let theme else { return }
        label.text = query.isEmpty ? "Search emoji" : query
        label.textColor = (query.isEmpty ? theme.palette.secondaryText : theme.palette.text).uiColor
        field.accessibilityValue = query
        emptyLabel.isHidden = !isSearching || query.isEmpty || !emoji.isEmpty
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let fieldArea = isSearching ? bounds.height - Self.resultsHeight : bounds.height
        cancelButton.isHidden = !isSearching
        results.isHidden = !isSearching
        let cancelWidth: CGFloat = isSearching ? 64 : 0
        cancelButton.frame = CGRect(x: bounds.width - cancelWidth, y: 0, width: cancelWidth, height: fieldArea)
        field.frame = CGRect(x: 8, y: 4, width: bounds.width - 16 - cancelWidth, height: fieldArea - 6)
        icon.frame = CGRect(x: 4, y: 0, width: 32, height: field.bounds.height)
        let maximum = field.bounds.width - 52
        let width = min(label.intrinsicContentSize.width, maximum)
        label.frame = CGRect(x: 38, y: 0, width: width, height: field.bounds.height)
        caret.isHidden = !isSearching
        caret.frame = CGRect(x: query.isEmpty ? 36 : label.frame.maxX + 1, y: field.bounds.height * 0.22,
                             width: 2, height: field.bounds.height * 0.56)
        results.frame = CGRect(x: 4, y: fieldArea, width: bounds.width - 8, height: Self.resultsHeight)
        emptyLabel.frame = results.frame
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { emoji.count }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: EmojiCell.reuseIdentifier, for: indexPath)
        if let cell = cell as? EmojiCell, let theme {
            cell.configure(emoji: emoji[indexPath.item], name: nil, fontSize: 32, showsMarker: false, theme: theme)
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        CGSize(width: 46, height: Self.resultsHeight - 2)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        onChoose?(emoji[indexPath.item])
    }
}
