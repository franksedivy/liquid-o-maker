import Metal

/// Fixed-step 2D flow with staggered velocities, pressure projection and advected milk.
/// Milk begins in a thin upper layer and is replenished there for 4.5 seconds.
/// Momentum and relative density produce descending plumes in a fixed-volume domain.
/// Closed walls and a scalar feed approximate mixing, not volume-increasing free-surface pouring.
final class FluidSimulation {
    private struct Parameters { var dt: Float; var time: Float; var motion: Float; var seed: Float; var milk: Float }
    private let kernels: [String: MTLComputePipelineState]
    private var velocity: [MTLTexture]
    private var milk: [MTLTexture]
    private var pressure: [MTLTexture]
    private let divergence: MTLTexture
    private var initialized = false
    private(set) var time: Double = 0
    static let step = 1.0 / 60.0
    var milkTexture: MTLTexture { milk[0] }

    init(device: MTLDevice, library: MTLLibrary) throws {
        var pipelines: [String: MTLComputePipelineState] = [:]
        for name in ["fluidInitialize", "fluidAdvectVelocity", "fluidDivergence", "fluidPressure", "fluidProject", "fluidAdvectMilk"] {
            guard let function = library.makeFunction(name: name) else { throw RenderError.unavailable("Missing fluid kernel: \(name)") }
            pipelines[name] = try device.makeComputePipelineState(function: function)
        }
        kernels = pipelines
        func texture(_ size: Int, _ format: MTLPixelFormat) throws -> MTLTexture {
            let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: size, height: size, mipmapped: false)
            desc.usage = [.shaderRead, .shaderWrite]
            desc.storageMode = .shared
            guard let texture = device.makeTexture(descriptor: desc) else { throw RenderError.unavailable("Cannot allocate fluid grid") }
            return texture
        }
        velocity = try [texture(256, .rg32Float), texture(256, .rg32Float)]
        milk = try [texture(512, .r32Float), texture(512, .r32Float)]
        pressure = try [texture(256, .r32Float), texture(256, .r32Float)]
        divergence = try texture(256, .r32Float)
    }

    func reset() { initialized = false; time = 0 }

    func encode(command: MTLCommandBuffer, targetTime: Double, settings: LatteSettings, maxSteps: Int = 12) {
        guard let encoder = command.makeComputeCommandEncoder() else { return }
        func dispatch(_ name: String, _ textures: [MTLTexture], _ size: Int, _ parameters: Parameters) {
            encoder.setComputePipelineState(kernels[name]!)
            for (index, texture) in textures.enumerated() { encoder.setTexture(texture, index: index) }
            var parameters = parameters
            encoder.setBytes(&parameters, length: MemoryLayout<Parameters>.stride, index: 0)
            encoder.dispatchThreads(MTLSize(width: size, height: size, depth: 1), threadsPerThreadgroup: MTLSize(width: 16, height: 16, depth: 1))
            encoder.memoryBarrier(scope: .textures)
        }
        var parameters = Parameters(dt: Float(Self.step), time: Float(time), motion: settings.motion, seed: settings.seed, milk: settings.milk)
        if !initialized {
            dispatch("fluidInitialize", [velocity[0], milk[0], pressure[0]], 512, parameters)
            initialized = true
        }
        let count = min(maxSteps, max(0, Int(((targetTime - time) / Self.step + 0.00001).rounded(.down))))
        for _ in 0..<count {
            parameters.time = Float(time)
            dispatch("fluidAdvectVelocity", [velocity[0], velocity[1], milk[0]], 256, parameters)
            velocity.swapAt(0, 1)
            dispatch("fluidDivergence", [velocity[0], divergence], 256, parameters)
            for _ in 0..<40 {
                dispatch("fluidPressure", [pressure[0], divergence, pressure[1]], 256, parameters)
                pressure.swapAt(0, 1)
            }
            dispatch("fluidProject", [velocity[0], pressure[0], velocity[1]], 256, parameters)
            velocity.swapAt(0, 1)
            dispatch("fluidAdvectMilk", [milk[0], velocity[0], milk[1]], 512, parameters)
            milk.swapAt(0, 1)
            time += Self.step
        }
        encoder.endEncoding()
    }

    /// Readback is used only by the offline verification path, after command completion.
    func diagnostics() -> (milk: [Float], divergence: Double, beforeProjection: Double, boundary: Float) {
        var concentrations = [Float](repeating: 0, count: 512 * 512)
        milk[0].getBytes(&concentrations, bytesPerRow: 512 * 4, from: MTLRegionMake2D(0, 0, 512, 512), mipmapLevel: 0)
        var speeds = [Float](repeating: 0, count: 256 * 256 * 2)
        velocity[0].getBytes(&speeds, bytesPerRow: 256 * 8, from: MTLRegionMake2D(0, 0, 256, 256), mipmapLevel: 0)
        var before = [Float](repeating: 0, count: 256 * 256 * 2)
        if time > 0 {
            velocity[1].getBytes(&before, bytesPerRow: 256 * 8, from: MTLRegionMake2D(0, 0, 256, 256), mipmapLevel: 0)
        }
        var beforeSum = 0.0
        var sum = 0.0
        var boundary: Float = 0
        for y in 0..<256 { for x in 0..<256 {
            let i = (y * 256 + x) * 2
            let left: Float = x > 0 ? speeds[i - 2] : 0
            let top: Float = y > 0 ? speeds[i - 512 + 1] : 0
            let d = speeds[i] - left + speeds[i + 1] - top
            sum += Double(d * d)
            let beforeLeft: Float = x > 0 ? before[i - 2] : 0
            let beforeTop: Float = y > 0 ? before[i - 512 + 1] : 0
            let beforeD = before[i] - beforeLeft + before[i + 1] - beforeTop
            beforeSum += Double(beforeD * beforeD)
            if x == 255 { boundary = max(boundary, abs(speeds[i])) }
            if y == 255 { boundary = max(boundary, abs(speeds[i + 1])) }
        } }
        return (concentrations, sqrt(sum / (256 * 256)), sqrt(beforeSum / (256 * 256)), boundary)
    }
}
