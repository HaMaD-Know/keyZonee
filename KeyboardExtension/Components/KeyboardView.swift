import UIKit

/// What the keyboard needs from whoever is showing it: the extension's view controller, or
/// the preview inside the app.
@MainActor
protocol KeyboardViewHost: AnyObject {
    var showsGlobeKey: Bool { get }
    var hasFullAccess: Bool { get }
    /// Connects a button to the system's "next keyboard" behaviour.
    func attachGlobeKey(_ button: UIButton)
    func playClick()
    func dismissKeyboard()
    func keyboardHeightDidChange(_ height: CGFloat)
}

/// The complete keyboard. Owns the typing engine and switches between keys, emoji, emoji
/// search and quick settings. The emoji and settings views are created only when first used.
final class KeyboardView: UIView {
    private enum Mode { case keys, emoji, emojiSearch, quickSettings }

    let engine: TypingEngine
    private weak var host: KeyboardViewHost?
    private let store: SettingsStore
    private let services: KeyboardServices

    private let background = KeyboardBackgroundView()
    private let suggestionBar = SuggestionBarView()
    private let grid = KeyGridView()
    private let callout = KeyCalloutView()
    private let feedback = KeyFeedback()
    private var emojiKeyboard: EmojiKeyboardView?
    private var searchHeader: EmojiSearchHeaderView?
    private var quickSettings: QuickSettingsView?

    /// Emoji search terms are typed into this document instead of the host's.
    private let searchTarget = MemoryTextTarget()
    private lazy var searchEngine: TypingEngine = {
        var settings = KeyboardSettings()
        settings.autocorrection = false
        settings.autoCapitalization = false
        settings.doubleSpacePeriod = false
        return TypingEngine(target: searchTarget, settings: settings,
                            traits: InputTraits(returnKey: .search, capitalization: .none, allowsAutocorrection: false))
    }()

    private var settings: KeyboardSettings
    private var themes: ThemeSelection
    private var traits = InputTraits()
    private var mode = Mode.keys
    private var page = KeyboardPage.letters
    private var formFactor = FormFactor.phonePortrait
    private var drawnFormFactor: FormFactor?
    private var suggestionGeneration = 0
    private var reportedHeight: CGFloat = 0

    /// - Parameter isPreview: draws an opaque background where the system would supply one.
    init(target: TextTarget, store: SettingsStore, services: KeyboardServices, host: KeyboardViewHost, isPreview: Bool = false) {
        self.host = host
        self.store = store
        self.services = services
        settings = store.settings
        themes = store.theme
        engine = TypingEngine(target: target, settings: settings)
        super.init(frame: .zero)
        background.imitatesSystemBackdrop = isPreview
        clipsToBounds = true
        [background, suggestionBar, grid, callout].forEach(addSubview)
        grid.delegate = self
        grid.callout = callout
        host.attachGlobeKey(grid.globeButton)
        engine.isKnownWord = { [services] in services.isKnownWord($0) }
        suggestionBar.onSelect = { [weak self] in self?.accept($0) }
        suggestionBar.onOpenSettings = { [weak self] in self?.setMode(.quickSettings) }
        services.loadLanguage { [weak self] engine in
            guard let self else { return }
            self.engine.suggestionEngine = engine
            self.refreshSuggestions()
        }
        applyPreferences()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("KeyboardView is created in code") }

    // MARK: Updates from the host

    /// Reads preferences again, because the app may have changed them since last time.
    func reloadPreferences() {
        settings = store.settings
        themes = store.theme
        applyPreferences()
    }

    /// Applies preferences directly; used by the live preview while the user edits a theme.
    func apply(settings: KeyboardSettings, themes: ThemeSelection) {
        guard settings != self.settings || themes != self.themes else { return }
        self.settings = settings
        self.themes = themes
        applyPreferences()
    }

    private func applyPreferences() {
        engine.settings = settings
        grid.behaviour = KeyGridView.Behaviour(
            showsPopups: settings.keyPopups, allowsAlternates: settings.longPressAlternates,
            longPressDelay: settings.longPressDelay, allowsSpaceCursor: settings.spaceCursor)
        feedback.configure(settings: settings, isAllowed: host?.hasFullAccess ?? false)
        reportHeightIfNeeded()
        engine.refreshCapitalization()
        refreshAppearance()
        refreshSuggestions()
    }

