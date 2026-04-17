import SwiftUI
@preconcurrency import AVFoundation

enum ModelStatus: Equatable, Sendable {
    case checking
    case available
    case unavailable(String)
}

@MainActor
final class CameraViewModel: ObservableObject {
    @Published private(set) var modelStatus: ModelStatus = .checking
    @Published private(set) var accessState: CameraAccessState = .notDetermined
    @Published private(set) var cameraPosition: AVCaptureDevice.Position = .back
    @Published private(set) var capturedPhoto: CapturedPhoto?
    @Published private(set) var visibleSuggestions: [GuidanceSuggestion] = []
    @Published private(set) var lastGuidance: PhotoGuidanceResult?

    private let environment: AppEnvironment
    private let cameraController: CameraSessionController
    private var analysisService: LiveCameraAnalysisService?

    init(
        environment: AppEnvironment = .production,
        cameraController: CameraSessionController = CameraSessionController()
    ) {
        self.environment = environment
        self.cameraController = cameraController
        self.cameraController.onAccessStateChange = { [weak self] state in
            self?.accessState = state
        }
    }

    var previewSession: AVCaptureSession {
        cameraController.previewSession
    }

    func startCamera() {
        resolveModelAndAnalysisIfNeeded()
        cameraController.requestAccessAndStart()
    }

    func switchCamera() {
        cameraController.switchCamera()
        cameraPosition = cameraController.currentPosition
    }

    func capturePhoto() {
        cameraController.capturePhoto { [weak self] result in
            Task { @MainActor in
                if case let .success(photo) = result {
                    self?.capturedPhoto = photo
                }
            }
        }
    }

    func applyModelResolution(_ result: Result<ModelArtifacts, Error>) {
        switch result {
        case .success:
            modelStatus = .available
        case let .failure(error):
            modelStatus = .unavailable(error.localizedDescription)
        }
    }

    func publishGuidance(_ guidance: PhotoGuidanceResult) {
        lastGuidance = guidance
        visibleSuggestions = Array(guidance.suggestions.sorted { $0.confidence > $1.confidence }.prefix(3))
    }

    private static func makeAnalysisService(environment: AppEnvironment) -> LiveCameraAnalysisService? {
        guard let artifacts = try? environment.modelArtifactResolver.resolve() else {
            return nil
        }

        let runner = VisionModelRunner(artifacts: artifacts)
        let temporaryImageStore = TemporaryImageStore()
        let pipeline = LiveGuidancePipeline(
            config: environment.runtimeConfig,
            promptBuilder: GuidancePromptBuilder(registry: environment.lutRegistry),
            parser: GuidanceParser(registry: environment.lutRegistry),
            temporaryImageStore: temporaryImageStore,
            infer: { imageURL, prompt, maxTokens in
                try await runner.infer(imageURL: imageURL, prompt: prompt, maxTokens: maxTokens)
            }
        )

        return LiveCameraAnalysisService(
            config: environment.runtimeConfig,
            exporter: FrameImageExporter(),
            metricsEstimator: FrameMetricsEstimator(),
            coordinator: FrameAnalysisCoordinator(config: environment.runtimeConfig),
            pipeline: pipeline,
            temporaryImageStore: temporaryImageStore,
            diagnosticsCenter: environment.diagnosticsCenter
        )
    }

    private func resolveModelAndAnalysisIfNeeded() {
        guard analysisService == nil else {
            return
        }

        guard let service = Self.makeAnalysisService(environment: environment) else {
            modelStatus = .unavailable("Model artifacts are unavailable.")
            return
        }

        analysisService = service
        cameraController.onVideoFrame = { [weak service] sampleBuffer in
            service?.handle(sampleBuffer: sampleBuffer, orientation: .portrait)
        }
        service.onGuidance = { [weak self] guidance in
            self?.publishGuidance(guidance)
        }
        modelStatus = .available
    }
}
