import Foundation

/// Builds the key arrangement for a form factor, page and text field.
enum LayoutProvider {
    static func layout(formFactor: FormFactor, page: KeyboardPage, traits: InputTraits, showsGlobe: Bool) -> KeyboardLayout {
        if page == .numberPad { return numberPad(traits: traits, showsGlobe: showsGlobe) }
        switch formFactor {
        case .phonePortrait, .phoneLandscape:
            return phone(page: page, traits: traits, showsGlobe: showsGlobe, isLandscape: formFactor == .phoneLandscape)
        case .padRegular:
            return padRegular(page: page, traits: traits, showsGlobe: showsGlobe)
        case .padWide:
            return padWide(page: page, traits: traits, showsGlobe: showsGlobe)
        }
    }

    /// The page to open for a text field.
    static func initialPage(for traits: InputTraits) -> KeyboardPage {
        switch traits.kind {
        case .numberPad, .decimalPad: return .numberPad
        case .numbersAndPunctuation: return .numbers
        case .text, .email, .url, .webSearch, .social: return .letters
        }
    }

    // MARK: Building blocks

    private static func characters(_ text: String) -> [KeyDefinition] {
        text.map { .text(String($0)) }
    }

    private static func characters(_ text: String, secondary: String) -> [KeyDefinition] {
        zip(text, secondary).map { .text(String($0), secondary: String($1)) }
    }

    private static func backspace(_ width: KeyDefinition.Width) -> KeyDefinition {
        KeyDefinition("backspace", .backspace, width: width)
    }

    private static func returnKey(_ width: KeyDefinition.Width) -> KeyDefinition {
        KeyDefinition("return", .returnKey, width: width)
    }

    private static func page(_ page: KeyboardPage, id: String = "page", _ width: KeyDefinition.Width) -> KeyDefinition {
        KeyDefinition(id, .page(page), width: width)
    }

    private static let space = KeyDefinition("space", .space, width: .flexible)

    /// Extra keys beside the space bar that suit the field, such as "@" for email addresses.
    private static func contextKeys(for traits: InputTraits) -> (before: [KeyDefinition], after: [KeyDefinition]) {
        switch traits.kind {
        case .email: return ([], [.text("@"), .text(".")])
        case .url: return ([.text("/")], [.text("."), .text(".com", width: .columns(1.25))])
        case .webSearch: return ([], [.text(".")])
        case .social: return ([.text("@")], [.text("#")])
        case .text, .numberPad, .decimalPad, .numbersAndPunctuation: return ([], [])
        }
    }

    // MARK: Phone

    private static func phone(page current: KeyboardPage, traits: InputTraits, showsGlobe: Bool, isLandscape: Bool) -> KeyboardLayout {
        var rows: [[KeyDefinition]]
        switch current {
        case .letters, .numberPad:
            rows = [
                characters("qwertyuiop"),
                characters("asdfghjkl"),
                [KeyDefinition("shift", .shift, width: .columns(1.5))] + characters("zxcvbnm")
                    + [backspace(.columns(1.5))]
            ]
        case .numbers, .symbols:
            let isNumbers = current == .numbers
            let punctuation = [".", ",", "?", "!", "'"].map { KeyDefinition.text($0, width: .columns(1.4)) }
            rows = [
                characters(isNumbers ? "1234567890" : "[]{}#%^*+="),
                characters(isNumbers ? "-/:;()$&@\"" : "_\\|~<>€£¥•"),
                [page(isNumbers ? .symbols : .numbers, id: "more", .columns(1.5))] + punctuation
                    + [backspace(.columns(1.5))]
            ]
        }
        let context = current == .letters ? contextKeys(for: traits) : ([], [])
        let isCrowded = !context.0.isEmpty || !context.1.isEmpty
        var bottom = [page(current == .letters ? .numbers : .letters, .columns(isCrowded ? 1.2 : 1.25))]
        if showsGlobe { bottom.append(KeyDefinition("globe", .nextKeyboard, width: .columns(isCrowded ? 1.1 : 1.25))) }
        bottom.append(KeyDefinition("emoji", .emoji, width: .columns(isCrowded ? 1.1 : 1.25)))
        let showsCursorKeys = isLandscape && !isCrowded
        if showsCursorKeys { bottom.append(KeyDefinition("left", .cursorLeft)) }
        bottom += context.0 + [space] + context.1
        if showsCursorKeys { bottom.append(KeyDefinition("right", .cursorRight)) }
        bottom.append(returnKey(.columns(isCrowded ? 1.9 : 2.25)))
        rows.append(bottom)
        return KeyboardLayout(rows: rows, columns: 10)
    }

    // MARK: iPad

