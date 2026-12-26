import SwiftUI

/// Real text fields for trying the keyboard, with a speed test. Nothing typed here is stored.
struct TypingTestView: View {
    private static let prompts = [
        "The quick brown fox jumps over the lazy dog while the sun sets.",
        "Good keyboards feel invisible, so your thoughts reach the page first.",
        "Pack a warm jacket, two books and a map before the train leaves.",
        "Small daily habits often matter more than one great effort."
    ]

    @State private var promptIndex = 0
    @State private var typed = ""
    @State private var startedAt: Date?
    @State private var score: TypingScore?
    @State private var email = ""
    @State private var address = ""
    @State private var number = ""
    @State private var search = ""
    @FocusState private var isTesting: Bool

    private var prompt: String { Self.prompts[promptIndex] }

    var body: some View {
        Form {
            Section {
                Text(prompt).font(.title3)
                TextField("Start typing to begin", text: $typed, axis: .vertical)
                    .lineLimit(3...6)
                    .focused($isTesting)
                    .accessibilityIdentifier("typing-field")
                if let score {
                    HStack {
                        result("\(score.wordsPerMinute)", "words per minute")
                        Divider()
                        result(score.accuracy.formatted(.percent.precision(.fractionLength(0))), "accuracy")
                    }
                    .accessibilityIdentifier("typing-result")
                }
                HStack {
                    Button("Finish") { finish() }.disabled(startedAt == nil || score != nil)
                    Spacer()
                    Button("New text") { restart() }
                }
                .buttonStyle(.borderless)
            } header: {
                Text("Speed test")
            } footer: {
                Text("Switch to KeyZonee with the globe key. What you type stays on this screen and is never saved.")
            }

            Section("Other kinds of fields") {
                TextField("Email address", text: $email)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    .accessibilityIdentifier("email-field")
                TextField("Web address", text: $address)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .accessibilityIdentifier("url-field")
                TextField("Amount", text: $number)
                    .keyboardType(.decimalPad)
                    .accessibilityIdentifier("number-field")
                TextField("Search", text: $search)
                    .submitLabel(.search)
                    .accessibilityIdentifier("search-field")
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Typing test")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: typed) { _, text in
            guard score == nil, !text.isEmpty else { return }
            if startedAt == nil { startedAt = .now }
            if text.count >= prompt.count, text.hasSuffix(String(prompt.suffix(1))) { finish() }
        }
    }

    private func result(_ value: String, _ label: String) -> some View {
        VStack {
            Text(value).font(.system(.title, design: .rounded, weight: .bold)).foregroundStyle(Brand.gradient)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func finish() {
        guard let startedAt else { return }
        score = TypingScore(prompt: prompt, typed: typed, seconds: Date.now.timeIntervalSince(startedAt))
    }

    private func restart() {
        promptIndex = (promptIndex + 1) % Self.prompts.count
        typed = ""
        startedAt = nil
        score = nil
        isTesting = true
    }
}