    /// The host's text field changed or was replaced.
    func update(traits: InputTraits) {
        guard traits != self.traits else { return }
        let isNewField = traits.kind != self.traits.kind || traits.isSecure != self.traits.isSecure
        self.traits = traits
        engine.traits = traits
        if isNewField {
            page = LayoutProvider.initialPage(for: traits)
            if mode == .emojiSearch || mode == .quickSettings { setMode(.keys) }
        }
        refreshAppearance()
        textDidChange()
    }

    /// The text or cursor changed, by this keyboard or by the host.
    func textDidChange() {
        engine.refreshCapitalization()
        refreshKeys()
        refreshSuggestions()
    }

    /// Prepares for a new appearance on screen.
    func prepareToAppear() {
        page = LayoutProvider.initialPage(for: traits)
        engine.reset()
        setMode(.keys)
        reloadPreferences()
    }

    func prepareToDisappear() {
        grid.cancelPresses()
        emojiKeyboard?.prepareToHide()
    }

    /// Releases everything that is not on screen.
    func handleMemoryWarning() {
        services.purgeCaches()
        if mode != .emoji {
            emojiKeyboard?.removeFromSuperview()
            emojiKeyboard = nil
        }
        if mode != .quickSettings {
            quickSettings?.removeFromSuperview()
            quickSettings = nil
        }
        if mode != .emoji, mode != .emojiSearch {
            searchHeader?.removeFromSuperview()
            searchHeader = nil
        }
    }

    // MARK: Layout

    private var barHeight: CGFloat { formFactor.barHeight }
    private var bottomPadding: CGFloat { formFactor == .phoneLandscape ? 2 : 4 }

    var preferredHeight: CGFloat {
        let results = mode == .emojiSearch ? EmojiSearchHeaderView.resultsHeight : 0
        return barHeight + results + formFactor.keyAreaHeight(scale: settings.heightScale) + bottomPadding
    }

    /// The height the keyboard would take at a given width, for hosts that size it themselves.
    func preferredHeight(forWidth width: CGFloat) -> CGFloat {
        formFactor = resolvedFormFactor(width: width)
        return preferredHeight
    }

    private func resolvedFormFactor(width: CGFloat) -> FormFactor {
        FormFactor.resolve(width: width, isPad: traitCollection.userInterfaceIdiom == .pad,
                           isVerticallyCompact: traitCollection.verticalSizeClass == .compact)
    }

    private func reportHeightIfNeeded() {
        guard preferredHeight != reportedHeight, bounds.width > 0 else { return }
        reportedHeight = preferredHeight
        host?.keyboardHeightDidChange(preferredHeight)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0 else { return }
        formFactor = resolvedFormFactor(width: bounds.width)
        let formFactorChanged = formFactor != drawnFormFactor
        drawnFormFactor = formFactor

        background.frame = bounds
        let area = bounds.inset(by: UIEdgeInsets(top: 0, left: safeAreaInsets.left, bottom: 0, right: safeAreaInsets.right))
        let headerHeight = barHeight + (mode == .emojiSearch ? EmojiSearchHeaderView.resultsHeight : 0)
        let header = CGRect(x: area.minX, y: 0, width: area.width, height: min(headerHeight, area.height))
        let body = CGRect(x: area.minX, y: header.maxY, width: area.width,
                          height: max(0, area.height - header.height - bottomPadding))
        suggestionBar.frame = header
        searchHeader?.frame = header
        grid.frame = body
        emojiKeyboard?.frame = body
        quickSettings?.frame = area

        if formFactorChanged { refreshAppearance() }
        reportHeightIfNeeded()
    }

    // MARK: Appearance

    private var activeEngine: TypingEngine { mode == .emojiSearch ? searchEngine : engine }

    private var appearance: KeyAppearance {
        var theme = themes.resolved(isDark: traits.isDark)
        theme.metrics.keySpacing = max(1.5, theme.metrics.keySpacing + settings.keySize.spacingAdjustment)
        let traits = activeEngine.traits
        return KeyAppearance(
            theme: theme, formFactor: formFactor, shift: activeEngine.shift.state, returnKey: traits.returnKey,
            isReturnEnabled: !traits.returnKeyNeedsText || activeEngine.target.hasText)
    }

