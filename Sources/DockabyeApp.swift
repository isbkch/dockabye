import SwiftUI

@main
struct DockabyeApp: App {
    @NSApplicationDelegateAdaptor(Delegate.self) private var delegate

    var body: some Scene {
        Settings { SettingsView(bedroom: delegate.home.bedroom) }
            .commands { BedtimeCommands(home: delegate.home, bedroom: delegate.home.bedroom) }
    }
}

@MainActor
final class Delegate: NSObject, NSApplicationDelegate {
    let home = Home()
    #if DEBUG
    private var driver: Driver?
    #endif

    func applicationDidFinishLaunching(_ n: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        home.show()
        NSApp.activate()
        #if DEBUG
        driver = Driver(home: home)
        #endif
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows v: Bool) -> Bool { home.show(); return false }
    func applicationDidBecomeActive(_ n: Notification) { home.applicationActivityChanged() }
    func applicationDidResignActive(_ n: Notification) { home.applicationActivityChanged() }
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
}

struct BedtimeCommands: Commands {
    let home: Home
    @Bindable var bedroom: Bedroom

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Open Bedroom") { home.show() }.keyboardShortcut("0")
        }
        CommandGroup(replacing: .undoRedo) { UndoButtons(bedroom: bedroom) }
        CommandMenu("Bedtime") {
            Button("Tuck In the Next One") { bedroom.pressAnything() }
                .keyboardShortcut(.return, modifiers: .command).disabled(bedroom.phase != .bedtime || bedroom.awake.isEmpty || locked)
            Button("Tuck In Everybody") { bedroom.tuckEverybody() }
                .keyboardShortcut("t").disabled(bedroom.phase == .lightsOut || bedroom.awake.isEmpty || locked)
            Button("Wake Everybody") { bedroom.wakeEverybody() }
                .keyboardShortcut("w", modifiers: [.command, .shift]).disabled(bedroom.asleep.isEmpty || locked)
            Divider()
            Button(bedroom.phase == .lightsOut ? "Turn the Lamp Back On" : "Turn Off the Lamp") { bedroom.pressLamp() }
                .keyboardShortcut("l").disabled(!(bedroom.phase == .lightsOut || (bedroom.phase == .bedtime && bedroom.everybodyAsleep)) || locked)
            if bedroom.phase == .morning { Button("Start Bedtime") { bedroom.startBedtime() }.keyboardShortcut("b") }
            Divider()
            Toggle("Play the Lullaby", isOn: $bedroom.prefs.sound).keyboardShortcut("m", modifiers: [.command, .shift])
        }
        CommandGroup(before: .toolbar) {
            Toggle("Little Hands", isOn: Binding(get: { home.littleHands }, set: { home.setLittleHands($0) }))
                .keyboardShortcut("k").disabled(locked)
        }
        CommandGroup(before: .windowList) {
            Button("The Quilt") { home.showQuilt() }.keyboardShortcut("u")
        }
        CommandGroup(replacing: .help) {
            Button("How Bedtime Works") { bedroom.showHelp() }
        }
    }
    private var locked: Bool { !bedroom.prefs.seenLetter }
}

/// Rebuilt whenever anyone moves, so the titles always name the right app.
private struct UndoButtons: View {
    var bedroom: Bedroom
    var body: some View {
        let _ = (bedroom.sleepers, bedroom.nights, bedroom.phase)
        let u = bedroom.undo
        Button(u.canUndo ? u.undoMenuItemTitle : "Undo") { textUndo("undo:") || run { u.undo() } }
            .keyboardShortcut("z").disabled(!u.canUndo && !editing)
        Button(u.canRedo ? u.redoMenuItemTitle : "Redo") { textUndo("redo:") || run { u.redo() } }
            .keyboardShortcut("z", modifiers: [.command, .shift]).disabled(!u.canRedo && !editing)
    }
    private var editing: Bool { NSApp.keyWindow?.firstResponder is NSTextView }
    private func textUndo(_ s: String) -> Bool { editing && NSApp.sendAction(Selector((s)), to: nil, from: nil) }
    private func run(_ f: () -> Void) -> Bool { f(); return true }
}

private extension Button where Label == Text {
    init(_ title: String, action: @escaping @MainActor () -> Bool) { self.init(action: { _ = action() }) { Text(title) } }
}
