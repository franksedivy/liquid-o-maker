import SwiftUI

struct FillWheel: NSViewRepresentable {
    @Binding var fill: Double

    func makeNSView(context: Context) -> WheelView { WheelView() }

    func updateNSView(_ view: WheelView, context: Context) {
        view.fill = $fill
    }

    final class WheelView: NSView {
        var fill: Binding<Double>?

        override func scrollWheel(with event: NSEvent) {
            guard let fill, event.momentumPhase.isEmpty else { return }
            let delta = event.scrollingDeltaY
            guard abs(delta) > abs(event.scrollingDeltaX) else { return }
            let next = Self.adjusted(fill.wrappedValue, delta: delta,
                                     inverted: event.isDirectionInvertedFromDevice,
                                     precise: event.hasPreciseScrollingDeltas)
            if next != fill.wrappedValue { fill.wrappedValue = next }
        }

        // Physical wheel up always fills, regardless of the natural scrolling preference.
        static func adjusted(_ fill: Double, delta: Double, inverted: Bool, precise: Bool) -> Double {
            let amount = (inverted ? -delta : delta) * (precise ? 0.001 : 0.01)
            return min(1, max(0, fill + amount))
        }
    }
}
