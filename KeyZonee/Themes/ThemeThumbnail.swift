import SwiftUI

/// A small drawing of a keyboard in a given theme. Much cheaper than a real keyboard view,
/// so a whole gallery can scroll smoothly.
struct ThemeThumbnail: View {
    let theme: ResolvedTheme

    var body: some View {
        Canvas { context, size in
            let palette = theme.palette
            let bounds = CGRect(origin: .zero, size: size)
            context.fill(Path(bounds), with: .color(ResolvedTheme.systemBackdrop(isDark: theme.isDark).color))
            if palette.backdrop == .glass {
                // Something colourful for the glass to be transparent over.
                context.fill(Path(bounds), with: .linearGradient(
                    Gradient(colors: [Brand.violet.opacity(0.45), Brand.blue.opacity(0.45)]),
                    startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
            }
            context.fill(Path(bounds), with: .linearGradient(
                Gradient(colors: [palette.backgroundTop.color, palette.backgroundBottom.color]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

            let layout = LayoutProvider.layout(formFactor: .phonePortrait, page: .letters, traits: InputTraits(returnKey: .go), showsGlobe: false)
            let scale = size.width / 375
            let inset = CGRect(x: size.width * 0.02, y: size.height * 0.06, width: size.width * 0.96, height: size.height * 0.9)
            let spacing = theme.metrics.keySpacing * scale
            for frame in LayoutCalculator.frames(for: layout, in: inset, spacing: spacing, rowSpacing: spacing * 1.7) {
                let shape = Path(roundedRect: frame.frame, cornerRadius: min(theme.metrics.cornerRadius * scale, frame.frame.height / 2), style: .continuous)
                let fill: RGBAColor = switch frame.key.action {
                case .text, .space: palette.key
                case .returnKey: palette.accent
                default: palette.specialKey
                }
                context.fill(shape, with: .color(fill.color))
                if palette.border.alpha > 0 { context.stroke(shape, with: .color(palette.border.color), lineWidth: 0.5) }
                if let text = frame.key.output(uppercase: false) {
                    let label = Text(text).font(.system(size: 19 * scale * theme.metrics.fontScale, design: .rounded))
                        .foregroundColor(palette.text.color)
                    context.draw(label, at: CGPoint(x: frame.frame.midX, y: frame.frame.midY))
                }
            }
        }
        .aspectRatio(1.75, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 16, style: .continuous))
        .accessibilityHidden(true)
    }
}
