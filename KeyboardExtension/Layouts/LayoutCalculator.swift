import Foundation

struct KeyFrame: Hashable {
    let key: KeyDefinition
    let row: Int
    /// The visible key cap.
    let frame: CGRect
    /// The area that responds to touches. These tile the keyboard without gaps.
    let touchFrame: CGRect
}

/// Converts a layout into rectangles. Pure geometry, so it is easy to test.
enum LayoutCalculator {
    static func frames(for layout: KeyboardLayout, in bounds: CGRect, spacing: CGFloat, rowSpacing: CGFloat) -> [KeyFrame] {
        guard bounds.width > 0, bounds.height > 0, !layout.rows.isEmpty else { return [] }
        let column = bounds.width / CGFloat(layout.columns)
        let rowHeight = bounds.height / CGFloat(layout.rows.count)
        var result: [KeyFrame] = []
        result.reserveCapacity(layout.keys.count)

        for (rowIndex, row) in layout.rows.enumerated() {
            var fixed: CGFloat = 0
            var flexibleCount = 0
            for key in row {
                switch key.width {
                case .columns(let count): fixed += column * CGFloat(count)
                case .flexible: flexibleCount += 1
                }
            }
            let remaining = max(0, bounds.width - fixed)
            // Rows without a flexible key are centred, like the middle row of letters.
            var x = bounds.minX + (flexibleCount == 0 ? remaining / 2 : 0)
            // An overfull row is squeezed instead of running off the edge.
            let squeeze = min(1, bounds.width / max(fixed, 1))
            let y = bounds.minY + CGFloat(rowIndex) * rowHeight

            for (index, key) in row.enumerated() {
                let width: CGFloat
                switch key.width {
                case .columns(let count): width = column * CGFloat(count) * squeeze
                case .flexible: width = remaining / CGFloat(flexibleCount)
                }
                let cell = CGRect(x: x, y: y, width: width, height: rowHeight)
                let left = index == 0 ? bounds.minX : cell.minX
                let right = index == row.count - 1 ? bounds.maxX : cell.maxX
                result.append(KeyFrame(
                    key: key,
                    row: rowIndex,
                    frame: cell.insetBy(dx: min(spacing, width * 0.5) / 2, dy: min(rowSpacing, rowHeight * 0.5) / 2),
                    touchFrame: CGRect(x: left, y: y, width: right - left, height: rowHeight)))
                x += width
            }
        }
        return result
    }

    /// The key under a touch. Points slightly outside the keyboard snap to the nearest key.
    static func key(at point: CGPoint, in frames: [KeyFrame]) -> KeyFrame? {
        if let hit = frames.first(where: { $0.touchFrame.contains(point) }) { return hit }
        return frames.min { distance(from: point, to: $0.touchFrame) < distance(from: point, to: $1.touchFrame) }
    }

    private static func distance(from point: CGPoint, to rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return dx * dx + dy * dy
    }
}
