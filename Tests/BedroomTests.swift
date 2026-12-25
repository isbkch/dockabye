import XCTest

@MainActor
final class FakeHands: AppHands {
    var apps: [RunningApp] = []
    var refuses: Set<String> = []
    var cannotOpen: Set<String> = []
    var turnedOff: [LightsOut] = []
    var log: [String] = []
    func running() -> [RunningApp] { apps }
    func tuck(_ id: String, style: TuckStyle) async -> Bool {
        log.append("tuck \(id) \(style.rawValue)")
        if refuses.contains(id) { return false }
        if style == .quit { apps.removeAll { $0.id == id } } else if let i = apps.firstIndex(where: { $0.id == id }) { apps[i].hidden = true }
        return true
    }
    func wake(_ id: String, path: String) async -> Bool {
        log.append("wake \(id)")
        if cannotOpen.contains(id) { return false }
        if let i = apps.firstIndex(where: { $0.id == id }) { apps[i].hidden = false } else { apps.append(app(id)) }
        return true
    }
    func turnOff(_ what: LightsOut) { turnedOff.append(what) }
}
func app(_ id: String, hidden: Bool = false) -> RunningApp {
    RunningApp(id: id, name: id.uppercased(), path: "/\(id).app", category: nil, hidden: hidden, facts: AppFacts())
}

@MainActor
final class BedroomTests: XCTestCase {
    var hands: FakeHands!
    var url: URL!
    var saved: Prefs!
    var clock = Date(timeIntervalSince1970: 1_790_000_000)

    override func setUp() async throws {
        hands = FakeHands()
        hands.apps = ["a", "b", "c"].map { app($0) }
        url = FileManager.default.temporaryDirectory.appendingPathComponent("dockabye-\(UUID().uuidString)/quilt.json")
        saved = Prefs()
        saved.seenLetter = true
    }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

    func room(_ change: (inout Prefs) -> Void = { _ in }) -> Bedroom {
        change(&saved)
        let r = Bedroom(hands: hands, log: NightLog(url: url), prefs: saved, now: { [unowned self] in clock }, pause: { _ in await Task.yield() }) { [unowned self] in saved = $0 }
        r.open()
        return r
    }
    func settle() async { for _ in 0..<60 { await Task.yield() } }

    func testOpeningCountsEverybody() {
        XCTAssertEqual(room().page.line, "There were three in the bed,")
    }

    func testAnyKeyTucksLeftToRightThenTurnsOffTheLampThenSleeps() async {
        let r = room()
        for _ in 0..<3 { r.pressAnything(); await settle() }
        XCTAssertTrue(r.everybodyAsleep)
        XCTAssertEqual(hands.log, ["tuck a hide", "tuck b hide", "tuck c hide"])
        XCTAssertEqual(r.phase, .bedtime)
        r.pressAnything()
        XCTAssertEqual(r.phase, .lightsOut)
        await settle()
        XCTAssertEqual(hands.turnedOff, [.display])
        XCTAssertEqual(r.nights.count, 1)
        XCTAssertEqual(r.nights[0].patches.map(\.name), ["A", "B", "C"])
        XCTAssertEqual(try NightLog(url: url).load(), r.nights)
    }

    func testMashingFasterThanAppsAnswerNeverDoublesUp() async {
        let r = room()
        for _ in 0..<50 { r.pressAnything() }
        await settle()
        XCTAssertEqual(hands.log.filter { $0.hasPrefix("tuck a") }.count, 1)
        XCTAssertEqual(hands.log.count, 3)
    }

    func testEscapeCancelsSleep() async {
        let r = room { $0.lightsOut = .mac }
        r.tuckEverybody(); await settle()
        r.pressLamp()
        XCTAssertEqual(r.phase, .lightsOut)
        r.lampOn()
        await settle()
        XCTAssertEqual(hands.turnedOff, [])
        XCTAssertEqual(r.phase, .bedtime)
    }

    func testLampRefusesWhileSomeoneIsUp() {
        let r = room()
        r.pressLamp()
        XCTAssertEqual(r.phase, .bedtime)
        XCTAssertEqual(r.page.line, "Not yet!")
    }

