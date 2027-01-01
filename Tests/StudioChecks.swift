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

        // GIVEN a customised paused preview
        // WHEN resetting it
        // THEN preserve the model and renderer while clearing motion and variation
        studio.phone = .air
        studio.renderer = .static
        studio.paused = true
        studio.seed = 8
        studio.fill = 1
        studio.reset()
        precondition(studio.phone == .air && studio.renderer == .static)
        precondition(studio.fill == 0.5 && studio.roll == 0 && studio.pitch == 0)
        precondition(!studio.paused && studio.seed == 0 && studio.generation == 1)
        print("Studio checks passed")
    }
}
