import AppKit
import MetalKit
import simd

/// Draws the room and runs its physics. Reads the bedroom, never changes it.
@MainActor
final class SceneRenderer: NSObject, MTKViewDelegate {
    // Mirrors of the structs in Shaders.metal.
    private struct Room {
        var size = SIMD2<Float>(1, 1); var time: Float = 0; var lamp: Float = 1
        var lampPos = SIMD2<Float>(); var lampScale: Float = 100; var floorY: Float = 0
        var window = SIMD4<Float>()
        var evening: Float = 0; var morning: Float = 0; var stars: Float = 0; var moon: Float = 0.5
        var head: Float = 100; var calm: Float = 0; var chain: Float = 0; var out: Float = 0
    }
    private struct Item {
        var rect: SIMD4<Float>; var a = SIMD4<Float>(); var b = SIMD4<Float>(); var p = SIMD4<Float>(); var k = SIMD4<Float>()
        var m = SIMD4<Float>(1, 1, 0, 0)
    }
    private struct Vert { var pos: SIMD3<Float>; var n: SIMD3<Float>; var uv: SIMD2<Float>; var pad = SIMD2<Float>() }
    private struct Bunk { var origin: SIMD2<Float>; var k: Float; var slot: Float; var first: Float; var count: Float; var foot: Float; var over: Float }
    private struct Strip { var a: SIMD4<Float>; var b: SIMD4<Float>; var k: SIMD4<Float> }

    /// Everything about one app that moves.
    struct Body {
        var id: String
        var color: SIMD3<Float>, second: SIMD3<Float>
        var slice = 0
        var x: Float = 0, vx: Float = 0
        var tuck: Float = 0, vTuck: Float = 0        // 0 sitting up, 1 tucked in
        var cap: Float = 0, vCap: Float = 0
        var open: Float = 1, yawn: Float = 0, blink: Float = 0, nextBlink: Float = 2
        var look = SIMD2<Float>()
        var squash: Float = 0, vSquash: Float = 0
        var shake: Float = 0
        var sway: Float = 0, vSway: Float = 0
        var alpha: Float = 0
        var glow: Float = 0
        var held: Float?                             // quilt position while a hand is on it
        var status = Sleeper.Status.awake
        var seed: Float = 0
    }

    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let wallPipe, itemPipe, quiltPipe, quiltShadowPipe: MTLRenderPipelineState
    private let bedroom: Bedroom
    private let icons: Icons
    private(set) var bodies: [Body] = []
    private(set) var layout = BedLayout(size: CGSize(width: 1180, height: 760), count: 1)
    private var cloths: [(cloth: Cloth, count: Int, vertices: [MTLBuffer], indices: MTLBuffer, indexCount: Int, written: Int, fresh: Bool)] = []
    private var clothKey: [Int] = []
    private var texture: MTLTexture?
    private var samples: MTLTexture?
    private var room = Room()
    private var clock: Float = 0
    private var last = CACurrentMediaTime()
    private var debt: Double = 0
    private var frame = 0
    private let gate = DispatchSemaphore(value: 3)
    private var stareAt: (id: String, until: Float)?
    private var chain: Float = 0, vChain: Float = 0
    private var beckon: Float = 0
    private var started = false

    var pointer: CGPoint?
    var focus: String?
    var reduceMotion = false
    var evening = false
    var isMoving = true
    var onFrame: (() -> Void)?
    private(set) var frameTimes: [Double] = []       // seconds between drawn frames, for the test driver

    init?(view: MTKView, bedroom: Bedroom, icons: Icons) {
        guard let device = view.device ?? MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(), let lib = device.makeDefaultLibrary() else { return nil }
        self.device = device; self.queue = queue; self.bedroom = bedroom; self.icons = icons
        view.device = device
        view.colorPixelFormat = .bgra8Unorm_srgb
        view.sampleCount = 1         // smoothing happens in `smooth`, which never leaves the GPU's tile memory
        func pipe(_ v: String, _ f: String) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = lib.makeFunction(name: v)
            d.fragmentFunction = lib.makeFunction(name: f)
            d.rasterSampleCount = 4
            let c = d.colorAttachments[0]!
            c.pixelFormat = .bgra8Unorm_srgb
            c.isBlendingEnabled = true
            c.sourceRGBBlendFactor = .one
            c.sourceAlphaBlendFactor = .one
            c.destinationRGBBlendFactor = .oneMinusSourceAlpha
            c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        guard let w = pipe("wallVertex", "wallFragment"), let i = pipe("itemVertex", "itemFragment"),
              let q = pipe("quiltVertex", "quiltFragment"), let s = pipe("quiltShadowVertex", "quiltShadowFragment") else { return nil }
        wallPipe = w; itemPipe = i; quiltPipe = q; quiltShadowPipe = s
        super.init()
    }

