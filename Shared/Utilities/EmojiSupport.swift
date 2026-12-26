import CoreText
import Foundation

/// Finds out whether the emoji font on this device can draw a sequence.
enum EmojiSupport {
    /// Emoji 15.0 shipped before iOS 17, the oldest system KeyZonee runs on, so only newer
    /// emoji have to be measured.
    static let baselineVersion = 15.0

    static func isSupported(_ emoji: String, version: Double) -> Bool {
        version <= baselineVersion || isRenderable(emoji)
    }

    private static let font = CTFontCreateWithName("AppleColorEmoji" as CFString, 32, nil)
    private static let referenceWidth = width(of: "😀")

    /// A missing glyph falls back to another font, and an unknown joined sequence is drawn as
    /// several emoji side by side, which makes it at least twice as wide as a single one.
    static func isRenderable(_ emoji: String) -> Bool {
        guard let width = width(of: emoji), let referenceWidth else { return false }
        return width > 0 && width < referenceWidth * 1.5
    }

    private static func width(of emoji: String) -> CGFloat? {
        let attributes = [kCTFontAttributeName: font] as CFDictionary
        guard let string = CFAttributedStringCreate(nil, emoji as CFString, attributes) else { return nil }
        let line = CTLineCreateWithAttributedString(string)
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let runAttributes = CTRunGetAttributes(run) as NSDictionary
            guard let value = runAttributes[kCTFontAttributeName as String] else { return nil }
            // The attribute is documented to always hold a CTFont.
            let name = CTFontCopyPostScriptName(value as! CTFont) as String
            guard name.contains("AppleColorEmoji") else { return nil }
            var glyphs = [CGGlyph](repeating: 0, count: CTRunGetGlyphCount(run))
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            if glyphs.contains(0) { return nil }
        }
        return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    }
}
