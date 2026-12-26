import SwiftUI

struct KeyboardSettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                SharingNotice()
                Section {
                    Toggle("Autocorrection", isOn: $model.settings.autocorrection)
                    Toggle("Predictive typing", isOn: $model.settings.predictions)
                    Toggle("Automatic capitalisation", isOn: $model.settings.autoCapitalization)
                    Toggle("Double-space for full stop", isOn: $model.settings.doubleSpacePeriod)
                } header: {
                    Text("Typing")
                } footer: {
                    Text("Corrections and predictions use an English word list stored on this device. Press delete right after a correction to undo it.")
                }

                Section {
                    Toggle("Typing sounds", isOn: $model.settings.sounds)
                    Toggle("Haptic feedback", isOn: $model.settings.haptics)
                    Picker("Haptic strength", selection: $model.settings.hapticStrength) {
                        ForEach(KeyboardSettings.HapticStrength.allCases) { Text($0.rawValue.capitalized).tag($0) }
                    }
                    .disabled(!model.settings.haptics)
                } header: {
                    Text("Feedback")
                } footer: {
                    Text("Sounds follow the Keyboard Clicks setting in iOS. iOS only allows haptics when the keyboard has Full Access, and iPad has no haptic hardware.")
                }

                Section {
                    Picker("Key size", selection: $model.settings.keySize) {
                        ForEach(KeyboardSettings.KeySize.allCases) { Text($0.rawValue.capitalized).tag($0) }
                    }
                    LabeledSlider(title: "Keyboard height", value: $model.settings.heightScale,
                                  range: KeyboardSettings.heightScaleRange, step: 0.05) {
                        $0.formatted(.percent.precision(.fractionLength(0)))
                    }
                } header: {
                    Text("Size")
                } footer: {
                    Text("iOS may limit the height in landscape or in small windows.")
                }

                Section {
                    Toggle("Magnify pressed keys", isOn: $model.settings.keyPopups)
                    Toggle("Accents and symbols", isOn: $model.settings.longPressAlternates)
                    Toggle("Move cursor with space bar", isOn: $model.settings.spaceCursor)
                    LabeledSlider(title: "Touch and hold delay", value: $model.settings.longPressDelay,
                                  range: KeyboardSettings.longPressDelayRange, step: 0.05) {
                        "\($0.formatted(.number.precision(.fractionLength(2)))) s"
                    }
                } header: {
                    Text("Touch and hold")
                }

                Section {
                    Button("Restore default settings", role: .destructive) {
                        // Emoji preferences live on their own tab and are kept.
                        var defaults = KeyboardSettings()
                        defaults.emojiSuggestions = model.settings.emojiSuggestions
                        defaults.recordRecentEmoji = model.settings.recordRecentEmoji
                        defaults.preferredSkinTone = model.settings.preferredSkinTone
                        model.settings = defaults
                    }
                }
            }
            .navigationTitle("Keyboard")
        }
    }
}
