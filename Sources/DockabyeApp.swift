import AppKit

@main
enum Main {
    @MainActor static func main() {
        // Dockabye remembers its own evening, so AppKit has nothing to restore (or to ask about at bedtime).
        UserDefaults.standard.register(defaults: ["ApplePersistenceIgnoreState": true, "NSQuitAlwaysKeepsWindows": false])
        let app = NSApplication.shared
        let delegate = Delegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class Delegate: NSObject, NSApplicationDelegate {
    private let home = Home()
    private lazy var menus = Menus(home: home)
    #if DEBUG
    private var driver: Driver?
    #endif

    func applicationWillFinishLaunching(_ n: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        menus.install()
    }
    func applicationDidFinishLaunching(_ n: Notification) {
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
}
