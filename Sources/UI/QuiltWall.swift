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
    var body: some View {
        Canvas { c, size in Self.draw(night, in: CGRect(origin: .zero, size: size), c) }
            .frame(width: side, height: side)
            .accessibilityElement()
            .accessibilityLabel(Self.caption(night))
    }

    static func draw(_ night: Night, in r: CGRect, _ c: GraphicsContext) {
        var c = c
        // Alternate nights are turned a quarter, the way real log cabins are set.
        let turn = Double(night.day.suffix(2)).map { Int($0) % 4 } ?? 0
        c.translateBy(x: r.midX, y: r.midY)
        c.rotate(by: .degrees(Double(turn) * 90))
        c.translateBy(x: -r.width / 2, y: -r.height / 2)
        let side = r.width, strips = LogCabin.strips(count: night.patches.count, in: side)
        for s in strips {
            let p = night.patches[s.patch], q = s.rect, light = s.patch % 4 >= 2
            c.fill(Path(q), with: .color(light ? mix(p.second, 0.35) : p.color.color))
            weave(c, q, kind: (s.patch + turn) % 4, thread: light ? p.color.color : mix(p.second, 0.5), side: side)
            // Puff: the light catches one edge, the seam swallows the other.
            let e = max(0.8, side * 0.012)
            c.fill(Path { $0.addRect(q); $0.addRect(q.insetBy(dx: e, dy: e)) }, with: .color(.black.opacity(0.17)), style: FillStyle(eoFill: true))
            if min(q.width, q.height) > 7 {
                c.stroke(Path(q.insetBy(dx: e * 2.2, dy: e * 2.2)), with: .color(Thread.muslin.opacity(0.75)), style: StrokeStyle(lineWidth: max(0.6, side * 0.006), lineCap: .round, dash: [side * 0.022, side * 0.016]))
            }
        }
        if let first = strips.first, strips.count > 1 { c.stroke(Path(first.rect), with: .color(.black.opacity(0.2)), lineWidth: 0.7) }
    }

    private static func mix(_ c: RGB, _ k: Double) -> Color {
        Color(.sRGB, red: Double(c.r) * (1 - k) + 0.93 * k, green: Double(c.g) * (1 - k) + 0.895 * k, blue: Double(c.b) * (1 - k) + 0.825 * k)
    }

    private static func weave(_ c: GraphicsContext, _ r: CGRect, kind: Int, thread: Color, side: CGFloat) {
        guard kind != 0, side > 40 else { return }
        var c = c
        c.clip(to: Path(r))
        let g = side * 0.045
        var p = Path()
        switch kind {
        case 1:
            var row = 0
            for y in stride(from: r.minY + g / 2, to: r.maxY, by: g) {
                for x in stride(from: r.minX + (row % 2 == 0 ? g / 2 : g), to: r.maxX, by: g) { p.addEllipse(in: CGRect(x: x - g * 0.16, y: y - g * 0.16, width: g * 0.32, height: g * 0.32)) }
                row += 1
            }
        case 2: for x in stride(from: r.minX, to: r.maxX, by: g) { p.addRect(CGRect(x: x, y: r.minY, width: g * 0.4, height: r.height)) }
        default:
            for x in stride(from: r.minX, to: r.maxX, by: g) { p.addRect(CGRect(x: x, y: r.minY, width: g * 0.5, height: r.height)) }
            for y in stride(from: r.minY, to: r.maxY, by: g) { p.addRect(CGRect(x: r.minX, y: y, width: r.width, height: g * 0.5)) }
        }
        c.fill(p, with: .color(thread.opacity(kind == 3 ? 0.24 : 0.42)))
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
            let side = min(168, (geo.size.width - 96) / CGFloat(columns))
            let rows = max(nights.count <= 9 ? 3 : 4, (nights.count + columns) / columns)
            VStack(spacing: 0) {
                ScrollViewReader { reader in
                    ScrollView {
                        sheet(nights, columns: columns, rows: rows, side: side)
                            .padding(.vertical, 22).frame(maxWidth: .infinity)
                    }
                    .onAppear { if let last = nights.last { reader.scrollTo(last.day, anchor: .bottom) } }
                }
                footer(nights)
            }
        }
        .padding(.top, 28)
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
                Button("Save This Square…") { save([n]) }
                Divider()
                Button("Unpick This Square") { bedroom.removeNight(n.day) }
            }
            .id(n.day)
    }

    private func blank(next: Bool, _ side: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 2)
            .stroke(style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [4, 4]))
            .foregroundStyle(Thread.ink.opacity(next ? 0.55 : 0.16))
            .overlay { if next { Text("tonight").font(Type.gill(max(12, side * 0.13))).foregroundStyle(Thread.ink.opacity(0.75)) } }
            .frame(width: side - side * 0.07, height: side - side * 0.07)
            .accessibilityHidden(!next)
            .accessibilityLabel("Tonight’s square goes here")
    }

    private func footer(_ nights: [Night]) -> some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                if let h = hovered, let n = nights.first(where: { $0.day == h }) {
                    Text(Square.caption(n)).font(Type.gill(18, .semibold))
                    Text("First to bed: \(n.patches.first?.name ?? ""). Last: \(n.patches.last?.name ?? "").").font(Type.gill(15)).opacity(0.85)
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
            if !nights.isEmpty { Button("Save as Picture…") { save(nights) }.buttonStyle(ClothButton()) }
        }
        .foregroundStyle(bright ? Thread.ink : Color(red: 0.96, green: 0.93, blue: 0.86))
        .padding(.horizontal, 26).frame(height: 78)
    }

    private func save(_ nights: [Night]) {
        guard let png = Self.picture(nights) else { failure = "The picture could not be made."; return }
        let p = NSSavePanel()
        p.allowedContentTypes = [.png]
        p.nameFieldStringValue = nights.count == 1 ? "Dockabye \(nights[0].day).png" : "Dockabye Quilt.png"
        guard p.runModal() == .OK, let url = p.url else { return }
        do { try png.write(to: url); failure = nil } catch { failure = "Could not save: \(error.localizedDescription)" }
    }

    /// Drawn straight into 8-bit sRGB so the file looks the same everywhere.
    static func picture(_ nights: [Night], square: CGFloat = 480) -> Data? {
        let columns = nights.count == 1 ? 1 : min(nights.count, nights.count <= 9 ? 3 : nights.count <= 30 ? 5 : 7)
        let rows = (nights.count + columns - 1) / columns, gap = square * 0.07, edge = square * 0.2
        let w = CGFloat(columns) * (square + gap) - gap + 2 * edge, h = CGFloat(rows) * (square + gap) - gap + 2 * edge
        let k = min(1, 8000 / max(w, h))
        let view = Canvas { c, size in
            c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Thread.muslin))
            c.stroke(Path(CGRect(origin: .zero, size: size).insetBy(dx: edge * 0.42, dy: edge * 0.42)), with: .color(Color(red: 0.66, green: 0.26, blue: 0.21).opacity(0.7)), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [22, 16]))
            for (i, n) in nights.enumerated() {
                Square.draw(n, in: CGRect(x: edge + CGFloat(i % columns) * (square + gap), y: edge + CGFloat(i / columns) * (square + gap), width: square, height: square), c)
            }
        }.frame(width: w, height: h)
        guard let ctx = CGContext(data: nil, width: Int(w * k), height: Int(h * k), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ImageRenderer(content: view).render { _, draw in ctx.scaleBy(x: k, y: k); draw(ctx) }
        return ctx.makeImage().flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
    }
}
