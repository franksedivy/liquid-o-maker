import SwiftUI
import LiquidOSurface

struct PhonePreview: View {
    @Bindable var studio: Studio

    var body: some View {
        VStack(spacing: 10) {
            GeometryReader { proxy in
                let model = studio.phone.metrics
                // Keep the entire diagonal in view throughout a turn.
                let scale = min(proxy.size.width, proxy.size.height) / hypot(model.width, model.height)
                let shape = RoundedRectangle(cornerRadius: model.corner * scale, style: .continuous)
                LiquidSurfaceView(fill: studio.fill, style: .init(tint: studio.tint, opacity: studio.opacity),
                                  renderer: studio.renderer, seed: studio.seed,
                                  motion: { .gravity(studio.gravity) }, isPaused: studio.paused)
                    .id(studio.generation)
                    .background(LinearGradient(colors: [Color(red: 0.53, green: 0.78, blue: 0.92),
                                                        Color(red: 0.87, green: 0.94, blue: 0.98)],
                                               startPoint: .top, endPoint: .bottom))
                    .frame(width: model.width * scale, height: model.height * scale)
                    .clipShape(shape)
                    .overlay(shape.stroke(.black.opacity(0.85), lineWidth: 6))
                    .shadow(color: .black.opacity(0.18), radius: 10, y: 6)
                    .rotationEffect(.degrees(studio.roll))
                    .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                    // AppKit can abort while measuring a rotated NSView. Only rotate the drawing.
                    .overlay {
                        FillWheel(fill: $studio.fill,
                                  phone: CGSize(width: model.width * scale, height: model.height * scale),
                                  corner: model.corner * scale, roll: studio.roll)
                    }
            }
            .padding(12)
            .frame(minWidth: 460, minHeight: 320)
            HStack {
                Text(studio.fill, format: .percent)
                Spacer()
                Text(studio.renderer == .static ? "Static" : studio.paused ? "Paused" : "Spring")
            }
            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            Divider()
            HStack(spacing: 20) {
                AngleControl(label: "Roll", value: $studio.roll, range: -180...180)
                AngleControl(label: "Pitch", value: $studio.pitch, range: 0...90)
            }
            HStack {
                Button("Left 30°") { studio.pose(-30) }
                Button("Upright") { studio.pose(0) }
                Button("Right 30°") { studio.pose(30) }
                Button("Flat") { studio.pitch = 90 }
                Spacer()
                Button("Reset") { studio.reset() }
            }.controlSize(.small)
        }
        .padding(16)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Label(studio.phone.rawValue, systemImage: "iphone").labelStyle(.titleAndIcon)
            }
        }
    }
}

private struct AngleControl: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        HStack(spacing: 6) {
            Slider(value: $value, in: range, step: 1) { Text(label) }
            TextField(label, value: Binding(get: { value }, set: {
                if $0.isFinite { value = min(range.upperBound, max(range.lowerBound, $0.rounded())) }
            }), format: .number)
            .labelsHidden().monospacedDigit().multilineTextAlignment(.trailing)
            .textFieldStyle(.roundedBorder).frame(width: 48)
            Text("°").foregroundStyle(.secondary)
        }
    }
}
