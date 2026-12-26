import UIKit

@MainActor
protocol EmojiKeyboardViewDelegate: AnyObject {
    func emojiKeyboard(_ view: EmojiKeyboardView, didChoose emoji: String)
    func emojiKeyboardDidRequestLetters(_ view: EmojiKeyboardView)
    func emojiKeyboard(_ view: EmojiKeyboardView, didDeleteWithRepeat count: Int)
}

/// Swipeable emoji categories. Each category is read from disk only when its page appears.
final class EmojiKeyboardView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    weak var delegate: EmojiKeyboardViewDelegate?
    let categoryBar = EmojiCategoryBar()

    private let services: KeyboardServices
    private let store: SettingsStore
    private let categories = EmojiCategory.allCases
    private let pages: UICollectionView
    private let pageLayout = UICollectionViewFlowLayout()
    private let optionsView = EmojiOptionsView()

    private var theme: ResolvedTheme?
    private var formFactor = FormFactor.phonePortrait
    private var current = EmojiCategory.smileys
    private var preferredTone = SkinTone.none
    private var variants = EmojiVariantChoices()
    private var favourites = FavouriteEmoji()
    private var recents = RecentEmoji()
    private var laidOutSize = CGSize.zero

    init(services: KeyboardServices, store: SettingsStore) {
        self.services = services
        self.store = store
        pageLayout.scrollDirection = .horizontal
        pageLayout.minimumLineSpacing = 0
        pageLayout.minimumInteritemSpacing = 0
        pages = UICollectionView(frame: .zero, collectionViewLayout: pageLayout)
        super.init(frame: .zero)
        pages.isPagingEnabled = true
        pages.showsHorizontalScrollIndicator = false
        pages.backgroundColor = .clear
        pages.dataSource = self
        pages.delegate = self
        pages.register(EmojiPageCell.self, forCellWithReuseIdentifier: EmojiPageCell.reuseIdentifier)
        optionsView.isHidden = true
        [pages, categoryBar, optionsView].forEach(addSubview)

        categoryBar.onSelect = { [weak self] in self?.show($0, animated: true) }
        categoryBar.onLetters = { [weak self] in
            guard let self else { return }
            self.delegate?.emojiKeyboardDidRequestLetters(self)
        }
        categoryBar.onDelete = { [weak self] count in
            guard let self else { return }
            self.delegate?.emojiKeyboard(self, didDeleteWithRepeat: count)
        }
        optionsView.onDismiss = { [weak self] in self?.hideOptions() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("EmojiKeyboardView is created in code") }

    func apply(_ appearance: KeyAppearance) {
        guard appearance.theme != theme || appearance.formFactor != formFactor else { return }
        theme = appearance.theme
        formFactor = appearance.formFactor
        categoryBar.apply(appearance.theme)
        pages.reloadData()
    }

    /// Call each time the emoji keyboard opens. Recents are captured here so that cells do not
    /// jump around while someone types several emoji from the recents page.
    func prepareForDisplay(settings: KeyboardSettings) {
        preferredTone = settings.preferredSkinTone
        reloadCollections()
        current = recents.items.isEmpty ? .smileys : .recents
        hideOptions()
        pages.reloadData()
        laidOutSize = .zero
        setNeedsLayout()
    }

    func prepareToHide() {
        categoryBar.stopDeleting()
        hideOptions()
    }

    private func reloadCollections() {
        recents = store.recents
        favourites = store.favourites
        variants = store.variants
    }

    // MARK: Content

    private func displayedItems(in category: EmojiCategory) -> [DisplayedEmoji] {
        switch category {
        case .recents:
            return recents.items.map { DisplayedEmoji(emoji: $0, name: nil, hasVariants: false) }
        case .favourites:
            return favourites.items.map { DisplayedEmoji(emoji: $0, name: nil, hasVariants: false) }
        default:
            return services.catalog.items(in: category).map { item in
                DisplayedEmoji(emoji: displayedVariant(of: item), name: item.name, hasVariants: item.hasVariants)
            }
        }
    }

    /// The variant chosen last time wins over the general skin tone preference.
    private func displayedVariant(of item: EmojiItem) -> String {
        guard item.hasVariants else { return item.emoji }
        if let choice = variants.choice(for: item.emoji), choice == item.emoji || item.variants.contains(choice) {
            return choice
        }
        return item.variant(for: preferredTone)
    }

    private var cellSize: CGFloat {
        switch formFactor {
        case .phonePortrait: return 46
        case .phoneLandscape: return 44
        case .padRegular: return 58
        case .padWide: return 60
        }
    }

    private func show(_ category: EmojiCategory, animated: Bool) {
        current = category
        categoryBar.select(category, animated: animated)
        guard let index = categories.firstIndex(of: category), pages.bounds.width > 0 else { return }
        pages.setContentOffset(CGPoint(x: CGFloat(index) * pages.bounds.width, y: 0), animated: false)
        guard animated, !UIAccessibility.isReduceMotionEnabled else { return }
        let transition = CATransition()
        transition.type = .fade
        transition.duration = 0.18
        pages.layer.add(transition, forKey: "category")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let barHeight = max(38, min(46, bounds.height * 0.18))
        categoryBar.frame = CGRect(x: 0, y: bounds.height - barHeight, width: bounds.width, height: barHeight)
        optionsView.frame = bounds
        guard bounds.size != laidOutSize else { return }
        laidOutSize = bounds.size
        pages.frame = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height - barHeight)
        pageLayout.itemSize = pages.bounds.size
        pageLayout.invalidateLayout()
        pages.layoutIfNeeded()
        categoryBar.layoutIfNeeded()
        show(current, animated: false)
    }

    // MARK: Pages

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        theme == nil ? 0 : categories.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: EmojiPageCell.reuseIdentifier, for: indexPath)
        guard let page = cell as? EmojiPageCell, let theme else { return cell }
        let category = categories[indexPath.item]
        page.configure(category: category, items: displayedItems(in: category), cellSize: cellSize, theme: theme)
        page.onSelect = { [weak self] emoji in
            guard let self else { return }
            self.delegate?.emojiKeyboard(self, didChoose: emoji)
        }
        page.onLongPress = { [weak self] in self?.showOptions(for: $0) }
        return page
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView === pages, scrollView.isDragging || scrollView.isDecelerating, scrollView.bounds.width > 0 else { return }
        let index = Int((scrollView.contentOffset.x / scrollView.bounds.width).rounded())
        guard categories.indices.contains(index), categories[index] != current else { return }
        current = categories[index]
        categoryBar.select(current, animated: true)
    }

    // MARK: Options

    private func showOptions(for displayed: DisplayedEmoji) {
        guard let theme else { return }
        let emoji = displayed.emoji
        let item = services.catalog.item(for: emoji)
        optionsView.isHidden = false
        bringSubviewToFront(optionsView)
        optionsView.show(emoji: emoji, item: item, isFavourite: favourites.contains(emoji), theme: theme)
        optionsView.onChoose = { [weak self] variant in
            guard let self else { return }
            if let item, item.hasVariants {
                self.variants.setChoice(variant, for: item.emoji)
                self.store.variants = self.variants
                self.reloadVisiblePages()
            }
            self.hideOptions()
            self.delegate?.emojiKeyboard(self, didChoose: variant)
        }
        optionsView.onToggleFavourite = { [weak self] in
            guard let self else { return }
            self.favourites.toggle(emoji)
            self.store.favourites = self.favourites
            self.optionsView.setFavourite(self.favourites.contains(emoji), theme: theme)
            if self.current == .favourites { self.reloadVisiblePages() }
        }
    }

    private func reloadVisiblePages() {
        UIView.performWithoutAnimation { pages.reloadItems(at: pages.indexPathsForVisibleItems) }
    }

    private func hideOptions() {
        optionsView.isHidden = true
        optionsView.onChoose = nil
        optionsView.onToggleFavourite = nil
    }
}
