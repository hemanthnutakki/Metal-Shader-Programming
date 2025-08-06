# Cinematic Camera FX 🎬✨

A real-time Metal-powered camera effects engine for iOS that delivers **cinematic + cute** aesthetics with **30+ FPS** performance.

## 🪩 Features

### Real-Time Effects Engine
- **Metal Compute Shaders**: Gaussian blur, edge detection
- **Vertex Shaders**: Wave distortion, motion-reactive warping  
- **Fragment Shaders**: Film grain, tone mapping, color grading
- **30+ FPS Performance**: Optimized GPU memory management

### Aesthetic Filters
- 🎭 **Cinematic**: Warm tones, film-like S-curves, ACES tone mapping
- 💭 **Dreamy**: Soft focus, ethereal glow effects
- 📷 **Vintage**: Sepia tones, film grain, nostalgic vignette
- 🌈 **Neon**: Edge-detected glows, cyberpunk vibes
- 🎞️ **Film**: High-quality grain, authentic film curves
- 🌸 **Soft**: Multi-sample blur, gentle highlights

### Glassmorphic UI
- **Ultra-thin material backgrounds**
- **Gradient borders and overlays**
- **Smooth haptic feedback**
- **Wave-reactive animations**

### Motion Integration
- **CoreMotion device tracking**
- **Responsive wave effects**
- **Orientation-based distortions**

## 🏗️ Architecture

```
CinematicCameraFX/
├── Engine/
│   ├── MetalCameraEngine.swift    # Core Metal rendering
│   └── FilterEngine.swift         # Filter management
├── UI/
│   ├── GlassmorphicView.swift    # Glass effect components
│   └── WaveAnimationView.swift   # Fluid animations
├── Shaders/
│   └── ShaderLibrary.metal       # GPU compute/render shaders
└── ContentView.swift             # Main interface
```

## 🚀 Performance Optimizations

- **Triple-buffered textures** for smooth frame delivery
- **CVMetalTextureCache** for zero-copy camera integration  
- **Compute pipeline batching** for efficient GPU utilization
- **Adaptive quality scaling** based on device capabilities
- **Memory pool management** to prevent allocation stalls

## 🎨 Shader Pipeline

1. **Camera Input** → CVPixelBuffer to MTLTexture
2. **Compute Stage** → Blur, edge detection, noise reduction
3. **Vertex Stage** → Motion-based warping, wave distortion
4. **Fragment Stage** → Color grading, tone mapping, effects
5. **Output** → Real-time preview rendering

## 📱 Requirements

- iOS 17.0+
- Metal-compatible device (A12 Bionic or newer recommended)
- Camera permissions

## 🛠️ Setup

1. Open `CinematicCameraFX.xcodeproj` in Xcode
2. Select your development team for code signing
3. Build and run on a physical device (Metal required)
4. Grant camera permissions when prompted

## 🎮 Usage

- **Tap filters button** to browse available effects
- **Adjust intensity slider** for real-time effect strength
- **Move device** to trigger motion-reactive distortions
- **Capture** with the cinematic shutter button

## 🔧 Customization

### Adding New Filters

1. Create fragment shader function in `ShaderLibrary.metal`
2. Add pipeline state in `FilterEngine.swift`
3. Include in filter selection UI
4. Configure LUT or parameters as needed

### Performance Tuning

- Adjust `maxBufferCount` in MetalCameraEngine
- Modify shader quality settings for target devices
- Enable/disable specific effect layers based on performance

## 📊 Performance Metrics

- **Target**: 30+ FPS at 1080p
- **GPU Memory**: ~50MB optimized allocation
- **Latency**: <33ms camera-to-display pipeline
- **Battery**: Efficient Metal compute reduces CPU overhead

Built with 💜 for creators who want professional-grade mobile cinematography.
