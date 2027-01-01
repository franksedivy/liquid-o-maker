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
                        HStack(alignment: .top) {
                            Text("Renderer")
                            Spacer()
                            rendererOption("Static", .static)
                            rendererOption("Spring", .spring)
                        }
                        .padding(.vertical, 4)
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

    private func rendererOption(_ title: String, _ renderer: LiquidSurfaceRenderer) -> some View {
        let selected = studio.renderer == renderer
        let frame = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return Button {
            studio.renderer = renderer
        } label: {
            VStack(spacing: 7) {
                RendererIcon(spring: renderer == .spring)
                    .frame(width: 72, height: 46)
                    .clipShape(frame)
                    .overlay(frame.strokeBorder(.black.opacity(0.12)))
                    .padding(3)
                    .overlay {
                        if selected {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.accentColor, lineWidth: 3)
                        }
                    }
                Text(title)
                    .font(.callout)
                    .fontWeight(selected ? .semibold : .regular)
                    .foregroundStyle(selected ? .primary : .secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func fraction(_ label: String, _ value: Binding<Double>) -> some View {
        HStack {
            Slider(value: value, in: 0...1, step: 0.01) { Text(label) }
            Text(value.wrappedValue, format: .percent).monospacedDigit().frame(width: 50)
        }
    }
}

/// Fixed illustrations keep the picker independent of the preview's animation clock.
private struct RendererIcon: View {
    let spring: Bool

    var body: some View {
        Canvas { context, size in
            let bottom = CGPoint(x: 0, y: size.height)
            let horizon = CGPoint(x: 0, y: size.height * 0.5)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [.white, .cyan.opacity(0.4)]), startPoint: .zero, endPoint: bottom))
            var line = Path()
            if spring {
                line.move(to: CGPoint(x: 0, y: 27))
                line.addCurve(to: CGPoint(x: 72, y: 12),
                              control1: CGPoint(x: 30, y: 43), control2: CGPoint(x: 40, y: 3))
            } else {
                line.move(to: horizon)
                line.addLine(to: CGPoint(x: size.width, y: horizon.y))
            }
            var water = line
            water.addLine(to: CGPoint(x: size.width, y: size.height))
            water.addLine(to: bottom)
            water.closeSubpath()
            context.fill(water, with: .linearGradient(Gradient(colors: [.cyan, .blue, .indigo]),
                         startPoint: CGPoint(x: 0, y: 13), endPoint: bottom))
            context.stroke(line, with: .color(.white), lineWidth: 1.5)
        }
    }
}
