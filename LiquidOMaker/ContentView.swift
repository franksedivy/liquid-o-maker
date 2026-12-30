import SwiftUI

struct ContentView: View {
    @State private var settings = LatteSettings()
    @State private var playing = true
    @State private var restart = 0
    @State private var failure: String?

    private let cream = Color(red: 0.90, green: 0.78, blue: 0.60)

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("LIQUID / LAB").font(.system(size: 12, weight: .semibold, design: .monospaced)).tracking(3).foregroundStyle(cream)
                        Text("Milk meets espresso.").font(.system(size: 30, weight: .medium, design: .serif))
                    }
                    Spacer()
                    Text("STUDY 01  /  LATTE").font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
                }
                .padding(.bottom, 30)

                ZStack(alignment: .bottomLeading) {
                    RoundedRectangle(cornerRadius: 18).fill(Color(red: 0.065, green: 0.061, blue: 0.055))
                    if let failure {
                        ContentUnavailableView("Preview unavailable", systemImage: "exclamationmark.triangle", description: Text(failure))
                    } else {
                        LattePreview(settings: settings, playing: playing, restart: restart, failure: $failure)
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                    }
                    Text("FRONT VIEW  ·  TOP-DOWN MIXING")
                        .font(.system(size: 9, design: .monospaced)).tracking(2)
                        .foregroundStyle(.white.opacity(0.55)).padding(22)
                }
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.08), lineWidth: 1))

                HStack(spacing: 12) {
                    Button { playing.toggle() } label: {
                        Label(playing ? "Pause" : "Play", systemImage: playing ? "pause.fill" : "play.fill").frame(width: 70)
                    }
                    .keyboardShortcut(.space, modifiers: [])
                    Button { restart += 1 } label: { Label("Restart", systemImage: "arrow.counterclockwise") }
                    Spacer()
                    Text(playing ? "MIXING" : "PAUSED").font(.system(size: 10, design: .monospaced)).tracking(2).foregroundStyle(cream)
                }
                .buttonStyle(.bordered).padding(.top, 22)
                Text("Milk enters above the espresso, sinks and folds into the coffee.")
                    .font(.system(size: 12)).foregroundStyle(.secondary).padding(.top, 14)
            }
            .padding(32)
            Rectangle().fill(.white.opacity(0.08)).frame(width: 1)
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Latte").font(.system(size: 28, weight: .medium, design: .serif))
                    Text("Espresso below. Milk from above.").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Divider()
                section("BODY") {
                    control("Fill level", value: $settings.fill, range: 0.25...0.92)
                    control("Milk feed", value: $settings.milk, range: 0.15...0.9)
                }
                section("SURFACE") { control("Foam depth", value: $settings.foam, range: 0...1) }
                section("MOVEMENT") {
                    control("Pour momentum", value: $settings.motion, range: 0...1)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack { Text("Playback speed"); Spacer(); Text(String(format: "%.2g×", settings.speed)).foregroundStyle(.secondary).monospacedDigit() }
                        Slider(value: $settings.speed, in: 0.25...3)
                    }
                }
                Button("New pour") { settings.seed += 1; restart += 1 }
                    .buttonStyle(.bordered).frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                Button("Reset study") { settings = LatteSettings(); restart += 1; playing = true }
                    .buttonStyle(.plain).foregroundStyle(cream)
                Text("VISUAL PROTOTYPE\n2D fluid flow + milk transport.\nFoam is visually modelled.")
                    .font(.system(size: 10, design: .monospaced)).lineSpacing(5).foregroundStyle(.secondary)
            }
            .font(.system(size: 12)).padding(28).frame(width: 280)
        }
        .tint(cream)
        .background(Color(red: 0.095, green: 0.09, blue: 0.082))
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(title).font(.system(size: 10, weight: .medium, design: .monospaced)).tracking(2).foregroundStyle(cream)
            content()
        }
    }

    private func control(_ title: String, value: Binding<Float>, range: ClosedRange<Float>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack { Text(title); Spacer(); Text("\(Int(value.wrappedValue * 100))%").foregroundStyle(.secondary).monospacedDigit() }
            Slider(value: value, in: range)
        }
    }
}
