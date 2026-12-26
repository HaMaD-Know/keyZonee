import XCTest
@testable import KeyZonee

final class LayoutTests: XCTestCase {
    private struct Screen { let name: String; let width: CGFloat; let isPad: Bool; let isCompact: Bool; let expected: FormFactor }

    private let screens = [
        Screen(name: "iPhone SE portrait", width: 375, isPad: false, isCompact: false, expected: .phonePortrait),
        Screen(name: "iPhone Pro Max portrait", width: 440, isPad: false, isCompact: false, expected: .phonePortrait),
        Screen(name: "iPhone landscape", width: 844, isPad: false, isCompact: true, expected: .phoneLandscape),
        Screen(name: "iPad mini portrait", width: 744, isPad: true, isCompact: false, expected: .padRegular),
        Screen(name: "iPad 11 portrait", width: 834, isPad: true, isCompact: false, expected: .padRegular),
        Screen(name: "iPad 11 landscape", width: 1194, isPad: true, isCompact: false, expected: .padWide),
        Screen(name: "iPad 13 landscape", width: 1376, isPad: true, isCompact: false, expected: .padWide),
        Screen(name: "iPad narrow window", width: 320, isPad: true, isCompact: false, expected: .phonePortrait)
    ]

    private let kinds = [InputTraits.Kind.text, .email, .url, .social, .webSearch]

    private func frames(_ factor: FormFactor, _ page: KeyboardPage, width: CGFloat, traits: InputTraits = InputTraits(),
                        globe: Bool = true) -> (KeyboardLayout, [KeyFrame], CGRect) {
        let layout = LayoutProvider.layout(formFactor: factor, page: page, traits: traits, showsGlobe: globe)
        let bounds = CGRect(x: 0, y: 0, width: width, height: factor.keyAreaHeight(scale: 1))
        return (layout, LayoutCalculator.frames(for: layout, in: bounds, spacing: 6, rowSpacing: 11), bounds)
    }

    /// `CGRect.contains` compares exactly, which rounding in the last digit can defeat.
    private func isInside(_ inner: CGRect, _ outer: CGRect) -> Bool {
        inner.minX >= outer.minX - 0.01 && inner.maxX <= outer.maxX + 0.01
            && inner.minY >= outer.minY - 0.01 && inner.maxY <= outer.maxY + 0.01
    }

    func testFormFactorFollowsAvailableSpace() {
        for screen in screens {
            XCTAssertEqual(FormFactor.resolve(width: screen.width, isPad: screen.isPad, isVerticallyCompact: screen.isCompact),
                           screen.expected, screen.name)
        }
    }

    func testTouchAreasTileTheKeyboardExactly() {
        for screen in screens {
            for page in [KeyboardPage.letters, .numbers, .symbols, .numberPad] {
                for kind in kinds {
                    for globe in [true, false] {
                        let (layout, frames, bounds) = frames(screen.expected, page, width: screen.width,
                                                              traits: InputTraits(kind: kind), globe: globe)
                        let label = "\(screen.name) \(page) \(kind)"
                        XCTAssertEqual(frames.count, layout.keys.count, label)
                        let area = frames.reduce(0) { $0 + $1.touchFrame.width * $1.touchFrame.height }
                        XCTAssertEqual(area, bounds.width * bounds.height, accuracy: 1, label)
                        for (a, b) in zip(frames, frames.dropFirst()) where a.row == b.row {
                            XCTAssertEqual(a.touchFrame.maxX, b.touchFrame.minX, accuracy: 0.01, label)
                        }
                        for frame in frames {
                            XCTAssertTrue(isInside(frame.frame, bounds), "\(label) \(frame.key.id)")
                            XCTAssertTrue(isInside(frame.frame, frame.touchFrame), "\(label) \(frame.key.id)")
                        }
                    }
                }
            }
        }
    }

    func testTouchTargetsAreLargeEnough() {
        for screen in screens {
            let (_, frames, _) = frames(screen.expected, .letters, width: screen.width)
            for frame in frames {
                XCTAssertGreaterThanOrEqual(frame.touchFrame.width, 31, "\(screen.name) \(frame.key.id)")
                XCTAssertGreaterThanOrEqual(frame.touchFrame.height, 40, "\(screen.name) \(frame.key.id)")
            }
            let space = frames.first { $0.key.action == .space }!
            XCTAssertGreaterThan(space.touchFrame.width, screen.width * 0.18, screen.name)
        }
    }

    func testExtraKeysNeverSqueezeTheSpaceBar() {
        for screen in screens {
            for kind in kinds {
                let (_, frames, _) = frames(screen.expected, .letters, width: screen.width, traits: InputTraits(kind: kind))
                let space = frames.first { $0.key.action == .space }!
                let letter = frames.first { $0.key.id == "char-q" }!
                XCTAssertGreaterThan(space.touchFrame.width, letter.touchFrame.width * 1.4, "\(screen.name) \(kind)")
                XCTAssertTrue(frames.allSatisfy { $0.touchFrame.width >= 31 }, "\(screen.name) \(kind)")
            }
        }
    }

