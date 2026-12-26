import UIKit

/// Adopting `UIInputViewAudioFeedback` is what allows `playInputClick()` to make a sound.
final class ClickableInputView: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}

/// Bridges `UITextDocumentProxy` to the typing engine.
final class DocumentProxyTarget: TextTarget {
    private weak var controller: UIInputViewController?

    init(controller: UIInputViewController) {
        self.controller = controller
    }

    private var proxy: UITextDocumentProxy? { controller?.textDocumentProxy }

    var textBefore: String { proxy?.documentContextBeforeInput ?? "" }
    var textAfter: String { proxy?.documentContextAfterInput ?? "" }
    var hasSelection: Bool { !(proxy?.selectedText ?? "").isEmpty }
    var hasText: Bool { proxy?.hasText ?? false }

    func insert(_ text: String) { proxy?.insertText(text) }
    func deleteBackward() { proxy?.deleteBackward() }
    func moveCursor(by offset: Int) { proxy?.adjustTextPosition(byCharacterOffset: offset) }
}

/// The keyboard extension's entry point.
final class KeyboardViewController: UIInputViewController {
    private var keyboardView: KeyboardView?
    private var heightConstraint: NSLayoutConstraint?
    private let store = SettingsStore.standard

    override func loadView() {
        let input = ClickableInputView(frame: CGRect(x: 0, y: 0, width: 320, height: 260), inputViewStyle: .keyboard)
        input.allowsSelfSizing = true
        view = input
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let keyboard = KeyboardView(target: DocumentProxyTarget(controller: self), store: store,
                                    services: .shared, host: self)
        keyboard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(keyboard)
        NSLayoutConstraint.activate([
            keyboard.topAnchor.constraint(equalTo: view.topAnchor),
            keyboard.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            keyboard.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            keyboard.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        keyboardView = keyboard
        setHeight(keyboard.preferredHeight)

        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in self.updateTraits() }
        requestSupplementaryLexicon { lexicon in
            let entries = Dictionary(lexicon.entries.map { ($0.userInput, $0.documentText) }, uniquingKeysWith: { first, _ in first })
            DispatchQueue.main.async {
                KeyboardServices.shared.loadLanguage { $0.autocorrector.setSupplementaryEntries(entries) }
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateTraits()
        keyboardView?.prepareToAppear()
        if hasFullAccess { store.recordHeartbeat() }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // System edge gestures otherwise hold back touches on the outermost keys.
        view.window?.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        keyboardView?.prepareToDisappear()
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        keyboardView?.handleMemoryWarning()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        updateTraits()
        keyboardView?.textDidChange()
    }

    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        keyboardView?.textDidChange()
    }

    private func updateTraits() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        keyboardView?.update(traits: InputTraits(proxy: textDocumentProxy, isInterfaceDark: isDark))
    }

    private func setHeight(_ height: CGFloat) {
        if let heightConstraint {
            heightConstraint.constant = height
            return
        }
        let constraint = view.heightAnchor.constraint(equalToConstant: height)
        // Slightly below required, so the system can still impose its own size.
        constraint.priority = UILayoutPriority(999)
        constraint.isActive = true
        heightConstraint = constraint
    }
}

extension KeyboardViewController: KeyboardViewHost {
    var showsGlobeKey: Bool { needsInputModeSwitchKey }

    func attachGlobeKey(_ button: UIButton) {
        button.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
    }

    func playClick() { UIDevice.current.playInputClick() }

    func keyboardHeightDidChange(_ height: CGFloat) { setHeight(height) }
}

extension InputTraits {
    @MainActor
    init(proxy: UITextDocumentProxy, isInterfaceDark: Bool) {
        self.init()
        kind = switch proxy.keyboardType ?? .default {
        case .emailAddress: .email
        case .URL: .url
        case .webSearch: .webSearch
        case .twitter: .social
        case .numberPad, .phonePad, .asciiCapableNumberPad: .numberPad
        case .decimalPad: .decimalPad
        case .numbersAndPunctuation: .numbersAndPunctuation
        default: .text
        }
        returnKey = switch proxy.returnKeyType ?? .default {
        case .go: .go
        case .google, .yahoo, .search: .search
        case .join: .join
        case .next: .next
        case .route: .route
        case .send: .send
        case .done: .done
        case .emergencyCall: .emergencyCall
        case .continue: .continueKey
        default: .newline
        }
        capitalization = switch proxy.autocapitalizationType ?? .sentences {
        case .none: .none
        case .words: .words
        case .allCharacters: .allCharacters
        default: .sentences
        }
        allowsAutocorrection = proxy.autocorrectionType != .no
        returnKeyNeedsText = proxy.enablesReturnKeyAutomatically ?? false
        isDark = isInterfaceDark || proxy.keyboardAppearance == .dark
        isSecure = (proxy.isSecureTextEntry ?? false) || Self.isSensitive(proxy.textContentType ?? nil)
    }

    /// Contents that must never influence suggestions, even in fields that are not masked.
    private static func isSensitive(_ type: UITextContentType?) -> Bool {
        guard let type else { return false }
        return [.password, .newPassword, .oneTimeCode, .username, .creditCardNumber].contains(type)
    }
}
