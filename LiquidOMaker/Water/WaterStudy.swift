import SwiftUI
import MetalKit

struct WaterStudyView: View {
    @State private var tilt: Double = 0
    @State private var particles = false
    @State private var playing = true
    @State private var reset = 0
    @State private var failure: String?

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 18) {
                Text("WATER / MOTION STUDY").font(.system(size: 11, weight: .medium, design: .monospaced)).tracking(2).foregroundStyle(.secondary)
                Text("Water in a glass").font(.system(size: 28, weight: .medium, design: .serif))
                ZStack {
                    WaterPreview(tilt: tilt, particles: particles, playing: playing, reset: reset, failure: $failure)
                    if let failure { ContentUnavailableView("Preview unavailable", systemImage: "exclamationmark.triangle", description: Text(failure)) }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                HStack {
                    Button { playing.toggle() } label: { Label(playing ? "Pause" : "Play", systemImage: playing ? "pause.fill" : "play.fill") }
                        .keyboardShortcut(.space, modifiers: [])
                    Button("Reset water") { tilt = 0; reset += 1 }
                    Spacer()
                    Text("8 × 12 cm · half filled").font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                }
                Text("Tilt, hold, then return upright. Watch the surface and the water move together.")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }.padding(28)
            Divider()
            VStack(alignment: .leading, spacing: 24) {
                Text("View").font(.headline)
                Picker("Display", selection: $particles) {
                    Text("Surface").tag(false)
                    Text("Particles").tag(true)
                }.pickerStyle(.segmented)
                Text("Both views show the same water.").font(.caption).foregroundStyle(.secondary)
                Divider()
                HStack {
                    Text("Phone tilt").font(.headline)
                    Spacer()
                    Text(String(format: "%+.0f°", tilt)).monospacedDigit().foregroundStyle(.secondary)
                }
                Slider(value: $tilt, in: -30...30).accessibilityLabel("Phone tilt")
                HStack {
                    Button("−20°") { tilt = -20 }
                    Button("Upright") { tilt = 0 }
                    Button("+20°") { tilt = 20 }
                }.buttonStyle(.bordered)
                Text("The screen stays fixed while gravity changes direction. Holding a tilt lets the water settle at that angle.")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                Spacer()
                Text("LIQUIDFUN · 2D\nPlain water. No visual effects.")
                    .font(.system(size: 10, design: .monospaced)).lineSpacing(5).foregroundStyle(.secondary)
            }.padding(24).frame(width: 280)
        }
        .background(Color(red: 0.075, green: 0.085, blue: 0.095))
        .tint(Color(red: 0.40, green: 0.70, blue: 0.83))
    }
}

struct WaterPreview: NSViewRepresentable {
    var tilt: Double
    var particles: Bool
    var playing: Bool
    var reset: Int
    @Binding var failure: String?
    func makeCoordinator() -> WaterRenderer { WaterRenderer() }
    func makeNSView(context: Context) -> MTKView {
        let view = MTKView()
        do { try context.coordinator.prepare(view: view) }
        catch { let message = error.localizedDescription; DispatchQueue.main.async { failure = message } }
        return view
    }
    func updateNSView(_ view: MTKView, context: Context) {
        let renderer = context.coordinator
        renderer.tilt = Float(tilt)
        renderer.particles = particles
        if renderer.playing != playing { renderer.previous = nil }
        renderer.playing = playing
        if renderer.resetToken != reset { renderer.resetToken = reset; renderer.resetWater() }
        view.isPaused = !playing
        if !playing { view.draw() }
    }
}

