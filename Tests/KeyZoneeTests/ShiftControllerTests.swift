import XCTest
@testable import KeyZonee

final class ShiftControllerTests: XCTestCase {
    private func tap(_ shift: inout ShiftController, at time: TimeInterval) {
        shift.press(at: time)
        shift.release()
    }

    func testSinglePressAppliesToOneLetter() {
        var shift = ShiftController()
        tap(&shift, at: 0)
        XCTAssertEqual(shift.state, .on)
        shift.didType()
        XCTAssertEqual(shift.state, .off)
    }

    func testDoubleTapLocksAndNextPressUnlocks() {
        var shift = ShiftController()
        tap(&shift, at: 0)
        tap(&shift, at: 0.2)
        XCTAssertEqual(shift.state, .capsLock)
        shift.didType()
        XCTAssertEqual(shift.state, .capsLock)
        tap(&shift, at: 5)
        XCTAssertEqual(shift.state, .off)
    }

    func testSlowSecondPressTurnsShiftOff() {
        var shift = ShiftController()
        tap(&shift, at: 0)
        tap(&shift, at: 1)
        XCTAssertEqual(shift.state, .off)
    }

    func testTypingBetweenTapsPreventsCapsLock() {
        var shift = ShiftController()
        tap(&shift, at: 0)
        shift.didType()
        tap(&shift, at: 0.2)
        XCTAssertEqual(shift.state, .on)
    }

    func testHoldingShiftCapitalizesSeveralLetters() {
        var shift = ShiftController()
        shift.press(at: 0)
        shift.didType()
        shift.didType()
        XCTAssertEqual(shift.state, .on)
        shift.release()
        XCTAssertEqual(shift.state, .off)
    }

    func testAutomaticShiftNeverOverridesTheUser() {
        var shift = ShiftController()
        shift.applyAutomatic(true)
        XCTAssertTrue(shift.isAutomatic)
        shift.applyAutomatic(false)
        XCTAssertEqual(shift.state, .off)

        tap(&shift, at: 0)
        shift.applyAutomatic(false)
        XCTAssertEqual(shift.state, .on)

        shift.toggleCapsLock()
        shift.applyAutomatic(false)
        XCTAssertEqual(shift.state, .capsLock)
        shift.toggleCapsLock()
        XCTAssertEqual(shift.state, .off)
    }

    func testDoubleTapFromAutomaticCapitalLocks() {
        var shift = ShiftController()
        shift.applyAutomatic(true)
        tap(&shift, at: 0)
        XCTAssertEqual(shift.state, .off)
        tap(&shift, at: 0.2)
        XCTAssertEqual(shift.state, .capsLock)
    }
}
