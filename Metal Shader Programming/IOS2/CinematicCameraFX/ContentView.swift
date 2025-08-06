import SwiftUI
import AVFoundation
struct ContentView: View {
    @StateObject private var cameraEngine = MetalCameraEngine()
    @StateObject private var filterEngine = FilterEngine()
    @State private var showFilters = false
    @State private var currentFilterIndex = 0
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.purple.opacity(0.3), Color.pink.opacity(0.2), Color.blue.opacity(0.3)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            CameraPreviewView(engine: cameraEngine)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.white.opacity(0.2), lineWidth: 1)
                )
                .padding(.horizontal, 20)
                .padding(.top, 50)
            VStack {
                Spacer()
                if showFilters {
                    FilterSelectionPanel(
                        filterEngine: filterEngine,
                        currentIndex: $currentFilterIndex
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                HStack(spacing: 30) {
                    GlassmorphicButton(
                        icon: "camera.filters",
                        isActive: showFilters
                    ) {
                        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                            showFilters.toggle()
                        }
                    }
                    Button(action: {
                        let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
                        impactFeedback.impactOccurred()
                    }) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.2))
                                .frame(width: 80, height: 80)
                                .overlay(
                                    Circle()
                                        .stroke(Color.white, lineWidth: 3)
                                )
                            Circle()
                                .fill(Color.white)
                                .frame(width: 60, height: 60)
                        }
                    }
                    .scaleEffect(1.0)
                    .animation(.spring(response: 0.3, dampingFraction: 0.6), value: showFilters)
                    GlassmorphicButton(
                        icon: "gearshape.fill",
                        isActive: false
                    ) {
                    }
                }
                .padding(.horizontal, 40)
                .padding(.bottom, 50)
            }
        }
        .onAppear {
            cameraEngine.setupCamera()
            filterEngine.setupFilters()
        }
    }
}
struct CameraPreviewView: UIViewRepresentable {
    let engine: MetalCameraEngine
    func makeUIView(context: Context) -> UIView {
        return engine.previewView
    }
    func updateUIView(_ uiView: UIView, context: Context) {
    }
}
struct FilterSelectionPanel: View {
    @ObservedObject var filterEngine: FilterEngine
    @Binding var currentIndex: Int
    var body: some View {
        VStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Intensity")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.8))
                WaveAnimationView()
                    .frame(height: 40)
                    .overlay(
                        Slider(value: $filterEngine.filterIntensity, in: 0...1)
                            .accentColor(.white)
                    )
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 15) {
                    ForEach(0..<filterEngine.availableFilters.count, id: \.self) { index in
                        FilterThumbnail(
                            name: filterEngine.availableFilters[index],
                            isSelected: index == currentIndex
                        ) {
                            currentIndex = index
                            filterEngine.selectFilter(at: index)
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
        }
        .padding(20)
        .background(
            GlassmorphicView()
                .clipShape(RoundedRectangle(cornerRadius: 20))
        )
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
    }
}
struct FilterThumbnail: View {
    let name: String
    let isSelected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.white.opacity(0.3) : Color.white.opacity(0.1))
                    .frame(width: 60, height: 60)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isSelected ? Color.white : Color.white.opacity(0.3), lineWidth: isSelected ? 2 : 1)
                    )
                    .overlay(
                        Text(String(name.prefix(1)))
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                    )
                Text(name)
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.8))
                    .lineLimit(1)
            }
        }
        .scaleEffect(isSelected ? 1.1 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isSelected)
    }
}
#Preview {
    ContentView()
}