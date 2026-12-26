import SwiftUI
import UIKit

/// The real keyboard, running inside the app and typing into an in-memory document.
/// It keeps no recents and cannot change the user's saved settings.
struct KeyboardPreview: UIViewRepresentable {
    let settings: KeyboardSettings
    let themes: ThemeSelection
    let target: MemoryTextTarget
    @Environment(\.colorScheme) private var colorScheme

    func makeCoordinator() -> Host { Host() }

    func makeUIView(context: Context) -> KeyboardView {
        let store = SettingsStore(local: MemoryBackend(), shared: nil)
        store.settings = settings
        store.theme = themes
        let view = KeyboardView(target: target, store: store, services: .shared, host: context.coordinator, isPreview: true)
        view.layer.cornerRadius = 20
        view.layer.cornerCurve = .continuous
        context.coordinator.view = view
        return view
    }

    func updateUIView(_ view: KeyboardView, context: Context) {
        view.apply(settings: settings, themes: themes)
        view.update(traits: InputTraits(isDark: colorScheme == .dark))
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: KeyboardView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        return CGSize(width: width, height: uiView.preferredHeight(forWidth: width))
    }

    @MainActor
    final class Host: KeyboardViewHost {
        weak var view: KeyboardView?

        // The app has no other keyboard to switch to, and may always use haptics.
        let showsGlobeKey = false
        let hasFullAccess = true

        func attachGlobeKey(_ button: UIButton) {}
        func playClick() {}
        func dismissKeyboard() {}
        func keyboardHeightDidChange(_ height: CGFloat) { view?.invalidateIntrinsicContentSize() }
    }
}

/// A line of text and the keyboard that types into it.
struct InteractivePreview: View {
    let settings: KeyboardSettings
    let themes: ThemeSelection
    @State private var target = MemoryTextTarget()
    @State private var text = ""

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(text.isEmpty ? "Tap the keys to try KeyZonee" : text)
                    .foregroundStyle(text.isEmpty ? .secondary : .primary)
                    .lineLimit(2)
                    .truncationMode(.head)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("preview-text")
                if !text.isEmpty {
                    Button("Clear", systemImage: "xmark.circle.fill") { target.clear() }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 14, style: .continuous))
            KeyboardPreview(settings: settings, themes: themes, target: target)
        }
        .onAppear { target.onChange = { text = target.text } }
    }
}
