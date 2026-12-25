import SwiftUI
import UniformTypeIdentifiers

extension RGB { var color: Color { Color(.sRGB, red: Double(r), green: Double(g), blue: Double(b)) } }

enum Thread {
    static let muslin = Color(red: 0.93, green: 0.895, blue: 0.825)
    static let ink = Color(red: 0.17, green: 0.19, blue: 0.29)
}

/// One night, sewn as a log-cabin block.
struct Square: View {
    var night: Night
    var side: CGFloat
    @Environment(\.displayScale) private var scale
    var body: some View {
        Image(decorative: Self.art(night, pixels: Int((side * scale).rounded())), scale: scale)
            .accessibilityHidden(false)
            .accessibilityElement()
            .accessibilityLabel(Self.caption(night))
    }

    /// Finished squares, so a year of them scrolls without redrawing a stitch.
    @MainActor private static var drawer: [String: CGImage] = [:]
    @MainActor static func art(_ night: Night, pixels: Int) -> CGImage {
        let px = max(8, pixels), key = "\(night.hashValue)|\(px)"
        if let i = drawer[key] { return i }
        if drawer.count > 1200 { drawer.removeAll() }
        let i = Cotton.paint(CGSize(width: px, height: px)) { c in draw(night, in: CGRect(x: 0, y: 0, width: px, height: px), c) }!
        drawer[key] = i
        return i
    }

    static func draw(_ night: Night, in r: CGRect, _ c: GraphicsContext) {
        var c = c
        // Each night is turned a quarter from the one before, the way real log cabins are set.
        let turn = Double(night.day.suffix(2)).map { Int($0) % 4 } ?? 0
        c.translateBy(x: r.midX, y: r.midY)
        c.rotate(by: .degrees(Double(turn) * 90))
        c.translateBy(x: -r.width / 2, y: -r.height / 2)
        let side = r.width, thread = max(0.8, side * 0.0075)
        for s in LogCabin.strips(count: night.patches.count, in: side) {
            let p = night.patches[s.patch], q = s.rect, pale = s.patch % 4 >= 2
            let ground = pale ? mix(p.second, 0.45) : mix(p.color, 0.04), figure = pale ? p.color : mix(p.second, 0.55)
            c.fill(Path(q), with: .color(ground.color))
            print(c, q, kind: (s.patch * 3 + turn) % 5, thread: figure.color, side: side)
            c.fill(Path(q), with: .tiledImage(Image(decorative: Cotton.weave, scale: 1), scale: max(0.5, side / 420)))
            // Wadding: the middle swells toward the light, the seams sink. The light is always top left of the wall, whichever way the block is turned.
            let d = min(min(q.width, q.height) * 0.42, side * 0.075), lit = [(0.0, -1.0), (-1, 0), (0, 1), (1, 0)]
            for (e, dir) in [(CGPoint(x: q.midX, y: q.minY), 0), (CGPoint(x: q.minX, y: q.midY), 1), (CGPoint(x: q.midX, y: q.maxY), 2), (CGPoint(x: q.maxX, y: q.midY), 3)] {
                let v = lit[(dir - turn + 4) % 4], shade = v.0 + v.1      // -1 faces the light, 1 faces away
                let inward = CGPoint(x: e.x - lit[dir].0 * d, y: e.y - lit[dir].1 * d)
                let tone: Color = shade < 0 ? .white.opacity(0.20) : .black.opacity(0.26)
                c.fill(Path(q), with: .linearGradient(Gradient(stops: [.init(color: .black.opacity(0.30), location: 0), .init(color: tone, location: 0.18), .init(color: tone.opacity(0), location: 1)]), startPoint: e, endPoint: inward))
            }
            c.stroke(Path(q), with: .color(.black.opacity(0.30)), lineWidth: max(0.5, side * 0.004))
            let inset = side * 0.026
            if min(q.width, q.height) > inset * 2.6, side > 60 {
                let sew = ground.luminance > 0.55 ? mixBlack(figure.luminance < ground.luminance ? figure : p.color, 0.15).color.opacity(0.80) : Thread.muslin.opacity(0.88)
                let line = StrokeStyle(lineWidth: thread, lineCap: .round, dash: [side * 0.024, side * 0.019])
                c.stroke(Path(q.insetBy(dx: inset, dy: inset).offsetBy(dx: 0, dy: thread * 0.7)), with: .color(.black.opacity(0.22)), style: line)
                c.stroke(Path(q.insetBy(dx: inset, dy: inset)), with: .color(sew), style: line)
            }
        }
    }

