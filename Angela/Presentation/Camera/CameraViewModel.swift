import SwiftUI
@preconcurrency import AVFoundation

enum ModelStatus: Equatable, Sendable {
    case checking
    case available
    case unavailable(String)
}

struct EditorSession: Identifiable, Equatable, Sendable {
    var id: String { photo.fileURL.absoluteString }

    let photo: CapturedPhoto
    let recipe: EditRecipe
}

protocol PostCaptureAnalyzing: Sendable {
    func analyzeCapturedPhoto(_ photo: CapturedPhoto) async -> PhotoGuidanceResult?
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
    private let diagnosticsCenter: DebugDiagnosticsCenter
    let saveDiagnosticsCenter: DebugDiagnosticsCenter
    private let cameraController: CameraSessionController
    private var postCaptureAnalyzer: PostCaptureAnalyzing?
    private var analysisService: LiveCameraAnalysisService?

    init(
        environment: AppEnvironment = .production,
        cameraController: CameraSessionController = CameraSessionController(),
        postCaptureAnalyzer: PostCaptureAnalyzing? = nil
    ) {
        self.environment = environment
        self.diagnosticsCenter = environment.diagnosticsCenter
        self.saveDiagnosticsCenter = environment.diagnosticsCenter
        self.cameraController = cameraController
        self.postCaptureAnalyzer = postCaptureAnalyzer
        self.cameraController.onAccessStateChange = { [weak self] state in
            self?.accessState = state
            Task {
                guard let self else { return }
                let status: DebugEvent.Status
                switch state {
                case .authorized:
                    status = .success
                case .denied, .restricted, .unavailable:
                    status = .failure
                case .notDetermined:
                    status = .info
                }

                await self.diagnosticsCenter.updateCameraAccessState(String(describing: state))
                await self.diagnosticsCenter.recordEvent(
                    subsystem: "camera",
                    name: "access_state_changed",
                    status: status,
                    details: ["state": String(describing: state)]
                )
            }
        }
        self.cameraController.onSessionEvent = { [weak self] name, details in
            Task {
                guard let self else { return }

                let status: DebugEvent.Status
                if details["error"] != nil || [
                    "access_denied",
                    "access_restricted",
                    "access_unavailable",
                    "capture_rejected",
                    "capture_failed",
                    "configure_failed"
                ].contains(name) {
                    status = .failure
                } else if [
                    "access_authorized",
                    "capture_completed",
                    "configure_completed"
                ].contains(name) {
                    status = .success
                } else {
                    status = .info
                }

                await self.diagnosticsCenter.updateCameraSessionState(details["state"] ?? name)
                await self.diagnosticsCenter.recordEvent(
                    subsystem: "camera",
                    name: name,
                    status: status,
                    details: details
                )

                if let photoURL = details["photoURL"] {
                    await self.diagnosticsCenter.updateCaptureURL(photoURL)
                }

                if let error = details["error"] {
                    await self.diagnosticsCenter.updateLatestError(error)
                }
            }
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
        Task {
            await diagnosticsCenter.recordEvent(
                subsystem: "camera",
                name: "capture_requested",
                status: .info,
                details: [:]
            )
        }
        cameraController.capturePhoto { [weak self] result in
            Task { @MainActor in
                if case let .success(photo) = result {
                    self?.capturedPhoto = photo
                }
                if case let .failure(error) = result {
                    await self?.diagnosticsCenter.updateLatestError(error.localizedDescription)
                }
            }
        }
    }

    func clearCapturedPhoto() {
        capturedPhoto = nil
    }

    func buildEditorSession(for photo: CapturedPhoto) async -> EditorSession {
        let fallbackGuidance = lastGuidance
        let guidance = await postCaptureAnalyzer?.analyzeCapturedPhoto(photo) ?? fallbackGuidance
        return Self.makeEditorSession(for: photo, guidance: guidance)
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
        Task {
            await diagnosticsCenter.updateLatestGuidance(guidance)
            await diagnosticsCenter.recordEvent(
                subsystem: "guidance",
                name: "guidance_published",
                status: .success,
                details: [
                    "sceneType": guidance.sceneType,
                    "lutID": guidance.lutID
                ]
            )
        }
    }

    static func makeEditorSession(for photo: CapturedPhoto, guidance: PhotoGuidanceResult?) -> EditorSession {
        let recipe = guidance.map(PostCaptureAnalysisPipeline.makeRecipe) ?? EditRecipe(
            lutID: "neutral_clean",
            lutStrength: 0.65,
            exposureDelta: 0,
            temperatureDelta: 0,
            tintDelta: 0,
            highlightsDelta: 0,
            shadowsDelta: 0,
            cropRect: CGRect(x: 0, y: 0, width: 1, height: 1)
        )

        return EditorSession(photo: photo, recipe: recipe)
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
            subjectDetector: VisionSubjectDetector(),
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
        if postCaptureAnalyzer == nil {
            postCaptureAnalyzer = service
        }
        cameraController.onVideoFrame = { [weak service] sampleBuffer in
            service?.handle(sampleBuffer: sampleBuffer, orientation: .portrait)
        }
        service.onGuidance = { [weak self] guidance in
            self?.publishGuidance(guidance)
        }
        modelStatus = .available
    }
}
