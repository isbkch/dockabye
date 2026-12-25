import AppKit
import MetalKit

/// The room as a real AppKit view: mouse, trackpad, keyboard, menus and VoiceOver.
@MainActor
final class RoomView: MTKView, NSMenuItemValidation {
    let bedroom: Bedroom
    private(set) var renderer: SceneRenderer?
    private var pressed: (id: String, start: CGPoint, from: Float, moved: Bool)?
    private var pressedLamp = false
    private var swipe: (id: String, travelled: CGFloat, from: Float)?
    private var crossed = false
    private var tips: [String] = []
    private var tipKey = ""
    private var fast = true
    private var menuTarget: String?
    private lazy var lampElement = Spot(parent: self, facts: { [weak self] in
        guard let self else { return Spot.Facts() }
        return Spot.Facts(label: "Bedside lamp", value: bedroom.phase == .lightsOut ? "off" : "on", help: "When everybody is asleep, turns off the light.",
                          frame: screenRect(renderer?.layout.lampRect ?? .zero))
    }, press: { [weak self] in self?.bedroom.pressLamp() })
    private var people: [String: Spot] = [:]

    init(bedroom: Bedroom, icons: Icons) {
        self.bedroom = bedroom
        super.init(frame: CGRect(x: 0, y: 0, width: 1180, height: 760), device: MTLCreateSystemDefaultDevice())
        renderer = SceneRenderer(view: self, bedroom: bedroom, icons: icons)
        delegate = renderer
        renderer?.onFrame = { [weak self] in self?.afterFrame() }
        autoResizeDrawable = true
        layer?.isOpaque = true
        updateMotion()
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(self, selector: #selector(updateMotion), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
    }

    @available(*, unavailable) required init(coder: NSCoder) { fatalError("not used") }

    var hasMetal: Bool { renderer != nil }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    // MARK: Staying cheap

    @objc private func updateMotion() { renderer?.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || Self.forcedCalm }
    #if DEBUG
    static var forcedCalm = false
    func forceCalm(_ on: Bool) { Self.forcedCalm = on; updateMotion() }
    #else
    static let forcedCalm = false
    #endif

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        renderer?.evening = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .aqua
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        viewDidChangeEffectiveAppearance()
        guard let window else { return }
        window.acceptsMouseMovedEvents = true
        window.makeFirstResponder(self)
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(occlusion), name: NSWindow.didChangeOcclusionStateNotification, object: window)
        nc.addObserver(self, selector: #selector(occlusion), name: NSWindow.didChangeScreenNotification, object: window)
        occlusion()
    }

    @objc private func occlusion() {
        isPaused = !(window?.occlusionState.contains(.visible) ?? false)
        pace()
    }

    /// Full speed while something moves, half speed when it is only breathing.
    private func pace() {
        let top = min(120, window?.screen?.maximumFramesPerSecond ?? 60)
        let want = fast ? top : 30
        if preferredFramesPerSecond != want { preferredFramesPerSecond = want }
    }

    private func afterFrame() {
        guard let renderer else { return }
        let f = renderer.isMoving || pressed != nil || swipe != nil
        if f != fast { fast = f; pace() }
        updateTips()
    }

