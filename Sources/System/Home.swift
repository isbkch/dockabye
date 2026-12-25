import AppKit
import Observation
import SwiftUI

/// Wires the bedroom to the real Mac: windows, sound, waking up, little hands.
@MainActor @Observable
final class Home: NSObject, NSWindowDelegate {
    let bedroom: Bedroom
    @ObservationIgnored let room: RoomView
    @ObservationIgnored let icons = Icons()
    @ObservationIgnored private let hands: AppHands
    @ObservationIgnored private let sound = Sound()
    @ObservationIgnored private let teller: Storyteller
    @ObservationIgnored private var window: NSWindow?
    @ObservationIgnored private var quiltWindow: NSWindow?
    @ObservationIgnored private var settingsWindow: NSWindow?
    @ObservationIgnored private var refreshing: Task<Void, Never>?
    @ObservationIgnored private var telling: Task<Void, Never>?
    @ObservationIgnored private var told: Set<String> = []
    @ObservationIgnored private var keys: Any?
    @ObservationIgnored private var escapeTimer: Timer?
    private(set) var littleHands = false
    private(set) var escaping = 0.0
    private(set) var explaining = false

    static var support: URL {
        #if DEBUG
        if let p = ProcessInfo.processInfo.environment["DOCKABYE_HOME"] { return URL(fileURLWithPath: p, isDirectory: true) }
        #endif
        return URL.applicationSupportDirectory.appendingPathComponent("Dockabye", isDirectory: true)
    }

    override init() {
        let file = Self.support.appendingPathComponent("bedtime.json")
        let prefs = (try? JSONDecoder().decode(Prefs.self, from: Data(contentsOf: file))) ?? Prefs()
        teller = Storyteller(url: Self.support.appendingPathComponent("lines.json"))
        let mac = WorkspaceHands()
        var hands: AppHands = mac
        #if DEBUG
        if let n = ProcessInfo.processInfo.environment["DOCKABYE_CROWD"].flatMap(Int.init) {
            hands = CrowdHands(count: n, refusing: Set((ProcessInfo.processInfo.environment["DOCKABYE_REFUSE"] ?? "").split(separator: ",").compactMap { Int($0) }))
        }
        #endif
        self.hands = hands
        bedroom = Bedroom(hands: hands, log: NightLog(url: Self.support.appendingPathComponent("quilt.json")), prefs: prefs, savePrefs: { p in
            try? FileManager.default.createDirectory(at: Self.support, withIntermediateDirectories: true)
            try? JSONEncoder().encode(p).write(to: file, options: .atomic)
        })
        room = RoomView(bedroom: bedroom, icons: icons)
        super.init()
        let icons = icons
        bedroom.colors = { [weak bedroom] id in icons.colors(id: id, path: bedroom?.sleepers.first { $0.id == id }?.path ?? "") }
        bedroom.onMoment = { [weak self] m in self?.moment(m) }
        bedroom.open()
        mac.onChange = { [weak self] in self?.somethingMoved() }
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(self, selector: #selector(screenWoke), name: NSWorkspace.screensDidWakeNotification, object: nil)
        nc.addObserver(self, selector: #selector(screenWoke), name: NSWorkspace.didWakeNotification, object: nil)
        keys = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] e in
            nonisolated(unsafe) let event = e
            return MainActor.assumeIsolated { self?.guardKeys(event) ?? true } ? e : nil
        }
        followMusic()
    }

    // MARK: Main window

    func show() {
        if window == nil {
            let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let size = NSSize(width: min(1180, screen.width * 0.9), height: min(760, screen.height * 0.9))
            let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
            w.title = "Dockabye"
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.isReleasedWhenClosed = false
            w.isRestorable = false
            w.contentMinSize = NSSize(width: 720, height: 540)
            w.collectionBehavior = [.fullScreenPrimary]
            w.backgroundColor = NSColor(red: 0.10, green: 0.13, blue: 0.20, alpha: 1)
            w.delegate = self
            w.tabbingMode = .disallowed
            let host = NSHostingView(rootView: Nursery(bedroom: bedroom, home: self))
            host.sizingOptions = []
            w.contentView = host
            w.center()
            w.setFrameAutosaveName("Bedroom")
            window = w
        }
        let first = window?.isVisible != true
        window?.makeKeyAndOrderFront(nil)
        focusRoom()
        if first, bedroom.prefs.seenLetter, bedroom.prefs.littleHands { setLittleHands(true) }
        writeLines()
    }

    func focusRoom() { DispatchQueue.main.async { [self] in room.window?.makeFirstResponder(room) } }

    func windowDidBecomeKey(_ n: Notification) { somethingMoved() }
    func windowDidChangeOcclusionState(_ n: Notification) { updateMusic() }
    func applicationActivityChanged() { updateMusic() }

    // MARK: Moments

    private func moment(_ m: Bedroom.Moment) {
        room.renderer?.react(to: m)
        switch m {
        case .tucked: sound.play(.tuck)
        case .woke: sound.play(.wake)
        case .refused, .notYet: sound.play(.refuse)
        case .lampOff, .lampOn: sound.play(.lamp)
        case .joined: sound.play(.hello); writeLines()
        case .left: break
        }
    }

