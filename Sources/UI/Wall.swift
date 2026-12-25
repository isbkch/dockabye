import SwiftUI

enum Type {
    static func gill(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .custom("Gill Sans", fixedSize: size).weight(weight) }
}

extension String {
    /// Gill Sans Regular kerns a space almost away before A, T, V, W, Y and an opening quote; a hair space puts it back.
    /// Only for the regular weight: the semibold hardly kerns there, and has no hair space of its own.
    var spaced: String { [" “", " A", " T", " V", " W", " Y"].reduce(self) { $0.replacingOccurrences(of: $1, with: "\u{200A}" + $1) } }
}

/// The words on the wall. Big for the child, small print for the grown-up.
struct WallText: View {
    var page: Page
    var room: CGSize           // the patch of wall it may use
    var tall: CGFloat          // its height on a page without a button, so headlines keep their size
    var bright: Bool           // light wallpaper behind the words
    var calm: Bool

    var body: some View {
        let size = fit
        VStack(alignment: .leading, spacing: size * 0.10) {
            Text(page.line)
                .font(Type.gill(size, .semibold))
            if let second = page.second {
                Text(second.spaced).font(Type.gill(size * 0.72))
            }
            if let small = page.smallPrint, !small.isEmpty {
                Text(small.spaced)
                    .font(Type.gill(max(14, size * 0.31)))
                    .opacity(bright ? 0.88 : 0.86)
                    .padding(.top, size * 0.14)
                    .contentTransition(.numericText())
            }
        }
        .foregroundStyle(bright ? Color(red: 0.12, green: 0.18, blue: 0.24) : Color(red: 0.97, green: 0.94, blue: 0.87))
        .lineSpacing(0)
        .fixedSize(horizontal: false, vertical: true)
        .multilineTextAlignment(.leading)
        .frame(width: room.width, height: room.height, alignment: .topLeading)
        .id(page.line + (page.second ?? ""))
        // One page leaves before the next arrives, so two lots of words never lie on top of each other.
        .transition(.asymmetric(insertion: (calm ? AnyTransition.opacity : .opacity.combined(with: .offset(y: 8))).animation((calm ? Animation.easeOut(duration: 0.15) : .spring(response: 0.42, dampingFraction: 0.86)).delay(0.10)),
                                removal: .opacity.animation(.easeOut(duration: 0.10))))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .allowsHitTesting(false)
    }

    /// Largest size at which this page still fits its patch of wall.
    private var fit: CGFloat {
        var s = min(tall * 0.27, room.width * 0.085, 88)
        func lines(_ t: String?, _ size: CGFloat, _ weight: NSFont.Weight) -> CGFloat {
            guard let t, !t.isEmpty else { return 0 }
            let f = NSFont(name: weight == .semibold ? "GillSans-SemiBold" : "GillSans", size: size) ?? .systemFont(ofSize: size, weight: weight)
            return (t as NSString).boundingRect(with: CGSize(width: room.width - 4, height: 4000), options: [.usesLineFragmentOrigin, .usesFontLeading],
                                                attributes: [.font: f]).height
        }
        while s > 15 {
            let h = lines(page.line, s, .semibold) + lines(page.second, s * 0.72, .regular) + lines(page.smallPrint, max(14, s * 0.31), .regular) + s * 0.4
            if h <= room.height { break }
            s -= 1
        }
        return s
    }
}

/// Hosts the AppKit room inside SwiftUI.
struct Room: NSViewRepresentable {
    let view: RoomView
    func makeNSView(context: Context) -> RoomView { view }
    func updateNSView(_ v: RoomView, context: Context) {}
}