    private func refreshAppearance() {
        let appearance = self.appearance
        background.apply(appearance.theme)
        suggestionBar.apply(appearance)
        searchHeader?.apply(appearance)
        emojiKeyboard?.apply(appearance)
        refreshKeys(appearance)
        if mode == .quickSettings { refreshQuickSettings() }
    }

    private func refreshKeys(_ appearance: KeyAppearance? = nil) {
        let showsGlobe = host?.showsGlobeKey ?? false
        emojiKeyboard?.categoryBar.showsGlobe = showsGlobe
        let layout = LayoutProvider.layout(formFactor: formFactor, page: page, traits: activeEngine.traits, showsGlobe: showsGlobe)
        grid.apply(layout: layout, appearance: appearance ?? self.appearance)
    }

    // MARK: Modes

    private func setMode(_ newMode: Mode) {
        guard newMode != mode else { return }
        let previous = mode
        mode = newMode
        grid.cancelPresses()
        if previous == .emoji { emojiKeyboard?.prepareToHide() }

        switch newMode {
        case .keys:
            page = LayoutProvider.initialPage(for: traits)
        case .emoji:
            let header = makeSearchHeaderIfNeeded()
            searchTarget.clear()
            header.show(query: "", results: [])
            makeEmojiKeyboardIfNeeded().prepareForDisplay(settings: settings)
        case .emojiSearch:
            page = .letters
            searchTarget.clear()
            updateSearch()
        case .quickSettings:
            _ = makeQuickSettingsIfNeeded()
        }
        searchHeader?.setSearching(newMode == .emojiSearch)
        suggestionBar.isHidden = newMode != .keys
        searchHeader?.isHidden = newMode != .emoji && newMode != .emojiSearch
        grid.isHidden = newMode == .emoji || newMode == .quickSettings
        emojiKeyboard?.isHidden = newMode != .emoji
        quickSettings?.isHidden = newMode != .quickSettings
        bringSubviewToFront(callout)

        refreshAppearance()
        reportHeightIfNeeded()
        setNeedsLayout()
        if window != nil, !UIAccessibility.isReduceMotionEnabled {
            let transition = CATransition()
            transition.type = .fade
            transition.duration = 0.16
            layer.add(transition, forKey: "mode")
        }
        if newMode == .keys { textDidChange() }
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }

    private func makeEmojiKeyboardIfNeeded() -> EmojiKeyboardView {
        if let emojiKeyboard { return emojiKeyboard }
        let view = EmojiKeyboardView(services: services, store: store)
        view.delegate = self
        host?.attachGlobeKey(view.categoryBar.globeButton)
        insertSubview(view, belowSubview: callout)
        emojiKeyboard = view
        return view
    }

    private func makeSearchHeaderIfNeeded() -> EmojiSearchHeaderView {
        if let searchHeader { return searchHeader }
        let view = EmojiSearchHeaderView()
        view.onActivate = { [weak self] in self?.setMode(.emojiSearch) }
        view.onCancel = { [weak self] in self?.setMode(.emoji) }
        view.onChoose = { [weak self] in self?.insertEmoji($0) }
        insertSubview(view, belowSubview: callout)
        searchHeader = view
        return view
    }

    private func makeQuickSettingsIfNeeded() -> QuickSettingsView {
        if let quickSettings { return quickSettings }
        let view = QuickSettingsView()
        view.onClose = { [weak self] in self?.setMode(.keys) }
        view.onChange = { [weak self] settings in
            guard let self else { return }
            self.store.settings = settings
            self.settings = settings
            self.applyPreferences()
        }
        view.onSelectTheme = { [weak self] id in
            guard let self else { return }
            self.themes.themeID = id
            self.store.theme = self.themes
            self.applyPreferences()
        }
        insertSubview(view, belowSubview: callout)
        quickSettings = view
        return view
    }

    private func refreshQuickSettings() {
        quickSettings?.show(settings: settings, themes: themes, appearance: appearance, hasFullAccess: host?.hasFullAccess ?? false)
    }

    // MARK: Suggestions and search