    func testRefusalPutsItBackAwake() async {
        hands.refuses = ["b"]
        let r = room { $0.style = .quit }
        r.tuck("b"); await settle()
        XCTAssertEqual(r.sleepers.first { $0.id == "b" }?.status, .awake)
        XCTAssertTrue(r.page.line.contains("won’t lie down"))
        XCTAssertTrue(saved.tucked.isEmpty)
    }

    func testFinderIsNeverQuit() async {
        hands.apps = [app("com.apple.finder")]
        let r = room { $0.style = .quit }
        r.tuck("com.apple.finder"); await settle()
        XCTAssertEqual(hands.log, ["tuck com.apple.finder hide"])
    }

    func testUndoAndRedo() async {
        let r = room()
        r.tuck("a"); await settle()
        r.undo.undo(); await settle()
        XCTAssertEqual(r.awake.count, 3)
        r.undo.redo(); await settle()
        XCTAssertEqual(r.asleep.map(\.id), ["a"])
    }

    func testTuckEverybodyIsOneUndo() async {
        let r = room()
        r.tuckEverybody(); await settle()
        XCTAssertTrue(r.everybodyAsleep)
        r.undo.undo(); await settle()
        XCTAssertEqual(r.awake.count, 3)
    }

    func testGroupUndoRedoStaysAGroup() async {
        let r = room()
        r.tuckEverybody(); await settle()
        r.undo.undo(); await settle()
        XCTAssertEqual(r.undo.redoActionName, "Tucking In Everybody")
        r.undo.redo(); await settle()
        XCTAssertTrue(r.everybodyAsleep)
        XCTAssertEqual(r.undo.undoActionName, "Tucking In Everybody")
    }

    func testChangingYourMindWhileTheAppIsStillAnswering() async {
        let r = room()
        r.toggle("a"); r.toggle("a")                    // in, and straight out again
        await settle()
        XCTAssertEqual(r.sleepers[0].status, .awake)
        XCTAssertEqual(hands.log, ["tuck a hide", "wake a"])
        r.toggle("b"); r.toggle("b"); r.toggle("b")     // in, out, no, in
        await settle()
        XCTAssertEqual(r.sleepers[1].status, .asleep)
        XCTAssertFalse(r.sleepers.contains { $0.settling })
    }

    func testUndoRightAfterTuckingIsNotLost() async {
        let r = room()
        r.tuck("a"); r.undo.undo()
        await settle()
        XCTAssertEqual(r.sleepers[0].status, .awake)
    }

    func testPageTurnsToTheLampOnceEverybodyIsAsleep() async {
        let r = room()
        for id in ["a", "b", "c"] { r.tuck(id); await settle() }
        XCTAssertEqual(r.page.line, "Everybody’s asleep.")
    }

    func testQuitAppsKeepTheirPlaceInBed() async {
        let r = room { $0.style = .quit }
        r.tuck("a"); await settle()
        r.tuck("b"); await settle()
        XCTAssertEqual(room().sleepers.map(\.id), ["a", "b", "c"])
    }

    func testTonightIsSewnOnlyAfterTheLamp() async {
        let r = room()
        XCTAssertFalse(r.tonightIsSewn)
        r.tuckEverybody(); await settle()
        XCTAssertFalse(r.tonightIsSewn)
        r.pressLamp(); await settle()
        XCTAssertTrue(r.tonightIsSewn)
    }

    func testQuitAppsStayInBedUntilMorningAcrossRelaunch() async {
        let r = room { $0.style = .quit }
        r.tuckEverybody(); await settle()
        r.pressLamp(); await settle()
        XCTAssertTrue(hands.apps.isEmpty)
        clock.addTimeInterval(10 * 3600)
        let next = room()
        XCTAssertEqual(next.phase, .morning)
        XCTAssertEqual(next.asleep.count, 3)
        next.wakeEverybody(); await settle()
        XCTAssertEqual(Set(hands.apps.map(\.id)), ["a", "b", "c"])
        XCTAssertEqual(next.awake.count, 3)
        XCTAssertTrue(saved.tucked.isEmpty)
    }