    private static func mix(_ c: RGB, _ k: Float) -> RGB { RGB(c.r * (1 - k) + 0.93 * k, c.g * (1 - k) + 0.895 * k, c.b * (1 - k) + 0.825 * k) }
    private static func mixBlack(_ c: RGB, _ k: Float) -> RGB { RGB(c.r * (1 - k), c.g * (1 - k), c.b * (1 - k)) }

    /// Old-fashioned shirt and dress prints.
    private static func print(_ c: GraphicsContext, _ r: CGRect, kind: Int, thread: Color, side: CGFloat) {
        guard kind != 0, side > 36 else { return }
        var c = c
        c.clip(to: Path(r))
        let g = side * 0.05
        var p = Path()
        switch kind {
        case 1, 4:
            var row = 0
            for y in stride(from: r.minY + g / 2, to: r.maxY, by: g) {
                for x in stride(from: r.minX + (row % 2 == 0 ? g / 2 : g), to: r.maxX, by: g) {
                    if kind == 1 { p.addEllipse(in: CGRect(x: x - g * 0.17, y: y - g * 0.17, width: g * 0.34, height: g * 0.34)) } else {
                        p.move(to: CGPoint(x: x, y: y - g * 0.2)); p.addLine(to: CGPoint(x: x + g * 0.2, y: y)); p.addLine(to: CGPoint(x: x, y: y + g * 0.2)); p.addLine(to: CGPoint(x: x - g * 0.2, y: y)); p.closeSubpath()
                    }
                }
                row += 1
            }
        case 2: for x in stride(from: r.minX, to: r.maxX, by: g) { p.addRect(CGRect(x: x, y: r.minY, width: g * 0.42, height: r.height)) }
        default:
            var a = Path(), b = Path()
            for x in stride(from: r.minX, to: r.maxX, by: g * 1.2) { a.addRect(CGRect(x: x, y: r.minY, width: g * 0.6, height: r.height)) }
            for y in stride(from: r.minY, to: r.maxY, by: g * 1.2) { b.addRect(CGRect(x: r.minX, y: y, width: r.width, height: g * 0.6)) }
            c.fill(a, with: .color(thread.opacity(0.34)))
            c.fill(b, with: .color(thread.opacity(0.34)))
        }
        c.fill(p, with: .color(thread.opacity(0.62)))
    }

    static func date(_ night: Night) -> Date {
        let p = night.day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return night.finished }
        return Calendar.current.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) ?? night.finished
    }

    static func caption(_ n: Night) -> String {
        let d = date(n).formatted(.dateTime.weekday(.wide).day().month(.wide))
        let who = n.child.isEmpty ? "" : ", tucked in by \(n.child)"
        return "\(d). \(Rhyme.capital(Rhyme.word(n.patches.count))) \(n.patches.count == 1 ? "app" : "apps")\(who)."
    }
}

/// Cloth, as pixels.
enum Cotton {
    /// Draws straight into 8-bit sRGB, so files and screen agree.
    @MainActor static func paint(_ size: CGSize, _ draw: @escaping (GraphicsContext) -> Void) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ImageRenderer(content: Canvas { c, _ in draw(c) }.frame(width: size.width, height: size.height)).render { _, into in into(ctx) }
        return ctx.makeImage()
    }

    /// A tile of plain weave: only shadow, laid over every fabric.
    static let weave: CGImage = {
        let n = 128
        var px = [UInt8](repeating: 0, count: n * n * 4), seed: UInt64 = 0x9E37_79B9_7F4A_7C15
        func noise() -> Double { seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17; return Double(seed % 1000) / 1000 }
        let warp = (0..<n).map { _ in noise() }, weft = (0..<n).map { _ in noise() }
        for y in 0..<n {
            for x in 0..<n {
                let over = (x / 2 + y / 2) % 2 == 0
                let v = 0.93 + (over ? 0.05 : -0.02) + (warp[x / 2 * 2] - 0.5) * 0.07 + (weft[y / 2 * 2] - 0.5) * 0.07 + (noise() - 0.5) * 0.05
                px[(y * n + x) * 4 + 3] = UInt8(max(0, min(1, 1.02 - v)) * 255)
            }
        }
        let c = CGContext(data: &px, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        return c.makeImage()!
    }()
}

