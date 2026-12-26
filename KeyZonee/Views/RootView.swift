import SwiftUI

struct RootView: View {
    enum Tab: Hashable { case home, themes, emoji, keyboard, about }

    @State private var tab = Tab.home

    var body: some View {
        TabView(selection: $tab) {
            HomeView(openThemes: { tab = .themes })
                .tabItem { Label("Home", systemImage: "house") }
                .tag(Tab.home)
            ThemesView()
                .tabItem { Label("Themes", systemImage: "paintpalette") }
                .tag(Tab.themes)
            EmojiSettingsView()
                .tabItem { Label("Emoji", systemImage: "face.smiling") }
                .tag(Tab.emoji)
            KeyboardSettingsView()
                .tabItem { Label("Keyboard", systemImage: "keyboard") }
                .tag(Tab.keyboard)
            AboutView()
                .tabItem { Label("About", systemImage: "info.circle") }
                .tag(Tab.about)
        }
    }
}

/// Explains why a change made here might not show up on the keyboard.
struct SharingNotice: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if !model.sharesSettingsWithKeyboard {
            Label {
                Text("This copy of KeyZonee was signed without its App Group, so the keyboard cannot see changes made in the app. Use the settings button on the keyboard itself instead.")
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
            .font(.footnote)
            .accessibilityIdentifier("sharing-notice")
        }
    }
}