    private func somethingMoved() {
        // Notifications arrive in bursts; look once, a moment later.
        refreshing?.cancel()
        refreshing = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            self?.bedroom.refresh()
        }
    }

    @objc private func screenWoke() { bedroom.screenWoke() }

    /// Calls itself again whenever anything it read has changed.
    private func followMusic() {
        withObservationTracking { updateMusic() } onChange: { [weak self] in
            Task { @MainActor in self?.followMusic() }
        }
    }

    private func updateMusic() {
        let p = bedroom.prefs
        let audible = window?.occlusionState.contains(.visible) ?? false
        sound.room(awake: bedroom.awake.count, asleep: bedroom.asleep.count, lightsOut: bedroom.phase == .lightsOut)
        sound.update(on: p.sound && p.seenLetter && audible && NSApp.isActive && bedroom.phase != .morning, volume: p.volume)
    }

    // MARK: Tonight's lines

    private func writeLines() {
        guard bedroom.prefs.usesModel, Storyteller.isAvailable else { return }
        let before = telling
        telling = Task { [weak self] in
            await before?.value
            guard let list = self?.bedroom.sleepers else { return }
            for s in list where s.status == .awake && !LineBank.knows(s.id) {
                guard let self, self.bedroom.prefs.usesModel, !self.told.contains(s.id) else { continue }
                self.told.insert(s.id)
                if let line = await self.teller.line(id: s.id, name: s.name, category: s.category) { self.bedroom.setLine(line, for: s.id) }
            }
        }
    }

    // MARK: Little hands: a full-screen room that keys and clicks cannot leave

    func setLittleHands(_ on: Bool) {
        guard on != littleHands, let window else { return }
        littleHands = on
        escaping = 0
        explaining = on
        if on { Task { [weak self] in try? await Task.sleep(for: .seconds(7)); self?.explaining = false } }
        if on != window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) } else { applyLock() }
        if !on { NSApp.presentationOptions = window.styleMask.contains(.fullScreen) ? [.fullScreen, .autoHideDock, .autoHideMenuBar] : [] }
        focusRoom()
    }

    func window(_ window: NSWindow, willUseFullScreenPresentationOptions proposed: NSApplication.PresentationOptions = []) -> NSApplication.PresentationOptions {
        littleHands ? [.fullScreen, .hideDock, .hideMenuBar, .disableProcessSwitching, .disableHideApplication, .disableAppleMenu] : proposed
    }
    func windowDidEnterFullScreen(_ n: Notification) { applyLock(); focusRoom() }
    func windowDidExitFullScreen(_ n: Notification) {
        if littleHands { littleHands = false }
        focusRoom()
    }
    func windowDidFailToEnterFullScreen(_ window: NSWindow) { littleHands = false }

    private func applyLock() {
        guard littleHands else { return }
        NSApp.presentationOptions = [.fullScreen, .hideDock, .hideMenuBar, .disableProcessSwitching, .disableHideApplication, .disableAppleMenu]
    }

    /// Returns whether the event may continue on its way.
    private func guardKeys(_ e: NSEvent) -> Bool {
        guard littleHands else { return true }
        if e.keyCode == 53 {
            if e.type == .keyUp { stopEscaping() } else if escapeTimer == nil {
                if bedroom.phase == .lightsOut { bedroom.lampOn() }
                escapeTimer = Timer.scheduledTimer(withTimeInterval: 1 / 60, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        self.escaping += 1 / 90
                        if self.escaping >= 1 { self.stopEscaping(); self.setLittleHands(false) }
                    }
                }
            }
        } else if e.type == .keyDown, !e.isARepeat { room.anyKey() }
        return false
    }

    private func stopEscaping() {
        escapeTimer?.invalidate()
        escapeTimer = nil
        escaping = 0
    }

    // MARK: The other windows

    func showSettings() {
        if settingsWindow == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(bedroom: bedroom)))
            w.styleMask = [.titled, .closable]
            w.title = "Dockabye Settings"
            w.isReleasedWhenClosed = false
            w.isRestorable = false
            w.center()
            settingsWindow = w
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    func showAbout() {
        let words = NSAttributedString(string: "Your apps, in bed.\nMade for small hands and tired grown-ups.",
                                       attributes: [.font: NSFont(name: "GillSans", size: 13) ?? .systemFont(ofSize: 12), .foregroundColor: NSColor.labelColor,
                                                    .paragraphStyle: { let p = NSMutableParagraphStyle(); p.alignment = .center; p.lineSpacing = 2; return p }()])
        // Straight from the bundle: the system's icon cache can lag behind a fresh copy of the app.
        let icon = NSImage(named: "AppIcon") ?? NSApp.applicationIconImage ?? NSImage()
        icon.size = NSSize(width: 128, height: 128)
        NSApp.orderFrontStandardAboutPanel(options: [.credits: words, .applicationIcon: icon])
    }


    func showQuilt() {
        if quiltWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 640), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
            w.title = "The Quilt"
            w.titlebarAppearsTransparent = true
            w.isReleasedWhenClosed = false
            w.isRestorable = false
            w.contentMinSize = NSSize(width: 460, height: 420)
            w.tabbingMode = .disallowed
            let host = NSHostingView(rootView: QuiltWall(bedroom: bedroom))
            host.sizingOptions = []
            w.contentView = host
            w.center()
            w.setFrameAutosaveName("Quilt")
            quiltWindow = w
        }
        quiltWindow?.makeKeyAndOrderFront(nil)
    }

    #if DEBUG
    var mainWindow: NSWindow? { window }
    var soundRunning: Bool { sound.isRunning }
    #endif
}