    func testWiggleDuringTheNightIsNotMorning() async {
        let r = room()
        r.tuckEverybody(); await settle()
        r.pressLamp(); await settle()
        clock.addTimeInterval(600)
        r.screenWoke()
        XCTAssertEqual(r.phase, .lightsOut)
        clock.addTimeInterval(9 * 3600)
        r.screenWoke()
        XCTAssertEqual(r.phase, .morning)
    }

    func testStayingUpLateIsSkippedAndRemembered() async {
        let r = room()
        r.setStaysUp("b", true)
        r.pressAnything(); await settle(); r.pressAnything(); await settle()
        XCTAssertEqual(r.asleep.map(\.id), ["a", "c"])
        XCTAssertTrue(r.everybodyAsleep)
        XCTAssertEqual(saved.stayUpLate["b"], "B")
        XCTAssertEqual(room().late.map(\.id), ["b"])
    }

    func testGettingOutOfBedFromTheDock() async {
        let r = room()
        r.tuck("a"); await settle()
        hands.apps[0].hidden = false
        r.refresh()
        XCTAssertEqual(r.awake.count, 3)
        XCTAssertEqual(r.page.line, "A is up again!")
    }

    func testAppsComingAndGoing() {
        let r = room()
        hands.apps.append(app("d")); r.refresh()
        XCTAssertEqual(r.sleepers.map(\.id), ["a", "b", "c", "d"])
        hands.apps.removeFirst(); r.refresh()
        XCTAssertEqual(r.sleepers.map(\.id), ["b", "c", "d"])
    }

    func testAppThatCannotBeReopenedLeavesTheBed() async {
        let r = room { $0.style = .quit }
        r.tuck("a"); await settle()
        hands.cannotOpen = ["a"]
        r.wake("a"); await settle()
        XCTAssertNil(r.sleepers.first { $0.id == "a" })
        XCTAssertEqual(r.page.line, "A isn’t coming.")
    }

    func testCorruptQuiltIsNotOverwritten() async throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: url)
        let r = room()
        XCTAssertNotNil(r.trouble)
        r.tuckEverybody(); await settle(); r.pressLamp(); await settle()
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "not json")
    }

    func testDamagedQuiltIsSetAsideNotDeleted() async throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{oops".utf8).write(to: url)
        let r = room()
        XCTAssertNotNil(r.damagedQuilt)
        r.startNewQuilt()
        XCTAssertNil(r.trouble)
        r.tuckEverybody(); await settle(); r.pressLamp(); await settle()
        XCTAssertEqual(try NightLog(url: url).load().count, 1)
        let files = try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)
        let old = try XCTUnwrap(files.first { $0.contains("damaged") })
        XCTAssertEqual(try String(contentsOf: url.deletingLastPathComponent().appendingPathComponent(old), encoding: .utf8), "{oops")
    }

    func testLetterOverABedOfSleepers() {
        hands.apps = [app("a", hidden: true), app("b", hidden: true)]
        let b = room { $0.seenLetter = false }
        b.finishLetter()
        XCTAssertEqual(b.page.line, "Everybody’s asleep.")
    }

    func testEverybodyStayingUpIsNotAnEmptyBed() {
        let b = room()
        for s in b.sleepers { b.setStaysUp(s.id, true) }
        b.pressLamp()
        XCTAssertEqual(b.page, Rhyme.allLate)
        XCTAssertEqual(b.phase, .bedtime)
    }

    func testEmptyMac() {
        hands.apps = []
        let r = room()
        XCTAssertEqual(r.page.line, "Nobody’s in bed.")
        r.pressAnything()
        XCTAssertEqual(r.phase, .bedtime)
    }

    func testNothingHappensBeforeTheLetterIsRead() {
        let r = room { $0.seenLetter = false }
        r.pressAnything()
        XCTAssertTrue(hands.log.isEmpty)
    }

    func testPrefsSurviveUnknownAndBrokenFields() throws {
        let p = try JSONDecoder().decode(Prefs.self, from: Data(#"{"child":"Mo","style":"explode","volume":9}"#.utf8))
        XCTAssertEqual(p.child, "Mo"); XCTAssertEqual(p.style, .hide); XCTAssertEqual(p.volume, 1)
    }
}
