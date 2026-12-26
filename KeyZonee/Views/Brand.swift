import SwiftUI

enum Brand {
    static let repository = URL(string: "https://github.com/HaMaD-Know/keyZonee")!
    static let violet = Color(red: 0.49, green: 0.27, blue: 0.95)
    static let blue = Color(red: 0.22, green: 0.51, blue: 0.98)
    static let accent = Color("AccentColor")
    static let gradient = LinearGradient(colors: [violet, blue], startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// The KeyZonee mark: a key cap with a "K" whose arm becomes a cursor.
struct BrandMark: View {
    var size: CGFloat = 64

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            .fill(Brand.gradient)
            .overlay {
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .strokeBorder(.white.opacity(0.35), lineWidth: max(1, size * 0.02))
            }
            .overlay {
                KeyMarkShape()
                    .stroke(.white, style: StrokeStyle(lineWidth: size * 0.12, lineCap: .round, lineJoin: .round))
                    .padding(size * 0.27)
            }
            .frame(width: size, height: size)
            .shadow(color: Brand.violet.opacity(0.35), radius: size * 0.12, y: size * 0.06)
            .accessibilityHidden(true)
    }
}

struct KeyMarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let stem = rect.minX + rect.width * 0.12
        path.move(to: CGPoint(x: stem, y: rect.minY))
        path.addLine(to: CGPoint(x: stem, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX - rect.width * 0.08, y: rect.minY))
        path.addLine(to: CGPoint(x: stem + rect.width * 0.2, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.08, y: rect.maxY))
        return path
    }
}
