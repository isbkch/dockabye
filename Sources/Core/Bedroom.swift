import Foundation
import Observation

/// What the system can tell us about one ordinary (Dock-visible) app.
struct RunningApp: Equatable, Sendable {
    var id: String               // bundle identifier, or path when there is none
    var name: String
    var path: String
    var category: String?
    var hidden: Bool
    var facts: AppFacts
}

/// The only things Dockabye is able to do to other apps.
@MainActor
protocol AppHands: AnyObject {
    func running() -> [RunningApp]
    /// Resolves once the app has really gone (hidden or quit); false if it refused.
    func tuck(_ id: String, style: TuckStyle) async -> Bool
    func wake(_ id: String, path: String) async -> Bool
    func turnOff(_ what: LightsOut)
}

struct Prefs: Codable, Equatable, Sendable {
    /// Remembered so the morning can bring everything back, even after a restart.
    struct Tucked: Codable, Equatable, Sendable {
        var id: String, name: String, path: String, quit: Bool
        var place: Int?          // where in the bed, so nobody wakes up on the wrong side of it
    }
    var child = ""
    var style = TuckStyle.hide
    var lightsOut = LightsOut.display
    var stayUpLate: [String: String] = [:]   // id -> name
    var seenLetter = false
    var sound = true
    var volume = 0.6
    var usesModel = true
    var littleHands = false
    var tucked: [Tucked] = []
    var lightsOutAt: Date?

    init() {}

    init(from decoder: Decoder) throws {
        // Tolerant: a missing or broken field falls back to its default instead of losing everything.
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ k: CodingKeys, _ d: T) -> T { ((try? c.decodeIfPresent(T.self, forKey: k)) ?? nil) ?? d }
        child = get(.child, ""); style = get(.style, .hide); lightsOut = get(.lightsOut, .display)
        stayUpLate = get(.stayUpLate, [:]); seenLetter = get(.seenLetter, false); sound = get(.sound, true)
        volume = min(1, max(0, get(.volume, 0.6))); usesModel = get(.usesModel, true); littleHands = get(.littleHands, false)
        tucked = get(.tucked, []); lightsOutAt = (try? c.decodeIfPresent(Date.self, forKey: .lightsOutAt)) ?? nil
    }
}

struct Sleeper: Identifiable, Equatable, Sendable {
    enum Status: Equatable, Sendable { case awake, asleep, late }
    var id: String
    var name: String
    var path: String
    var category: String?
    var facts: AppFacts
    var status: Status
    var line: String
    var quit = false             // it was quit rather than hidden, so waking means reopening
    var settling = false         // the real app has not answered yet
}

@MainActor @Observable
final class Bedroom {
    enum Phase: Equatable { case bedtime, lightsOut, morning }
    /// One-shot things the room and the music box react to.
    enum Moment: Equatable { case tucked(String), woke(String), refused(String), lampOff, lampOn, notYet, joined(String), left(String) }

    private(set) var sleepers: [Sleeper] = []
    private(set) var phase: Phase = .bedtime
    private(set) var page: Page = Rhyme.opening(awake: 0)
    private(set) var nights: [Night] = []
    private(set) var countdown: Int?
    /// Set when the quilt could not be read or written; shown to the grown-up.
    var trouble: String?
    private(set) var damagedQuilt: URL?
    var prefs: Prefs { didSet { if prefs != oldValue { savePrefs(prefs) } } }

    @ObservationIgnored let undo = UndoManager()
    @ObservationIgnored var onMoment: ((Moment) -> Void)?
    @ObservationIgnored var colors: (String) -> (RGB, RGB) = { _ in (RGB(0.4, 0.5, 0.6), RGB(0.8, 0.8, 0.7)) }
    @ObservationIgnored private let hands: AppHands
    @ObservationIgnored private let log: NightLog
    @ObservationIgnored private let savePrefs: (Prefs) -> Void
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let pause: (Double) async -> Void
    @ObservationIgnored private var order: [String] = []       // tuck-in order, for the quilt square
    @ObservationIgnored private var lightsTask: Task<Void, Never>?
    @ObservationIgnored private var logReadable = true
    @ObservationIgnored private var wishes: [String: Sleeper.Status] = [:]   // asked for while the app was still answering

