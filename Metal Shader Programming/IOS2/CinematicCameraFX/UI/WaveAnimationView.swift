import SwiftUI
struct WaveAnimationView: View {
    @State private var wavePhase = 0.0
    @State private var amplitude: CGFloat = 10
    @State private var frequency: Double = 2
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(0..<3, id: \.self) { index in
                    WavePath(
                        phase: wavePhase + Double(index) * 0.5,
                        amplitude: amplitude * (1.0 - CGFloat(index) * 0.3),
                        frequency: frequency + Double(index) * 0.5
                    )
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.cyan.opacity(0.8 - Double(index) * 0.2),
                                Color.blue.opacity(0.6 - Double(index) * 0.2),
                                Color.purple.opacity(0.4 - Double(index) * 0.1)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        lineWidth: 2.0 - CGFloat(index) * 0.5
                    )
                    .blendMode(.screen)
                }
                ParticleSystemView()
                    .blendMode(.screen)
            }
        }
        .onAppear {
            startWaveAnimation()
        }
    }
    private func startWaveAnimation() {
        withAnimation(.linear(duration: 2.0).repeatForever(autoreverses: false)) {
            wavePhase = .pi * 4
        }
    }
}
struct WavePath: Shape {
    var phase: Double
    var amplitude: CGFloat
    var frequency: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = rect.width
        let height = rect.height
        let midHeight = height / 2
        path.move(to: CGPoint(x: 0, y: midHeight))
        for x in stride(from: 0, through: width, by: 1) {
            let relativeX = x / width
            let normalizedX = relativeX * frequency * 2 * .pi
            let y = sin(normalizedX + phase) * amplitude + midHeight
            path.addLine(to: CGPoint(x: x, y: y))
        }
        return path
    }
}
struct ParticleSystemView: View {
    @State private var particles: [Particle] = []
    private let particleCount = 20
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(particles.indices, id: \.self) { index in
                    ParticleView(particle: particles[index])
                }
            }
            .onAppear {
                initializeParticles(in: geometry.size)
                startParticleAnimation()
            }
        }
    }
    private func initializeParticles(in size: CGSize) {
        particles = (0..<particleCount).map { _ in
            Particle(
                position: CGPoint(
                    x: CGFloat.random(in: 0...size.width),
                    y: CGFloat.random(in: 0...size.height)
                ),
                velocity: CGPoint(
                    x: CGFloat.random(in: -1...1),
                    y: CGFloat.random(in: -1...1)
                ),
                size: CGFloat.random(in: 1...3),
                opacity: Double.random(in: 0.3...0.8),
                color: [Color.cyan, Color.blue, Color.purple, Color.pink].randomElement()!
            )
        }
    }
    private func startParticleAnimation() {
        Timer.scheduledTimer(withTimeInterval: 0.016, repeats: true) { _ in
            updateParticles()
        }
    }
    private func updateParticles() {
        for index in particles.indices {
            particles[index].position.x += particles[index].velocity.x
            particles[index].position.y += particles[index].velocity.y
            if particles[index].position.x < 0 { particles[index].position.x = UIScreen.main.bounds.width }
            if particles[index].position.x > UIScreen.main.bounds.width { particles[index].position.x = 0 }
            if particles[index].position.y < 0 { particles[index].position.y = UIScreen.main.bounds.height }
            if particles[index].position.y > UIScreen.main.bounds.height { particles[index].position.y = 0 }
        }
    }
}
struct ParticleView: View {
    let particle: Particle
    @State private var isAnimating = false
    var body: some View {
        Circle()
            .fill(particle.color)
            .frame(width: particle.size, height: particle.size)
            .opacity(particle.opacity * (isAnimating ? 0.2 : 1.0))
            .position(particle.position)
            .scaleEffect(isAnimating ? 1.5 : 1.0)
            .animation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true), value: isAnimating)
            .onAppear {
                isAnimating = true
            }
    }
}
struct Particle {
    var position: CGPoint
    var velocity: CGPoint
    let size: CGFloat
    let opacity: Double
    let color: Color
}
struct ResponsiveWaveView: View {
    let intensity: CGFloat
    @State private var phase = 0.0
    var body: some View {
        WavePath(
            phase: phase,
            amplitude: 5 + intensity * 15,
            frequency: 1 + Double(intensity) * 2
        )
        .stroke(
            LinearGradient(
                colors: [
                    Color.cyan.opacity(0.8),
                    Color.blue.opacity(0.6),
                    Color.purple.opacity(0.4)
                ],
                startPoint: .leading,
                endPoint: .trailing
            ),
            lineWidth: 2 + intensity * 2
        )
        .animation(.easeInOut(duration: 0.3), value: intensity)
        .onAppear {
            withAnimation(.linear(duration: 3.0).repeatForever(autoreverses: false)) {
                phase = .pi * 4
            }
        }
    }
}
#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 30) {
            WaveAnimationView()
                .frame(height: 100)
            ResponsiveWaveView(intensity: 0.7)
                .frame(height: 60)
            Text("Wave Animations")
                .foregroundColor(.white)
                .font(.title2)
        }
        .padding()
    }
}