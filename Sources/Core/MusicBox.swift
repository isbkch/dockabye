import Foundation
import Synchronization

/// A small synthesiser that plays Brahms' Lullaby (1868) on a music box.
/// Every app that is awake adds a plucked voice; each one tucked in takes its voice away and slows the tune.
/// `render` runs on the audio thread: no locks, no allocation.
final class MusicBox: @unchecked Sendable {
    enum Sound: Int { case tuck = 1, wake, refuse, lamp, hello }

    // Set from the main thread.
    private let awake = Atomic<Int>(0)
    private let asleep = Atomic<Int>(0)
    private let winding = Atomic<Bool>(false)       // lights out: the spring runs down
    private let queued = (0..<8).map { _ in Slot() }
    private let tail = Atomic<Int>(0)
    private final class Slot: Sendable { let v = Atomic<Int>(0) }

    // Audio thread only.
    /// A struck bar of metal is a decaying two-pole resonator: two multiplies a sample.
    private struct Partial { var y1 = 0.0, y2 = 0.0, a = 0.0, b = 0.0, left = 0 }
    private var partials = [Partial](repeating: Partial(), count: 128)
    private var next = 0
    private var head = 0
    private var beat = -1.0
    private var tempo = 80.0
    private var level = 0.0
    private var cursor = 0
    private var lastEighth = -100
    private var hush = 1.0
    private var noise: UInt32 = 0x1234_5678
    private var puff = 0.0, puffDecay = 0.999, puffGain = 0.0, low = 0.0, low2 = 0.0, puffCut = 0.05
    let rate: Double

    init(rate: Double) { self.rate = rate }

    func set(awake a: Int, asleep s: Int, lightsOut: Bool) {
        awake.store(a, ordering: .relaxed)
        asleep.store(s, ordering: .relaxed)
        winding.store(lightsOut, ordering: .relaxed)
    }

    func play(_ s: Sound) {
        let t = tail.load(ordering: .relaxed)
        queued[t % queued.count].v.store(s.rawValue, ordering: .releasing)
        tail.store(t + 1, ordering: .releasing)
    }

    // (semitones above middle C, start beat, length). Three beats to the bar, one beat of pickup.
    private static let melody: [(Int, Double, Double)] = {
        let raw: [(Int, Double)] = [
            (4, 0.5), (4, 0.5), (7, 1.5), (4, 0.5), (4, 1), (7, 2), (4, 0.5), (7, 0.5), (12, 1), (11, 1.5), (9, 0.5), (9, 1), (7, 1),
            (2, 0.5), (4, 0.5), (5, 1), (2, 1), (2, 0.5), (4, 0.5), (5, 2), (2, 0.5), (5, 0.5), (11, 0.5), (9, 0.5), (7, 1), (11, 1), (12, 2),
            (0, 0.5), (0, 0.5), (12, 2), (9, 0.5), (5, 0.5), (7, 2), (4, 0.5), (0, 0.5), (5, 1), (7, 1), (9, 1), (7, 2),
            (0, 0.5), (0, 0.5), (12, 2), (9, 0.5), (5, 0.5), (7, 2), (4, 0.5), (0, 0.5), (5, 1), (4, 1), (2, 1), (0, 2),
        ]
        var t = -1.0
        return raw.map { n in defer { t += n.1 }; return (n.0, t, n.1) }
    }()
    private static let loop = 48.0
    private static let chords: [[Int]] = [[0, 4, 7, 12], [0, 4, 7, 12], [0, 4, 9, 12], [0, 4, 7, 12], [-5, 2, 5, 11], [-5, 2, 5, 11], [-5, 2, 7, 11], [0, 4, 7, 12],
                                          [-7, 0, 5, 9], [0, 4, 7, 12], [-7, 2, 5, 9], [0, 4, 7, 12], [-7, 0, 5, 9], [0, 4, 7, 12], [-5, 2, 5, 11], [0, 4, 7, 12]]

    private func ring(_ f: Double, gain: Double, seconds: Double) {
        guard f < rate * 0.45 else { return }
        let w = 2 * Double.pi * f / rate, r = pow(0.001, 1 / (seconds * rate))
        // Starts at zero crossing, so there is never a click.
        partials[next] = Partial(y1: 0, y2: -gain * sin(w) / (r * r), a: 2 * r * cos(w), b: r * r, left: Int(seconds * rate * 1.2))
        next = (next + 1) % partials.count
    }