    private func refreshSuggestions() {
        guard mode == .keys else { return }
        suggestionGeneration += 1
        let generation = suggestionGeneration
        guard let request = engine.suggestionRequest(limit: formFactor.isPad ? 5 : 3) else {
            suggestionBar.show([])
            return
        }
        services.suggestions(for: request) { [weak self] suggestions in
            // Skip results that a newer key press has already made obsolete.
            guard let self, generation == self.suggestionGeneration else { return }
            self.suggestionBar.show(suggestions)
        }
    }

    private func accept(_ suggestion: Suggestion) {
        playFeedback()
        engine.accept(suggestion)
        if suggestion.kind == .emoji { record(suggestion.text) }
        textDidChange()
    }

    private func updateSearch() {
        let query = searchTarget.text
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else {
            // Before anything is typed, offer what the user is most likely to want.
            searchHeader?.show(query: query, results: store.favourites.items + store.recents.items)
            return
        }
        services.search(query, limit: 60) { [weak self] results in
            guard let self, self.mode == .emojiSearch, self.searchTarget.text == query else { return }
            self.searchHeader?.show(query: query, results: results)
        }
    }

    private func insertEmoji(_ emoji: String) {
        playFeedback()
        engine.insertEmoji(emoji)
        record(emoji)
    }

    private func record(_ emoji: String) {
        guard settings.recordRecentEmoji, !traits.isSecure else { return }
        var recents = store.recents
        recents.record(emoji)
        store.recents = recents
    }

    private func playFeedback() {
        if settings.sounds { host?.playClick() }
        feedback.play()
    }
}

// MARK: - Keys

extension KeyboardView: KeyGridViewDelegate {
    func keyGrid(_ grid: KeyGridView, didTouch key: KeyDefinition) {
        playFeedback()
    }

    func keyGridDidPressShift(_ grid: KeyGridView) {
        activeEngine.pressShift(at: ProcessInfo.processInfo.systemUptime)
        refreshKeys()
    }

    func keyGridDidReleaseShift(_ grid: KeyGridView) {
        activeEngine.releaseShift()
        refreshKeys()
    }

    func keyGrid(_ grid: KeyGridView, didMoveCursorForward forward: Bool) {
        activeEngine.moveCursor(forward: forward)
    }

    func keyGrid(_ grid: KeyGridView, didTrigger key: KeyDefinition, text: String?, repeatCount: Int) {
        let engine = activeEngine
        switch key.action {
        case .text:
            guard let output = text ?? key.output(uppercase: engine.shift.isUppercase) else { return }
            engine.type(output)
            // An apostrophe is almost always followed by a letter.
            if output == "'", page != .letters, traits.kind == .text { page = .letters }
        case .space:
            engine.typeSpace(at: ProcessInfo.processInfo.systemUptime)
            if page != .letters, LayoutProvider.initialPage(for: engine.traits) == .letters { page = .letters }
        case .tab:
            engine.type("\t")
        case .backspace:
            if repeatCount > 0, repeatCount % 2 == 0, settings.sounds { host?.playClick() }
            engine.backspace(repeatCount: repeatCount)
        case .returnKey:
            if mode == .emojiSearch { return setMode(.emoji) }
            guard appearance.isReturnEnabled else { return }
            engine.typeReturn()
            page = LayoutProvider.initialPage(for: traits)
        case .page(let next):
            page = next
        case .emoji:
            return setMode(.emoji)
        case .capsLock:
            engine.toggleCapsLock()
        case .cursorLeft:
            engine.moveCursor(forward: false)
        case .cursorRight:
            engine.moveCursor(forward: true)
        case .dismiss:
            host?.dismissKeyboard()
        case .shift, .nextKeyboard:
            break
        }
        refreshKeys()
        if mode == .emojiSearch { updateSearch() } else { refreshSuggestions() }
    }
}

// MARK: - Emoji

extension KeyboardView: EmojiKeyboardViewDelegate {
    func emojiKeyboard(_ view: EmojiKeyboardView, didChoose emoji: String) {
        insertEmoji(emoji)
    }

    func emojiKeyboardDidRequestLetters(_ view: EmojiKeyboardView) {
        playFeedback()
        setMode(.keys)
    }

    func emojiKeyboard(_ view: EmojiKeyboardView, didDeleteWithRepeat count: Int) {
        if count == 0 { playFeedback() }
        engine.backspace(repeatCount: count)
    }
}
