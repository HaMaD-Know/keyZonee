import SwiftUI

struct ThemesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    SharingNotice()
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 158), spacing: 16)], spacing: 18) {
                        ForEach(KeyboardTheme.all) { card(for: $0) }
                    }
                    NavigationLink {
                        ThemeEditorView(theme: model.themes.theme)
                    } label: {
                        Label("Customise \(model.themes.theme.name)", systemImage: "slider.horizontal.3")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("customise-theme")
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Live preview").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
                        InteractivePreview(settings: model.settings, themes: model.themes)
                    }
                }
                .padding(16)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Themes")
        }
    }

    private func card(for theme: KeyboardTheme) -> some View {
        let isSelected = model.themes.themeID == theme.id
        return Button {
            withAnimation(.snappy) { model.themes.themeID = theme.id }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ThemeThumbnail(theme: model.themes.resolved(theme, isDark: colorScheme == .dark))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(isSelected ? AnyShapeStyle(Brand.gradient) : AnyShapeStyle(.quaternary),
                                          lineWidth: isSelected ? 3 : 1)
                    }
                HStack {
                    Text(theme.name).font(.subheadline.weight(.medium))
                    if model.themes.customizations[theme.id] != nil {
                        Image(systemName: "pencil.circle").foregroundStyle(.secondary).accessibilityLabel("Customised")
                    }
                    Spacer()
                    if isSelected { Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.accent) }
                }
                .padding(.horizontal, 4)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(theme.name) theme")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("theme-card-\(theme.id)")
    }
}