/// Every night so far, sewn together. New squares go in reading order; the rest is blank muslin, waiting.
struct QuiltWall: View {
    @Bindable var bedroom: Bedroom
    @State private var hovered: String?
    @State private var failure: String?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            let nights = bedroom.nights
            let columns = nights.count <= 9 ? 4 : nights.count <= 30 ? 6 : 7
            let rows = max(nights.count <= 9 ? 3 : 4, (nights.count + columns) / columns)
            // A young quilt fits the window whole; an old one scrolls.
            let wide = (geo.size.width - 64) / (CGFloat(columns) + 0.28), tall = (geo.size.height - 78 - 34 - 35) / (CGFloat(rows) + 0.28)
            let side = max(72, min(210, nights.count <= 30 ? min(wide, tall) : wide))
            VStack(spacing: 0) {
                ScrollViewReader { reader in
                    ScrollView {
                        sheet(nights, columns: columns, rows: rows, side: side)
                            .padding(.top, 9).padding(.bottom, 26).frame(maxWidth: .infinity)
                    }
                    .onAppear { if let last = nights.last { reader.scrollTo(last.day, anchor: .bottom) } }
                }
                .overlay(alignment: .top) { HangingRail() }
                footer(nights)
            }
            .padding(.top, 34)
        }
        .ignoresSafeArea()
        .background(wall)
        .frame(minWidth: 460, minHeight: 420)
    }

    private var bright: Bool { scheme == .light }
    private var wall: some View { (bright ? Color(red: 0.70, green: 0.775, blue: 0.745) : Color(red: 0.17, green: 0.225, blue: 0.27)).ignoresSafeArea() }

    private func sheet(_ nights: [Night], columns: Int, rows: Int, side: CGFloat) -> some View {
        let gap = side * 0.07
        return VStack(spacing: gap) {
            ForEach(0..<rows, id: \.self) { r in
                HStack(spacing: gap) {
                    ForEach(0..<columns, id: \.self) { c in
                        let i = r * columns + c
                        if i < nights.count { sewn(nights[i], side) } else { blank(next: i == nights.count, side) }
                    }
                }
            }
        }
        .padding(side * 0.14)
        .background {
            RoundedRectangle(cornerRadius: 5).fill(Thread.muslin)
                .overlay(Image(decorative: Cotton.weave, scale: 2).resizable(resizingMode: .tile).opacity(0.55).clipShape(RoundedRectangle(cornerRadius: 5)))
                .overlay(RoundedRectangle(cornerRadius: 3).inset(by: side * 0.045).stroke(style: StrokeStyle(lineWidth: 1.3, lineCap: .round, dash: [6, 4])).foregroundStyle(Color(red: 0.66, green: 0.26, blue: 0.21).opacity(0.65)))
                .shadow(color: .black.opacity(0.35), radius: 16, x: 3, y: 10)
        }
    }

    private func sewn(_ n: Night, _ side: CGFloat) -> some View {
        Square(night: n, side: side - side * 0.07)
            .shadow(color: .black.opacity(hovered == n.day ? 0.35 : 0), radius: 6, y: 3)
            .scaleEffect(hovered == n.day ? 1.045 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: hovered)
            .zIndex(hovered == n.day ? 1 : 0)
            .onHover { hovered = $0 ? n.day : (hovered == n.day ? nil : hovered) }
            .contextMenu {
                Button("Save This Square…") { Self.save([n]) { failure = $0 } }
                Divider()
                Button("Unpick This Square") { bedroom.removeNight(n.day) }
            }
            .id(n.day)
    }

    /// Squares still to come are only pencilled on the muslin.
    private func blank(next: Bool, _ side: CGFloat) -> some View {
        Rectangle()
            .stroke(Thread.ink.opacity(next ? 0.42 : 0.13), lineWidth: 1)
            .overlay { if next { Text(bedroom.tonightIsSewn ? "tomorrow" : "tonight").font(Type.gill(max(13, side * 0.13))).foregroundStyle(Thread.ink.opacity(0.8)) } }
            .frame(width: side - side * 0.07, height: side - side * 0.07)
            .accessibilityHidden(!next)
            .accessibilityLabel(bedroom.tonightIsSewn ? "Tomorrow’s square goes here" : "Tonight’s square goes here")
    }

    private func footer(_ nights: [Night]) -> some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                if let h = hovered, let n = nights.first(where: { $0.day == h }) {
                    Text(Square.caption(n)).font(Type.gill(18, .semibold))
                    Text("First to bed: \(n.patches.first?.name ?? ""). Last: \(n.patches.last?.name ?? "").".spaced).font(Type.gill(15)).opacity(0.85)
                } else if nights.isEmpty {
                    Text("Your first square gets sewn tonight.").font(Type.gill(18, .semibold))
                    Text("Every bedtime adds one, in the colours of whoever you tucked in.").font(Type.gill(15)).opacity(0.85)
                } else {
                    Text(nights.count == 1 ? "One bedtime so far." : "\(Rhyme.capital(Rhyme.word(nights.count))) bedtimes so far.").font(Type.gill(18, .semibold))
                    Text(failure ?? "The first one tucked in is always the middle of its square.").font(Type.gill(15)).opacity(0.85)
                }
            }
            .lineLimit(2)
            Spacer()
            if !nights.isEmpty { Button("Save as Picture…") { Self.save(nights) { failure = $0 } }.buttonStyle(ClothButton()) }
        }
        .foregroundStyle(bright ? Thread.ink : Color(red: 0.96, green: 0.93, blue: 0.86))
        .padding(.horizontal, 26).frame(height: 78)
    }

    static func save(_ nights: [Night], failed: @escaping @MainActor (String?) -> Void) {
        let p = NSSavePanel()
        p.allowedContentTypes = [.png]
        p.nameFieldStringValue = nights.count == 1 ? "Dockabye \(nights[0].day).png" : "Dockabye Quilt.png"
        func finish(_ r: NSApplication.ModalResponse) {
            guard r == .OK, let url = p.url else { return }
            failed(write(nights, to: url))
        }
        if let w = NSApp.keyWindow, w.attachedSheet == nil { p.beginSheetModal(for: w) { finish($0) } } else { finish(p.runModal()) }
    }

    /// Returns what went wrong, if anything did.
    static func write(_ nights: [Night], to url: URL) -> String? {
        guard let png = picture(nights) else { return "The picture could not be made." }
        do { try png.write(to: url); return nil } catch { return "The picture could not be saved: \(error.localizedDescription)" }
    }

    /// Drawn straight into 8-bit sRGB so the file looks the same everywhere.
    static func picture(_ nights: [Night], square: CGFloat = 480) -> Data? {
        let columns = nights.count == 1 ? 1 : min(nights.count, nights.count <= 9 ? 3 : nights.count <= 30 ? 5 : 7)
        let rows = (nights.count + columns - 1) / columns, gap = square * 0.07, edge = square * 0.2
        let w = CGFloat(columns) * (square + gap) - gap + 2 * edge, h = CGFloat(rows) * (square + gap) - gap + 2 * edge
        let k = min(1, 8000 / max(w, h))
        let all = CGRect(x: 0, y: 0, width: w, height: h)
        func draw(_ c: GraphicsContext) {
            c.fill(Path(all), with: .color(Thread.muslin))
            c.fill(Path(all), with: .tiledImage(Image(decorative: Cotton.weave, scale: 1)))
            c.stroke(Path(all.insetBy(dx: edge * 0.42, dy: edge * 0.42)), with: .color(Color(red: 0.66, green: 0.26, blue: 0.21).opacity(0.7)), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [22, 16]))
            for (i, n) in nights.enumerated() {
                Square.draw(n, in: CGRect(x: edge + CGFloat(i % columns) * (square + gap), y: edge + CGFloat(i / columns) * (square + gap), width: square, height: square), c)
            }
        }
        return Cotton.paint(CGSize(width: (w * k).rounded(), height: (h * k).rounded())) { c in var c = c; c.scaleBy(x: k, y: k); draw(c) }
            .flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
    }
}

/// The quilt hangs from this; a long one runs up behind it.
private struct HangingRail: View {
    var body: some View {
        Capsule()
            .fill(LinearGradient(colors: [Color(red: 0.80, green: 0.50, blue: 0.33), Color(red: 0.60, green: 0.32, blue: 0.20), Color(red: 0.42, green: 0.21, blue: 0.13)], startPoint: .top, endPoint: .bottom))
            .frame(height: 15)
            .overlay(alignment: .leading) { knob.offset(x: -9) }
            .overlay(alignment: .trailing) { knob.offset(x: 9) }
            .padding(.horizontal, 26)
            .shadow(color: .black.opacity(0.40), radius: 5, x: 1, y: 4)
            .accessibilityHidden(true)
    }
    private var knob: some View {
        Circle().fill(RadialGradient(colors: [Color(red: 0.88, green: 0.60, blue: 0.42), Color(red: 0.52, green: 0.27, blue: 0.17)], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 1, endRadius: 17)).frame(width: 25, height: 25)
    }
}
