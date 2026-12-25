import AppKit

/// The menu bar. Built by hand so every title and enabled state is worked out at the moment it is needed.
@MainActor
final class Menus: NSObject, NSMenuItemValidation {
    private let home: Home
    private var bedroom: Bedroom { home.bedroom }
    init(home: Home) { self.home = home }

    private func item(_ title: String, _ action: Selector?, _ key: String = "", _ mods: NSEvent.ModifierFlags = .command, mine: Bool = true) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.keyEquivalentModifierMask = mods
        if mine { i.target = self }
        return i
    }

    private func menu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let top = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let m = NSMenu(title: title)
        m.items = items
        top.submenu = m
        return top
    }

    func install() {
        let services = NSMenuItem(title: "Services", action: nil, keyEquivalent: "")
        services.submenu = NSMenu(title: "Services")
        NSApp.servicesMenu = services.submenu
        let line = NSMenuItem.separator
        let app = menu("Dockabye", [
            item("About Dockabye", #selector(about)), line(),
            item("Settings…", #selector(settings), ","), line(),
            services, line(),
            item("Hide Dockabye", #selector(NSApplication.hide(_:)), "h", mine: false),
            item("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option], mine: false),
            item("Show All", #selector(NSApplication.unhideAllApplications(_:)), mine: false), line(),
            item("Quit Dockabye", #selector(NSApplication.terminate(_:)), "q", mine: false),
        ])
        let file = menu("File", [
            item("Open Bedroom", #selector(openBedroom), "0"),
            item("Save Quilt as Picture…", #selector(saveQuilt), "s"), line(),
            item("Close", #selector(NSWindow.performClose(_:)), "w", mine: false),
        ])
        let edit = menu("Edit", [
            item("Undo", #selector(undo), "z"), item("Redo", #selector(redo), "z", [.command, .shift]), line(),
            item("Cut", #selector(NSText.cut(_:)), "x", mine: false), item("Copy", #selector(NSText.copy(_:)), "c", mine: false),
            item("Paste", #selector(NSText.paste(_:)), "v", mine: false), item("Select All", #selector(NSText.selectAll(_:)), "a", mine: false),
        ])
        let view = menu("View", [
            item("Little Hands", #selector(littleHands), "k"),      // macOS adds Enter Full Screen itself
        ])
        let bedtime = menu("Bedtime", [
            item("Tuck In the Next One", #selector(tuckNext), "\r"),
            item("Tuck In Everybody", #selector(tuckAll), "t"),
            item("Wake Everybody", #selector(wakeAll), "e"), line(),
            item("Turn Off the Lamp", #selector(lamp), "l"),
            item("Start Bedtime", #selector(startBedtime), "b"), line(),
            item("Play the Lullaby", #selector(lullaby), "m", [.command, .shift]),
        ])
        let window = menu("Window", [
            item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m", mine: false),
            item("Zoom", #selector(NSWindow.performZoom(_:)), mine: false), line(),
            item("The Quilt", #selector(quilt), "u"), line(),
            item("Bring All to Front", #selector(NSApplication.arrangeInFront(_:)), mine: false),
        ])
        let help = menu("Help", [item("How Bedtime Works", #selector(howItWorks), "?")])
        NSApp.windowsMenu = window.submenu
        NSApp.helpMenu = help.submenu
        let bar = NSMenu()
        bar.items = [app, file, edit, view, bedtime, window, help]
        NSApp.mainMenu = bar
    }

    /// The field being typed in, if any: it keeps its own undo.
    private var editor: NSTextView? { NSApp.keyWindow?.firstResponder as? NSTextView }
    private var undoer: UndoManager { editor?.undoManager ?? bedroom.undo }

    func validateMenuItem(_ i: NSMenuItem) -> Bool {
        let ready = bedroom.prefs.seenLetter
        switch i.action {
        case #selector(undo):
            i.title = undoer.canUndo ? undoer.undoMenuItemTitle : "Undo"
            return undoer.canUndo
        case #selector(redo):
            i.title = undoer.canRedo ? undoer.redoMenuItemTitle : "Redo"
            return undoer.canRedo
        case #selector(saveQuilt): return !bedroom.nights.isEmpty
        case #selector(littleHands): i.state = home.littleHands ? .on : .off; return ready
        case #selector(tuckNext): return ready && bedroom.phase == .bedtime && !bedroom.awake.isEmpty
        case #selector(tuckAll): return ready && bedroom.phase != .lightsOut && !bedroom.awake.isEmpty
        case #selector(wakeAll): return ready && !bedroom.asleep.isEmpty
        case #selector(lamp):
            i.title = bedroom.phase == .lightsOut ? "Turn the Lamp Back On" : "Turn Off the Lamp"
            return ready && (bedroom.phase == .lightsOut || bedroom.phase == .bedtime && bedroom.everybodyAsleep)
        case #selector(startBedtime): return ready && bedroom.phase == .morning
        case #selector(lullaby): i.state = bedroom.prefs.sound ? .on : .off; return true
        case #selector(howItWorks): return ready && !home.littleHands
        default: return true
        }
    }

    @objc private func about() { home.showAbout() }
    @objc private func settings() { home.showSettings() }
    @objc private func openBedroom() { home.show() }
    @objc private func saveQuilt() { home.showQuilt(); QuiltWall.save(bedroom.nights) { [bedroom] in bedroom.trouble = $0 } }
    @objc private func undo() { undoer.undo() }
    @objc private func redo() { undoer.redo() }
    @objc private func littleHands() { home.show(); home.setLittleHands(!home.littleHands) }
    @objc private func tuckNext() { bedroom.pressAnything() }
    @objc private func tuckAll() { bedroom.tuckEverybody() }
    @objc private func wakeAll() { bedroom.wakeEverybody() }
    @objc private func lamp() { bedroom.pressLamp() }
    @objc private func startBedtime() { bedroom.startBedtime() }
    @objc private func lullaby() { bedroom.prefs.sound.toggle() }
    @objc private func quilt() { home.showQuilt() }
    @objc private func howItWorks() { home.show(); bedroom.showHelp() }
}
