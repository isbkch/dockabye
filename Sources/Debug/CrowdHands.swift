#if DEBUG
import AppKit

/// Test double, debug builds only: a bed full of installed apps that are never touched, however many are asked for.
/// Ids in `refusing` won't lie down; everything answers after a realistic delay.
@MainActor
final class CrowdHands: AppHands {
    private var apps: [RunningApp] = []
    private let refusing: Set<Int>
    private var all: [RunningApp] = []

    init(count: Int, refusing: Set<Int>) {
        self.refusing = refusing
        let fm = FileManager.default
        let paths = ["/System/Applications", "/System/Applications/Utilities"].flatMap { d in ((try? fm.contentsOfDirectory(atPath: d)) ?? []).sorted().filter { $0.hasSuffix(".app") }.map { d + "/" + $0 } }
        for i in 0..<count where !paths.isEmpty {
            let p = paths[i % paths.count], b = Bundle(path: p)
            let base = b?.bundleIdentifier ?? p
            all.append(RunningApp(id: i < paths.count ? base : "\(base).\(i)", name: fm.displayName(atPath: p).replacingOccurrences(of: ".app", with: ""), path: p,
                                  category: b?.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String, hidden: false, facts: AppFacts()))
        }
        apps = all
    }
    func running() -> [RunningApp] { apps }
    func tuck(_ id: String, style: TuckStyle) async -> Bool {
        try? await Task.sleep(for: .milliseconds(160))
        guard let i = apps.firstIndex(where: { $0.id == id }) else { return true }
        if let k = all.firstIndex(where: { $0.id == id }), refusing.contains(k) { return false }
        if style == .quit { apps.remove(at: i) } else { apps[i].hidden = true }
        return true
    }
    func wake(_ id: String, path: String) async -> Bool {
        try? await Task.sleep(for: .milliseconds(160))
        if let i = apps.firstIndex(where: { $0.id == id }) { apps[i].hidden = false } else if let a = all.first(where: { $0.id == id }) { apps.append(a) }
        return true
    }
    func turnOff(_ what: LightsOut) { NSLog("Dockabye: crowd would turn off \(what.rawValue)") }
}
#endif