    func testKeyIdentifiersAreUnique() {
        for factor in FormFactor.allCases {
            for page in [KeyboardPage.letters, .numbers, .symbols, .numberPad] {
                for kind in kinds {
                    let layout = LayoutProvider.layout(formFactor: factor, page: page, traits: InputTraits(kind: kind), showsGlobe: true)
                    XCTAssertEqual(Set(layout.keys.map(\.id)).count, layout.keys.count, "\(factor) \(page) \(kind)")
                }
            }
        }
    }

    func testEssentialKeysExistEverywhere() {
        for factor in FormFactor.allCases {
            let actions = LayoutProvider.layout(formFactor: factor, page: .letters, traits: InputTraits(), showsGlobe: true)
                .keys.map(\.action)
            for action in [KeyAction.shift, .backspace, .space, .returnKey, .emoji, .nextKeyboard, .page(.numbers)] {
                XCTAssertTrue(actions.contains(action), "\(factor) \(action)")
            }
            for letter in "qwertyuiopasdfghjklzxcvbnm" {
                XCTAssertTrue(actions.contains(.text(String(letter))), "\(factor) \(letter)")
            }
        }
    }

    func testGlobeKeyAppearsOnlyWhenNeeded() {
        let layout = LayoutProvider.layout(formFactor: .phonePortrait, page: .letters, traits: InputTraits(), showsGlobe: false)
        XCTAssertFalse(layout.keys.contains { $0.action == .nextKeyboard })
    }

    func testPadLayoutsAreNotStretchedPhoneLayouts() {
        let phone = LayoutProvider.layout(formFactor: .phonePortrait, page: .letters, traits: InputTraits(), showsGlobe: true)
        let regular = LayoutProvider.layout(formFactor: .padRegular, page: .letters, traits: InputTraits(), showsGlobe: true)
        let wide = LayoutProvider.layout(formFactor: .padWide, page: .letters, traits: InputTraits(), showsGlobe: true)
        XCTAssertEqual(phone.rows.count, 4)
        XCTAssertEqual(regular.rows[0].last?.action, .backspace)
        XCTAssertEqual(regular.rows[1].last?.action, .returnKey)
        XCTAssertEqual(wide.rows.count, 5)
        XCTAssertTrue(wide.keys.contains { $0.action == .tab })
        XCTAssertTrue(wide.keys.contains { $0.action == .capsLock })
    }

    func testFieldTypeChangesTheLayout() {
        func actions(_ kind: InputTraits.Kind) -> [KeyAction] {
            LayoutProvider.layout(formFactor: .phonePortrait, page: .letters, traits: InputTraits(kind: kind), showsGlobe: false)
                .keys.map(\.action)
        }
        XCTAssertTrue(actions(.email).contains(.text("@")))
        XCTAssertTrue(actions(.url).contains(.text(".com")))
        XCTAssertFalse(actions(.text).contains(.text("@")))
        XCTAssertEqual(LayoutProvider.initialPage(for: InputTraits(kind: .decimalPad)), .numberPad)
        XCTAssertEqual(LayoutProvider.initialPage(for: InputTraits(kind: .numbersAndPunctuation)), .numbers)
        XCTAssertEqual(LayoutProvider.initialPage(for: InputTraits(kind: .email)), .letters)
    }

    func testHitTestingSnapsToTheNearestKey() {
        let (_, frames, bounds) = frames(.phonePortrait, .letters, width: 390)
        XCTAssertEqual(LayoutCalculator.key(at: CGPoint(x: 1, y: 1), in: frames)?.key.id, "char-q")
        // The gap left of "a" belongs to "a".
        XCTAssertEqual(LayoutCalculator.key(at: CGPoint(x: 2, y: 80), in: frames)?.key.id, "char-a")
        XCTAssertEqual(LayoutCalculator.key(at: CGPoint(x: -30, y: -30), in: frames)?.key.id, "char-q")
        XCTAssertEqual(LayoutCalculator.key(at: CGPoint(x: bounds.maxX, y: bounds.maxY), in: frames)?.key.id, "return")
        for frame in frames {
            XCTAssertEqual(LayoutCalculator.key(at: CGPoint(x: frame.frame.midX, y: frame.frame.midY), in: frames)?.key, frame.key)
        }
    }

    func testEmptyBoundsProduceNoKeys() {
        let layout = LayoutProvider.layout(formFactor: .phonePortrait, page: .letters, traits: InputTraits(), showsGlobe: true)
        XCTAssertTrue(LayoutCalculator.frames(for: layout, in: .zero, spacing: 6, rowSpacing: 10).isEmpty)
        XCTAssertNil(LayoutCalculator.key(at: .zero, in: []))
    }

    func testKeyOutput() {
        XCTAssertEqual(KeyDefinition.text("a").output(uppercase: true), "A")
        XCTAssertEqual(KeyDefinition.text(",", secondary: "!").output(uppercase: true), "!")
        XCTAssertEqual(KeyDefinition.text("@").output(uppercase: true), "@")
        XCTAssertNil(KeyDefinition("shift", .shift).output(uppercase: false))
        XCTAssertTrue(KeyDefinition.text("e").alternates(uppercase: false).contains("é"))
        XCTAssertTrue(KeyDefinition.text("s").alternates(uppercase: true).contains("ẞ"))
        XCTAssertTrue(KeyDefinition.text("s").alternates(uppercase: true).allSatisfy { $0.count == 1 })
    }
}