    // MARK: Mouse

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeInKeyWindow, .inVisibleRect, .mouseMoved, .mouseEnteredAndExited], owner: self))
    }

    private func person(at p: CGPoint) -> String? {
        guard let l = renderer?.layout, let i = l.index(at: p, count: bedroom.sleepers.count) else { return nil }
        return bedroom.sleepers[i].id
    }

    private func here(_ e: NSEvent) -> CGPoint { convert(e.locationInWindow, from: nil) }

    override func mouseMoved(with e: NSEvent) {
        let p = here(e)
        renderer?.pointer = p
        if renderer?.layout.lampRect.contains(p) == true { NSCursor.pointingHand.set() } else if let id = person(at: p), status(id) != .late { NSCursor.openHand.set() } else { NSCursor.arrow.set() }
    }
    override func mouseExited(with e: NSEvent) { renderer?.pointer = nil; NSCursor.arrow.set() }

    private func status(_ id: String) -> Sleeper.Status? { bedroom.sleepers.first { $0.id == id }?.status }

    override func mouseDown(with e: NSEvent) {
        window?.makeFirstResponder(self)
        guard bedroom.prefs.seenLetter else { return }
        let p = here(e)
        renderer?.focus = nil
        if renderer?.layout.lampRect.contains(p) == true { pressedLamp = true; return }
        guard let id = person(at: p) else { return }
        pressed = (id, p, renderer?.position(of: id) ?? 0, false)
        crossed = false
        renderer?.press(id)
    }

    override func mouseDragged(with e: NSEvent) {
        let p = here(e)
        renderer?.pointer = p
        guard var d = pressed, let l = renderer?.layout, bedroom.phase != .lightsOut, status(d.id) != .late else { return }
        let dy = p.y - d.start.y
        if !d.moved, abs(dy) < 4 { return }
        d.moved = true
        pressed = d
        NSCursor.closedHand.set()
        pull(d.id, from: d.from, by: dy, head: l.head)
    }

    private func pull(_ id: String, from: Float, by dy: CGFloat, head: CGFloat) {
        let t = from - Float(dy / (head * (BedLayout.hemAwake - BedLayout.hemAsleep)))
        renderer?.hold(id, at: t)
        let over = (t > 0.5) != (from > 0.5)
        if over != crossed { crossed = over; NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now) }
    }

    private func letGo(_ id: String) {
        guard let landing = renderer?.release(id) else { return }
        if landing > 0.5, status(id) == .awake { bedroom.tuck(id); thump() } else if landing <= 0.5, status(id) == .asleep { bedroom.wake(id) }
    }

    override func mouseUp(with e: NSEvent) {
        if pressedLamp {
            pressedLamp = false
            if renderer?.layout.lampRect.contains(here(e)) == true { bedroom.pressLamp(); thump() }
            return
        }
        guard let d = pressed else { return }
        pressed = nil
        if d.moved { letGo(d.id); mouseMoved(with: e) } else if person(at: here(e)) == d.id { act(on: d.id) }
    }

    /// Two fingers pull the quilt, too.
    override func scrollWheel(with e: NSEvent) {
        guard e.hasPreciseScrollingDeltas, bedroom.prefs.seenLetter, bedroom.phase != .lightsOut, let l = renderer?.layout else { return }
        switch e.phase {
        case .began:
            if let id = person(at: here(e)), status(id) != .late { swipe = (id, 0, renderer?.position(of: id) ?? 0); crossed = false }
        case .changed:
            guard var s = swipe else { return }
            // Fingers up means quilt up, whichever way scrolling is set.
            s.travelled += e.isDirectionInvertedFromDevice ? e.scrollingDeltaY : -e.scrollingDeltaY
            swipe = s
            pull(s.id, from: s.from, by: s.travelled, head: l.head)
        case .ended, .cancelled:
            if let s = swipe { swipe = nil; letGo(s.id) }
        default: break
        }
    }

    func act(on id: String) {
        guard bedroom.prefs.seenLetter else { return }
        let was = status(id)
        bedroom.toggle(id)
        if was == .awake { thump() }
    }

    private func thump() { NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now) }

    // MARK: Keyboard. Any key will do; Tab and arrows are for people who aim.

    override func keyDown(with e: NSEvent) {
        guard bedroom.prefs.seenLetter else { return super.keyDown(with: e) }
        guard e.modifierFlags.isDisjoint(with: [.command, .control]) else { return super.keyDown(with: e) }
        if e.isARepeat { return }
        let ids = bedroom.sleepers.map(\.id)
        let now = renderer?.focus.flatMap { ids.firstIndex(of: $0) }
        func move(_ by: Int) {
            guard !ids.isEmpty else { return }
            let next = now.map { ($0 + by + ids.count) % ids.count } ?? (by > 0 ? 0 : ids.count - 1)
            renderer?.focus = ids[next]
            NSAccessibility.post(element: element(ids[next]) as Any, notification: .focusedUIElementChanged)
        }
        switch e.keyCode {
        case 53: if bedroom.phase == .lightsOut { bedroom.lampOn() } else { renderer?.focus = nil }
        case 48: move(e.modifierFlags.contains(.shift) ? -1 : 1)
        case 124: move(1)
        case 123: move(-1)
        case 36, 49, 76: if let i = now { act(on: ids[i]) } else { anyKey() }
        default: anyKey()
        }
    }

    func anyKey() {
        renderer?.focus = nil
        let before = bedroom.asleep.count
        bedroom.pressAnything()
        if bedroom.asleep.count != before { thump() }
    }

    // MARK: Right-click

    override func menu(for e: NSEvent) -> NSMenu? {
        guard bedroom.prefs.seenLetter, let id = person(at: here(e)), let s = bedroom.sleepers.first(where: { $0.id == id }) else { return nil }
        menuTarget = id
        let m = NSMenu(title: s.name)
        if s.status != .late { m.addItem(withTitle: s.status == .awake ? "Tuck In \(s.name)" : "Wake \(s.name)", action: #selector(menuToggle), keyEquivalent: "") }
        let stay = m.addItem(withTitle: "Let \(s.name) Stay Up Late", action: #selector(menuStay), keyEquivalent: "")
        stay.state = s.status == .late ? .on : .off
        m.items.forEach { $0.target = self }
        return m
    }
    @objc private func menuToggle() { if let id = menuTarget { act(on: id) } }
    @objc private func menuStay() { if let id = menuTarget { bedroom.setStaysUp(id, status(id) != .late) } }
    func validateMenuItem(_ item: NSMenuItem) -> Bool { bedroom.phase != .lightsOut }

    // MARK: Tooltips: who is this, really?

    private func updateTips() {
        guard let l = renderer?.layout else { return }
        let key = "\(l.size)|" + bedroom.sleepers.map(\.id).joined(separator: "|")
        guard key != tipKey else { return }
        tipKey = key
        removeAllToolTips()
        tips = bedroom.sleepers.map(\.id)
        for i in tips.indices { addToolTip(l.hitRect(i), owner: self, userData: UnsafeMutableRawPointer(bitPattern: i + 1)) }
        window?.invalidateCursorRects(for: self)
        NSAccessibility.post(element: self, notification: .layoutChanged)
    }

    @objc func view(_ view: NSView, stringForToolTip tag: NSView.ToolTipTag, point: NSPoint, userData: UnsafeMutableRawPointer?) -> String {
        let i = Int(bitPattern: userData) - 1
        guard tips.indices.contains(i), let s = bedroom.sleepers.first(where: { $0.id == tips[i] }) else { return "" }
        return [s.name, SmallPrint.text(s.facts, now: Date())].compactMap { $0 }.joined(separator: "\n")
    }

    // MARK: VoiceOver

    override func isAccessibilityElement() -> Bool { false }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityLabel() -> String? { "Bedroom" }

    private func element(_ id: String) -> Spot? {
        guard bedroom.sleepers.contains(where: { $0.id == id }) else { return nil }
        if let e = people[id] { return e }
        let e = Spot(parent: self, facts: { [weak self] in self?.facts(id) ?? Spot.Facts() }, press: { [weak self] in self?.act(on: id) },
                     focus: { [weak self] in self?.renderer?.focus = id },
                     extra: { [weak self] in if let self { bedroom.setStaysUp(id, status(id) != .late) } })
        people[id] = e
        return e
    }

    private func facts(_ id: String) -> Spot.Facts {
        guard let s = bedroom.sleepers.first(where: { $0.id == id }) else { return Spot.Facts() }
        let (value, help) = switch s.status {
        case .awake: ("awake", "Tucks it in and hides the app.")
        case .asleep: ("asleep", "Wakes it up.")
        case .late: ("staying up late", "")
        }
        return Spot.Facts(label: s.name, value: value, help: help, frame: screenRect(rect(of: id)), focused: renderer?.focus == id,
                          extra: s.status == .late ? "Back to normal bedtime" : "Let it stay up late")
    }

    override func accessibilityChildren() -> [Any]? {
        guard bedroom.prefs.seenLetter else { return [] }
        return bedroom.sleepers.compactMap { element($0.id) } + [lampElement]
    }

    private func screenRect(_ r: CGRect) -> NSRect { window?.convertToScreen(convert(r, to: nil)) ?? .zero }
    private func rect(of id: String) -> CGRect {
        guard let l = renderer?.layout, let i = bedroom.sleepers.firstIndex(where: { $0.id == id }) else { return .zero }
        return l.hitRect(i)
    }
}

/// Something in the room, as VoiceOver sees it. AppKit declares these methods without an actor but always calls them on the main thread.
final class Spot: NSAccessibilityElement, @unchecked Sendable {
    struct Facts: Sendable { var label = "", value = "", help = "", frame = CGRect.zero, focused = false, extra: String? }
    private let facts: @MainActor @Sendable () -> Facts
    private let press: @MainActor @Sendable () -> Void
    private let focus: @MainActor @Sendable () -> Void
    private let extra: @MainActor @Sendable () -> Void

    @MainActor
    init(parent: NSView, facts: @escaping @MainActor @Sendable () -> Facts, press: @escaping @MainActor @Sendable () -> Void,
         focus: @escaping @MainActor @Sendable () -> Void = {}, extra: @escaping @MainActor @Sendable () -> Void = {}) {
        self.facts = facts; self.press = press; self.focus = focus; self.extra = extra
        super.init()
        setAccessibilityParent(parent)
        setAccessibilityRole(.button)
    }

    private var now: Facts { let f = facts; return MainActor.assumeIsolated { f() } }
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityLabel() -> String? { now.label }
    override func accessibilityValue() -> Any? { now.value }
    override func accessibilityHelp() -> String? { now.help }
    override func accessibilityFrame() -> NSRect { now.frame }
    override func isAccessibilityFocused() -> Bool { now.focused }
    override func setAccessibilityFocused(_ on: Bool) { let f = focus; if on { MainActor.assumeIsolated { f() } } }
    override func accessibilityPerformPress() -> Bool { let f = press; MainActor.assumeIsolated { f() }; return true }
    override func accessibilityCustomActions() -> [NSAccessibilityCustomAction]? {
        guard let name = now.extra else { return nil }
        let extra = extra
        return [NSAccessibilityCustomAction(name: name) { MainActor.assumeIsolated { extra() }; return true }]
    }
}
