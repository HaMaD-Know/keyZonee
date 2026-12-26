import SwiftUI

struct EmojiSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var isPickingFavourite = false
    @State private var isBuildingCombination = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                SharingNotice()
                Section {
                    ForEach(model.favourites.items, id: \.self) { Text($0).font(.title2) }
                        .onMove { model.favourites.move(from: $0, to: $1) }
                        .onDelete { model.favourites.remove(at: $0) }
                    Button("Add emoji", systemImage: "plus") { isPickingFavourite = true }
                        .accessibilityIdentifier("add-favourite")
                    Button("Add combination", systemImage: "plus.square.on.square") { isBuildingCombination = true }
                        .accessibilityIdentifier("add-combination")
                } header: {
                    HStack {
                        Text("Favourites")
                        Spacer()
                        if !model.favourites.items.isEmpty { EditButton().font(.footnote) }
                    }
                } footer: {
                    Text("A combination is a group of up to \(FavouriteEmoji.combinationLimit) emoji, such as 🎉🥳🎂, typed with one tap. On the keyboard, touch and hold any emoji to add it here.")
                }

                Section {
                    Picker("Preferred skin tone", selection: $model.settings.preferredSkinTone) {
                        ForEach(SkinTone.allCases) { Text("\($0.sample) \($0.name)").tag($0) }
                    }
                    Button("Forget individual choices") { model.clearVariantChoices() }
                } header: {
                    Text("Skin tone")
                } footer: {
                    Text("Choosing a tone for one emoji on the keyboard overrides this for that emoji.")
                }

                Section {
                    Toggle("Suggest emoji while typing", isOn: $model.settings.emojiSuggestions)
                } footer: {
                    Text("Shows a matching emoji next to word suggestions, for example 🍕 after “pizza”. Needs predictive typing.")
                }

                Section {
                    Toggle("Remember recent emoji", isOn: $model.settings.recordRecentEmoji)
                    if !model.recents.items.isEmpty {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: 8) {
                            ForEach(model.recents.items, id: \.self) { emoji in
                                Text(emoji).font(.title)
                                    .contextMenu {
                                        Button("Remove", systemImage: "trash", role: .destructive) { model.recents.remove(emoji) }
                                    }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    Button("Clear recent emoji", role: .destructive) { model.clearRecents() }
                        .accessibilityIdentifier("clear-recents")
                } header: {
                    Text("Recents")
                } footer: {
                    Text("Emoji used on the keyboard are listed here only if it has Full Access. Clearing works either way.")
                }
            }
            .navigationTitle("Emoji")
            .sheet(isPresented: $isPickingFavourite) {
                EmojiPickerView(title: "Add favourites", isSelected: { model.favourites.contains($0) }) {
                    model.favourites.toggle($0)
                }
            }
            .sheet(isPresented: $isBuildingCombination) {
                CombinationBuilderView()
            }
        }
    }
}

/// Browses and searches every emoji this device can draw.
struct EmojiPickerView: View {
    let title: String
    var isSelected: (String) -> Bool = { _ in false }
    let onSelect: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            EmojiGrid(isSelected: isSelected, onSelect: onSelect)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

struct EmojiGrid: View {
    var isSelected: (String) -> Bool = { _ in false }
    let onSelect: (String) -> Void
    @State private var query = ""
    @State private var results: [String] = []

    private let columns = [GridItem(.adaptive(minimum: 46), spacing: 4)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 4, pinnedViews: .sectionHeaders) {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    ForEach(EmojiCategory.unicode) { category in
                        Section {
                            ForEach(KeyboardServices.shared.catalog.items(in: category)) { cell($0.emoji, name: $0.name) }
                        } header: {
                            Text(category.title)
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 6)
                                .background(.bar)
                        }
                    }
                } else {
                    ForEach(results, id: \.self) { cell($0, name: nil) }
                }
            }
            .padding(.horizontal)
        }
        .overlay {
            if !query.isEmpty, results.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search emoji")
        .onChange(of: query) { _, text in
            KeyboardServices.shared.search(text, limit: 120) { found in
                if text == query { results = found }
            }
        }
    }

    private func cell(_ emoji: String, name: String?) -> some View {
        Button { onSelect(emoji) } label: {
            Text(emoji)
                .font(.system(size: 32))
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(isSelected(emoji) ? Brand.accent.opacity(0.25) : .clear, in: .rect(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name ?? emoji)
        .accessibilityAddTraits(isSelected(emoji) ? .isSelected : [])
    }
}

/// Assembles a multi-emoji favourite.
struct CombinationBuilderView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var parts: [String] = []

    private var combination: String { parts.joined() }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Text(combination.isEmpty ? "Pick up to \(FavouriteEmoji.combinationLimit) emoji" : combination)
                        .font(combination.isEmpty ? .body : .largeTitle)
                        .foregroundStyle(combination.isEmpty ? .secondary : .primary)
                        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                    Button("Remove last", systemImage: "delete.left") { parts.removeLast() }
                        .labelStyle(.iconOnly)
                        .disabled(parts.isEmpty)
                }
                .padding(.horizontal)
                Divider()
                EmojiGrid { emoji in
                    if parts.count < FavouriteEmoji.combinationLimit { parts.append(emoji) }
                }
            }
            .navigationTitle("New combination")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        model.favourites.add(combination)
                        dismiss()
                    }
                    .disabled(parts.isEmpty || model.favourites.contains(combination))
                }
            }
        }
    }
}
