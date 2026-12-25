import AVFoundation

/// Plays the music box through the speakers.
@MainActor
final class Sound {
    private let engine = AVAudioEngine()
    private let box: MusicBox
    private let node: AVAudioSourceNode
    private var observer: NSObjectProtocol?
    private var wanted = false
    private(set) var failed = false

    init() {
        let rate = 44_100.0
        let box = MusicBox(rate: rate)
        self.box = box
        node = Self.source(box)
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)
        let reverb = AVAudioUnitReverb()
        reverb.loadFactoryPreset(.mediumRoom)
        reverb.wetDryMix = 26
        engine.attach(node)
        engine.attach(reverb)
        engine.connect(node, to: reverb, format: format)
        engine.connect(reverb, to: engine.mainMixerNode, format: nil)
        observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            // Headphones in or out: carry on through the new device.
            MainActor.assumeIsolated { if self?.wanted == true { self?.start() } }
        }
    }

    /// Outside the main actor on purpose: the block runs on the audio thread.
    nonisolated private static func source(_ box: MusicBox) -> AVAudioSourceNode {
        AVAudioSourceNode(format: AVAudioFormat(standardFormatWithSampleRate: box.rate, channels: 1)!) { _, _, frames, list in
            for b in UnsafeMutableAudioBufferListPointer(list) {
                if let p = b.mData?.assumingMemoryBound(to: Float.self) { box.render(p, count: Int(frames)) }
            }
            return noErr
        }
    }

    private func start() {
        do { try engine.start(); failed = false } catch { failed = true }
    }

    func update(on: Bool, volume: Double) {
        #if DEBUG
        let muted = ProcessInfo.processInfo.environment["DOCKABYE_MUTE"] != nil
        #else
        let muted = false
        #endif
        engine.mainMixerNode.outputVolume = muted ? 0 : Float(volume * volume)
        if on != wanted || (on && !engine.isRunning) {
            wanted = on
            if on { start() } else { engine.pause() }
        }
    }

    func room(awake: Int, asleep: Int, lightsOut: Bool) { box.set(awake: awake, asleep: asleep, lightsOut: lightsOut) }
    func play(_ s: MusicBox.Sound) { box.play(s) }
    var isRunning: Bool { engine.isRunning }
}
