#if DEBUG
import AppKit

/// Test driver, debug builds only. Reads commands from a file and posts real NSEvents into this app's own queue,
/// so hit-testing, gestures, menus and the responder chain are the ones a person would use.
@MainActor
final class Driver {
    private let home: Home
    private let input: URL, output: URL
    private var offset = 0
    private var timer: Timer?
    private var queue: [String] = []
    private var busy = false

    init?(home: Home) {
        guard let p = ProcessInfo.processInfo.environment["DOCKABYE_DRIVE"] else { return nil }
        self.home = home
        input = URL(fileURLWithPath: p + "/in")
        output = URL(fileURLWithPath: p + "/out")
        try? Data().write(to: input)
        try? Data().write(to: output)
        let t = Timer(timeInterval: 0.02, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.poll() } }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        say("ready \(home.mainWindow?.windowNumber ?? 0)")
    }

    private func say(_ s: String) {
        guard let h = try? FileHandle(forWritingTo: output) else { return }
        h.seekToEndOfFile(); h.write(Data((s + "\n").utf8)); try? h.close()
    }

    private func poll() {
        if let d = try? Data(contentsOf: input), d.count > offset, let s = String(data: d[offset...], encoding: .utf8), s.hasSuffix("\n") {
            offset = d.count
            queue += s.split(separator: "\n").map(String.init)
        }
        guard !busy, !queue.isEmpty else { return }
        let line = queue.removeFirst()
        busy = true
        Task { await run(line); say("ok \(line)"); busy = false }
    }

    private var window: NSWindow? { NSApp.keyWindow ?? home.mainWindow }

    private func mouse(_ t: NSEvent.EventType, _ x: Double, _ y: Double, clicks: Int = 1) {
        guard let w = window, let v = w.contentView else { return }
        let p = NSPoint(x: x, y: v.bounds.height - y)
        if let e = NSEvent.mouseEvent(with: t, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: clicks, pressure: 1) { NSApp.postEvent(e, atStart: false) }
    }

    private func key(_ t: NSEvent.EventType, _ code: UInt16, _ chars: String, _ mods: NSEvent.ModifierFlags) {
        if mods.contains(.shift), let c = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: t == .keyDown) {
            // With Shift, the letters an event carries are easy to get wrong by hand; let the keyboard layout fill them in.
            c.flags = mods.contains(.command) ? [.maskCommand, .maskShift] : .maskShift
            if let e = NSEvent(cgEvent: c) { NSApp.postEvent(e, atStart: false) }
            return
        }
        guard let w = window, let e = NSEvent.keyEvent(with: t, location: .zero, modifierFlags: mods, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, characters: chars, charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code) else { return }
        NSApp.postEvent(e, atStart: false)
    }

    private func wait(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }

    private func find(_ label: String, in e: Any?, depth: Int = 0) -> NSRect? {
        guard depth < 40, let o = e as? NSObject, let a = o as? any NSAccessibilityProtocol else { return nil }
        for t in [a.accessibilityLabel(), a.accessibilityTitle(), a.accessibilityValue() as? String] where t == label { let f = a.accessibilityFrame(); if f.width > 0 { return f } }
        for c in a.accessibilityChildren() ?? [] { if let r = find(label, in: c, depth: depth + 1) { return r } }
        return nil
    }

    private func tree(_ e: Any?, _ depth: Int = 0) -> [String] {
        guard depth < 30, let a = e as? any NSAccessibilityProtocol else { return [] }
        let role = a.accessibilityRole()?.rawValue ?? "?"
        let bits = [a.accessibilityLabel(), a.accessibilityTitle(), (a.accessibilityValue()).map { "\($0)" }, a.accessibilityHelp()].compactMap { $0 }.filter { !$0.isEmpty }
        let me = String(repeating: "  ", count: depth) + role + " " + bits.joined(separator: " | ")
        return [me] + (a.accessibilityChildren() ?? []).flatMap { tree($0, depth + 1) }
    }

    private func run(_ line: String) async {
        let w = line.split(separator: " ").map(String.init)
        func n(_ i: Int) -> Double { w.indices.contains(i) ? Double(w[i]) ?? 0 : 0 }
        let rest = w.dropFirst().joined(separator: " ")
        switch w[0] {
        case "click": mouse(.leftMouseDown, n(1), n(2)); await wait(40); mouse(.leftMouseUp, n(1), n(2)); await wait(30)
        case "down": mouse(.leftMouseDown, n(1), n(2))
        case "up": mouse(.leftMouseUp, n(1), n(2))
        case "move": mouse(.mouseMoved, n(1), n(2))
        case "drag":     // x y dy ms
            mouse(.leftMouseDown, n(1), n(2)); let steps = max(4, Int(n(4) / 12))
            for i in 1...steps { mouse(.leftMouseDragged, n(1), n(2) + n(3) * Double(i) / Double(steps)); await wait(12) }
            if w.last != "hold" { mouse(.leftMouseUp, n(1), n(2) + n(3)) }
        case "app":      // act on a sleeper by bundle id: app click|drag <id> [dy]
            guard let i = home.bedroom.sleepers.firstIndex(where: { $0.id == w[2] }), let l = home.room.renderer?.layout else { say("no such sleeper"); return }
            let c = l.headCenter(i)
            if w[1] == "click" { await run("click \(c.x) \(c.y)") } else if w[1] == "move" { await run("move \(c.x) \(c.y)") } else { await run("drag \(c.x) \(c.y + l.head * 0.6) \(n(3)) \(w.count > 4 ? w[4] : "300") \(w.last == "hold" ? "hold" : "")") }
        case "lamp": if let l = home.room.renderer?.layout { await run("click \(l.lamp.x) \(l.lamp.y)") }
        case "tap":
            var r: NSRect?
            for win in NSApp.windows where win.isVisible && r == nil { if let f = find(rest, in: win) { r = f; win.makeKeyAndOrderFront(nil); await wait(60)
                let p = win.convertPoint(fromScreen: NSPoint(x: f.midX, y: f.midY)); mouse(.leftMouseDown, p.x, (win.contentView?.bounds.height ?? 0) - p.y); await wait(50); mouse(.leftMouseUp, p.x, (win.contentView?.bounds.height ?? 0) - p.y); await wait(60) } }
            if r == nil { say("not found: \(rest)") }
        case "key":      // key <code> <char> [cmd,shift]
            var m: NSEvent.ModifierFlags = []; let f = w.count > 3 ? w[3] : ""
            if f.contains("cmd") { m.insert(.command) }; if f.contains("shift") { m.insert(.shift) }
            key(.keyDown, UInt16(n(1)), w.count > 2 ? w[2] : "", m); await wait(15); key(.keyUp, UInt16(n(1)), w.count > 2 ? w[2] : "", m); await wait(15)
        case "keydown": key(.keyDown, UInt16(n(1)), "x", [])
        case "keyup": key(.keyUp, UInt16(n(1)), "x", [])
        case "type": for c in rest { key(.keyDown, 0, String(c), []); key(.keyUp, 0, String(c), []); await wait(10) }
        case "scroll":   // x y dy steps: two-finger swipe
            guard let win = window, let v = win.contentView else { return }
            let H = NSScreen.screens[0].frame.height   // the event carries no window, so its screen point is read as a window point
            for i in 0...Int(n(4)) + 1 {
                guard let c = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: Int32(i == 0 || i > Int(n(4)) ? 0 : n(3)), wheel2: 0, wheel3: 0) else { return }
                c.location = CGPoint(x: n(1), y: H - (v.bounds.height - n(2)))
                c.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
                c.setIntegerValueField(.scrollWheelEventScrollPhase, value: i == 0 ? 1 : i > Int(n(4)) ? 4 : 2)
                c.setIntegerValueField(.mouseEventWindowUnderMousePointer, value: Int64(win.windowNumber)); c.setIntegerValueField(.mouseEventWindowUnderMousePointerThatCanHandleThisEvent, value: Int64(win.windowNumber))
                if let e = NSEvent(cgEvent: c) { home.room.scrollWheel(with: e) }
                await wait(12)
            }
        case "menu":     // menu Bedtime>Tuck In Everybody
            let parts = rest.split(separator: ">").map(String.init); var m = NSApp.mainMenu; var item: NSMenuItem?
            for p in parts { m?.update(); item = m?.items.first { $0.title == p }; m = item?.submenu }
            if let item, let host = item.menu { host.update(); if item.isEnabled { host.performActionForItem(at: host.index(of: item)) } else { say("disabled: \(rest)") } } else { say("no menu: \(rest)") }
        case "menus":
            func dump(_ m: NSMenu, _ d: Int) { m.update(); for i in m.items where !i.isSeparatorItem { say(String(repeating: "  ", count: d) + i.title + (i.isEnabled ? "" : " (off)") + (i.keyEquivalent.isEmpty ? "" : "  [\(i.keyEquivalentModifierMask.contains(.shift) ? "⇧" : "")\(i.keyEquivalentModifierMask.contains(.command) ? "⌘" : "")\(i.keyEquivalent)]")); if let s = i.submenu, !["Services"].contains(i.title) { dump(s, d + 1) } } }
            if let m = NSApp.mainMenu { dump(m, 0) }
        case "size": home.mainWindow?.setContentSize(NSSize(width: n(1), height: n(2)))
        case "look": NSApp.appearance = w[1] == "light" ? NSAppearance(named: .aqua) : NSAppearance(named: .darkAqua)
        case "ctx":      // ctx <id> <part of a title>: right-click, choose
            guard let i = home.bedroom.sleepers.firstIndex(where: { $0.id == w[1] }), let c = home.room.renderer?.layout.headCenter(i), let win = home.room.window,
                  let e = NSEvent.mouseEvent(with: .rightMouseDown, location: home.room.convert(c, to: nil), modifierFlags: [], timestamp: 0, windowNumber: win.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1),
                  let m = home.room.menu(for: e) else { say("no context menu"); return }
            m.items.forEach { say("  ctx: \($0.title) \($0.state == .on ? "✓" : "")") }
            let part = w.dropFirst(2).joined(separator: " ")
            if let k = m.items.firstIndex(where: { $0.title.contains(part) }), !part.isEmpty { m.performActionForItem(at: k) }
        case "cancel":   // closes the save panel; it is never confirmed from here, because where it saves belongs to the user
            guard let p = NSApp.windows.compactMap({ $0 as? NSSavePanel }).first(where: \.isVisible) else { say("no panel"); return }
            p.cancel(nil)
        case "export": say("export: \(QuiltWall.write(home.bedroom.nights, to: URL(fileURLWithPath: rest)) ?? "fine")")
        case "slow": home.room.renderer?.slowness = Float(n(1))
        case "calm": home.room.forceCalm(w[1] == "on")
        case "wait": await wait(Int(n(1)))
        case "stats0": home.room.renderer?.resetFrameTimes()
        case "stats":
            let t = (home.room.renderer?.frameTimes ?? []).sorted(); guard !t.isEmpty else { return }
            say(String(format: "frames %d median %.1f p95 %.1f p99 %.1f max %.1f ms fps %d", t.count, t[t.count / 2] * 1000, t[t.count * 95 / 100] * 1000, t[t.count * 99 / 100] * 1000, t.last! * 1000, home.room.preferredFramesPerSecond))
        case "state":
            let b = home.bedroom
            say("phase \(b.phase) little \(home.littleHands) focus \(home.room.renderer?.focus ?? "-") music \(home.soundRunning) nights \(b.nights.count) key \(NSApp.keyWindow?.title ?? "-") active \(NSApp.isActive) opts \(NSApp.presentationOptions.rawValue)")
            say("page \(b.page.line) / \(b.page.second ?? "") / \(b.page.smallPrint ?? "")")
            for s in b.sleepers { say("  \(s.id) \(s.status)\(s.settling ? " settling" : "")\(s.quit ? " quit" : "") “\(s.line)”") }
        case "ax": for win in NSApp.windows where win.isVisible { tree(win).forEach(say) }
        case "windows": for win in NSApp.windows where win.isVisible { say("window \(win.windowNumber) \(win.title) \(win.frame)") }
        case "unpick": if let n = home.bedroom.nights.last { home.bedroom.removeNight(n.day) }
        case "wake": home.bedroom.screenWoke()
        case "tip": if let i = home.bedroom.sleepers.first { say(SmallPrint.text(i.facts, now: Date()) ?? "-") }
        default: say("? \(line)")
        }
    }
}
#endif
