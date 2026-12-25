import AppKit
import Darwin
import IOKit.pwr_mgt

/// The real thing: sees, hides, quits and reopens ordinary apps through NSWorkspace. Needs no permission.
@MainActor
final class WorkspaceHands: AppHands {
    var onChange: (() -> Void)?
    private var tokens: [NSObjectProtocol] = []

    init() {
        let nc = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
                     NSWorkspace.didHideApplicationNotification, NSWorkspace.didUnhideApplicationNotification] {
            tokens.append(nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.onChange?() }
            })
        }
    }

    private func ordinary() -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && !$0.isTerminated && $0.processIdentifier != getpid()
                && $0.bundleIdentifier != Bundle.main.bundleIdentifier && Self.allowed($0)
        }
    }

    #if DEBUG
    /// Test runs may only ever see apps the test itself opened.
    static let only: Set<String>? = ProcessInfo.processInfo.environment["DOCKABYE_ONLY"].map { Set($0.split(separator: ",").map(String.init)) }
    static func allowed(_ a: NSRunningApplication) -> Bool { only.map { $0.contains(a.bundleIdentifier ?? "") } ?? true }
    #else
    static func allowed(_ a: NSRunningApplication) -> Bool { true }
    #endif

    static func id(_ a: NSRunningApplication) -> String { a.bundleIdentifier ?? a.bundleURL?.path ?? "pid-\(a.processIdentifier)" }

    func running() -> [RunningApp] {
        let windows = Self.windowCounts(), insomniacs = Self.keepingAwake(), dock = Self.dockOrder()
        var byID: [String: RunningApp] = [:]
        var order: [(id: String, launched: Date)] = []
        for a in ordinary() {
            let id = Self.id(a), pid = a.processIdentifier
            let family = [pid] + Self.children(pid)
            var facts = AppFacts(launched: a.launchDate, windows: windows[pid] ?? 0)
            for p in family {
                let u = Self.usage(p)
                facts.memory += u.memory
                facts.cpuSeconds += u.cpu
                if insomniacs.contains(p) { facts.keepsMacAwake = true }
            }
            if var twin = byID[id] {
                // Two copies of the same app share a pillow.
                twin.facts.windows += facts.windows
                twin.facts.memory += facts.memory
                twin.facts.cpuSeconds += facts.cpuSeconds
                twin.facts.keepsMacAwake = twin.facts.keepsMacAwake || facts.keepsMacAwake
                twin.hidden = twin.hidden && a.isHidden
                byID[id] = twin
            } else {
                byID[id] = RunningApp(id: id, name: a.localizedName ?? "Somebody", path: a.bundleURL?.path ?? "", category: Self.category(a.bundleURL),
                                      hidden: a.isHidden, facts: facts)
                order.append((id, a.launchDate ?? .distantPast))
            }
        }
        // Same order as the Dock, so you recognise the row. Guests line up after, by arrival.
        return order.sorted { l, r in
            let a = dock[l.id] ?? .max, b = dock[r.id] ?? .max
            return a != b ? a < b : l.launched < r.launched
        }.compactMap { byID[$0.id] }
    }

    func tuck(_ id: String, style: TuckStyle) async -> Bool {
        let apps = ordinary().filter { Self.id($0) == id }
        guard !apps.isEmpty else { return true }
        for a in apps { if style == .quit { a.terminate() } else { a.hide() } }
        // `hide()` reports false even when it works, so watch what happens instead.
        for i in 0..<(style == .quit ? 80 : 30) {
            if apps.allSatisfy({ $0.isTerminated || (style == .hide && $0.isHidden) }) { return true }
            if style == .hide, i == 12 { apps.forEach { $0.hide() } }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return apps.allSatisfy { $0.isTerminated || (style == .hide && $0.isHidden) }
    }

    func wake(_ id: String, path: String) async -> Bool {
        let apps = ordinary().filter { Self.id($0) == id }
        if !apps.isEmpty {
            apps.forEach { $0.unhide() }
            for _ in 0..<20 {
                if apps.allSatisfy({ !$0.isHidden }) { return true }
                try? await Task.sleep(for: .milliseconds(100))
            }
            return true
        }
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) ?? URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        let c = NSWorkspace.OpenConfiguration()
        c.activates = false
        c.addsToRecentItems = false
        return (try? await NSWorkspace.shared.openApplication(at: url, configuration: c)) != nil
    }

    func turnOff(_ what: LightsOut) {
        let arg: String
        switch what {
        case .display: arg = "displaysleepnow"
        case .mac: arg = "sleepnow"
        case .nothing: return
        }
        #if DEBUG
        if ProcessInfo.processInfo.environment["DOCKABYE_NO_SLEEP"] != nil { NSLog("Dockabye: would run pmset \(arg)"); return }
        #endif
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        p.arguments = [arg]
        try? p.run()
    }

    // MARK: What the Mac knows

    private static func dockOrder() -> [String: Int] {
        guard let apps = CFPreferencesCopyAppValue("persistent-apps" as CFString, "com.apple.dock" as CFString) as? [[String: Any]] else { return ["com.apple.finder": -1] }
        var r = ["com.apple.finder": -1]
        for (i, a) in apps.enumerated() {
            if let id = (a["tile-data"] as? [String: Any])?["bundle-identifier"] as? String, r[id] == nil { r[id] = i }
        }
        return r
    }

    private static func windowCounts() -> [pid_t: Int] {
        let list = CGWindowListCopyWindowInfo([.excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        var r: [pid_t: Int] = [:]
        for w in list where (w[kCGWindowLayer as String] as? Int) == 0 && (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.05 {
            guard let pid = w[kCGWindowOwnerPID as String] as? pid_t, let b = w[kCGWindowBounds as String] as? [String: Double],
                  (b["Height"] ?? 0) > 120, (b["Width"] ?? 0) > 160 else { continue }
            r[pid, default: 0] += 1
        }
        return r
    }

    private static func children(_ pid: pid_t) -> [pid_t] {
        var buffer = [pid_t](repeating: 0, count: 1024)
        let n = proc_listchildpids(pid, &buffer, Int32(buffer.count * MemoryLayout<pid_t>.size))
        return Array(buffer.prefix(max(0, min(Int(n), buffer.count)))).filter { $0 > 0 }
    }

    private static let timebase: Double = {
        var t = mach_timebase_info()
        mach_timebase_info(&t)
        return Double(t.numer) / Double(t.denom) / 1e9
    }()

    private static func usage(_ pid: pid_t) -> (memory: UInt64, cpu: Double) {
        var info = rusage_info_v4()
        let r = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
        }
        return r == 0 ? (info.ri_phys_footprint, Double(info.ri_user_time + info.ri_system_time) * timebase) : (0, 0)
    }

    private static func keepingAwake() -> Set<pid_t> {
        var out: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&out) == kIOReturnSuccess, let d = out?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return [] }
        let kinds: Set<String> = ["PreventUserIdleSystemSleep", "PreventUserIdleDisplaySleep", "NoIdleSleepAssertion", "NoDisplaySleepAssertion", "PreventSystemSleep"]
        return Set(d.compactMap { pid, list in
            list.contains { kinds.contains($0["AssertType"] as? String ?? "") && ($0["AssertLevel"] as? Int ?? 255) > 0 } ? pid.int32Value : nil
        })
    }

    private static var categories: [URL: String] = [:]
    private static func category(_ url: URL?) -> String? {
        guard let url else { return nil }
        if let c = categories[url] { return c.isEmpty ? nil : c }
        let c = Bundle(url: url)?.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String ?? ""
        categories[url] = c
        return c.isEmpty ? nil : c
    }
}
