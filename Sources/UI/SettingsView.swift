import SwiftUI

struct SettingsView: View {
    @Bindable var bedroom: Bedroom

    var body: some View {
        Form {
            Section {
                TextField("Who’s helping", text: $bedroom.prefs.child, prompt: Text("Name"))
                    .onChange(of: bedroom.prefs.child) { _, n in if n.count > 24 { bedroom.prefs.child = String(n.prefix(24)) } }
            }
            Section {
                Toggle("Start in Little Hands", isOn: $bedroom.prefs.littleHands)
            } footer: { Text("Fills the screen, and every key tucks somebody in. Hold Escape to get out. Also in the View menu.") }
            Section {
                Picker("When an app is tucked in", selection: $bedroom.prefs.style) { ForEach(TuckStyle.allCases, id: \.self) { Text($0.title).tag($0) } }
                Picker("When the lamp goes out", selection: $bedroom.prefs.lightsOut) { ForEach(LightsOut.allCases, id: \.self) { Text($0.title).tag($0) } }
            } footer: {
                Text(bedroom.prefs.style == .hide
                     ? "Hidden apps keep running. Finder is always hidden, never quit."
                     : "Apps can still stop and ask about unsaved work. They’re opened again when you wake them. Finder is only hidden.")
            }
            Section {
                Toggle("Play the lullaby", isOn: $bedroom.prefs.sound)
                Slider(value: $bedroom.prefs.volume, in: 0.05...1) { Text("Volume") } minimumValueLabel: { Image(systemName: "speaker.fill").accessibilityLabel("Quieter") } maximumValueLabel: { Image(systemName: "speaker.wave.3.fill").accessibilityLabel("Louder") }
                    .disabled(!bedroom.prefs.sound)
            }
            Section {
                Toggle("Make up lines for apps it doesn’t know", isOn: $bedroom.prefs.usesModel).disabled(!Storyteller.isAvailable)
            } footer: { Text(Storyteller.status) }
            Section("Allowed to stay up late") {
                if bedroom.prefs.stayUpLate.isEmpty {
                    Text("Nobody. Right-click an app in bed to let it stay up, for backups or anything that works at night.").foregroundStyle(.secondary)
                }
                ForEach(bedroom.prefs.stayUpLate.sorted { $0.value < $1.value }, id: \.key) { id, name in
                    LabeledContent(name) { Button("Back to Bed") { bedroom.setStaysUp(id, false) } }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }
}