struct Nursery: View {
    @Bindable var bedroom: Bedroom
    let home: Home
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let layout = BedLayout(size: geo.size, count: bedroom.sleepers.count)
            let button: CGFloat = bedroom.phase == .morning ? 66 : 0
            let bright = bedroom.phase == .morning || (scheme == .light && bedroom.phase != .lightsOut)
            ZStack(alignment: .topLeading) {
                Room(view: home.room)
                if home.room.hasMetal {
                    if bedroom.prefs.seenLetter {
                        ZStack(alignment: .topLeading) {
                            WallText(page: bedroom.page, room: CGSize(width: layout.text.width, height: layout.text.height - button), tall: layout.text.height, bright: bright, calm: reduceMotion)
                        }
                        .offset(x: layout.text.minX, y: layout.text.minY)
                        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.42, dampingFraction: 0.86), value: bedroom.page)
                        morning(layout)
                        reward(layout)
                    } else {
                        Letter(bedroom: bedroom, size: geo.size) { home.focusRoom(); if bedroom.prefs.littleHands { home.setLittleHands(true) } }
                    }
                } else {
                    NoMetal()
                }
                if home.littleHands { EscapeRing(progress: home.escaping, explaining: home.explaining) }
            }
            .overlay(alignment: .bottom) { if let t = bedroom.trouble { Trouble(text: t, damaged: bedroom.damagedQuilt, renew: bedroom.startNewQuilt) { bedroom.trouble = nil; home.focusRoom() } } }
        }
        .ignoresSafeArea()
        .animation(.default, value: bedroom.phase)
        .onChange(of: bedroom.page) { _, page in
            let words: [String] = [page.line, page.second, page.smallPrint].compactMap { $0 }
            NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                                 userInfo: [.announcement: words.joined(separator: " "), .priority: NSAccessibilityPriorityLevel.high.rawValue])
        }
    }

    /// Tonight's square, fresh off the needle. Pinned up when the lamp goes out; opens the quilt.
    @ViewBuilder private func reward(_ layout: BedLayout) -> some View {
        let side = min(layout.window.height * 0.86, (layout.window.minX - layout.text.minX) * 0.30)
        if bedroom.phase != .bedtime, let night = bedroom.nights.last {
            Button { home.showQuilt() } label: {
                Square(night: night, side: side)
                    .padding(side * 0.05).background(Thread.muslin)
                    .overlay(alignment: .top) { Pin().offset(y: -5) }
                    .shadow(color: .black.opacity(0.45), radius: 7, x: 2, y: 6)
                    .brightness(bedroom.phase == .lightsOut ? -0.10 : 0).saturation(bedroom.phase == .lightsOut ? 0.85 : 1)
            }
            .buttonStyle(.plain)
            .help("Open the quilt")
            .accessibilityLabel("Newest square. Opens the quilt.")
            .rotationEffect(.degrees(2.2), anchor: .top)
            .position(x: layout.window.minX - side * 0.5 - max(26, layout.size.width * 0.032), y: layout.window.midY)
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .scale(scale: 1.5).combined(with: .opacity).animation(.spring(response: 0.42, dampingFraction: 0.62).delay(1.1)), removal: .opacity))
        }
    }

    @ViewBuilder private func morning(_ layout: BedLayout) -> some View {
        if bedroom.phase == .morning {
            Button(bedroom.asleep.isEmpty ? "Start Bedtime" : "Wake Everybody") {
                bedroom.asleep.isEmpty ? bedroom.startBedtime() : bedroom.wakeEverybody()
                home.focusRoom()
            }
            .buttonStyle(ClothButton())
            .fixedSize()
            .offset(x: layout.text.minX, y: layout.text.maxY - 58)
            .transition(.opacity)
        }
    }
}