    init(hands: AppHands, log: NightLog, prefs: Prefs, now: @escaping () -> Date = Date.init,
         pause: @escaping (Double) async -> Void = { try? await Task.sleep(for: .seconds($0)) },
         savePrefs: @escaping (Prefs) -> Void = { _ in }) {
        self.hands = hands; self.log = log; self.prefs = prefs; self.now = now; self.pause = pause; self.savePrefs = savePrefs
        undo.levelsOfUndo = 100
    }

    // MARK: Who is where

    var awake: [Sleeper] { sleepers.filter { $0.status == .awake } }
    var asleep: [Sleeper] { sleepers.filter { $0.status == .asleep } }
    var late: [Sleeper] { sleepers.filter { $0.status == .late } }
    var everybodyAsleep: Bool { awake.isEmpty && !asleep.isEmpty }
    /// 1 while everyone is up, 0 when the last one is tucked in.
    var liveliness: Double {
        let n = awake.count + asleep.count
        return n == 0 ? 0 : Double(awake.count) / Double(n)
    }

    private func index(_ id: String) -> Int? { sleepers.firstIndex { $0.id == id } }
    private var evening: String { NightLog.evening(of: now()) }

    // MARK: Opening the door

    func open() {
        do { nights = try log.load() } catch {
            logReadable = false
            trouble = "The quilt file is damaged, so tonight’s square can’t be sewn on. It hasn’t been changed."
            damagedQuilt = log.url
        }
        let remembered = Dictionary(prefs.tucked.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var seen = Set<String>()
        sleepers = hands.running().filter { seen.insert($0.id).inserted }.map { app in
            Sleeper(id: app.id, name: app.name, path: app.path, category: app.category, facts: app.facts,
                    status: prefs.stayUpLate[app.id] != nil ? .late : app.hidden ? .asleep : .awake,
                    line: LineBank.line(bundleID: app.id, category: app.category, evening: evening))
        }
        // Apps we quit last night are still in bed, waiting for morning.
        for t in prefs.tucked.sorted(by: { ($0.place ?? .max) < ($1.place ?? .max) }) where t.quit && !seen.contains(t.id) {
            sleepers.insert(Sleeper(id: t.id, name: t.name, path: t.path, category: nil, facts: AppFacts(), status: .asleep,
                                    line: LineBank.line(bundleID: t.id, category: nil, evening: evening), quit: true), at: min(sleepers.count, max(0, t.place ?? .max)))
        }
        order = asleep.map(\.id)
        prefs.tucked = asleep.map { s in remembered[s.id] ?? Prefs.Tucked(id: s.id, name: s.name, path: s.path, quit: s.quit) }
        if let out = prefs.lightsOutAt, Self.isMorning(after: out, now: now()), !asleep.isEmpty {
            goodMorning()
        } else {
            prefs.lightsOutAt = nil
            phase = .bedtime
            page = openingPage
        }
    }

    static func isMorning(after out: Date, now: Date, calendar: Calendar = .current) -> Bool {
        let gone = now.timeIntervalSince(out)
        if gone > 4 * 3600 { return true }
        return gone > 3600 && (5..<12).contains(calendar.component(.hour, from: now))
    }

    func setLine(_ line: String, for id: String) {
        // Never change words that are already on the wall.
        if let i = index(id), sleepers[i].status != .asleep { sleepers[i].line = line }
    }

    // MARK: Bedtime

    /// While undoing, the action keeps the name it already had.
    private func nameUndo(_ s: String) { if !undo.isUndoing, !undo.isRedoing { undo.setActionName(s) } }

    func tuck(_ id: String) {
        guard let i = index(id), sleepers[i].status == .awake, phase != .lightsOut else { return }
        if sleepers[i].settling { wishes[id] = .asleep; return }
        if phase == .morning { phase = .bedtime }
        let style: TuckStyle = id == "com.apple.finder" ? .hide : prefs.style
        sleepers[i].status = .asleep
        sleepers[i].settling = true
        sleepers[i].quit = style == .quit
        order.removeAll { $0 == id }
        order.append(id)
        let s = sleepers[i]
        prefs.tucked.removeAll { $0.id == id }
        prefs.tucked.append(.init(id: id, name: s.name, path: s.path, quit: s.quit, place: i))
        page = Rhyme.tucked(name: s.name, line: s.line, left: awake.count, print: SmallPrint.text(s.facts, now: now()))
        undo.registerUndo(withTarget: self) { room in MainActor.assumeIsolated { room.wake(id) } }
        nameUndo("Tucking In \(s.name)")
        onMoment?(.tucked(id))
        Task {
            let gone = await hands.tuck(id, style: style)
            guard let j = index(id) else { return }
            sleepers[j].settling = false
            if !gone, sleepers[j].status == .asleep {
                sleepers[j].status = .awake
                sleepers[j].quit = false
                forget(id)
                if phase == .bedtime { page = Rhyme.refused(name: s.name) }
                onMoment?(.refused(id))
            } else if wishes[id] == .awake {
                wake(id)
            } else if everybodyAsleep {
                turnToLamp()
            }
            wishes[id] = nil
        }
    }

    /// Once the last line has been read, the page turns to the lamp.
    private func turnToLamp() {
        let reading = page
        Task { [weak self] in
            await self?.pause(3)
            guard let self, self.page == reading, self.phase == .bedtime, self.everybodyAsleep else { return }
            self.page = Rhyme.allAsleep(lateOnes: self.late.count, sleeps: self.prefs.lightsOut)
        }
    }

    func wake(_ id: String) {
        guard let i = index(id), sleepers[i].status == .asleep else { return }
        if sleepers[i].settling { wishes[id] = .awake; return }
        if phase == .lightsOut { lampOn() }
        let wasMorning = phase == .morning
        sleepers[i].status = .awake
        sleepers[i].settling = true
        let s = sleepers[i]
        forget(id)
        page = wasMorning ? Rhyme.rose(name: s.name, left: asleep.count) : Rhyme.woke(name: s.name, awake: awake.count)
        undo.registerUndo(withTarget: self) { room in MainActor.assumeIsolated { room.tuck(id) } }
        nameUndo("Waking \(s.name)")
        onMoment?(.woke(id))
        Task {
            let up = await hands.wake(id, path: s.path)
            guard let j = index(id) else { return }
            sleepers[j].settling = false
            sleepers[j].quit = false
            if !up {
                // Uninstalled or refusing to open: let it leave the bed instead of pretending.
                sleepers.remove(at: j)
                page = Page(line: "\(s.name) isn’t coming.", second: "It may have moved house.", smallPrint: "The app could not be opened.")
                onMoment?(.left(id))
            } else if wishes[id] == .asleep {
                tuck(id)
            } else {
                refresh()
            }
            wishes[id] = nil
        }
    }

    private func forget(_ id: String) {
        order.removeAll { $0 == id }
        prefs.tucked.removeAll { $0.id == id }
    }

    func toggle(_ id: String) {
        guard let i = index(id) else { return }
        if wishes.removeValue(forKey: id) != nil { return }      // changed their mind back again
        switch sleepers[i].status {
        case .awake: tuck(id)
        case .asleep: wake(id)
        case .late: page = Rhyme.staysUp(name: sleepers[i].name)
        }
    }

    func setStaysUp(_ id: String, _ stays: Bool) {
        guard let i = index(id) else {
            if !stays { prefs.stayUpLate[id] = nil }
            return
        }
        let name = sleepers[i].name
        if stays {
            guard sleepers[i].status != .late else { return }
            if sleepers[i].status == .asleep { wake(id) }
            prefs.stayUpLate[id] = name
            if let j = index(id) { sleepers[j].status = .late }
            page = Rhyme.staysUp(name: name)
        } else {
            guard sleepers[i].status == .late else { return }
            prefs.stayUpLate[id] = nil
            sleepers[i].status = .awake
            page = Rhyme.mustSleep(name: name)
        }
        undo.registerUndo(withTarget: self) { room in MainActor.assumeIsolated { room.setStaysUp(id, !stays) } }
        nameUndo(stays ? "Letting \(name) Stay Up" : "Sending \(name) to Bed")
    }

    /// Any key, anywhere: do the next obvious thing. This is the toddler's entire interface.
    func pressAnything() {
        guard prefs.seenLetter else { return }
        switch phase {
        case .bedtime:
            if let next = awake.first(where: { !$0.settling }) { tuck(next.id) } else if everybodyAsleep { lampOff() }
        case .morning:
            if let next = asleep.first(where: { !$0.settling }) { wake(next.id) }
        case .lightsOut:
            break
        }
    }

    func tuckEverybody() { everybody(awake.map(\.id), toBed: true) }
    func wakeEverybody() { everybody(asleep.map(\.id), toBed: false) }

    /// Moves several at once, as one thing to undo.
    private func everybody(_ ids: [String], toBed: Bool) {
        guard !ids.isEmpty, phase != .lightsOut || !toBed else { return }
        let morning = phase == .morning
        undo.disableUndoRegistration()
        for id in ids { if toBed { tuck(id) } else { wake(id) } }
        undo.enableUndoRegistration()
        undo.registerUndo(withTarget: self) { room in MainActor.assumeIsolated { room.everybody(ids, toBed: !toBed) } }
        nameUndo(toBed ? "Tucking In Everybody" : "Waking Everybody")
        if ids.count > 1 { page = toBed ? Rhyme.everybodyTucked(ids.count) : Rhyme.everybodyUp(morning: morning) }
    }

    // MARK: The lamp

    func pressLamp() {
        switch phase {
        case .lightsOut: lampOn()
        case .bedtime where everybodyAsleep: lampOff()
        case .bedtime:
            let n = awake.count
            page = n == 0 ? openingPage : Page(line: "Not yet!", second: n == 1 ? "One is still up." : "\(Rhyme.capital(Rhyme.word(n))) are still up.")
            onMoment?(.notYet)
        case .morning: break
        }
    }

    private func lampOff() {
        phase = .lightsOut
        prefs.lightsOutAt = now()
        sew()
        onMoment?(.lampOff)
        lightsTask?.cancel()
        let what = prefs.lightsOut
        guard what != .nothing else {
            page = Rhyme.lightsOut(child: prefs.child, seconds: nil, sleeps: what)
            return
        }
        countdown = 8
        page = Rhyme.lightsOut(child: prefs.child, seconds: 8, sleeps: what)
        lightsTask = Task { [weak self] in
            for s in stride(from: 7, through: 0, by: -1) {
                await self?.pause(1)
                guard let self, !Task.isCancelled, self.phase == .lightsOut else { return }
                self.countdown = s
                self.page = Rhyme.lightsOut(child: self.prefs.child, seconds: s, sleeps: what)
            }
            guard let self, !Task.isCancelled else { return }
            self.countdown = nil
            self.hands.turnOff(what)
        }
    }

    func lampOn() {
        guard phase == .lightsOut else { return }
        lightsTask?.cancel()
        countdown = nil
        prefs.lightsOutAt = nil
        phase = .bedtime
        page = Rhyme.allAsleep(lateOnes: late.count, sleeps: prefs.lightsOut)
        onMoment?(.lampOn)
    }

    /// The screen came back on.
    func screenWoke() {
        if phase == .lightsOut, countdown == nil, let out = prefs.lightsOutAt, Self.isMorning(after: out, now: now()) { goodMorning() }
        refresh()
    }

    private func goodMorning() {
        prefs.lightsOutAt = nil
        phase = .morning
        undo.removeAllActions()
        page = Rhyme.morning(asleep: asleep.count)
    }

    func startBedtime() {
        guard phase == .morning else { return }
        phase = .bedtime
        page = openingPage
    }

    private func sew() {
        guard logReadable else { return }
        let patches = order.compactMap { id in sleepers.first { $0.id == id && $0.status == .asleep } }.map { s in
            let c = colors(s.id)
            return Night.Patch(name: s.name, color: c.0, second: c.1)
        }
        guard !patches.isEmpty else { return }
        nights = NightLog.adding(Night(day: evening, finished: now(), child: prefs.child.trimmingCharacters(in: .whitespaces), patches: patches), to: nights)
        do { try log.save(nights) } catch { trouble = "Tonight’s square could not be saved: \(error.localizedDescription)" }
    }

    // MARK: Keeping up with the real Mac

    /// Reconciles the bed with what is really running.
    func refresh() {
        let live = Dictionary(hands.running().map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for i in sleepers.indices.reversed() {
            let s = sleepers[i]
            guard let app = live[s.id] else {
                if s.status == .asleep && s.quit || s.settling { continue }
                sleepers.remove(at: i)
                forget(s.id)
                if phase == .bedtime, s.status != .asleep, prefs.seenLetter { page = Rhyme.left(name: s.name) }
                onMoment?(.left(s.id))
                continue
            }
            sleepers[i].facts = app.facts
            sleepers[i].name = app.name
            sleepers[i].path = app.path
            guard !s.settling else { continue }
            if s.status == .asleep, !app.hidden {
                // Somebody clicked it in the Dock. It got out of bed.
                sleepers[i].status = .awake
                sleepers[i].quit = false
                forget(s.id)
                if phase == .bedtime { page = Rhyme.woke(name: s.name, awake: awake.count) }
                onMoment?(.woke(s.id))
            } else if s.status == .awake, app.hidden {
                sleepers[i].status = .asleep
                order.append(s.id)
                prefs.tucked.append(.init(id: s.id, name: s.name, path: s.path, quit: false))
                onMoment?(.tucked(s.id))
            }
        }
        let known = Set(sleepers.map(\.id))
        for app in hands.running() where !known.contains(app.id) && !sleepers.contains(where: { $0.id == app.id }) {
            sleepers.append(Sleeper(id: app.id, name: app.name, path: app.path, category: app.category, facts: app.facts,
                                    status: prefs.stayUpLate[app.id] != nil ? .late : app.hidden ? .asleep : .awake,
                                    line: LineBank.line(bundleID: app.id, category: app.category, evening: evening)))
            if phase == .bedtime, prefs.seenLetter { page = Rhyme.joined(name: app.name) }
            onMoment?(.joined(app.id))
        }
    }

    func finishLetter() {
        prefs.seenLetter = true
        page = openingPage
    }

    /// The first page of an evening; some apps, or all of them, may be hidden already.
    private var openingPage: Page {
        if !awake.isEmpty || sleepers.isEmpty { return Rhyme.opening(awake: awake.count, asleep: asleep.count) }
        return asleep.isEmpty ? Rhyme.allLate : Rhyme.allAsleep(lateOnes: late.count, sleeps: prefs.lightsOut)
    }

    /// Brings the first-night letter back.
    func showHelp() {
        if phase == .lightsOut { lampOn() }
        prefs.seenLetter = false
    }

    var tonightIsSewn: Bool { nights.contains { $0.day == evening } }

    /// Puts the damaged file to one side, never away, and begins again.
    func startNewQuilt() {
        guard let old = damagedQuilt else { return }
        let stamp = now().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false).dateTimeSeparator(.space)).replacingOccurrences(of: ":", with: ".")
        let aside = old.deletingLastPathComponent().appendingPathComponent("quilt, damaged \(stamp).json")
        do {
            try FileManager.default.moveItem(at: old, to: aside)
            logReadable = true
            damagedQuilt = nil
            trouble = nil
            nights = []
        } catch { trouble = "The damaged quilt could not be moved: \(error.localizedDescription)" }
    }

    func removeNight(_ day: String) {
        guard logReadable, let gone = nights.first(where: { $0.day == day }) else { return }
        nights.removeAll { $0.day == day }
        do { try log.save(nights) } catch { trouble = "The quilt could not be saved: \(error.localizedDescription)" }
        undo.registerUndo(withTarget: self) { room in MainActor.assumeIsolated { room.restore(gone) } }
        nameUndo("Unpicking a Square")
    }

    private func restore(_ night: Night) {
        nights = NightLog.adding(night, to: nights)
        do { try log.save(nights) } catch { trouble = "The quilt could not be saved: \(error.localizedDescription)" }
        undo.registerUndo(withTarget: self) { room in MainActor.assumeIsolated { room.removeNight(night.day) } }
    }
}
