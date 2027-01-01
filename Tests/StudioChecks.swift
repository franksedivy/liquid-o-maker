import SwiftUI
import LiquidOSurface

@main
struct StudioChecks {
    @MainActor static func main() {
        let studio = Studio()
        // GIVEN the initial half-full phone
        // WHEN turning left, right and flat
        // THEN the gravity projection changes independently of fill
        precondition(studio.fill == 0.5 && studio.gravity == SIMD2(0, -1))
        for angle in [-30.0, 30, 90] {
            studio.pose(angle)
            precondition(abs(studio.gravity.x - sin(angle * .pi / 180)) < 1e-10)
            studio.pitch = 90
            precondition(abs(studio.gravity.x) + abs(studio.gravity.y) < 1e-10)
            precondition(studio.fill == 0.5)
        }

        // GIVEN both scroll directions and device settings
        // WHEN applying wheel and trackpad input
        // THEN physical up fills and values stay bounded
        let adjust = FillWheel.WheelView.adjusted
        precondition(adjust(0.5, 1, false, false) == 0.51)
        precondition(adjust(0.5, -10, true, true) == 0.51)
        precondition(adjust(0.5, -100, false, false) == 0)
        precondition(adjust(0.5, 100, false, false) == 1)

        // GIVEN Static with a known wave
        // WHEN slider and wheel changes include a repeated value
        // THEN only changes advance the wave and New Wave preserves fill
        studio.renderer = .static
        studio.fill = 0.6
        precondition(studio.seed == 1)
        studio.fill = 0.6
        precondition(studio.seed == 1)
        studio.fill = adjust(studio.fill, -1, false, false)
        precondition(studio.seed == 2)
        let previousFill = studio.fill
        studio.newWave()
        precondition(studio.seed == 3 && studio.fill == previousFill)

        // GIVEN Spring is selected
        // WHEN changing fill
        // THEN Static retains its variation
        studio.renderer = .spring
        studio.fill = 0.4
        precondition(studio.seed == 3)

        // GIVEN a stationary scroll view covering the preview
        // WHEN the drawn phone rotates clockwise
        // THEN the active region follows the phone and excludes the background
        let wheel = FillWheel.WheelView(frame: CGRect(x: 0, y: 0, width: 500, height: 500))
        wheel.phone = CGSize(width: 100, height: 300)
        wheel.corner = 20
        let above = CGPoint(x: 250, y: 130)
        let right = CGPoint(x: 370, y: 250)
        precondition(wheel.containsPhone(above) && !wheel.containsPhone(right))
        wheel.roll = 90
        precondition(!wheel.containsPhone(above) && wheel.containsPhone(right))
        wheel.roll = 45
        precondition(wheel.containsPhone(CGPoint(x: 330, y: 170)))
        precondition(!wheel.containsPhone(CGPoint(x: 170, y: 170)))

        // GIVEN a customised paused preview
        // WHEN resetting it
        // THEN preserve the model and renderer while clearing motion and variation
        studio.phone = .air
        studio.renderer = .static
        studio.paused = true
        studio.newWave()
        studio.fill = 1
        studio.reset()
        precondition(studio.phone == .air && studio.renderer == .static)
        precondition(studio.fill == 0.5 && studio.roll == 0 && studio.pitch == 0)
        precondition(!studio.paused && studio.seed == 0 && studio.generation == 1)
        checkPreviewLayout()
        print("Studio checks passed")
    }

    // GIVEN a live AppKit window hosting the phone
    // WHEN switching angles, sizes and renderers during layout
    // THEN AppKit can measure the scroll overlay without aborting
    @MainActor private static func checkPreviewLayout() {
        NSApplication.shared.finishLaunching()
        let studio = Studio()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 690),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: PhonePreview(studio: studio))
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        for (index, angle) in [0, 30, -30, 45, -45, 90, -90, 135, 180].enumerated() {
            studio.pose(Double(angle))
            studio.fill = Double(index) / 10
            studio.phone = Phone.allCases[index % Phone.allCases.count]
            studio.renderer = index.isMultiple(of: 2) ? .spring : .static
            window.setContentSize(CGSize(width: 510 + index, height: 600 + index))
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            window.contentView?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
        }
    }
}
