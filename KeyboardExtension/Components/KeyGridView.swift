import UIKit

@MainActor
protocol KeyGridViewDelegate: AnyObject {
    /// A finger landed on a key; the moment for sound and haptics.
    func keyGrid(_ grid: KeyGridView, didTouch key: KeyDefinition)
    /// A key was typed. `text` overrides the key's own output for alternates and flicks.
    func keyGrid(_ grid: KeyGridView, didTrigger key: KeyDefinition, text: String?, repeatCount: Int)
    func keyGridDidPressShift(_ grid: KeyGridView)
    func keyGridDidReleaseShift(_ grid: KeyGridView)
    func keyGrid(_ grid: KeyGridView, didMoveCursorForward forward: Bool)
}

/// Lays out keys and turns touches into key events.
///
/// One view tracks every finger instead of using a button per key. That makes three things
/// possible: gaps between keys belong to the nearest key, fast overlapping presses are typed
/// in the order the fingers landed, and a finger may slide to a neighbouring key.
final class KeyGridView: UIView {
    struct Behaviour: Equatable {
        var showsPopups = true
        var allowsAlternates = true
        var longPressDelay: TimeInterval = 0.35
        var allowsSpaceCursor = true
    }

    private enum Phase { case pressed, alternates, cursor, finished }

    private final class Press {
        var target: KeyFrame
        let start: CGPoint
        var phase = Phase.pressed
        var isFlicked = false
        var cursorX: CGFloat = 0
        var repeatCount = 0
        var timer: Timer?

        init(target: KeyFrame, start: CGPoint) {
            self.target = target
            self.start = start
        }
    }

    private static let repeatDelay: TimeInterval = 0.42
    private static let repeatInterval: TimeInterval = 0.085
    private static let cursorPointsPerCharacter: CGFloat = 9
    private static let flickDistance: CGFloat = 16
    /// How far a finger may leave a key before the neighbour takes over.
    private static let slideTolerance: CGFloat = 8

    weak var delegate: KeyGridViewDelegate?
    weak var callout: KeyCalloutView?
    var behaviour = Behaviour()

    /// Placed over the globe key, because iOS needs the real touch events to show its menu.
    let globeButton = UIButton(type: .custom)

