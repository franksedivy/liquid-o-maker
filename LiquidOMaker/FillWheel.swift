import SwiftUI

struct FillWheel: NSViewRepresentable {
    @Binding var fill: Double
    let phone: CGSize
    let corner: CGFloat
    let roll: Double

    func makeNSView(context: Context) -> WheelView { WheelView() }

    func updateNSView(_ view: WheelView, context: Context) {
        view.fill = $fill
        view.phone = phone
        view.corner = corner
        view.roll = roll
    }

    final class WheelView: NSView {
        var fill: Binding<Double>?
        var phone = CGSize.zero
        var corner: CGFloat = 0
        var roll = 0.0

        override var isFlipped: Bool { true }

        /// Map the pointer back into the upright phone, centred on the preview.
        func containsPhone(_ point: CGPoint) -> Bool {
            let offset = CGPoint(x: point.x - bounds.midX, y: point.y - bounds.midY)
            let local = offset.applying(CGAffineTransform(rotationAngle: -roll * .pi / 180))
            let rect = CGRect(x: -phone.width / 2, y: -phone.height / 2,
                              width: phone.width, height: phone.height)
            return RoundedRectangle(cornerRadius: corner, style: .continuous).path(in: rect).contains(local)
        }

        override func scrollWheel(with event: NSEvent) {
            guard containsPhone(convert(event.locationInWindow, from: nil)) else {
                super.scrollWheel(with: event)
                return
            }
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
