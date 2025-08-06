import Foundation
import Metal
import MetalKit
class FilterEngine: ObservableObject {
    @Published var filterIntensity: Float = 0.5
    @Published var availableFilters = ["Cinematic", "Dreamy", "Vintage", "Neon", "Film", "Soft"]
    @Published var currentFilterIndex = 0
    private var device: MTLDevice!
    private var library: MTLLibrary!
    private var commandQueue: MTLCommandQueue!
    private var cinematicPipeline: MTLRenderPipelineState!
    private var dreamyPipeline: MTLRenderPipelineState!
    private var vintagePipeline: MTLRenderPipelineState!
    private var neonPipeline: MTLRenderPipelineState!
    private var filmGrainPipeline: MTLRenderPipelineState!
    private var softFocusPipeline: MTLRenderPipelineState!
    private var cinematicLUT: MTLTexture!
    private var vintageLUT: MTLTexture!
    private var filterParametersBuffer: MTLBuffer!
    init() {
        setupMetal()
    }
    private func setupMetal() {
        guard let device = MTLCreateSystemDefaultDevice() else {
            fatalError("Metal is not supported")
        }
        self.device = device
        commandQueue = device.makeCommandQueue()!
        library = device.makeDefaultLibrary()!
        setupFilterPipelines()
        createLookupTextures()
        setupParametersBuffer()
    }
    func setupFilters() {
    }
    private func setupFilterPipelines() {
        let vertexFunction = library.makeFunction(name: "filterVertexShader")!
        let cinematicFragment = library.makeFunction(name: "cinematicFragmentShader")!
        cinematicPipeline = createPipeline(vertex: vertexFunction, fragment: cinematicFragment)
        let dreamyFragment = library.makeFunction(name: "dreamyFragmentShader")!
        dreamyPipeline = createPipeline(vertex: vertexFunction, fragment: dreamyFragment)
        let vintageFragment = library.makeFunction(name: "vintageFragmentShader")!
        vintagePipeline = createPipeline(vertex: vertexFunction, fragment: vintageFragment)
        let neonFragment = library.makeFunction(name: "neonFragmentShader")!
        neonPipeline = createPipeline(vertex: vertexFunction, fragment: neonFragment)
        let filmFragment = library.makeFunction(name: "filmGrainFragmentShader")!
        filmGrainPipeline = createPipeline(vertex: vertexFunction, fragment: filmFragment)
        let softFragment = library.makeFunction(name: "softFocusFragmentShader")!
        softFocusPipeline = createPipeline(vertex: vertexFunction, fragment: softFragment)
    }
    private func createPipeline(vertex: MTLFunction, fragment: MTLFunction) -> MTLRenderPipelineState {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertex
        descriptor.fragmentFunction = fragment
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        do {
            return try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            fatalError("Failed to create pipeline: \(error)")
        }
    }
    private func createLookupTextures() {
        cinematicLUT = createLUTTexture(name: "cinematic")
        vintageLUT = createLUTTexture(name: "vintage")
    }
    private func createLUTTexture(name: String) -> MTLTexture {
        let descriptor = MTLTextureDescriptor()
        descriptor.pixelFormat = .rgba8Unorm
        descriptor.width = 256
        descriptor.height = 256
        descriptor.depth = 1
        descriptor.usage = [.shaderRead]
        guard let texture = device.makeTexture(descriptor: descriptor) else {
            fatalError("Failed to create LUT texture")
        }
        let lutData = generateLUTData(for: name)
        texture.replace(region: MTLRegion(origin: MTLOrigin(x: 0, y: 0, z: 0),
                                        size: MTLSize(width: 256, height: 256, depth: 1)),
                      mipmapLevel: 0,
                      with: lutData,
                      bytesPerRow: 256 * 4)
        return texture
    }
    private func generateLUTData(for filterName: String) -> Data {
        var lutData = Data(count: 256 * 256 * 4)
        lutData.withUnsafeMutableBytes { bytes in
            let pixels = bytes.bindMemory(to: UInt8.self)
            for y in 0..<256 {
                for x in 0..<256 {
                    let index = (y * 256 + x) * 4
                    let r = Float(x) / 255.0
                    let g = Float(y) / 255.0
                    let b = 0.5 // Simplified for example
                    var finalR: Float
                    var finalG: Float
                    var finalB: Float
                    switch filterName {
                    case "cinematic":
                        finalR = pow(r * 1.1, 0.9)
                        finalG = pow(g * 0.95, 1.0)
                        finalB = pow(b * 0.9, 1.1)
                    case "vintage":
                        finalR = r * 0.9 + g * 0.1
                        finalG = r * 0.1 + g * 0.8 + b * 0.1
                        finalB = r * 0.1 + g * 0.1 + b * 0.6
                    default:
                        finalR = r
                        finalG = g
                        finalB = b
                    }
                    pixels[index] = UInt8(min(255, max(0, finalR * 255)))
                    pixels[index + 1] = UInt8(min(255, max(0, finalG * 255)))
                    pixels[index + 2] = UInt8(min(255, max(0, finalB * 255)))
                    pixels[index + 3] = 255 // Alpha
                }
            }
        }
        return lutData
    }
    private func setupParametersBuffer() {
        let bufferSize = MemoryLayout<FilterParameters>.size
        filterParametersBuffer = device.makeBuffer(length: bufferSize, options: .storageModeShared)!
    }
    func selectFilter(at index: Int) {
        guard index < availableFilters.count else { return }
        currentFilterIndex = index
    }
    func getCurrentPipeline() -> MTLRenderPipelineState {
        switch currentFilterIndex {
        case 0: return cinematicPipeline
        case 1: return dreamyPipeline
        case 2: return vintagePipeline
        case 3: return neonPipeline
        case 4: return filmGrainPipeline
        case 5: return softFocusPipeline
        default: return cinematicPipeline
        }
    }
    func updateFilterParameters(time: Float) {
        let parameters = FilterParameters(
            intensity: filterIntensity,
            time: time,
            filterType: Int32(currentFilterIndex),
            padding: 0
        )
        let bufferPointer = filterParametersBuffer.contents().bindMemory(to: FilterParameters.self, capacity: 1)
        bufferPointer.pointee = parameters
    }
    func getFilterParametersBuffer() -> MTLBuffer {
        return filterParametersBuffer
    }
    func getLUTTexture() -> MTLTexture? {
        switch currentFilterIndex {
        case 0: return cinematicLUT
        case 2: return vintageLUT
        default: return nil
        }
    }
}
struct FilterParameters {
    let intensity: Float
    let time: Float
    let filterType: Int32
    let padding: Int32
}