    // MARK: Things that happen to people

    private func index(_ id: String) -> Int? { bodies.firstIndex { $0.id == id } }

    func hold(_ id: String, at tuck: Float) {
        guard let i = index(id) else { return }
        // Rubber band past either end.
        let t = tuck > 1 ? 1 + (tuck - 1) * 0.3 : tuck < 0 ? tuck * 0.3 : tuck
        bodies[i].held = min(1.25, max(-0.35, t))
    }

    /// Lets go; returns where the quilt was heading (0 awake … 1 asleep).
    func release(_ id: String) -> Float {
        guard let i = index(id), bodies[i].held != nil else { return 0 }
        bodies[i].held = nil
        return bodies[i].tuck + bodies[i].vTuck * 0.12
    }

    func position(of id: String) -> Float { index(id).map { bodies[$0].tuck } ?? 0 }
    func press(_ id: String) { if let i = index(id) { bodies[i].vSquash = 2.6 } }

    func react(to m: Bedroom.Moment) {
        switch m {
        case .tucked(let id):
            guard let i = index(id) else { return }
            bodies[i].yawn = 1
            stareAt = (id, clock + 1.6)
        case .woke(let id):
            guard let i = index(id) else { return }
            bodies[i].vSquash = -3
            stareAt = (id, clock + 1.2)
        case .refused(let id): if let i = index(id) { bodies[i].shake = 1 }
        case .lampOff, .lampOn: vChain = 9
        case .notYet:
            vChain = 5
            for i in bodies.indices where bodies[i].status == .awake { bodies[i].vSquash = 2.2 }
        case .joined, .left: break
        }
    }

    // MARK: Keeping bodies in step with the bedroom

    private func sync(_ size: CGSize) {
        let s = bedroom.sleepers
        let ids = s.map(\.id)
        let fresh = BedLayout(size: size, count: s.count)
        let resized = fresh.size != layout.size
        layout = fresh
        if texture == nil || ids != bodies.map(\.id) {
            let old = Dictionary(bodies.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            bodies = s.map { p in
                if let b = old[p.id] { return b }
                let c = icons.colors(id: p.id, path: p.path)
                var b = Body(id: p.id, color: Self.linear(c.0), second: Self.linear(c.1))
                b.seed = Float(p.id.utf8.reduce(7) { ($0 &* 31 &+ Int($1)) % 9973 }) / 9973 * 6.28
                b.nextBlink = 1 + b.seed * 0.7
                b.status = p.status
                b.tuck = p.status == .awake ? 0 : 1
                b.cap = p.status == .asleep ? 1 : 0
                b.open = p.status == .asleep ? 0 : 1
                b.alpha = started ? 0 : 1
                b.x = .nan
                return b
            }
            uploadIcons(s)
        }
        for i in bodies.indices {
            bodies[i].status = s[i].status
            let x = Float(layout.headCenter(i).x)
            if bodies[i].x.isNaN || resized || reduceMotion { bodies[i].x = x; bodies[i].vx = 0 }
        }
        let key = layout.bunks.map(\.count) + [Int(BedLayout.quiltUnits(layout.bunks.count) * 100)]
        if key != clothKey {
            clothKey = key
            makeCloths()
        }
        started = true
    }

    static func linear(_ c: RGB) -> SIMD3<Float> { SIMD3(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2)) }

