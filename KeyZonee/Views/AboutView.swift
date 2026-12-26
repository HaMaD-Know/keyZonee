import SwiftUI

struct AboutView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 16) {
                        BrandMark(size: 60)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("KeyZonee").font(.system(.title2, design: .rounded, weight: .bold))
                            Text("Version \(version)").font(.subheadline).foregroundStyle(.secondary)
                                .accessibilityIdentifier("app-version")
                        }
                    }
                    .padding(.vertical, 6)
                }
                Section("Project") {
                    Link(destination: Brand.repository) {
                        Label("Source code on GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                    }
                    document("MIT License", symbol: "doc.text", resource: "LICENSE", fileExtension: "")
                    document("Third-party notices", symbol: "shippingbox", resource: "THIRD_PARTY_NOTICES", fileExtension: "md")
                }
                Section {
                    document("Privacy policy", symbol: "hand.raised", resource: "PRIVACY", fileExtension: "md")
                } header: {
                    Text("Privacy")
                } footer: {
                    Text("KeyZonee contains no networking code, analytics or advertising. It never stores what you type.")
                }
            }
            .navigationTitle("About")
        }
    }

    private func document(_ title: String, symbol: String, resource: String, fileExtension: String) -> some View {
        NavigationLink {
            DocumentView(title: title, resource: resource, fileExtension: fileExtension)
        } label: {
            Label(title, systemImage: symbol)
        }
    }
}

/// Shows one of the repository's documents, which are bundled so they are readable offline.
struct DocumentView: View {
    let title: String
    let resource: String
    let fileExtension: String

    private struct Block: Identifiable {
        let id: Int
        let text: AttributedString
        let font: Font
    }

    private var blocks: [Block] {
        guard let url = Bundle.main.url(forResource: resource, withExtension: fileExtension),
              let source = try? String(contentsOf: url, encoding: .utf8) else {
            return [Block(id: 0, text: "This document is missing from the app.", font: .body)]
        }
        // Join wrapped lines into paragraphs; headings and list items stand alone.
        var paragraphs: [String] = [""]
        for line in source.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("```") {
                paragraphs.append("")
            } else if trimmed.hasPrefix("#") || trimmed.hasPrefix("- ") || trimmed.hasPrefix("|") {
                paragraphs.append(trimmed)
                if trimmed.hasPrefix("#") { paragraphs.append("") }
            } else {
                paragraphs[paragraphs.count - 1] += (paragraphs.last!.isEmpty ? "" : " ") + trimmed
            }
        }
        return paragraphs.filter { !$0.isEmpty }.enumerated().map { index, paragraph in
            let level = paragraph.prefix(while: { $0 == "#" }).count
            var text = level > 0 ? String(paragraph.dropFirst(level)).trimmingCharacters(in: .whitespaces) : paragraph
            if text.hasPrefix("- ") { text = "•  " + text.dropFirst(2) }
            let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            return Block(id: index, text: (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text),
                         font: level == 1 ? .title2.bold() : level > 1 ? .headline : .body)
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(blocks) { Text($0.text).font($0.font) }
            }
            .textSelection(.enabled)
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
