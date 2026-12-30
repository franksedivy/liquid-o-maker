import Foundation

/// Integration checks against the actual vendored LiquidFun solver.
func checkWaterStudy() throws {
    guard let world = WaterCreate() else { throw RenderError.unavailable("Cannot create water world") }
    defer { WaterDestroy(world) }
    func advance(_ seconds: Double, _ tilt: Float) {
        for _ in 0..<Int(seconds*120) { WaterStep(world, tilt) }
    }
    func area() -> Double {
        var points = [WaterPoint](repeating: WaterPoint(x: 0, y: 0), count: 10000)
        let count = Int(WaterCopyPositions(world, &points, Int32(points.count)))
        var density = [Float](repeating: 0, count: 160*240)
        let support = WaterParticleRadius()*2.5
        for p in points.prefix(count) {
            let x0 = max(0, Int(floor((p.x-support)/0.05))), x1 = min(159, Int(ceil((p.x+support)/0.05)))
            let y0 = max(0, Int(floor((p.y-support)/0.05))), y1 = min(239, Int(ceil((p.y+support)/0.05)))
            if x0 > x1 || y0 > y1 { continue }
            for y in y0...y1 { for x in x0...x1 {
                let dx = (Float(x)+0.5)*0.05-p.x, dy = (Float(y)+0.5)*0.05-p.y
                let r2 = (dx*dx+dy*dy)/(support*support)
                if r2 <= 1 { density[y*160+x] += exp(-4*r2) }
            } }
        }
        return Double(density.filter { $0 >= 1 }.count)*0.0025
    }
    let rest = WaterGetStats(world)
    let restArea = area()
    let start = Date()
    advance(0.25, 20)
    let moving = WaterGetStats(world)
    advance(5.75, 20)
    let tilted = WaterGetStats(world)
    let tiltedArea = area()
    advance(0.25, 0)
    let rebound = WaterGetStats(world)
    advance(7.75, 0)
    let settled = WaterGetStats(world)
    let settledArea = area()
    advance(6, -30)
    let opposite = WaterGetStats(world)
    let duration = Date().timeIntervalSince(start)
    let expected = tan(Float.pi/9)
    print("Particles: \(rest.count). Area cm²: rest \(restArea), tilted \(tiltedArea), settled \(settledArea)")
    print("Surface slopes: rest \(rest.surfaceSlope), tilt \(tilted.surfaceSlope) (expected \(expected)), settled \(settled.surfaceSlope)")
    print("Mean speeds cm/s: moving \(moving.meanSpeed), rebound \(rebound.meanSpeed), settled \(settled.meanSpeed). 20 s playback checked in \(duration) s")
    guard restArea / 96 > 0.48, restArea / 96 < 0.52, rest.count > 1000, rest.count == tilted.count, rest.count == settled.count,
          [rest, moving, tilted, rebound, settled, opposite].allSatisfy({ $0.minX >= -0.08 && $0.maxX <= 8.08 && $0.minY >= -0.08 && $0.maxY < 12 && $0.meanSpeed.isFinite }),
          opposite.count == rest.count, abs(opposite.surfaceSlope + tan(Float.pi/6)) < 0.10,
          abs(rest.surfaceSlope) < 0.08, abs(tilted.surfaceSlope-expected) < 0.10,
          abs(settled.surfaceSlope) < 0.08, settled.meanSpeed < rebound.meanSpeed,
          abs(tiltedArea-restArea)/restArea < 0.04,
          abs(settledArea-restArea)/restArea < 0.04 else {
        throw RenderError.unavailable("Water containment / settling / surface-area checks failed; see diagnostics above")
    }
    let replay = WaterCreate()!
    defer { WaterDestroy(replay) }
    let repeated = WaterGetStats(replay)
    guard repeated.count == rest.count, repeated.surfaceSlope == rest.surfaceSlope else { throw RenderError.unavailable("Reset differs from the initial state") }
    print("PASS: half-filled rest, tilt response, rebound/settling, particle count, containment, <4% reconstructed area drift, deterministic reset")
}
