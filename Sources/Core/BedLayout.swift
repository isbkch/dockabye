import CoreGraphics

/// Where everything in the room goes. All values are in points, y pointing down.
struct BedLayout: Equatable {
    struct Bunk: Equatable {
        var first: Int
        var count: Int
        var x0: CGFloat          // left edge of the first slot
        var pillowY: CGFloat     // centre of a sleeping head
        var footY: CGFloat       // where the quilt is tucked in
        var width: CGFloat       // wood to wood
        var centerX: CGFloat
    }

    var size: CGSize
    var head: CGFloat            // width of one app's head
    var slot: CGFloat            // width of one app's share of the bed
    var bunks: [Bunk]
    var lamp: CGPoint            // centre of the lampshade
    var lampScale: CGFloat
    var window: CGRect
    var text: CGRect
    var floorY: CGFloat

    static let slotRatio: CGFloat = 1.24
    static let maxHead: CGFloat = 236

    init(size: CGSize, count: Int) {
        self.size = size
        let w = max(size.width, 320), h = max(size.height, 300)
        let n = max(count, 1)
        let lampRoom = max(84, w * 0.135)
        let margin = max(18, w * 0.045)
        let bedRoom = w - lampRoom - margin
        let top = h * 0.335
        let bottom = h - max(16, h * 0.055)

        // Fewest bunks that give the biggest heads.
        var best: (s: CGFloat, rows: Int) = (0, 1)
        for rows in 1...5 where rows <= n {
            let perRow = CGFloat((n + rows - 1) / rows)
            let s = min(bedRoom / (perRow * Self.slotRatio + 0.70),
                        (bottom - top) / (Self.unitsAbove + Self.quiltUnits(rows) + Self.unitsBelow) / CGFloat(rows),
                        Self.maxHead)
            if s > best.s * 1.02 { best = (s, rows) }
        }
        let s = best.s, rows = best.rows
        head = s
        slot = s * Self.slotRatio

        let quilt = Self.quiltUnits(rows) * s
        let bunkH = (Self.unitsAbove + Self.unitsBelow) * s + quilt
        let perRow = (n + rows - 1) / rows
        let bedW = CGFloat(perRow) * slot + 0.70 * s
        let cx = lampRoom + bedRoom / 2
        let y0 = bottom - bunkH * CGFloat(rows)
        var made: [Bunk] = []
        var first = 0
        for r in 0..<rows {
            // Top bunks take the extra heads so nobody is alone at the bottom.
            let c = n / rows + (r < n % rows ? 1 : 0)
            let py = y0 + bunkH * CGFloat(r) + Self.unitsAbove * s
            made.append(Bunk(first: first, count: c, x0: cx - CGFloat(c) * slot / 2,
                             pillowY: py, footY: py + quilt, width: bedW, centerX: cx))
            first += c
        }
        bunks = made
        floorY = min(h - 8, made.last!.footY - 0.10 * s)
        lampScale = min(max(h * 0.15, 78), lampRoom * 0.92)
        lamp = CGPoint(x: max((cx - bedW / 2) / 2, lampScale * 0.56), y: floorY - lampScale * 1.62)

        let winW = min(w * 0.19, h * 0.25)
        window = CGRect(x: w - margin - winW, y: h * 0.052, width: winW, height: h * 0.215)
        let textX = max(margin, min(cx - bedW / 2, lampRoom))
        text = CGRect(x: textX, y: h * 0.075, width: max(200, window.minX - textX - margin), height: h * 0.25)
    }

    static let unitsAbove: CGFloat = 1.06
    static let unitsBelow: CGFloat = 0.30
    static func quiltUnits(_ rows: Int) -> CGFloat { rows == 1 ? 1.98 : 1.42 }

    func bunk(of index: Int) -> Int {
        bunks.lastIndex { index >= $0.first } ?? 0
    }

    func headCenter(_ index: Int) -> CGPoint {
        let b = bunks[bunk(of: index)]
        return CGPoint(x: b.x0 + (CGFloat(index - b.first) + 0.5) * slot, y: b.pillowY)
    }

    /// The whole area that belongs to one app: head, pyjamas and its strip of quilt.
    func hitRect(_ index: Int) -> CGRect {
        let c = headCenter(index), b = bunks[bunk(of: index)]
        return CGRect(x: c.x - slot / 2, y: c.y - 0.95 * head, width: slot, height: b.footY - c.y + 0.95 * head)
    }

    func index(at p: CGPoint, count: Int) -> Int? {
        (0..<count).first { hitRect($0).contains(p) }
    }

    var lampRect: CGRect {
        CGRect(x: lamp.x - lampScale * 0.55, y: lamp.y - lampScale * 0.55, width: lampScale * 1.1, height: lampScale * 2.2)
    }

    // Quilt hem positions, relative to the pillow, in heads.
    static let hemAwake: CGFloat = 0.98
    static let hemAsleep: CGFloat = 0.30
}