/// A button cut from felt, with a running stitch.
struct ClothButton: ButtonStyle {
    var prominent = true
    @Environment(\.isFocused) private var focused
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        configuration.label
            .font(Type.gill(17, .semibold))
            .foregroundStyle(prominent ? Color(red: 0.99, green: 0.95, blue: 0.87) : Color(red: 0.20, green: 0.22, blue: 0.30))
            .lineLimit(1).fixedSize()
            .padding(.horizontal, 20).padding(.vertical, 10)
            .background(shape.fill(prominent ? Color(red: 0.66, green: 0.26, blue: 0.21) : Color(red: 0.89, green: 0.84, blue: 0.74)))
            .overlay(shape.inset(by: 4).stroke(style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [5, 4]))
                .foregroundStyle((prominent ? Color(red: 0.99, green: 0.86, blue: 0.70) : Color(red: 0.45, green: 0.40, blue: 0.36)).opacity(focused ? 1 : 0.6)))
            .shadow(color: .black.opacity(configuration.isPressed ? 0.15 : 0.28), radius: configuration.isPressed ? 1 : 4, y: configuration.isPressed ? 1 : 3)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .offset(y: configuration.isPressed ? 1.5 : 0)
            .animation(.spring(response: 0.22, dampingFraction: 0.6), value: configuration.isPressed)
            .contentShape(shape)
    }
}

private struct Pin: View {
    var body: some View {
        Circle().fill(RadialGradient(colors: [Color(red: 0.95, green: 0.48, blue: 0.38), Color(red: 0.58, green: 0.18, blue: 0.14)], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 9))
            .frame(width: 13, height: 13).shadow(color: .black.opacity(0.4), radius: 2, x: 1, y: 2)
    }
}

struct Trouble: View {
    var text: String
    var damaged: URL?
    var renew: () -> Void
    var dismiss: () -> Void
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(text.spaced).font(Type.gill(16)).fixedSize(horizontal: false, vertical: true)
            if let damaged {
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([damaged]) }.buttonStyle(ClothButton(prominent: false))
                Button("Start a New Quilt") { renew(); dismiss() }.buttonStyle(ClothButton())
            }
            Button("OK", action: dismiss).buttonStyle(ClothButton(prominent: false))
        }
        .foregroundStyle(Color(red: 0.20, green: 0.18, blue: 0.20))
        .padding(.leading, 20).padding([.trailing, .vertical], 12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 0.96, green: 0.92, blue: 0.83)).shadow(radius: 10, y: 4))
        .frame(maxWidth: damaged == nil ? 640 : 860)
        .padding(20)
    }
}

struct NoMetal: View {
    var body: some View {
        ContentUnavailableView("It’s too dark to see the bed", systemImage: "moon.zzz",
                               description: Text("Dockabye draws with Metal, and this Mac didn’t offer a graphics device. Restarting the Mac usually helps."))
            .frame(maxWidth: .infinity, maxHeight: .infinity).background(.background)
    }
}

/// Shows while Escape is held in Little Hands mode.
struct EscapeRing: View {
    var progress: Double
    var explaining: Bool
    var body: some View {
        ZStack {
            HStack(spacing: 10) {
                Text("esc").font(Type.gill(14, .semibold)).padding(.horizontal, 9).padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 5).stroke(Color(red: 1, green: 0.85, blue: 0.55), lineWidth: 1.5))
                Text("Every key tucks somebody in. Grown-ups: hold Escape to get out.").font(Type.gill(18))
            }
            .foregroundStyle(.white).padding(.horizontal, 18).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(red: 0.10, green: 0.11, blue: 0.20).opacity(0.92)))
            .opacity(explaining && progress < 0.05 ? 1 : 0)
            .animation(.easeInOut(duration: 0.4), value: explaining)
            .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 22)
            ring
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }
    private var ring: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().stroke(.white.opacity(0.25), lineWidth: 6)
                Circle().trim(from: 0, to: progress).stroke(Color(red: 1, green: 0.85, blue: 0.55), style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
            }.frame(width: 54, height: 54)
            Text("Keep holding Escape").font(Type.gill(15)).foregroundStyle(.white)
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(red: 0.10, green: 0.11, blue: 0.20).opacity(0.92)))
        .opacity(progress > 0.05 ? 1 : 0)
    }
}
