import CoreGraphics
import Foundation

struct PostCaptureAnalysisPipeline: Sendable {
    static func makeInput(photo: CapturedPhoto, imageSize: CGSize, metrics: FrameMetrics) -> FrameAnalysisInput {
        FrameAnalysisInput(
            frameID: UUID(),
            timestamp: photo.createdAt,
            orientation: .portrait,
            mode: .postCapture,
            imageFileURL: photo.fileURL,
            imageSize: imageSize,
            subjectCandidates: [],
            cropCandidates: [CandidateRect(rect: CGRect(x: 0, y: 0, width: 1, height: 1), source: "center")],
            metrics: metrics,
            thermalCondition: ThermalCondition(processInfoState: ProcessInfo.processInfo.thermalState)
        )
    }

    static func makeRecipe(from guidance: PhotoGuidanceResult) -> EditRecipe {
        let temperature: Double
        switch guidance.whiteBalanceShift {
        case .cooler:
            temperature = -0.35
        case .neutral:
            temperature = 0.0
        case .warmer:
            temperature = 0.35
        }

        return EditRecipe(
            lutID: guidance.lutID,
            lutStrength: 0.65,
            exposureDelta: min(max(guidance.exposureEVSuggestion, -1.0), 1.0),
            temperatureDelta: temperature,
            tintDelta: 0.0,
            highlightsDelta: guidance.sceneType == "backlit" ? -0.2 : 0.0,
            shadowsDelta: guidance.sceneType == "backlit" ? 0.35 : 0.0,
            cropRect: guidance.cropRect
        )
    }
}
