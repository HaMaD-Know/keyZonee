import Foundation

/// Tracks shift and caps lock, including holding shift while typing another key.
struct ShiftController {
    enum State: Equatable { case off, on, capsLock }

    static let doubleTapInterval: TimeInterval = 0.35

    private(set) var state = State.off
    /// True when the current `.on` state came from automatic capitalisation.
    private(set) var isAutomatic = false

    private var lastPress: TimeInterval?
    private var isHeld = false
    private var typedWhileHeld = false

    var isUppercase: Bool { state != .off }

    mutating func press(at time: TimeInterval) {
        isHeld = true
        typedWhileHeld = false
        let isDoubleTap = lastPress.map { time - $0 <= Self.doubleTapInterval } ?? false
        lastPress = time
        if isDoubleTap && state != .capsLock {
            state = .capsLock
            lastPress = nil
        } else {
            state = state == .off ? .on : .off
        }
        isAutomatic = false
    }

    /// A dedicated caps-lock key, as found on wide iPad layouts.
    mutating func toggleCapsLock() {
        state = state == .capsLock ? .off : .capsLock
        isAutomatic = false
        lastPress = nil
    }

    mutating func release() {
        isHeld = false
        if typedWhileHeld && state == .on { state = .off }
        typedWhileHeld = false
    }

    /// Call after a letter was inserted.
    mutating func didType() {
        lastPress = nil
        if isHeld {
            typedWhileHeld = true
        } else if state == .on {
            state = .off
            isAutomatic = false
        }
    }

    /// Applies the automatic state. Never overrides caps lock or a shift the user pressed.
    mutating func applyAutomatic(_ shouldCapitalize: Bool) {
        guard state != .capsLock, !isHeld else { return }
        if shouldCapitalize, state == .off {
            state = .on
            isAutomatic = true
        } else if !shouldCapitalize, state == .on, isAutomatic {
            state = .off
            isAutomatic = false
        }
    }
}