    private func uploadIcons(_ s: [Sleeper]) {
        let side = s.isEmpty ? 1 : s.count > 14 ? 256 : 512
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm_srgb, width: side, height: side, mipmapped: true)
        d.textureType = .type2DArray
        d.arrayLength = max(1, s.count)
        d.usage = .shaderRead
        guard let t = device.makeTexture(descriptor: d) else { return }
        for (i, p) in s.enumerated() {
            let px = Icons.pixels(icons.image(id: p.id, path: p.path), side: side)
            t.replace(region: MTLRegionMake2D(0, 0, side, side), mipmapLevel: 0, slice: i, withBytes: px, bytesPerRow: side * 4, bytesPerImage: side * side * 4)
            bodies[i].slice = i
        }
        if let cb = queue.makeCommandBuffer(), let b = cb.makeBlitCommandEncoder() {
            b.generateMipmaps(for: t)
            b.endEncoding()
            cb.commit()
        }
        texture = t
    }

    // MARK: Cloth, in units of 1/100 head

    private static let slotUnits = Float(BedLayout.slotRatio * 100)
    private static let overhang: Float = 17

    private func makeCloths() {
        let foot = Float(BedLayout.quiltUnits(layout.bunks.count) * 100)
        cloths = layout.bunks.enumerated().compactMap { b, bunk in
            let width = Float(bunk.count) * Self.slotUnits + 2 * Self.overhang
            let columns = Int(width / (bodies.count <= 10 ? 11 : bodies.count <= 20 ? 14 : 18)) + 1
            let c = Cloth(x0: -Self.overhang, width: width, chin: Float(BedLayout.hemAsleep * 100), foot: foot, columns: columns, hem: 20)
            var ix: [UInt32] = []
            ix.reserveCapacity((c.rows - 1) * (c.cols - 1) * 6)
            for r in 0..<(c.rows - 1) {
                for k in 0..<(c.cols - 1) {
                    let a = UInt32(r * c.cols + k), d = a + UInt32(c.cols)
                    ix += [a, a + 1, d, a + 1, d + 1, d]
                }
            }
            let bytes = c.rows * c.cols * MemoryLayout<Vert>.stride
            guard let ib = device.makeBuffer(bytes: ix, length: ix.count * 4) else { return nil }
            let vb = (0..<3).compactMap { _ in device.makeBuffer(length: bytes) }
            guard vb.count == 3 else { return nil }
            c.settle(hem: hem(b, c), steps: 90, ground: ground(b))
            return (c, bunk.count, vb, ib, ix.count, 0, true)
        }
    }

    private func hemLine(_ i: Int) -> Float {
        let awake = Float(BedLayout.hemAwake * 100), asleep = Float(BedLayout.hemAsleep * 100)
        guard bodies.indices.contains(i) else { return asleep }      // nobody here: the bed is made
        let b = bodies[i]
        let base = awake + (asleep - awake) * b.tuck
        return base - 15 * b.glow
    }

    private func hem(_ bunk: Int, _ c: Cloth) -> [Float] {
        let first = layout.bunks[bunk].first, n = layout.bunks[bunk].count
        return (0..<c.cols).map { k in
            let f = (c.x0 + Float(k) * c.dx) / Self.slotUnits - 0.5
            let i = Int(f.rounded(.down))
            let u = simd_smoothstep(0.20, 0.80, f - Float(i))
            let a = hemLine(first + min(n - 1, max(0, i))), b = hemLine(first + min(n - 1, max(0, i + 1)))
            let gap = abs(f - f.rounded())
            return a + (b - a) * u + gap * 9
        }
    }

    /// Height of the sleepers under the quilt. Mirrored by `bump` in the shader.
    private func ground(_ bunk: Int) -> (Float, Float) -> Float {
        let n = layout.bunks[bunk].count, slot = Self.slotUnits, foot = Float(BedLayout.quiltUnits(layout.bunks.count))
        return { x, y in
            let f = x / slot
            let i = Float(min(n - 1, max(0, Int(f.rounded(.down)))))
            let u = (f - i - 0.5) / 0.44
            let a = max(0, 1 - u * u)
            let vy = y / 100
            return a.squareRoot() * a * 30 * simd_smoothstep(0.1, 0.5, vy) * (1 - simd_smoothstep(foot * 0.78, foot * 1.16, vy) * 0.75)
        }
    }

    private func write(_ i: Int) {
        let c = cloths[i].cloth
        cloths[i].written = (cloths[i].written + 1) % 3
        let out = cloths[i].vertices[cloths[i].written].contents().bindMemory(to: Vert.self, capacity: c.rows * c.cols)
        let C = c.cols, R = c.rows, dx = c.dx, dy = c.dy, x0 = c.x0, slot = Self.slotUnits
        c.position.withUnsafeBufferPointer { p in
            for r in 0..<R {
                for k in 0..<C {
                    let j = r * C + k
                    let l = p[k > 0 ? j - 1 : j], q = p[k < C - 1 ? j + 1 : j], u = p[r > 0 ? j - C : j], d = p[r < R - 1 ? j + C : j]
                    var n = simd_cross(q - l, d - u)
                    if n.z < 0 { n = -n }
                    let len = simd_length(n)
                    out[j] = Vert(pos: p[j], n: len > 1e-5 ? n / len : SIMD3(0, 0, 1), uv: SIMD2((x0 + Float(k) * dx) / slot, Float(r) * dy / slot))
                }
            }
        }
    }

    // MARK: Time

    private func advance(_ dt: Float) {
        let calm = reduceMotion
        var moving = false
        if let s = stareAt, s.until < clock { stareAt = nil }
        for i in bodies.indices {
            var b = bodies[i]
            let goal: Float = b.status == .awake ? 0 : 1
            if let h = b.held {
                let old = b.tuck
                b.tuck += (h - b.tuck) * min(1, dt * 30)
                b.vTuck = b.vTuck * 0.6 + (b.tuck - old) / max(dt, 1e-3) * 0.4
                moving = true
            } else if calm {
                b.tuck += (goal - b.tuck) * min(1, dt * 14); b.vTuck = 0
            } else {
                let w: Float = goal > 0.5 ? 8.6 : 11
                b.vTuck += ((goal - b.tuck) * w * w - b.vTuck * 2 * w * 0.66) * dt
                b.tuck += b.vTuck * dt
            }
            let capGoal: Float = b.status == .asleep && b.held == nil && b.tuck > 0.62 ? 1 : 0
            if calm { b.cap += (capGoal - b.cap) * min(1, dt * 14) } else {
                b.vCap += ((capGoal - b.cap) * 190 - b.vCap * (capGoal > 0.5 ? 15 : 24)) * dt
                b.cap = max(0, b.cap + b.vCap * dt)
                if b.cap > 1 { b.cap = 1; if b.vCap > 1.5 { b.vSquash += 1.2; b.vSway += 0.9 }; b.vCap *= -0.28 }
            }
            b.vx += ((Float(layout.headCenter(i).x) - b.x) * 120 - b.vx * 17) * dt; b.x += b.vx * dt
            b.vSquash += (-b.squash * 320 - b.vSquash * 17) * dt; b.squash += b.vSquash * dt
            b.vSway += (-b.sway * 60 - b.vSway * 5) * dt; b.sway += b.vSway * dt
            b.shake = max(0, b.shake - dt * 1.4)
            b.alpha += (1 - b.alpha) * min(1, dt * 7)
            b.glow += ((b.status == .late ? 1 : 0) - b.glow) * min(1, dt * 5)
            b.yawn = max(0, b.yawn - dt * 1.15)
            let lids: Float = b.status == .asleep && b.held == nil ? (b.yawn > 0.42 ? 0.50 : 0) : 1 - max(0, min(0.75, b.tuck * 0.62)) * (b.status == .late ? 0.25 : 1)
            b.open += (lids - b.open) * min(1, dt * (lids > b.open ? 13 : 7.5))
            b.nextBlink -= dt
            if b.nextBlink < 0 { b.blink = 1; b.nextBlink = 1.6 + 3.6 * abs(sin(clock * 1.7 + b.seed)) }
            b.blink = max(0, b.blink - dt * 6.5)
            // Eyes go to whoever is being tucked in, then the pointer, then wander.
            var gaze = calm ? SIMD2<Float>(0, 0.1) : SIMD2(sin(clock * 0.47 + b.seed * 3), 0.35 * sin(clock * 0.31 + b.seed * 5))
            let here = headPosition(i, b)
            if b.status == .late { gaze = SIMD2(0.15 * sin(clock * 1.3 + b.seed), 0.75) } else if let s = stareAt, s.id != b.id, let j = index(s.id) {
                gaze = simd_clamp((SIMD2(bodies[j].x, Float(layout.headCenter(j).y)) - here) / (layout.head.f * 1.2), SIMD2(-1, -0.8), SIMD2(1, 0.8))
            } else if let p = pointer {
                gaze = simd_clamp((SIMD2(Float(p.x), Float(p.y)) - here) / (layout.head.f * 1.1), SIMD2(-1, -0.9), SIMD2(1, 0.9))
            }
            b.look += (gaze - b.look) * min(1, dt * 9)
            if abs(b.vTuck) > 0.003 || abs(b.tuck - goal) > 0.002 || abs(b.vCap) > 0.01 || b.yawn > 0 || b.alpha < 0.99 || abs(b.vx) > 0.5 || abs(b.vSquash) > 0.02 || b.shake > 0 { moving = true }
            bodies[i] = b
        }
        let out = bedroom.phase == .lightsOut, morning = bedroom.phase == .morning
        func ease(_ v: inout Float, _ to: Float, _ rate: Float) { let d = (to - v) * min(1, dt * rate); v += d; if abs(d) > 1e-4 { moving = true } }
        ease(&room.lamp, morning || out ? 0 : 0.36 + 0.64 * Float(bedroom.liveliness), out ? 5.5 : 2.2)
        ease(&room.out, out ? 1 : 0, 2.0)
        ease(&room.morning, morning ? 1 : 0, 1.1)
        ease(&room.evening, evening ? 1 : 0, 3)
        ease(&room.stars, morning ? 0 : Float(min(34, bedroom.asleep.count)), 2.4)
        // Everyone is down: the lamp's chain gives a little tug now and then, to be noticed.
        if bedroom.phase == .bedtime, bedroom.everybodyAsleep, !calm {
            beckon += dt
            if beckon > 3.4 { beckon = 0; vChain = 5.5 }
        } else { beckon = 1.2 }
        vChain += (-chain * 210 - vChain * 9) * dt; chain += vChain * dt
        if abs(vChain) > 0.02 { moving = true }

        // Cloth at a fixed 120 Hz.
        debt = min(debt + Double(dt), 0.05)
        while debt >= 1 / 120 {
            debt -= 1 / 120
            for i in cloths.indices {
                let bunk = layout.bunks[i]
                let busy = cloths[i].fresh || cloths[i].cloth.energy > 0.035
                    || bodies.dropFirst(bunk.first).prefix(bunk.count).contains { $0.held != nil || abs($0.vTuck) > 0.003 || abs($0.tuck - ($0.status == .awake ? 0 : 1)) > 0.002 || abs($0.glow - ($0.status == .late ? 1 : 0)) > 0.004 }
                guard busy else { continue }
                moving = true
                cloths[i].cloth.step(hem: hem(i, cloths[i].cloth), ground: ground(i))
                write(i)
                cloths[i].fresh = false
            }
        }
        isMoving = moving
    }

    private func headPosition(_ i: Int, _ b: Body) -> SIMD2<Float> {
        let s = layout.head.f, y = Float(layout.headCenter(i).y)
        let up = 1 - min(1, max(0, b.tuck))
        let bob = reduceMotion ? 0 : up * abs(sin(clock * 2.5 + b.seed * 2)) * 0.045 * s
        return SIMD2(b.x, y - (1 - b.tuck) * 0.30 * s - bob + b.tuck * 0.02 * s)
    }

    // MARK: Drawing

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        let raw = now - last
        last = now
        if raw < 0.5 { frameTimes.append(raw); if frameTimes.count > 600 { frameTimes.removeFirst(300) } }
        let size = view.bounds.size
        guard size.width > 10, size.height > 10 else { return }
        sync(size)
        #if DEBUG
        let dt = Float(min(raw, 1 / 20)) * slowness
        #else
        let dt = Float(min(raw, 1 / 20))
        #endif
        clock += dt
        advance(dt)
        guard let drawable = view.currentDrawable, let cb = queue.makeCommandBuffer(), let target = smooth(drawable.texture) else { return }
        let pass = MTLRenderPassDescriptor()
        let color = pass.colorAttachments[0]!
        color.texture = target
        color.resolveTexture = drawable.texture
        color.loadAction = .dontCare          // the wall covers everything
        color.storeAction = .multisampleResolve
        gate.wait()
        let gate = gate
        cb.addCompletedHandler { _ in gate.signal() }
        encode(cb, pass, size)
        cb.present(drawable)
        cb.commit()
        frame += 1
        onFrame?()
    }

    private func smooth(_ final: MTLTexture) -> MTLTexture? {
        if let t = samples, t.width == final.width, t.height == final.height { return t }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: final.pixelFormat, width: final.width, height: final.height, mipmapped: false)
        d.textureType = .type2DMultisample
        d.sampleCount = 4
        d.usage = .renderTarget
        d.storageMode = device.supportsFamily(.apple1) ? .memoryless : .private
        samples = device.makeTexture(descriptor: d)
        return samples
    }

    private func encode(_ cb: MTLCommandBuffer, _ pass: MTLRenderPassDescriptor, _ size: CGSize) {
        let s = layout.head.f, slot = layout.slot.f
        room.size = SIMD2(size.width.f, size.height.f)
        room.time = clock.truncatingRemainder(dividingBy: 3600)
        room.lampPos = SIMD2(layout.lamp.x.f, layout.lamp.y.f)
        room.lampScale = layout.lampScale.f
        room.floorY = layout.floorY.f
        room.window = SIMD4(layout.window.minX.f, layout.window.minY.f, layout.window.width.f, layout.window.height.f)
        room.moon = Float(MoonPhase.fraction(on: Date()))
        room.head = s
        room.calm = reduceMotion ? 1 : 0
        room.chain = chain

        let cherry = SIMD4<Float>(0.60, 0.325, 0.205, 1)
        var back: [Item] = []
        let top = layout.bunks[0], bottom = layout.bunks[layout.bunks.count - 1]
        let y0 = top.pillowY.f - s, y1 = bottom.footY.f + 0.3 * s
        back.append(Item(rect: SIMD4(top.centerX.f + 0.10 * s, (y0 + y1) / 2 + 0.10 * s, top.width.f + 1.1 * s, y1 - y0 + 1.1 * s), p: SIMD4(0.42, 0, 0, 0), k: SIMD4(9, 0, 0, 0)))
        back.append(Item(rect: SIMD4(room.lampPos.x, room.lampPos.y + 0.60 * room.lampScale, 1.3 * room.lampScale, 2.5 * room.lampScale), k: SIMD4(7, 0, 0, 0)))
        var strips = bodies.map { b in
            Strip(a: SIMD4(b.color, 1), b: SIMD4(b.second, 1), k: SIMD4(reduceMotion ? 0 : (b.status == .awake ? 0.25 : 1), b.seed * 2, b.glow * (0.9 + 0.1 * sin(clock * 3 + b.seed)), b.tuck))
        }
        if strips.isEmpty { strips.append(Strip(a: SIMD4(0.10, 0.16, 0.25, 1), b: SIMD4(0.6, 0.5, 0.35, 1), k: SIMD4())) }

        guard let e = cb.makeRenderCommandEncoder(descriptor: pass) else { return }
        e.setVertexBytes(&room, length: MemoryLayout<Room>.stride, index: 0)
        e.setFragmentBytes(&room, length: MemoryLayout<Room>.stride, index: 0)
        e.setRenderPipelineState(wallPipe)
        e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        if let texture { e.setFragmentTexture(texture, index: 0) }
        draw(e, back)

        for (r, bunk) in layout.bunks.enumerated() {
            var items: [Item] = []
            let cx = bunk.centerX.f, w = bunk.width.f, py = bunk.pillowY.f, fy = bunk.footY.f
            let boardTop = py - 0.88 * s
            items.append(Item(rect: SIMD4(cx, (boardTop + fy) / 2 - 0.26 * s, w + 0.3 * s, fy - boardTop + 0.52 * s), a: cherry, p: SIMD4(r == 0 ? 1 : 0, 0, 0, 0), k: SIMD4(1, 0, 0, 0)))
            items.append(Item(rect: SIMD4(cx, (py + 0.10 * s + fy + 0.1 * s) / 2, w - 0.26 * s, fy - py), k: SIMD4(2, Float(r) * 3.7, 0, 0)))
            let range = bodies.isEmpty ? 0..<0 : bunk.first..<(bunk.first + bunk.count)
            for i in range {
                let b = bodies[i]
                items.append(Item(rect: SIMD4(b.x, py + 0.03 * s, 1.55 * s, 1.40 * s), b: SIMD4(b.color, 1), p: SIMD4(b.tuck, 0, 0, 0), k: SIMD4(3, b.seed, 0, 0)))
            }
            if bodies.isEmpty { items.append(Item(rect: SIMD4(cx, py + 0.03 * s, 1.55 * s, 1.40 * s), b: SIMD4(0.10, 0.16, 0.25, 1), k: SIMD4(3, 1, 0, 0))) }
            for i in range {
                let b = bodies[i], up = 1 - min(1, max(0, b.tuck))
                let h = headPosition(i, b)
                let wiggle = reduceMotion ? 0 : up * sin(clock * 1.25 + b.seed * 3) * 0.05
                let lean = b.tuck * (Int(b.seed * 10) % 2 == 0 ? 0.075 : -0.065) * (b.status == .late ? 0.3 : 1)
                let no = b.shake > 0 && !reduceMotion ? sin(b.shake * 26) * 0.20 * b.shake : 0
                let wave = reduceMotion ? 0 : up * sin(clock * 2.5 + b.seed * 2)
                let side: Float = Int(b.seed * 7) % 2 == 0 ? 1 : -1
                let squeeze = SIMD2<Float>(1 + b.squash, 1 - b.squash) * (0.7 + 0.3 * b.alpha)
                items.append(Item(rect: SIMD4(h.x + no * s * 0.3, h.y + 0.86 * s, 1.2 * s, 1.75 * s), a: SIMD4(b.color, 1), b: SIMD4(b.second, b.alpha), p: SIMD4(b.tuck, wave, 0, 0), k: SIMD4(4, Float(b.slice), wiggle * 0.3, 0)))
                let open = b.open * (1 - sin(min(1, b.blink) * .pi))
                let breath = reduceMotion || b.status == .awake ? 0 : sin(clock * 1.45 + b.seed * 2) * 0.012
                items.append(Item(rect: SIMD4(h.x + no * s * 0.3, h.y - breath * s, 2.6 * s, 2.6 * s),
                                  a: SIMD4(b.color, b.glow), b: SIMD4(b.sway + breath * 2, side, 0, b.alpha), p: SIMD4(open, b.yawn, b.look.x, b.look.y),
                                  k: SIMD4(5, Float(b.slice), wiggle + lean + no, b.cap), m: SIMD4(squeeze.x, squeeze.y, 0, 0)))
                if b.id == focus, bedroom.phase != .lightsOut { items.append(Item(rect: SIMD4(h.x, h.y, 1.5 * s, 1.5 * s), k: SIMD4(8, 0, 0, 0))) }
            }
            draw(e, items)
            guard r < cloths.count else { continue }
            let c = cloths[r]
            let x0 = Float(bunk.x0)
            var bk = Bunk(origin: SIMD2(x0, py), k: s / 100, slot: slot / s * 100, first: Float(bunk.first), count: Float(max(1, bunk.count)), foot: Float(BedLayout.quiltUnits(layout.bunks.count)), over: Self.overhang / Self.slotUnits)
            e.setVertexBuffer(c.vertices[c.written], offset: 0, index: 1)
            e.setVertexBytes(&bk, length: MemoryLayout<Bunk>.stride, index: 2)
            e.setFragmentBytes(&bk, length: MemoryLayout<Bunk>.stride, index: 2)
            e.setRenderPipelineState(quiltShadowPipe)
            e.drawIndexedPrimitives(type: .triangle, indexCount: c.cloth.cols * 6 * min(4, c.cloth.rows - 1) - 24, indexType: .uint32, indexBuffer: c.indices, indexBufferOffset: 0)
            if let sb = device.makeBuffer(bytes: strips, length: strips.count * MemoryLayout<Strip>.stride) {
                e.setVertexBuffer(sb, offset: 0, index: 3)
                e.setFragmentBuffer(sb, offset: 0, index: 3)
            }
            e.setRenderPipelineState(quiltPipe)
            e.drawIndexedPrimitives(type: .triangle, indexCount: c.indexCount, indexType: .uint32, indexBuffer: c.indices, indexBufferOffset: 0)
            draw(e, [Item(rect: SIMD4(cx, fy + 0.09 * s, w + 0.24 * s, 0.58 * s), a: cherry, k: SIMD4(6, 0, 0, 0))])
        }
        e.endEncoding()
    }

    private func draw(_ e: MTLRenderCommandEncoder, _ items: [Item]) {
        guard !items.isEmpty, let b = device.makeBuffer(bytes: items, length: items.count * MemoryLayout<Item>.stride) else { return }
        e.setRenderPipelineState(itemPipe)
        e.setVertexBuffer(b, offset: 0, index: 1)
        e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: items.count)
    }

    #if DEBUG
    var slowness: Float = 1        // the test driver's slow motion
    #endif
    func resetFrameTimes() { frameTimes.removeAll() }
}

extension CGFloat { var f: Float { Float(self) } }
