import SwiftUI
import AppKit

@main
struct LiquidOMakerApp: App {
    init() {
        if CommandLine.arguments.contains("--check-glass") { exit(Int32(GlassRunChecks())) }
        if let i = CommandLine.arguments.firstIndex(of: "--glass-snapshot"), CommandLine.arguments.count > i+1 {
            do {
                try WaveRenderer.snapshot(path: CommandLine.arguments[i+1], frames: 180, glass: true, tilt: 20)
                exit(0)
            } catch { fputs("Glass snapshot failed: \(error)\n", stderr); exit(1) }
        }
        if CommandLine.arguments.contains("--check-wave") { exit(Int32(WaveRunChecks())) }
        if let i = CommandLine.arguments.firstIndex(of: "--wave-snapshot"), CommandLine.arguments.count > i+1 {
            do {
                try WaveRenderer.snapshot(path: CommandLine.arguments[i+1], frames: CommandLine.arguments.count > i+2 ? Int(CommandLine.arguments[i+2]) ?? 0 : 0)
                exit(0)
            } catch { fputs("Wave snapshot failed: \(error)\n", stderr); exit(1) }
        }
        if CommandLine.arguments.contains("--check-water") {
            do { try checkWaterStudy(); exit(0) }
            catch { fputs("Water check failed: \(error)\n", stderr); exit(1) }
        }
        if let i = CommandLine.arguments.firstIndex(of: "--water-snapshot"), CommandLine.arguments.count > i+1 {
            let args = CommandLine.arguments
            do {
                try WaterRenderer.snapshot(path: args[i+1], tilt: args.count > i+2 ? Float(args[i+2]) ?? 0 : 0,
                                           seconds: args.count > i+3 ? Double(args[i+3]) ?? 0 : 0,
                                           particles: args.count > i+4 && args[i+4] == "particles")
                exit(0)
            } catch { fputs("Water snapshot failed: \(error)\n", stderr); exit(1) }
        }
        if CommandLine.arguments.contains("--check-simulation") {
            do { try LatteRenderer.checkSimulation(); exit(0) }
            catch { fputs("Simulation check failed: \(error)\n", stderr); exit(1) }
        }
        // Deterministic offscreen preview for visual verification; uses the same shader as the app.
        if let index = CommandLine.arguments.firstIndex(of: "--snapshot"),
           CommandLine.arguments.count > index + 1 {
            do {
                let time = CommandLine.arguments.count > index + 2 ? Float(CommandLine.arguments[index + 2]) ?? 0 : 0
                try LatteRenderer.snapshot(to: CommandLine.arguments[index + 1], time: time)
                exit(0)
            } catch {
                fputs("Snapshot failed: \(error)\n", stderr)
                exit(1)
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            WaveStudyView()
                .preferredColorScheme(.dark)
                .frame(minWidth: 960, minHeight: 680)
        }
        .defaultSize(width: 1220, height: 820)
    }
}
