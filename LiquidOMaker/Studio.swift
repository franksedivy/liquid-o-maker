import SwiftUI
import LiquidOSurface

enum Phone: String, CaseIterable {
    case se = "iPhone SE", pro = "iPhone 16 Pro", air = "iPhone Air", max = "iPhone 16 Pro Max"
    var metrics: (width: CGFloat, height: CGFloat, corner: CGFloat) {
        switch self {
        case .se: (375, 667, 0)
        case .pro: (402, 874, 62)
        case .air: (420, 912, 62)
        case .max: (440, 956, 62)
        }
    }

    var label: String { "\(rawValue)  ·  \(Int(metrics.width)) × \(Int(metrics.height)) pt" }
}

@MainActor @Observable
final class Studio {
    var phone = Phone.pro
    var tint = Color.cyan
    var opacity = 1.0
    var renderer = LiquidSurfaceRenderer.spring
    var fill = 0.5 {
        didSet {
            if renderer == .static && fill != oldValue { newWave() }
        }
    }
    var roll = 0.0
    var pitch = 0.0
    private(set) var seed: UInt64 = 0
    var paused = false
    private(set) var generation = 0

    var gravity: SIMD2<Double> {
        let radians = roll * .pi / 180
        return SIMD2(sin(radians), -cos(radians)) * cos(pitch * .pi / 180)
    }

    func newWave() {
        seed &+= 1
    }

    func pose(_ degrees: Double) {
        roll = degrees
        pitch = 0
    }

    /// Keep the selected device and renderer, and clear the simulated momentum.
    func reset() {
        pose(0)
        fill = 0.5
        seed = 0
        paused = false
        generation += 1
    }
}
