import SwiftUI
import MetalKit

private struct Uniforms {
    var resolution: SIMD2<Float>
    var time: Float
    var fill: Float
    var milk: Float
    var foam: Float
    var motion: Float
    var seed: Float
}

enum RenderError: LocalizedError {
    case unavailable(String)
    var errorDescription: String? {
        switch self { case .unavailable(let reason): return reason }
    }
}

struct LattePreview: NSViewRepresentable {
    var settings: LatteSettings
    var playing: Bool
    var restart: Int
    @Binding var failure: String?

    func makeCoordinator() -> LatteRenderer { LatteRenderer() }

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView()
        do {
            try context.coordinator.prepare(view: view)
        } catch {
            let message = error.localizedDescription
            DispatchQueue.main.async { failure = message }
        }
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) {
        let renderer = context.coordinator
        let initialStateChanged = renderer.settings.milk != settings.milk || renderer.settings.motion != settings.motion || renderer.settings.seed != settings.seed
        renderer.settings = settings
        if renderer.playing != playing {
            renderer.clock.synchronize(now: CACurrentMediaTime())
        }
        renderer.playing = playing
        if renderer.restartToken != restart || initialStateChanged {
            renderer.restartToken = restart
            renderer.clock.restart()
            renderer.simulation?.reset()
        }
        view.isPaused = !playing
        if !playing { view.draw() }
    }
}

final class LatteRenderer: NSObject, MTKViewDelegate {
    var settings = LatteSettings()
    var playing = true
    var restartToken = 0
    var clock = PlaybackClock()
    fileprivate var simulation: FluidSimulation?
    private var queue: MTLCommandQueue?
    private var pipeline: MTLRenderPipelineState?

    func prepare(view: MTKView) throws {
        guard let device = MTLCreateSystemDefaultDevice() else { throw RenderError.unavailable("Metal is not available on this Mac.") }
        view.device = device
        view.colorPixelFormat = .bgra8Unorm
        view.preferredFramesPerSecond = 60
        view.framebufferOnly = true
        view.enableSetNeedsDisplay = false
        try prepare(device: device)
        view.delegate = self
    }

    private func prepare(device: MTLDevice) throws {
        guard let url = Bundle.main.url(forResource: "Latte.metal", withExtension: "txt") else {
            throw RenderError.unavailable("The liquid shader resource is missing.")
        }
        let source = try String(contentsOf: url, encoding: .utf8)
        let library = try device.makeLibrary(source: source, options: nil)
        guard let queue = device.makeCommandQueue(),
              let vertex = library.makeFunction(name: "latteVertex"), let fragment = library.makeFunction(name: "latteFragment") else {
            throw RenderError.unavailable("The liquid shader could not be loaded.")
        }
        self.queue = queue
        simulation = try FluidSimulation(device: device, library: library)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertex
        descriptor.fragmentFunction = fragment
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        clock.tick(now: CACurrentMediaTime(), playing: playing, speed: settings.speed)
        guard let drawable = view.currentDrawable, let pass = view.currentRenderPassDescriptor,
              let command = queue?.makeCommandBuffer() else { return }
        simulation?.encode(command: command, targetTime: clock.elapsed, settings: settings)
        encode(command: command, pass: pass, width: drawable.texture.width, height: drawable.texture.height, time: Float(simulation?.time ?? 0))
        command.present(drawable)
        command.commit()
    }

    private func encode(command: MTLCommandBuffer, pass: MTLRenderPassDescriptor, width: Int, height: Int, time: Float) {
        guard let pipeline, let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { return }
        var uniforms = Uniforms(resolution: SIMD2(Float(width), Float(height)), time: time,
                                fill: settings.fill, milk: settings.milk, foam: settings.foam, motion: settings.motion, seed: settings.seed)
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentTexture(simulation?.milkTexture, index: 0)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
    }

    private func advanceOffline(to target: Double) throws {
        guard let simulation, let queue else { throw RenderError.unavailable("Simulation not initialized") }
        repeat {
            guard let command = queue.makeCommandBuffer() else { throw RenderError.unavailable("No simulation command buffer") }
            simulation.encode(command: command, targetTime: max(0, target), settings: settings, maxSteps: 30)
            command.commit()
            command.waitUntilCompleted()
            if let error = command.error { throw error }
        } while simulation.time + FluidSimulation.step * 0.5 < target
    }

