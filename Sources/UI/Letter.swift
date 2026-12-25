import SwiftUI

/// First launch: a note on the wall for the grown-up, with everyone already awake in bed underneath it.
struct Letter: View {
    @Bindable var bedroom: Bedroom
    var size: CGSize
    var done: () -> Void
    @FocusState private var naming: Bool
    private let ink = Color(red: 0.17, green: 0.19, blue: 0.29)

    var body: some View {
        let roomy = size.height > 640
        VStack(alignment: .leading, spacing: roomy ? 14 : 10) {
            Text("These are your apps.\nThey’re not tired.")
                .font(Type.gill(roomy ? 36 : 28, .semibold)).lineSpacing(-2)
                .accessibilityAddTraits(.isHeader)
            Text("Sit somebody small on your lap and tuck them in, one by one. Press a face, pull up the quilt, or bang any key. When they’re all asleep, turn off the lamp.".spaced)
                .font(Type.gill(roomy ? 18 : 16)).fixedSize(horizontal: false, vertical: true)
            Stitch().padding(.vertical, 2)
            row("Who’s helping?") {
                TextField("Name", text: $bedroom.prefs.child, prompt: Text("Name, if you like"))
                    .textFieldStyle(.plain).font(Type.gill(17)).focused($naming).tint(ink)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.6)))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(ink.opacity(naming ? 0.9 : 0.25), lineWidth: naming ? 2 : 1))
                    .onSubmit(begin)
                    .onChange(of: bedroom.prefs.child) { _, n in if n.count > 24 { bedroom.prefs.child = String(n.prefix(24)) } }
            }
            row("When one is tucked in") {
                Picker("When one is tucked in", selection: $bedroom.prefs.style) {
                    ForEach(TuckStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                }.labelsHidden().pickerStyle(.radioGroup).font(Type.gill(16)).horizontalRadioGroupLayout()
            }
            Text(bedroom.prefs.style == .hide
                 ? "It keeps running. Nothing is closed or lost."
                 : "It can still stop and ask about unsaved work. It’s opened again in the morning.")
                .font(Type.gill(15)).foregroundStyle(ink.opacity(0.82)).frame(height: 36, alignment: .topLeading).padding(.leading, 172)
            row("Very small hands?") {
                Toggle("Fill the screen, and let every key tuck somebody in. Hold Escape to get out.", isOn: $bedroom.prefs.littleHands)
                    .toggleStyle(.checkbox).font(Type.gill(15)).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Start Bedtime", action: begin).buttonStyle(ClothButton()).keyboardShortcut(.defaultAction)
            }
        }
        .foregroundStyle(ink)
        .environment(\.colorScheme, .light)
        .padding(roomy ? 30 : 22)
        .frame(width: min(600, size.width - 48))
        .background(Paper())
        .rotationEffect(.degrees(-0.6))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, roomy ? 46 : 34)
        .transition(.asymmetric(insertion: .identity, removal: .offset(y: -size.height * 0.9).combined(with: .opacity)))
    }

    private func begin() {
        withAnimation(.spring(response: 0.55, dampingFraction: 0.9)) { bedroom.finishLetter() }
        done()
    }

    private func row(_ label: String, @ViewBuilder _ content: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(label).font(Type.gill(16, .semibold)).frame(width: 158, alignment: .leading)
            content()
        }
    }
}

struct Stitch: View {
    var body: some View {
        Line().stroke(style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [7, 5])).foregroundStyle(Color(red: 0.66, green: 0.26, blue: 0.21).opacity(0.7)).frame(height: 2)
            .accessibilityHidden(true)
    }
    private struct Line: Shape { func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: 0, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } } }
}

/// A sheet of writing paper held up with a wooden peg.
struct Paper: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(Color(red: 0.965, green: 0.935, blue: 0.865))
            .shadow(color: .black.opacity(0.42), radius: 22, x: 4, y: 14)
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: 3).fill(Color(red: 0.72, green: 0.47, blue: 0.30))
                    .overlay(alignment: .center) { Rectangle().fill(.black.opacity(0.28)).frame(width: 1.5) }
                    .overlay(alignment: .center) { Rectangle().fill(Color(white: 0.75)).frame(height: 3).offset(y: -4) }
                    .frame(width: 15, height: 44).offset(y: -20)
                    .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
            }
            .accessibilityHidden(true)
    }
}
