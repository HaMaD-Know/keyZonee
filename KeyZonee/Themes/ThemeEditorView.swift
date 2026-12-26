import SwiftUI

/// Edits the customisation layered on top of one built-in theme, with the real keyboard as preview.
struct ThemeEditorView: View {
    let theme: KeyboardTheme
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @State private var target = MemoryTextTarget()

    private var customization: ThemeCustomization { model.themes.customizations[theme.id] ?? ThemeCustomization() }
    private var resolved: ResolvedTheme { model.themes.resolved(theme, isDark: colorScheme == .dark) }

    var body: some View {
        VStack(spacing: 0) {
            KeyboardPreview(settings: model.settings, themes: model.themes, target: target)
                .frame(maxWidth: 700)
                .padding(12)
            Form {
                Section {
                    color("Background", \.background, resolved.opaqueBackground, supportsOpacity: false)
                    color("Letter keys", \.key, resolved.palette.key)
                    color("Control keys", \.specialKey, resolved.palette.specialKey)
                    color("Key text", \.text, resolved.palette.text, supportsOpacity: false)
                    color("Accent", \.accent, resolved.palette.accent, supportsOpacity: false)
                } header: {
                    Text("Colours")
                } footer: {
                    Text("If text would be hard to read on a colour you choose, KeyZonee switches it to black or white.")
                }
                Section("Shape and size") {
                    slider("Corner radius", \.cornerRadius, resolved.metrics.cornerRadius, ThemeMetrics.cornerRadiusRange, step: 1) { "\(Int($0)) pt" }
                    slider("Key spacing", \.keySpacing, resolved.metrics.keySpacing, ThemeMetrics.keySpacingRange, step: 0.5) {
                        "\($0.formatted(.number.precision(.fractionLength(0...1)))) pt"
                    }
                    slider("Font size", \.fontScale, resolved.metrics.fontScale, ThemeMetrics.fontScaleRange, step: 0.05) {
                        $0.formatted(.percent.precision(.fractionLength(0)))
                    }
                }
                Section {
                    Button("Reset \(theme.name) to default", role: .destructive) {
                        withAnimation { model.themes.resetCustomization(for: theme.id) }
                    }
                    .disabled(customization.isEmpty)
                    .accessibilityIdentifier("reset-theme")
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Customise \(theme.name)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func update(_ change: (inout ThemeCustomization) -> Void) {
        var customization = self.customization
        change(&customization)
        model.themes.setCustomization(customization, for: theme.id)
    }

    private func color(_ title: String, _ path: WritableKeyPath<ThemeCustomization, RGBAColor?>, _ current: RGBAColor,
                       supportsOpacity: Bool = true) -> some View {
        ColorPicker(title, selection: Binding(
            get: { (customization[keyPath: path] ?? current).color },
            set: { newValue in update { $0[keyPath: path] = RGBAColor(UIColor(newValue)) } }
        ), supportsOpacity: supportsOpacity)
    }

    private func slider(_ title: String, _ path: WritableKeyPath<ThemeCustomization, Double?>, _ current: Double,
                        _ range: ClosedRange<Double>, step: Double, format: @escaping (Double) -> String) -> some View {
        LabeledSlider(title: title, value: Binding(
            get: { current },
            set: { newValue in update { $0[keyPath: path] = newValue } }
        ), range: range, step: step, format: format)
    }
}

struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: (Double) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(format(value)).foregroundStyle(.secondary).monospacedDigit()
            }
            .accessibilityHidden(true)
            Slider(value: $value, in: range, step: step) { Text(title) }
                .accessibilityValue(format(value))
        }
    }
}