    static func checkSimulation() throws {
        guard let device = MTLCreateSystemDefaultDevice() else { throw RenderError.unavailable("Metal unavailable") }
        let renderer = LatteRenderer()
        try renderer.prepare(device: device)
        try renderer.advanceOffline(to: 0)
        let initial = renderer.simulation!.diagnostics()
        let start = CACurrentMediaTime()
        try renderer.advanceOffline(to: 3)
        let evolved = renderer.simulation!.diagnostics()
        let duration = CACurrentMediaTime() - start
        let change = zip(initial.milk, evolved.milk).reduce(0.0) { $0 + Double(abs($1.0 - $1.1)) } / Double(initial.milk.count)
        func mean(_ values: [Float]) -> Double { values.reduce(0.0) { $0 + Double($1) } / Double(values.count) }
        func centroid(_ values: [Float]) -> Double {
            var weighted = 0.0, total = 0.0
            for (i, value) in values.enumerated() {
                weighted += Double(value) * (Double(i / 512) + 0.5) / 512
                total += Double(value)
            }
            return weighted / max(total, 0.00001)
        }
        let top = initial.milk.prefix(512 * 40).reduce(0, +) / Float(512 * 40)
        let bottom = initial.milk.suffix(512 * 256).reduce(0, +) / Float(512 * 256)
        let originalMean = mean(initial.milk)
        let evolvedMean = mean(evolved.milk)
        let descent = centroid(evolved.milk) - centroid(initial.milk)
        guard top > 0.9, bottom == 0, initial.divergence == 0,
              evolved.milk.allSatisfy({ $0.isFinite && $0 >= 0 && $0 <= 1 }),
              evolved.divergence.isFinite, evolved.divergence < 0.25,
              evolved.divergence < evolved.beforeProjection,
              evolved.boundary == 0, change > 0.015, descent > 0.02,
              evolvedMean > originalMean else {
            throw RenderError.unavailable("Pour validation failed: change \(change), divergence \(evolved.divergence), descent \(descent), added milk \(evolvedMean - originalMean)")
        }
        renderer.simulation!.reset()
        try renderer.advanceOffline(to: 0)
        guard renderer.simulation!.diagnostics().milk == initial.milk else { throw RenderError.unavailable("Reset is not deterministic") }
        try renderer.advanceOffline(to: 3)
        guard renderer.simulation!.diagnostics().milk == evolved.milk else { throw RenderError.unavailable("Replay is not deterministic") }
        try renderer.advanceOffline(to: 6)
        let afterPour = renderer.simulation!.diagnostics()
        try renderer.advanceOffline(to: 12)
        let afterMixing = renderer.simulation!.diagnostics()
        let drift = abs(mean(afterPour.milk) - mean(afterMixing.milk))
        guard drift < 0.025 else { throw RenderError.unavailable("Milk continues to enter after pour: drift \(drift)") }
        try renderer.advanceOffline(to: 20)
        let settled = renderer.simulation!.diagnostics()
        guard settled.milk.allSatisfy({ $0.isFinite && $0 >= 0 && $0 <= 1 }), settled.divergence < 0.25 else {
            throw RenderError.unavailable("Longer mixing is unstable")
        }
        print("PASS: bright upper milk / pure espresso below / initially still; top feed; downward transport; feed stops; closed walls; pressure projection; deterministic replay; stable through 20 s")
        print("3 s simulation: \(String(format: "%.2f", duration)) s wall time; descent \(descent); added milk \(evolvedMean - originalMean); divergence RMS \(evolved.divergence); post-pour drift \(drift)")
    }

    static func snapshot(to path: String, time: Float) throws {
        guard let device = MTLCreateSystemDefaultDevice() else { throw RenderError.unavailable("Metal unavailable") }
        let renderer = LatteRenderer()
        try renderer.prepare(device: device)
        try renderer.advanceOffline(to: Double(time))
        let width = 1200, height = 900
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        descriptor.usage = [.renderTarget]
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor), let command = renderer.queue?.makeCommandBuffer() else { throw RenderError.unavailable("Cannot create snapshot target") }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        renderer.encode(command: command, pass: pass, width: width, height: height, time: time)
        command.commit()
        command.waitUntilCompleted()
        if let error = command.error { throw error }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        texture.getBytes(&pixels, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        for index in stride(from: 0, to: pixels.count, by: 4) { pixels.swapAt(index, index + 2) }
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                                          bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                          colorSpaceName: .deviceRGB, bytesPerRow: width * 4, bitsPerPixel: 32),
              let data = bitmap.bitmapData else { throw RenderError.unavailable("Cannot allocate snapshot") }
        pixels.withUnsafeBytes { data.update(from: $0.bindMemory(to: UInt8.self).baseAddress!, count: pixels.count) }
        guard let png = bitmap.representation(using: .png, properties: [:]) else { throw RenderError.unavailable("Cannot encode PNG") }
        try png.write(to: URL(fileURLWithPath: path))
    }
}
