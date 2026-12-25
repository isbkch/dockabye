import XCTest

final class MusicBoxTests: XCTestCase {
    static let rate = 22_050.0
    func rms(_ b: MusicBox, seconds: Double) -> (rms: Double, peak: Float) {
        var out = [Float](repeating: 0, count: Int(seconds * Self.rate))
        for s in stride(from: 0, to: out.count, by: 512) {
            out.withUnsafeMutableBufferPointer { b.render($0.baseAddress! + s, count: min(512, $0.count - s)) }
        }
        XCTAssertTrue(out.allSatisfy(\.isFinite))
        return ((out.reduce(0.0) { $0 + Double($1 * $1) } / Double(out.count)).squareRoot(), out.map(abs).max() ?? 0)
    }
    func testBusyRoomIsLouderThanSleepyRoomAndNeverClips() {
        let a = MusicBox(rate: Self.rate), b = MusicBox(rate: Self.rate)
        a.set(awake: 12, asleep: 0, lightsOut: false); b.set(awake: 0, asleep: 12, lightsOut: false)
        let loud = rms(a, seconds: 12), soft = rms(b, seconds: 12)
        XCTAssertGreaterThan(loud.rms, soft.rms * 1.1); XCTAssertGreaterThan(soft.rms, 0.004)
        XCTAssertLessThan(loud.peak, 0.95)
    }
    func testLampOffEndsInSilence() {
        let b = MusicBox(rate: Self.rate)
        b.set(awake: 0, asleep: 3, lightsOut: false); _ = rms(b, seconds: 4)
        b.set(awake: 0, asleep: 3, lightsOut: true); _ = rms(b, seconds: 20)
        XCTAssertLessThan(rms(b, seconds: 2).rms, 0.0005)
    }
    func testEmptyRoomIsSilentAndMashingIsSafe() {
        let b = MusicBox(rate: Self.rate)
        XCTAssertLessThan(rms(b, seconds: 2).peak, 0.02)
        for _ in 0..<300 { b.play(.tuck); b.play(.lamp) }
        XCTAssertLessThanOrEqual(rms(b, seconds: 1).peak, 1)
    }
}
