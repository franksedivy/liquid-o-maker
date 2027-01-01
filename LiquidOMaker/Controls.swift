import SwiftUI
import LiquidOSurface

struct Controls: View {
    private enum Pane: String, CaseIterable {
        case appearance = "Appearance", simulation = "Simulation", phone = "iPhone Preview"

        var symbol: String {
            switch self {
            case .appearance: "paintpalette"
            case .simulation: "water.waves"
            case .phone: "iphone"
            }
        }
    }

    @Bindable var studio: Studio
    @State private var pane: Pane? = .simulation
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        NavigationSplitView {
            List(selection: $pane) {
                Section("Workspace") {
                    ForEach(Pane.allCases, id: \.self) { item in
                        Label(item.rawValue, systemImage: item.symbol).tag(item)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 177, ideal: 198, max: 260)
        } detail: {
            Form {
                switch pane ?? .simulation {
                case .appearance:
                    Section("Water") {
                        ColorPicker("Tint", selection: $studio.tint, supportsOpacity: false)
                        fraction("Opacity", $studio.opacity)
                    }
                case .simulation:
                    Section("Surface") {
                        Picker("Renderer", selection: $studio.renderer) {
                            Text("Static").tag(LiquidSurfaceRenderer.static)
                            Text("Spring").tag(LiquidSurfaceRenderer.spring)
                        }
                        fraction("Fill", $studio.fill)
                        if studio.renderer == .static {
                            Button("New Wave") { studio.seed &+= 1 }
                        }
                    }
                    Text(studio.renderer == .static
                         ? "Static keeps its shape as the phone turns. Choose New Wave to change the surface."
                         : "Turn the phone with Roll. At full pitch the water keeps its last reliable angle.")
                        .foregroundStyle(.secondary)
                case .phone:
                    Section("Device") {
                        Picker("Model", selection: $studio.phone) {
                            ForEach(Phone.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                        Button("Show iPhone Preview") { openWindow(id: "phone-preview") }
                    }
                    Text("Scroll over the phone to fill or drain it. Use the controls below it to change roll and pitch.")
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .navigationTitle((pane ?? .simulation).rawValue)
            .toolbar {
                Button { studio.paused.toggle() } label: {
                    Label(studio.paused ? "Resume" : "Pause", systemImage: studio.paused ? "play.fill" : "pause.fill")
                }.disabled(studio.renderer == .static)
                Button { studio.reset() } label: {
                    Label("Reset Preview", systemImage: "arrow.counterclockwise")
                }.keyboardShortcut("r")
                Button { openWindow(id: "phone-preview") } label: {
                    Label("Preview", systemImage: "iphone").labelStyle(.titleAndIcon)
                }.keyboardShortcut("p")
            }
        }
        .frame(minWidth: 640, minHeight: 380)
    }

    private func fraction(_ label: String, _ value: Binding<Double>) -> some View {
        HStack {
            Slider(value: value, in: 0...1, step: 0.01) { Text(label) }
            Text(value.wrappedValue, format: .percent).monospacedDigit().frame(width: 50)
        }
    }
}
