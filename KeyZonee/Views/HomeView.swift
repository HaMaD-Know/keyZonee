import SwiftUI

struct HomeView: View {
    let openThemes: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    header
                    statusCard
                    SharingNotice()
                    if model.activation != .enabled { setupCard }
                    section("Preview") {
                        InteractivePreview(settings: model.settings, themes: model.themes)
                        Button("Change theme", systemImage: "paintpalette", action: openThemes)
                            .buttonStyle(.bordered)
                    }
                    NavigationLink {
                        TypingTestView()
                    } label: {
                        card {
                            HStack(spacing: 14) {
                                Image(systemName: "speedometer").font(.title2).foregroundStyle(Brand.gradient)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Typing test").font(.headline)
                                    Text("Try the keyboard in real text fields and measure your speed.")
                                        .font(.subheadline).foregroundStyle(.secondary)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("open-typing-test")
                    if model.activation == .enabled { setupCard }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("KeyZonee")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            BrandMark(size: 84)
            Text("KeyZonee")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
            Text("A private, open-source keyboard with every emoji.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 20)
    }

    private var statusCard: some View {
        card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: statusSymbol).font(.title2).foregroundStyle(statusColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(statusTitle).font(.headline).accessibilityIdentifier("activation-status")
                        Text(statusDetail).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Divider()
                HStack(alignment: .firstTextBaseline) {
                    Text("Full Access")
                    Spacer()
                    Text(model.lastFullAccess.map { "Last seen \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "Not detected (optional)")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                }
                .font(.subheadline)
            }
        }
    }

    private var statusSymbol: String {
        switch model.activation {
        case .enabled: "checkmark.circle.fill"
        case .disabled: "circle.dashed"
        case .unknown: "questionmark.circle"
        }
    }

    private var statusColor: Color {
        switch model.activation {
        case .enabled: .green
        case .disabled: .orange
        case .unknown: .secondary
        }
    }

    private var statusTitle: String {
        switch model.activation {
        case .enabled: "Keyboard is enabled"
        case .disabled: "Keyboard is not enabled yet"
        case .unknown: "Keyboard status unavailable"
        }
    }

    private var statusDetail: String {
        switch model.activation {
        case .enabled: "Touch and hold the globe key in any app to switch to it."
        case .disabled: "Follow the steps below to add it."
        case .unknown: "iOS did not say which keyboards are active. The steps below still work."
        }
    }

    private var setupCard: some View {
        section("Set up") {
            card {
                VStack(alignment: .leading, spacing: 16) {
                    step(1, "Open Settings", "Go to General, Keyboard, Keyboards.")
                    step(2, "Add New Keyboard", "Choose KeyZonee under Third-Party Keyboards.")
                    step(3, "Switch to it", "In any text field, touch and hold the globe key and pick KeyZonee.")
                    Text("“Allow Full Access” is optional. It only adds haptic feedback and lets recent emoji appear in this app. Everything else works without it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    } label: {
                        Label("Open KeyZonee in Settings", systemImage: "gear").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }
        }
    }

    private func step(_ number: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Brand.gradient, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func card(@ViewBuilder content: () -> some View) -> some View {
        content()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18, style: .continuous))
    }
}
