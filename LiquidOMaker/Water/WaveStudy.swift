import SwiftUI
import MetalKit

struct WaveStudyView: View {
    @State private var tilt = 0.0
    @State private var playing = true
    @State private var reset = 0
    @State private var step = 0
    @State private var failure: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("LIQUIDFUN / GLASS STUDY").font(.system(size: 11, design: .monospaced)).tracking(2).foregroundStyle(.secondary)
                    Text("Water in a glass").font(.system(size: 30, weight: .medium, design: .serif))
                }
                Spacer()
                Text("NATIVE C++ · PARTICLE VIEW").font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
            }
            ZStack {
                WavePreview(tilt: tilt, playing: playing, reset: reset, step: step, failure: $failure)
                if let failure { ContentUnavailableView("Preview unavailable", systemImage: "exclamationmark.triangle", description: Text(failure)) }
            }.clipShape(RoundedRectangle(cornerRadius: 10))
            HStack {
                Text("Tilt").frame(width: 40, alignment: .leading)
                Slider(value: $tilt, in: -30...30)
                Text(String(format: "%+.0f°", tilt)).monospacedDigit().frame(width: 50)
                Button("−20°") { tilt = -20 }
                Button("Upright") { tilt = 0 }
                Button("+20°") { tilt = 20 }
            }
            HStack(spacing: 12) {
                Button { playing.toggle() } label: { Label(playing ? "Pause" : "Play", systemImage: playing ? "pause.fill" : "play.fill") }
                    .keyboardShortcut(.space, modifiers: [])
                Button("Reset water") { tilt = 0; reset += 1 }
                Button("Step one frame") { step += 1 }.disabled(playing)
                Spacer()
                Link("Open browser reference", destination: URL(string: "https://google.github.io/liquidfun/testbed/index.html")!)
            }.buttonStyle(.bordered)
            Text("Half-filled glass · gravity 10 · particle radius 0.025 · damping 0.2 · 1/60 s steps · default water particles")
                .font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
            Text("Tilt moves the glass around its centre. Water keeps the Wave Machine settings. Reset restores settled, upright water.")
                .font(.system(size: 12)).foregroundStyle(.secondary)
        }.padding(28).background(Color(red: 0.075, green: 0.085, blue: 0.095))
    }
}
struct WavePreview: NSViewRepresentable {
    var tilt: Double
    var playing: Bool
    var reset: Int
    var step: Int
    @Binding var failure: String?
    func makeCoordinator() -> WaveRenderer { WaveRenderer() }
    func makeNSView(context: Context) -> MTKView {
        let view = MTKView()
        do { try context.coordinator.prepare(view: view) }
        catch { let message = error.localizedDescription; DispatchQueue.main.async { failure = message } }
        return view
    }
    func updateNSView(_ view: MTKView, context: Context) {
        let renderer = context.coordinator
        renderer.playing = playing
        if renderer.resetToken != reset { renderer.resetToken = reset; renderer.resetWorld() }
        if renderer.stepToken != step { renderer.stepToken = step; renderer.advance() }
        renderer.setTilt(Float(tilt))
        view.isPaused = !playing
        if !playing { view.draw() }
    }
}
final class WaveRenderer: NSObject, MTKViewDelegate {
    private var world: OpaquePointer
    private let glass: Bool
    init(glass: Bool = true) { self.glass = glass; world = glass ? GlassCreate()! : WaveCreate()!; super.init() }
    func setTilt(_ degrees: Float) { GlassSetTilt(world, degrees) }
    private var device: MTLDevice!
    private var queue: MTLCommandQueue!
    private var pipeline: MTLRenderPipelineState!
    private var vertices = [WaterPoint](repeating: WaterPoint(x: 0, y: 0), count: 30000)
    private var buffers: [MTLBuffer] = []
    private var index = 0
    private let inFlight = DispatchSemaphore(value: 3)
    var playing = true
    var resetToken = 0
    var stepToken = 0
    deinit { WaveDestroy(world) }
    func resetWorld() { WaveDestroy(world); world = glass ? GlassCreate()! : WaveCreate()! }
    func advance() { WaveStep(world) }
    func prepare(view: MTKView) throws {
        guard let device = MTLCreateSystemDefaultDevice() else { throw RenderError.unavailable("Metal unavailable") }
        try prepare(device: device)
        view.device = device
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColorMake(0.94, 0.94, 0.94, 1)
        view.preferredFramesPerSecond = 60
        view.delegate = self
    }
    private func prepare(device: MTLDevice) throws {
        self.device = device
        guard let url = Bundle.main.url(forResource: "Wave.metal", withExtension: "txt"), let queue = device.makeCommandQueue() else { throw RenderError.unavailable("Wave renderer unavailable") }
        self.queue = queue
        let library = try device.makeLibrary(source: String(contentsOf: url, encoding: .utf8), options: nil)
        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = library.makeFunction(name: "waveLines")
        desc.fragmentFunction = library.makeFunction(name: "waveInk")
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline = try device.makeRenderPipelineState(descriptor: desc)
        for _ in 0..<3 {
            guard let buffer = device.makeBuffer(length: vertices.count*MemoryLayout<WaterPoint>.stride, options: .storageModeShared) else { throw RenderError.unavailable("Cannot allocate line buffer") }
            buffers.append(buffer)
        }
    }
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    func draw(in view: MTKView) {
        guard let drawable = view.currentDrawable, let pass = view.currentRenderPassDescriptor, let command = queue?.makeCommandBuffer() else { return }
        // Match the browser: one fixed physics step before each displayed frame.
        if playing { advance() }
        inFlight.wait()
        index = (index+1)%buffers.count
        encode(command: command, pass: pass, width: drawable.texture.width, height: drawable.texture.height)
        let semaphore = inFlight
        command.addCompletedHandler { _ in semaphore.signal() }
        command.present(drawable); command.commit()
    }
    private func encode(command: MTLCommandBuffer, pass: MTLRenderPassDescriptor, width: Int, height: Int) {
        let count = Int(WaveCopyLines(world, &vertices, Int32(vertices.count)))
        vertices.withUnsafeBytes { buffers[index].contents().copyMemory(from: $0.baseAddress!, byteCount: count*MemoryLayout<WaterPoint>.stride) }
        guard let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { return }
        var size = SIMD2(Float(width), Float(height))
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBuffer(buffers[index], offset: 0, index: 0)
        encoder.setVertexBytes(&size, length: MemoryLayout<SIMD2<Float>>.stride, index: 1)
        encoder.drawPrimitives(type: .line, vertexStart: 0, vertexCount: count)
        encoder.endEncoding()
    }
    static func snapshot(path: String, frames: Int, glass: Bool = false, tilt: Float = 0) throws {
        let renderer = WaveRenderer(glass: glass)
        renderer.setTilt(tilt)
        guard let device = MTLCreateSystemDefaultDevice() else { throw RenderError.unavailable("Metal unavailable") }
        try renderer.prepare(device: device)
        for _ in 0..<max(0,frames) { renderer.advance() }
        let width = 1200, height = 700
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        desc.usage = .renderTarget; desc.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: desc), let command = renderer.queue.makeCommandBuffer() else { throw RenderError.unavailable("Snapshot unavailable") }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear; pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0.94,0.94,0.94,1)
        renderer.encode(command: command, pass: pass, width: width, height: height)
        command.commit(); command.waitUntilCompleted()
        if let error = command.error { throw error }
        var bytes = [UInt8](repeating: 0,count: width*height*4)
        texture.getBytes(&bytes, bytesPerRow: width*4, from: MTLRegionMake2D(0,0,width,height), mipmapLevel: 0)
        for i in stride(from: 0,to: bytes.count,by: 4) { bytes.swapAt(i,i+2) }
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil,pixelsWide: width,pixelsHigh: height,bitsPerSample: 8,samplesPerPixel: 4,hasAlpha: true,isPlanar: false,colorSpaceName: .deviceRGB,bytesPerRow: width*4,bitsPerPixel: 32),let destination = bitmap.bitmapData else { throw RenderError.unavailable("Cannot encode snapshot") }
        bytes.withUnsafeBytes { destination.update(from: $0.bindMemory(to: UInt8.self).baseAddress!,count: bytes.count) }
        try bitmap.representation(using: .png,properties: [:])!.write(to: URL(fileURLWithPath: path))
    }
}