final class WaterRenderer: NSObject, MTKViewDelegate {
    private struct Uniforms { var resolution: SIMD2<Float>; var radius: Float; var particles: Float }
    private var world: OpaquePointer = WaterCreate()!
    private var device: MTLDevice!
    private var queue: MTLCommandQueue!
    private var particlePipeline: MTLRenderPipelineState!
    private var compositePipeline: MTLRenderPipelineState!
    private var density: MTLTexture?
    private var positions = [WaterPoint](repeating: WaterPoint(x: 0, y: 0), count: 10000)
    private var buffers: [MTLBuffer] = []
    private var bufferIndex = 0
    private let inFlight = DispatchSemaphore(value: 3)
    private var accumulator = 0.0
    var previous: Double?
    var tilt: Float = 0
    var particles = false
    var playing = true
    var resetToken = 0
    deinit { WaterDestroy(world) }
    func resetWater() {
        WaterDestroy(world)
        world = WaterCreate()!
        accumulator = 0
        previous = nil
    }
    func prepare(view: MTKView) throws {
        guard let device = MTLCreateSystemDefaultDevice() else { throw RenderError.unavailable("Metal is unavailable") }
        try prepare(device: device)
        view.device = device
        view.colorPixelFormat = .bgra8Unorm
        view.preferredFramesPerSecond = 60
        view.delegate = self
    }
    private func prepare(device: MTLDevice) throws {
        self.device = device
        guard let queue = device.makeCommandQueue(), let url = Bundle.main.url(forResource: "Water.metal", withExtension: "txt") else {
            throw RenderError.unavailable("Cannot load water renderer")
        }
        self.queue = queue
        let library = try device.makeLibrary(source: String(contentsOf: url, encoding: .utf8), options: nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "waterParticle")
        descriptor.fragmentFunction = library.makeFunction(name: "waterDensity")
        let attachment = descriptor.colorAttachments[0]!
        attachment.pixelFormat = .r16Float
        attachment.isBlendingEnabled = true
        attachment.sourceRGBBlendFactor = .one
        attachment.destinationRGBBlendFactor = .one
        attachment.sourceAlphaBlendFactor = .one
        attachment.destinationAlphaBlendFactor = .one
        particlePipeline = try device.makeRenderPipelineState(descriptor: descriptor)
        let composite = MTLRenderPipelineDescriptor()
        composite.vertexFunction = library.makeFunction(name: "waterScreen")
        composite.fragmentFunction = library.makeFunction(name: "waterComposite")
        composite.colorAttachments[0].pixelFormat = .bgra8Unorm
        compositePipeline = try device.makeRenderPipelineState(descriptor: composite)
        for _ in 0..<3 {
            guard let buffer = device.makeBuffer(length: positions.count * MemoryLayout<WaterPoint>.stride, options: .storageModeShared) else {
                throw RenderError.unavailable("Cannot allocate particle buffer")
            }
            buffers.append(buffer)
        }
    }
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        if let previous, playing { accumulator += min(now - previous, 0.05) }
        previous = now
        while playing && accumulator >= 1.0/120.0 {
            WaterStep(world, tilt)
            accumulator -= 1.0/120.0
        }
        guard let drawable = view.currentDrawable, let pass = view.currentRenderPassDescriptor, let command = queue?.makeCommandBuffer() else { return }
        inFlight.wait()
        bufferIndex = (bufferIndex + 1) % buffers.count
        encode(command: command, pass: pass, width: drawable.texture.width, height: drawable.texture.height)
        let semaphore = inFlight
        command.addCompletedHandler { _ in semaphore.signal() }
        command.present(drawable)
        command.commit()
    }
    private func encode(command: MTLCommandBuffer, pass: MTLRenderPassDescriptor, width: Int, height: Int) {
        if density?.width != width || density?.height != height {
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r16Float, width: width, height: height, mipmapped: false)
            descriptor.usage = [.renderTarget, .shaderRead]
            density = device.makeTexture(descriptor: descriptor)
        }
        guard let density else { return }
        let count = Int(WaterCopyPositions(world, &positions, Int32(positions.count)))
        let buffer = buffers[bufferIndex]
        positions.withUnsafeBytes { buffer.contents().copyMemory(from: $0.baseAddress!, byteCount: count * MemoryLayout<WaterPoint>.stride) }
        var uniforms = Uniforms(resolution: SIMD2(Float(width), Float(height)), radius: WaterParticleRadius(), particles: particles ? 1 : 0)
        let particlePass = MTLRenderPassDescriptor()
        particlePass.colorAttachments[0].texture = density
        particlePass.colorAttachments[0].loadAction = .clear
        particlePass.colorAttachments[0].storeAction = .store
        particlePass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
        if let encoder = command.makeRenderCommandEncoder(descriptor: particlePass) {
            encoder.setRenderPipelineState(particlePipeline)
            encoder.setVertexBuffer(buffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: count)
            encoder.endEncoding()
        }
        if let encoder = command.makeRenderCommandEncoder(descriptor: pass) {
            encoder.setRenderPipelineState(compositePipeline)
            encoder.setFragmentTexture(density, index: 0)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
        }
    }
    static func snapshot(path: String, tilt: Float, seconds: Double, particles: Bool) throws {
        let renderer = WaterRenderer()
        guard let device = MTLCreateSystemDefaultDevice() else { throw RenderError.unavailable("Metal is unavailable") }
        try renderer.prepare(device: device)
        renderer.particles = particles
        for _ in 0..<max(0, Int(seconds * 120)) { WaterStep(renderer.world, tilt) }
        let width = 900, height = 1000
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        descriptor.usage = .renderTarget
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor), let command = renderer.queue.makeCommandBuffer() else { throw RenderError.unavailable("Cannot render snapshot") }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        renderer.encode(command: command, pass: pass, width: width, height: height)
        command.commit(); command.waitUntilCompleted()
        if let error = command.error { throw error }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        texture.getBytes(&bytes, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        for i in stride(from: 0, to: bytes.count, by: 4) { bytes.swapAt(i, i + 2) }
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: width*4, bitsPerPixel: 32), let destination = bitmap.bitmapData else { throw RenderError.unavailable("Cannot encode snapshot") }
        bytes.withUnsafeBytes { destination.update(from: $0.bindMemory(to: UInt8.self).baseAddress!, count: bytes.count) }
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }
}
