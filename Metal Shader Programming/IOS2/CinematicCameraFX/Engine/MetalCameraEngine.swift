import Foundation
import AVFoundation
import Metal
import MetalKit
import CoreMotion
class MetalCameraEngine: NSObject, ObservableObject {
    private var device: MTLDevice!
    private var commandQueue: MTLCommandQueue!
    private var library: MTLLibrary!
    private var captureSession: AVCaptureSession!
    private var videoDevice: AVCaptureDevice!
    private var videoOutput: AVCaptureVideoDataOutput!
    let previewView: MTKView
    private var vertexWarpPipeline: MTLRenderPipelineState!
    private var fragmentToneMappingPipeline: MTLRenderPipelineState!
    private var blurComputePipeline: MTLComputePipelineState!
    private var edgeDetectionPipeline: MTLComputePipelineState!
    private var inputTexture: MTLTexture?
    private var outputTexture: MTLTexture?
    private var intermediateTexture: MTLTexture?
    private let motionManager = CMMotionManager()
    @Published var deviceMotion: (x: Double, y: Double, z: Double) = (0, 0, 0)
    private var frameStartTime: CFTimeInterval = 0
    @Published var currentFPS: Double = 0
    private let maxBufferCount = 3
    private var currentBufferIndex = 0
    private var textureCache: CVMetalTextureCache!
    override init() {
        previewView = MTKView()
        super.init()
        setupMetal()
        setupMotionManager()
    }
    private func setupMetal() {
        guard let device = MTLCreateSystemDefaultDevice() else {
            fatalError("Metal is not supported on this device")
        }
        self.device = device
        commandQueue = device.makeCommandQueue()!
        library = device.makeDefaultLibrary()!
        previewView.device = device
        previewView.delegate = self
        previewView.preferredFramesPerSecond = 60
        previewView.colorPixelFormat = .bgra8Unorm
        previewView.framebufferOnly = false
        CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &textureCache)
        setupRenderPipelines()
    }
    private func setupRenderPipelines() {
        let vertexFunction = library.makeFunction(name: "vertexWarpShader")!
        let fragmentFunction = library.makeFunction(name: "fragmentPassthrough")!
        let pipelineDescriptor = MTLRenderPipelineDescriptor()
        pipelineDescriptor.vertexFunction = vertexFunction
        pipelineDescriptor.fragmentFunction = fragmentFunction
        pipelineDescriptor.colorAttachments[0].pixelFormat = previewView.colorPixelFormat
        do {
            vertexWarpPipeline = try device.makeRenderPipelineState(descriptor: pipelineDescriptor)
        } catch {
            fatalError("Failed to create vertex warp pipeline: \(error)")
        }
        let toneMapFunction = library.makeFunction(name: "fragmentToneMapping")!
        pipelineDescriptor.fragmentFunction = toneMapFunction
        do {
            fragmentToneMappingPipeline = try device.makeRenderPipelineState(descriptor: pipelineDescriptor)
        } catch {
            fatalError("Failed to create tone mapping pipeline: \(error)")
        }
        let blurFunction = library.makeFunction(name: "gaussianBlurCompute")!
        do {
            blurComputePipeline = try device.makeComputePipelineState(function: blurFunction)
        } catch {
            fatalError("Failed to create blur compute pipeline: \(error)")
        }
        let edgeFunction = library.makeFunction(name: "edgeDetectionCompute")!
        do {
            edgeDetectionPipeline = try device.makeComputePipelineState(function: edgeFunction)
        } catch {
            fatalError("Failed to create edge detection pipeline: \(error)")
        }
    }
    private func setupMotionManager() {
        guard motionManager.isDeviceMotionAvailable else { return }
        motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
            guard let motion = motion else { return }
            DispatchQueue.main.async {
                self?.deviceMotion = (
                    x: motion.attitude.roll,
                    y: motion.attitude.pitch,
                    z: motion.attitude.yaw
                )
            }
        }
    }
    func setupCamera() {
        captureSession = AVCaptureSession()
        captureSession.sessionPreset = .high
        guard let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            fatalError("Could not find camera device")
        }
        self.videoDevice = videoDevice
        do {
            try videoDevice.lockForConfiguration()
            if let formatRange = videoDevice.activeFormat.videoSupportedFrameRateRanges.first {
                videoDevice.activeVideoMinFrameDuration = CMTime(value: 1, timescale: Int32(max(30, formatRange.maxFrameRate)))
                videoDevice.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: Int32(max(30, formatRange.maxFrameRate)))
            }
            videoDevice.unlockForConfiguration()
        } catch {
            print("Failed to configure camera: \(error)")
        }
        guard let videoInput = try? AVCaptureDeviceInput(device: videoDevice) else {
            fatalError("Could not create video input")
        }
        if captureSession.canAddInput(videoInput) {
            captureSession.addInput(videoInput)
        }
        videoOutput = AVCaptureVideoDataOutput()
        videoOutput.setSampleBufferDelegate(self, queue: DispatchQueue(label: "camera.processing", qos: .userInteractive))
        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        if captureSession.canAddOutput(videoOutput) {
            captureSession.addOutput(videoOutput)
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.captureSession.startRunning()
        }
    }
    private func processFrame(_ pixelBuffer: CVPixelBuffer) {
        let startTime = CACurrentMediaTime()
        guard let commandBuffer = commandQueue.makeCommandBuffer() else { return }
        var textureRef: CVMetalTexture?
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let status = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault,
            textureCache,
            pixelBuffer,
            nil,
            .bgra8Unorm,
            width,
            height,
            0,
            &textureRef
        )
        guard status == kCVReturnSuccess,
              let texture = textureRef,
              let metalTexture = CVMetalTextureGetTexture(texture) else {
            return
        }
        inputTexture = metalTexture
        applyComputeEffects(commandBuffer: commandBuffer)
        if let drawable = previewView.currentDrawable {
            applyRenderEffects(commandBuffer: commandBuffer, drawable: drawable)
        }
        commandBuffer.addCompletedHandler { [weak self] _ in
            let endTime = CACurrentMediaTime()
            let frameTime = endTime - startTime
            DispatchQueue.main.async {
                self?.currentFPS = 1.0 / frameTime
            }
        }
        commandBuffer.commit()
    }
    private func applyComputeEffects(commandBuffer: MTLCommandBuffer) {
        guard let inputTexture = inputTexture else { return }
        let textureDescriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm,
            width: inputTexture.width,
            height: inputTexture.height,
            mipmapped: false
        )
        textureDescriptor.usage = [.shaderRead, .shaderWrite]
        guard let intermediate = device.makeTexture(descriptor: textureDescriptor) else { return }
        intermediateTexture = intermediate
        if let computeEncoder = commandBuffer.makeComputeCommandEncoder() {
            computeEncoder.setComputePipelineState(blurComputePipeline)
            computeEncoder.setTexture(inputTexture, index: 0)
            computeEncoder.setTexture(intermediate, index: 1)
            let threadGroupSize = MTLSize(width: 16, height: 16, depth: 1)
            let threadGroups = MTLSize(
                width: (inputTexture.width + threadGroupSize.width - 1) / threadGroupSize.width,
                height: (inputTexture.height + threadGroupSize.height - 1) / threadGroupSize.height,
                depth: 1
            )
            computeEncoder.dispatchThreadgroups(threadGroups, threadsPerThreadgroup: threadGroupSize)
            computeEncoder.endEncoding()
        }
    }
    private func applyRenderEffects(commandBuffer: MTLCommandBuffer, drawable: CAMetalDrawable) {
        guard let renderPassDescriptor = previewView.currentRenderPassDescriptor else { return }
        renderPassDescriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        guard let renderEncoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) else { return }
        renderEncoder.setRenderPipelineState(vertexWarpPipeline)
        renderEncoder.setFragmentTexture(intermediateTexture ?? inputTexture, index: 0)
        var motionData = SIMD3<Float>(
            Float(deviceMotion.x),
            Float(deviceMotion.y),
            Float(deviceMotion.z)
        )
        renderEncoder.setVertexBytes(&motionData, length: MemoryLayout<SIMD3<Float>>.size, index: 0)
        renderEncoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        renderEncoder.endEncoding()
        commandBuffer.present(drawable)
    }
}
extension MetalCameraEngine: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        processFrame(pixelBuffer)
    }
}
extension MetalCameraEngine: MTKViewDelegate {
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
    }
    func draw(in view: MTKView) {
    }
}