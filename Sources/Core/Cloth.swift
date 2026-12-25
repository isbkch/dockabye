import simd

/// A quilt. Position-based cloth lying on a row of sleeping bodies.
/// x is across the bed, y is toward the foot, z is up out of the mattress.
final class Cloth {
    let cols: Int
    let rows: Int
    let dx: Float
    let dy: Float
    let x0: Float
    let foot: Float
    let restHeight: Float
    let chin: Float
    /// How much of the slack slides down behind the footboard instead of bunching up.
    static let slide: Float = 0.62
    /// Rows in the turned-down linen hem; kept flat so the fold always looks ironed.
    let hemRows: Int
    private(set) var position: [SIMD3<Float>]
    private var previous: [SIMD3<Float>]
    private(set) var energy: Float = .infinity

    private struct Link { var a: Int32; var b: Int32; var rest: Float; var stiffness: Float }
    private var links: [Link] = []

    init(x0: Float, width: Float, chin: Float, foot: Float, columns: Int, hem: Float) {
        self.x0 = x0
        self.foot = foot
        self.chin = chin
        cols = max(4, columns)
        dx = width / Float(cols - 1)
        restHeight = (foot - chin) * 1.015
        rows = max(8, Int((restHeight / dx).rounded()) + 1)
        dy = restHeight / Float(rows - 1)
        hemRows = max(1, Int((hem / dy).rounded()))
        var p: [SIMD3<Float>] = []
        p.reserveCapacity(rows * cols)
        for r in 0..<rows {
            for c in 0..<cols {
                // A tiny deterministic unevenness so folds have somewhere to begin.
                let h = Float((c &* 73 ^ r &* 151) % 17) / 17
                p.append(SIMD3(x0 + Float(c) * dx, foot - restHeight + Float(r) * dy, 6 + h * 2))
            }
        }
        position = p
        previous = p
        let diagonal = (dx * dx + dy * dy).squareRoot()
        func id(_ c: Int, _ r: Int) -> Int32 { Int32(r * cols + c) }
        for r in 0..<rows {
            for c in 0..<cols {
                if c + 1 < cols { links.append(Link(a: id(c, r), b: id(c + 1, r), rest: dx, stiffness: 1)) }
                if r + 1 < rows { links.append(Link(a: id(c, r), b: id(c, r + 1), rest: dy, stiffness: 1)) }
                if c + 1 < cols, r + 1 < rows {
                    links.append(Link(a: id(c, r), b: id(c + 1, r + 1), rest: diagonal, stiffness: 0.35))
                    links.append(Link(a: id(c + 1, r), b: id(c, r + 1), rest: diagonal, stiffness: 0.35))
                }
                if c + 2 < cols { links.append(Link(a: id(c, r), b: id(c + 2, r), rest: 2 * dx, stiffness: 0.12)) }
                if r + 2 < rows { links.append(Link(a: id(c, r), b: id(c, r + 2), rest: 2 * dy, stiffness: 0.20)) }
            }
        }
    }

    /// One 1/120 s step. `hem` gives the y of the quilt's edge for every column;
    /// `ground` is the height of whoever is lying underneath.
    func step(hem: [Float], ground: (Float, Float) -> Float) {
        let n = rows * cols, cols = cols, rows = rows, foot = foot, x0 = x0, dx = dx, dy = dy, hemRows = hemRows, chin = chin
        var moved: Float = 0
        position.withUnsafeMutableBufferPointer { p in
            previous.withUnsafeMutableBufferPointer { q in
                links.withUnsafeBufferPointer { l in
                    for i in cols..<(n - cols) {
                        let v = (p[i] - q[i]) * SIMD3(0.93, 0.93, 0.90)
                        q[i] = p[i]
                        p[i] += v + SIMD3(0, 0.010, -0.055)
                        // The quilt is heavy: it does not creep sideways across the bed.
                        p[i].x += (x0 + Float(i % cols) * dx - p[i].x) * 0.03
                    }
                    for _ in 0..<10 {
                        for k in l {
                            let a = Int(k.a), b = Int(k.b)
                            let d = p[b] - p[a]
                            let length = max(simd_length(d), 1e-4)
                            let m = d * ((length - k.rest) / length * 0.5 * k.stiffness)
                            p[a] += m
                            p[b] -= m
                        }
                        for c in 0..<cols {
                            let x = x0 + Float(c) * dx
                            for r in 0...hemRows {
                                let y = hem[c] + Float(r) * dy
                                let i = r * cols + c
                                p[i] = SIMD3(x, y, ground(x, y) + 7)
                                q[i] = p[i]
                            }
                            let b = (rows - 1) * cols + c
                            p[b] = SIMD3(x, foot + max(0, hem[c] - chin) * Self.slide, ground(x, foot) + 4)
                            q[b] = p[b]
                        }
                    }
                    for i in 0..<n {
                        let floor = ground(p[i].x, p[i].y) + 2
                        if p[i].z < floor {
                            p[i].z = floor
                            // Friction against the pyjamas.
                            q[i].x += (p[i].x - q[i].x) * 0.5
                            q[i].y += (p[i].y - q[i].y) * 0.35
                        }
                        if !p[i].x.isFinite || !p[i].y.isFinite || !p[i].z.isFinite {
                            p[i] = SIMD3(x0 + Float(i % cols) * dx, foot - Float(rows - 1 - i / cols) * dy, 8)
                            q[i] = p[i]
                        }
                        moved = max(moved, simd_length_squared(p[i] - q[i]))
                    }
                }
            }
        }
        energy = moved.squareRoot()
    }

    /// Runs until it stops moving. Used for first layout and Reduce Motion.
    func settle(hem: [Float], steps: Int = 240, ground: (Float, Float) -> Float) {
        for i in 0..<steps {
            step(hem: hem, ground: ground)
            if i > 30, energy < 0.02 { break }
        }
    }
}