    private(set) var frames: [KeyFrame] = []
    private var layout: KeyboardLayout?
    private var appearance: KeyAppearance?
    private var keyViews: [KeyView] = []
    private var laidOutSize = CGSize.zero
    private var presses: [UITouch: Press] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        globeButton.isHidden = true
        globeButton.accessibilityLabel = "Next keyboard"
        globeButton.accessibilityIdentifier = "globe"
        addSubview(globeButton)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("KeyGridView is created in code") }

    // MARK: Content

    func apply(layout: KeyboardLayout, appearance: KeyAppearance) {
        let layoutChanged = layout != self.layout
        let metricsChanged = appearance.theme.metrics != self.appearance?.theme.metrics
            || appearance.formFactor != self.appearance?.formFactor
        self.layout = layout
        self.appearance = appearance
        if layoutChanged {
            cancelPresses()
        }
        if layoutChanged || metricsChanged {
            laidOutSize = .zero
            setNeedsLayout()
            layoutIfNeeded()
        } else {
            for (view, frame) in zip(keyViews, frames) { view.configure(key: frame.key, appearance: appearance) }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != laidOutSize, let layout, let appearance else { return }
        laidOutSize = bounds.size
        let spacing = CGFloat(appearance.theme.metrics.keySpacing) * appearance.formFactor.spacingMultiplier
        frames = LayoutCalculator.frames(for: layout, in: bounds, spacing: spacing,
                                         rowSpacing: spacing + appearance.formFactor.extraRowSpacing)
        // Reuse views when the page or orientation changes instead of rebuilding them.
        while keyViews.count < frames.count {
            let view = KeyView()
            keyViews.append(view)
            insertSubview(view, belowSubview: globeButton)
        }
        while keyViews.count > frames.count { keyViews.removeLast().removeFromSuperview() }

        UIView.performWithoutAnimation {
            var globeFrame: CGRect?
            for (view, frame) in zip(keyViews, frames) {
                view.isPressed = false
                view.isFlicked = false
                view.transform = .identity
                view.frame = frame.frame
                view.configure(key: frame.key, appearance: appearance)
                view.isAccessibilityElement = frame.key.action != .nextKeyboard
                if frame.key.action == .nextKeyboard { globeFrame = frame.touchFrame }
            }
            globeButton.isHidden = globeFrame == nil
            if let globeFrame { globeButton.frame = globeFrame }
        }
    }

    private func view(for frame: KeyFrame) -> KeyView? {
        frames.firstIndex(of: frame).flatMap { keyViews.indices.contains($0) ? keyViews[$0] : nil }
    }

    // MARK: Touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            let point = touch.location(in: self)
            guard let target = LayoutCalculator.key(at: point, in: frames) else { continue }
            // A new finger finishes any character still held, so fast typing keeps its order.
            for (other, press) in presses where press.phase == .pressed && isTypedOnRelease(press.target.key) {
                finish(press)
                presses[other]?.phase = .finished
            }
            let press = Press(target: target, start: point)
            presses[touch] = press
            begin(press)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let press = presses[touch] else { continue }
            move(press, to: touch.location(in: self))
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let press = presses.removeValue(forKey: touch) else { continue }
            finish(press)
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let press = presses.removeValue(forKey: touch) else { continue }
            cancel(press)
        }
    }

    /// Drops all touches without typing anything, for example when the keyboard goes away.
    func cancelPresses() {
        let active = presses.values
        presses = [:]
        active.forEach(cancel)
        callout?.hide()
    }

    private func isTypedOnRelease(_ key: KeyDefinition) -> Bool {
        key.isCharacter || key.action == .space
    }

    private func begin(_ press: Press) {
        let key = press.target.key
        view(for: press.target)?.isPressed = true
        delegate?.keyGrid(self, didTouch: key)
        switch key.action {
        case .shift:
            delegate?.keyGridDidPressShift(self)
        case .backspace, .cursorLeft, .cursorRight:
            delegate?.keyGrid(self, didTrigger: key, text: nil, repeatCount: 0)
            startRepeating(press)
        case .space:
            if behaviour.allowsSpaceCursor {
                press.timer = schedule(after: behaviour.longPressDelay, on: press) { grid, press in
                    grid.beginCursorMode(press)
                }
            }
        case .text:
            showPopup(for: press)
            armAlternates(for: press)
        default:
            break
        }
    }

    private func move(_ press: Press, to point: CGPoint) {
        switch press.phase {
        case .finished:
            return
        case .alternates:
            if let callout { callout.updateSelection(at: convert(point, to: callout.superview)) }
        case .cursor:
            while abs(point.x - press.cursorX) >= Self.cursorPointsPerCharacter {
                let forward = point.x > press.cursorX
                press.cursorX += forward ? Self.cursorPointsPerCharacter : -Self.cursorPointsPerCharacter
                delegate?.keyGrid(self, didMoveCursorForward: forward)
            }
        case .pressed:
            let key = press.target.key
            if key.isCharacter, let appearance, appearance.formFactor.isPad, key.secondary != nil {
                let isFlick = point.y - press.start.y > Self.flickDistance && abs(point.x - press.start.x) < 40
                if isFlick != press.isFlicked {
                    press.isFlicked = isFlick
                    view(for: press.target)?.isFlicked = isFlick
                    if isFlick { press.timer?.invalidate() }
                }
                if isFlick { return }
            }
            let tolerated = press.target.touchFrame.insetBy(dx: -Self.slideTolerance, dy: -Self.slideTolerance)
            guard !tolerated.contains(point) else { return }
            if key.isCharacter {
                guard let next = LayoutCalculator.key(at: point, in: frames), next.key.isCharacter, next != press.target else { return }
                press.timer?.invalidate()
                view(for: press.target)?.isPressed = false
                press.target = next
                view(for: next)?.isPressed = true
                showPopup(for: press)
                armAlternates(for: press)
            } else if key.action != .shift, key.action != .space, !press.target.touchFrame.insetBy(dx: -30, dy: -30).contains(point) {
                // Sliding well away from a control key abandons it.
                cancel(press)
                press.phase = .finished
            }
        }
    }

    private func finish(_ press: Press) {
        let phase = press.phase
        guard phase != .finished else { return }
        let key = press.target.key
        let alternative = phase == .alternates ? callout?.selection : nil
        let flicked = press.isFlicked ? key.secondary : nil
        cleanUp(press)
        switch key.action {
        case .shift:
            delegate?.keyGridDidReleaseShift(self)
        case .backspace, .cursorLeft, .cursorRight:
            break
        default:
            if phase != .cursor {
                delegate?.keyGrid(self, didTrigger: key, text: alternative ?? flicked, repeatCount: 0)
            }
        }
    }

    private func cancel(_ press: Press) {
        guard press.phase != .finished else { return }
        cleanUp(press)
        if press.target.key.action == .shift { delegate?.keyGridDidReleaseShift(self) }
    }

    private func cleanUp(_ press: Press) {
        press.timer?.invalidate()
        press.timer = nil
        if press.phase == .cursor { setCursorMode(false) }
        if press.target.key.isCharacter { callout?.hide() }
        press.phase = .finished
        if let view = view(for: press.target) {
            view.isPressed = false
            view.isFlicked = false
        }
    }

    // MARK: Long presses

    private func schedule(after delay: TimeInterval, repeats: Bool = false, on press: Press,
                          action: @escaping (KeyGridView, Press) -> Void) -> Timer {
        let timer = Timer(timeInterval: delay, repeats: repeats) { [weak self, weak press] timer in
            MainActor.assumeIsolated {
                guard let self, let press, press.phase != .finished else { return timer.invalidate() }
                action(self, press)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    private func startRepeating(_ press: Press) {
        press.timer = schedule(after: Self.repeatDelay, on: press) { grid, press in
            press.timer = grid.schedule(after: Self.repeatInterval, repeats: true, on: press) { grid, press in
                press.repeatCount += 1
                // Whole words are removed at a third of the speed of single characters.
                if press.repeatCount > TypingEngine.wordDeletionThreshold, press.repeatCount % 3 != 0 { return }
                grid.delegate?.keyGrid(grid, didTrigger: press.target.key, text: nil, repeatCount: press.repeatCount)
            }
        }
    }

    private func popupFrame(for press: Press) -> CGRect? {
        callout?.superview.map { convert(press.target.frame, to: $0) }
    }

    private func showPopup(for press: Press) {
        guard behaviour.showsPopups, let appearance, !appearance.formFactor.isPad, let frame = popupFrame(for: press),
              let text = press.target.key.output(uppercase: appearance.isUppercase) else { return }
        callout?.show(text, above: frame, appearance: appearance)
    }

    private func armAlternates(for press: Press) {
        guard behaviour.allowsAlternates, !press.target.key.alternates.isEmpty else { return }
        press.timer = schedule(after: behaviour.longPressDelay, on: press) { grid, press in
            guard let appearance = grid.appearance, let frame = grid.popupFrame(for: press) else { return }
            let key = press.target.key
            guard let base = key.output(uppercase: appearance.isUppercase) else { return }
            press.phase = .alternates
            // The plain character comes first, so an accidental long press still types it.
            grid.callout?.showPicker([base] + key.alternates(uppercase: appearance.isUppercase),
                                     above: frame, appearance: appearance)
        }
    }

    private func beginCursorMode(_ press: Press) {
        guard let touch = presses.first(where: { $0.value === press })?.key else { return }
        press.phase = .cursor
        press.cursorX = touch.location(in: self).x
        delegate?.keyGrid(self, didTouch: press.target.key)
        setCursorMode(true)
    }

    private func setCursorMode(_ isActive: Bool) {
        UIView.animate(withDuration: 0.15) {
            self.keyViews.forEach { $0.alpha = isActive ? 0.45 : 1 }
        }
    }
}