    /// - Parameters:
    ///   - rows: the rows above, whose keys are not repeated.
    ///   - isWide: whether there is room for the field's extra keys and the cursor keys together.
    private static func padBottomRow(below rows: [[KeyDefinition]], page current: KeyboardPage, traits: InputTraits,
                                     showsGlobe: Bool, isWide: Bool) -> [KeyDefinition] {
        let toggle: KeyboardPage = current == .letters ? .numbers : .letters
        let existing = Set(rows.joined().map(\.id))
        var context = current == .letters ? contextKeys(for: traits) : ([], [])
        context.0.removeAll { existing.contains($0.id) }
        context.1.removeAll { existing.contains($0.id) }
        var row = [page(toggle, .columns(1.2))]
        if showsGlobe { row.append(KeyDefinition("globe", .nextKeyboard)) }
        row.append(KeyDefinition("emoji", .emoji))
        row += context.0 + [space] + context.1
        if isWide || (context.0.isEmpty && context.1.isEmpty) {
            row += [
                KeyDefinition("left", .cursorLeft),
                KeyDefinition("right", .cursorRight),
                page(toggle, id: "page-right", .columns(1.2))
            ]
        }
        row.append(KeyDefinition("dismiss", .dismiss, width: .columns(1.2)))
        return row
    }

    private static func padRegular(page current: KeyboardPage, traits: InputTraits, showsGlobe: Bool) -> KeyboardLayout {
        var rows: [[KeyDefinition]]
        switch current {
        case .letters, .numberPad:
            rows = [
                characters("qwertyuiop", secondary: "1234567890") + [backspace(.columns(1))],
                characters("asdfghjkl", secondary: "@#$&*()'\"") + [returnKey(.columns(1.6))],
                [KeyDefinition("shift", .shift)] + characters("zxcvbnm", secondary: "%-+=/;:")
                    + [.text(",", secondary: "!"), .text(".", secondary: "?"), KeyDefinition("shift-right", .shift)]
            ]
        case .numbers:
            rows = [
                characters("1234567890") + [backspace(.columns(1))],
                characters("@#$&*()'\"") + [returnKey(.columns(1.6))],
                [page(.symbols, id: "more", .columns(1))] + characters("%-+=/;:")
                    + [.text(",", secondary: "!"), .text(".", secondary: "?"),
                       page(.symbols, id: "more-right", .columns(1))]
            ]
        case .symbols:
            rows = [
                characters("1234567890") + [backspace(.columns(1))],
                characters("€£¥_^[]{}") + [returnKey(.columns(1.6))],
                [page(.numbers, id: "more", .columns(1))] + characters("§|~…\\<>")
                    + [.text("!"), .text("?"), page(.numbers, id: "more-right", .columns(1))]
            ]
        }
        rows.append(padBottomRow(below: rows, page: current, traits: traits, showsGlobe: showsGlobe, isWide: false))
        return KeyboardLayout(rows: rows, columns: 11)
    }

    private static func padWide(page current: KeyboardPage, traits: InputTraits, showsGlobe: Bool) -> KeyboardLayout {
        var rows: [[KeyDefinition]]
        let tab = KeyDefinition("tab", .tab, width: .columns(1.5))
        if current == .letters || current == .numberPad {
            rows = [
                characters("`1234567890-=", secondary: "~!@#$%^&*()_+") + [backspace(.flexible)],
                [tab] + characters("qwertyuiop") + characters("[]\\", secondary: "{}|"),
                [KeyDefinition("caps", .capsLock, width: .columns(1.75))] + characters("asdfghjkl")
                    + characters(";'", secondary: ":\"") + [returnKey(.flexible)],
                [KeyDefinition("shift", .shift, width: .columns(2.25))] + characters("zxcvbnm")
                    + characters(",./", secondary: "<>?") + [KeyDefinition("shift-right", .shift, width: .flexible)]
            ]
        } else {
            rows = [
                characters("`1234567890<>") + [backspace(.flexible)],
                [tab] + characters("[]{}#%^*+=\\|~"),
                [.text("€", width: .columns(1.75))] + characters("-/:;()$&@£¥") + [returnKey(.flexible)],
                [.text("_", width: .columns(2.25))] + characters(".,?!'\"…•§°") + [.text("–", width: .flexible)]
            ]
        }
        rows.append(padBottomRow(below: rows, page: current, traits: traits, showsGlobe: showsGlobe, isWide: true))
        return KeyboardLayout(rows: rows, columns: 14.5)
    }

    // MARK: Number pad

    private static func numberPad(traits: InputTraits, showsGlobe: Bool) -> KeyboardLayout {
        let separator = Locale.current.decimalSeparator ?? "."
        let corner = showsGlobe ? KeyDefinition("globe", .nextKeyboard) : .text("-")
        return KeyboardLayout(rows: [
            characters("123") + [backspace(.columns(1))],
            characters("456") + [.text(separator)],
            characters("789") + [page(.letters, .columns(1))],
            [corner, .text("0"), .text(separator == "," ? "." : ","), returnKey(.columns(1))]
        ], columns: 4)
    }
}
