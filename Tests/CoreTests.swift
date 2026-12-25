import XCTest

final class CoreTests: XCTestCase {
    func testLayoutKeepsEverybodyInsideTheRoom() {
        for size in [CGSize(width: 720, height: 520), CGSize(width: 1180, height: 760), CGSize(width: 1728, height: 1117), CGSize(width: 3440, height: 1440), CGSize(width: 800, height: 1400)] {
            for n in [1, 2, 3, 7, 8, 13, 24, 40, 60] {
                let l = BedLayout(size: size, count: n)
                XCTAssertEqual(l.bunks.reduce(0) { $0 + $1.count }, n)
                XCTAssertGreaterThan(l.head, 14, "\(size) \(n)")
                for i in 0..<n {
                    let r = l.hitRect(i)
                    XCTAssertGreaterThanOrEqual(r.minX, 0); XCTAssertLessThanOrEqual(r.maxX, size.width)
                    XCTAssertLessThanOrEqual(r.maxY, size.height)
                    XCTAssertEqual(l.index(at: l.headCenter(i), count: n), i)
                }
                XCTAssertFalse(l.text.intersects(l.window))
                XCTAssertGreaterThan(l.lampRect.minX, -20)
            }
        }
    }

    func testClothStaysWholeUnderAbuse() {
        let c = Cloth(x0: 0, width: 600, chin: 100, foot: 340, columns: 50, hem: 20)
        var up = false
        for i in 0..<900 {
            if i % 9 == 0 { up.toggle() }   // toddler
            c.step(hem: (0..<50).map { up == ($0 % 14 < 7) ? 100 : 180 }) { _, _ in 5 }
        }
        XCTAssertTrue(c.position.allSatisfy { $0.x.isFinite && $0.x > -80 && $0.x < 680 && $0.y > 40 && $0.y < 420 && $0.z < 260 })
        c.settle(hem: .init(repeating: 100, count: 50), steps: 1200) { _, _ in 5 }
        XCTAssertLessThan(c.energy, 0.5)
    }

    func testNumberWords() {
        XCTAssertEqual(Rhyme.word(0), "no"); XCTAssertEqual(Rhyme.word(12), "twelve"); XCTAssertEqual(Rhyme.word(20), "twenty")
        XCTAssertEqual(Rhyme.word(42), "forty-two"); XCTAssertEqual(Rhyme.word(140), "140")
        XCTAssertEqual(Rhyme.opening(awake: 1).line, "There was one in the bed,")
    }

    func testSmallPrintIsMeasured() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        let now = Date(timeIntervalSince1970: 1_790_000_000), en = Locale(identifier: "en_US")
        func t(_ f: AppFacts) -> String? { SmallPrint.text(f, now: now, calendar: cal, locale: en) }
        XCTAssertNil(t(AppFacts()))
        XCTAssertEqual(t(AppFacts(launched: now.addingTimeInterval(-3 * 86400), windows: 14, memory: 2_900_000_000)), "Up for three days, fourteen windows open, 2.9 GB for dinner.")
        XCTAssertEqual(t(AppFacts(launched: now.addingTimeInterval(-600), windows: 1, memory: 1000)), "Up for ten minutes.")
        XCTAssertEqual(t(AppFacts(keepsMacAwake: true)), "Won’t let the Mac sleep.")
        XCTAssertEqual(t(AppFacts(launched: now.addingTimeInterval(500))), nil)
    }

    func testLineCheckKeepsGoodLinesAndDropsBadOnes() {
        XCTAssertEqual(LineCheck.clean("You Watched birds fly high.", appName: "Safari"), "watched birds fly high.")
        XCTAssertEqual(LineCheck.clean("built a castle with blocks. A tiny tower.", appName: "Figma"), "built a castle with blocks.")
        XCTAssertNil(LineCheck.clean("opened the computer for you", appName: "X"))
        XCTAssertNil(LineCheck.clean("a big red bus drove by", appName: "X"))
        XCTAssertNil(LineCheck.clean("sang to Safari all day long", appName: "Safari"))
        XCTAssertNil(LineCheck.clean("ran", appName: "X")); XCTAssertNil(LineCheck.clean("", appName: "X"))
        XCTAssertNil(LineCheck.clean("ran and ran and ran and ran and ran and ran and ran", appName: "X"))
    }

    func testLinesWithMissingArticlesAreTurnedAway() {
        for bad in ["lifted big rock over shoulder", "carried heavy bucket of water home", "stacked tall tower"] { XCTAssertNil(LineCheck.clean(bad, appName: "X"), bad) }
        for good in ["lifted a big rock over your shoulder", "built a tall tower", "carried a bucket of water home", "waved at all the boats", "painted the fence blue"] { XCTAssertNotNil(LineCheck.clean(good, appName: "X"), good) }
    }

    func testEveryHandWrittenLinePassesTheSameSpirit() {
        let all = LineBank.byBundle.values.flatMap { $0 } + LineBank.byCategory.flatMap(\.lines) + LineBank.anyone
        for l in all {
            XCTAssertTrue(".!?".contains(l.replacingOccurrences(of: "”", with: "").last!), l); XCTAssertLessThan(l.count, 60, l)
            let w = Set(l.lowercased().split { !$0.isLetter }.map(String.init))
            XCTAssertTrue(w.isDisjoint(with: LineCheck.banned), l)
        }
    }

    func testLogCabinFillsTheSquareWithoutOverlap() {
        for n in 1...30 {
            let s = LogCabin.strips(count: n, in: 100)
            XCTAssertEqual(s.count, n)
            XCTAssertEqual(s.reduce(0) { $0 + $1.rect.width * $1.rect.height }, 10_000, accuracy: 0.5)
            for i in 0..<n { for j in (i + 1)..<max(n, i + 1) where j < n {
                let x = s[i].rect.intersection(s[j].rect); XCTAssertTrue(x.isNull || x.width * x.height < 0.01)
            } }
        }
    }

    func testEveningBelongsToTheNightBefore() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        let d = ISO8601DateFormatter()
        XCTAssertEqual(NightLog.evening(of: d.date(from: "2026-12-25T20:00:00Z")!, calendar: cal), "2026-12-25")
        XCTAssertEqual(NightLog.evening(of: d.date(from: "2026-12-26T01:30:00Z")!, calendar: cal), "2026-12-25")
    }

    func testMoon() {
        let d = ISO8601DateFormatter()
        let eclipse = MoonPhase.fraction(on: d.date(from: "2024-04-08T18:21:00Z")!)
        XCTAssertLessThan(min(eclipse, 1 - eclipse), 0.03, "a solar eclipse is a new moon")
        XCTAssertEqual(MoonPhase.fraction(on: d.date(from: "2025-03-14T06:55:00Z")!), 0.5, accuracy: 0.03, "lunar eclipse")
    }
}
