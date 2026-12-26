import Foundation

/// The class of layout to use, chosen from the space the system gives the keyboard rather
/// than from the device model, so multitasking and unusual widths work too.
enum FormFactor: Hashable, CaseIterable {
    case phonePortrait
    case phoneLandscape
    /// iPad portrait and other mid-sized widths: letters with inline delete and return.
    case padRegular
    /// Full-width iPad landscape and 13-inch portrait: adds number row, tab and caps lock.
    case padWide

    static func resolve(width: CGFloat, isPad: Bool, isVerticallyCompact: Bool) -> FormFactor {
        if isPad {
            if width >= 1000 { return .padWide }
            // A narrow window or a small keyboard on iPad gets the phone layout.
            return width >= 560 ? .padRegular : .phonePortrait
        }
        if isVerticallyCompact { return .phoneLandscape }
        // Phones wider than any portrait phone but not compact have room for the tablet layout.
        return width >= 600 ? .padRegular : .phonePortrait
    }

    var isPad: Bool { self == .padRegular || self == .padWide }

    /// Height of one row of keys, including the gap below it.
    var rowHeight: CGFloat {
        switch self {
        case .phonePortrait: return 54
        case .phoneLandscape: return 40
        case .padRegular: return 66
        case .padWide: return 64
        }
    }

    /// Height of the suggestion bar above the keys.
    var barHeight: CGFloat {
        switch self {
        case .phonePortrait: return 44
        case .phoneLandscape: return 36
        case .padRegular, .padWide: return 50
        }
    }

    var rowCount: Int { self == .padWide ? 5 : 4 }

    var letterFontSize: CGFloat {
        switch self {
        case .phonePortrait: return 24
        case .phoneLandscape: return 21
        case .padRegular: return 25
        case .padWide: return 23
        }
    }

    var controlFontSize: CGFloat { isPad ? 18 : 16 }

    /// Extra vertical gap between rows beyond the horizontal key spacing.
    var extraRowSpacing: CGFloat {
        switch self {
        case .phonePortrait: return 5
        case .phoneLandscape: return 1
        case .padRegular, .padWide: return 3
        }
    }

    var spacingMultiplier: CGFloat { isPad ? 1.5 : 1 }

    /// Height of the key area for the user's height preference.
    func keyAreaHeight(scale: Double) -> CGFloat {
        (rowHeight * CGFloat(rowCount) * CGFloat(scale)).rounded()
    }
}