    private func strike(_ semitone: Int, octave: Int, gain: Double, decay: Double, kind: Int) {
        let f = 261.6256 * pow(2, Double(semitone) / 12 + Double(octave))
        switch kind {
        case 0:
            ring(f, gain: gain, seconds: decay * 1.9)
            ring(f * 2, gain: gain * 0.30, seconds: decay * 0.8)
            ring(f * 3.98, gain: gain * 0.20, seconds: 0.45)
            ring(f * 6.8, gain: gain * 0.09, seconds: 0.18)
        case 1:
            ring(f, gain: gain, seconds: decay * 1.9)
            ring(f * 3, gain: gain * 0.14, seconds: 0.22)
        default:
            // Slow swell: a long ring minus a short one.
            ring(f, gain: gain, seconds: decay * 1.8)
            ring(f, gain: -gain, seconds: 0.5)
        }
    }

    private func start(_ s: Sound) {
        func cloth(_ gain: Double, _ seconds: Double, _ cut: Double) { puff = 1; puffGain = gain; puffDecay = pow(0.001, 1 / (seconds * rate)); puffCut = cut }
        switch s {
        case .tuck: cloth(0.55, 0.38, 0.045); strike(7, octave: 0, gain: 0.16, decay: 0.5, kind: 1); strike(4, octave: -1, gain: 0.16, decay: 0.7, kind: 1)
        case .wake: cloth(0.30, 0.16, 0.10); strike(4, octave: 0, gain: 0.13, decay: 0.3, kind: 1); strike(9, octave: 0, gain: 0.15, decay: 0.5, kind: 1)
        case .refuse: strike(-1, octave: -1, gain: 0.22, decay: 0.22, kind: 1); strike(-4, octave: -1, gain: 0.20, decay: 0.34, kind: 1)
        case .lamp: cloth(0.9, 0.022, 0.5)
        case .hello: strike(12, octave: 0, gain: 0.12, decay: 0.3, kind: 1)
        }
    }

    /// Adds nothing outside -1...1. Mono; the engine spreads it into the room.
    func render(_ out: UnsafeMutablePointer<Float>, count: Int) {
        let up = awake.load(ordering: .relaxed), down = asleep.load(ordering: .relaxed), dying = winding.load(ordering: .relaxed)
        let total = max(1, up + down)
        let lively = Double(up) / Double(total)
        let quiet = up + down == 0
        while head < tail.load(ordering: .acquiring) {
            if tail.load(ordering: .acquiring) - head > queued.count { head = tail.load(ordering: .acquiring) - queued.count }
            if let s = Sound(rawValue: queued[head % queued.count].v.load(ordering: .acquiring)) { start(s) }
            head += 1
        }
        for i in 0..<count {
            // Time.
            let goal = dying ? 26 : 56 + 30 * lively
            tempo += (goal - tempo) * (dying ? 0.6 : 0.9) / rate
            hush += ((dying ? 0 : 1) - hush) * (dying ? 0.30 : 1.5) / rate
            level += ((quiet ? 0 : 1) - level) * 0.8 / rate
            if hush > 0.03 {
                beat += tempo / 60 / rate
                if beat >= Self.loop - 1 { beat -= Self.loop; cursor = 0; lastEighth = -100 }
                while cursor < Self.melody.count, Self.melody[cursor].1 <= beat {
                    let n = Self.melody[cursor]
                    strike(n.0, octave: 1, gain: 0.15 * hush * level, decay: 1.5 + n.2 * 0.5, kind: 0)
                    cursor += 1
                }
                let eighth = Int((beat * 2).rounded(.down))
                if eighth != lastEighth, beat >= 0 {
                    lastEighth = eighth
                    let chord = Self.chords[(eighth / 6) % 16], place = eighth % 6
                    let voices = min(up, 14), g = 0.085 / Double(max(voices, 3)).squareRoot() * 1.7
                    for v in 0..<voices where (v * 5 + v / 6) % 6 == place {
                        strike(chord[v % 4], octave: v % 3 == 2 ? 1 : v % 3 == 1 ? 0 : -1, gain: g * hush * level, decay: 0.55, kind: 1)
                    }
                    // The sleepers are one soft low breath at the start of the bar.
                    if place == 0, down > 0 { strike(chord[0], octave: -1, gain: 0.055 * hush * level, decay: 2.2, kind: 2) }
                }
            }
            // Sound.
            var x = 0.0
            for k in partials.indices where partials[k].left > 0 {
                let y = partials[k].a * partials[k].y1 - partials[k].b * partials[k].y2
                partials[k].y2 = partials[k].y1
                partials[k].y1 = y
                partials[k].left -= 1
                x += y
            }
            if puff > 0.0005 {
                noise = noise &* 1_664_525 &+ 1_013_904_223
                let w = Double(Int32(bitPattern: noise)) / 2_147_483_648
                low += (w - low) * puffCut
                low2 += (low - low2) * puffCut
                x += low2 * puff * puffGain * 1.6
                puff *= puffDecay
            }
            out[i] = Float(tanh(x))
        }
    }
}
