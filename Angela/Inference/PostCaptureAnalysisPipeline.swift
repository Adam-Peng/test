import CoreGraphics
import Foundation

struct PostCaptureAnalysisPipeline: Sendable {
    static func makeInput(
        photo: CapturedPhoto,
        imageSize: CGSize,
        metrics: FrameMetrics,
        analysisImageURL: URL? = nil,
        subjectCandidates: [CandidateRect] = []
    ) -> FrameAnalysisInput {
        FrameAnalysisInput(
            frameID: UUID(),
            timestamp: photo.createdAt,
            orientation: .portrait,
            mode: .postCapture,
            imageFileURL: analysisImageURL ?? photo.fileURL,
            imageSize: imageSize,
            subjectCandidates: subjectCandidates,
            cropCandidates: makeCropCandidates(from: subjectCandidates),
            metrics: metrics,
            thermalCondition: ThermalCondition(processInfoState: ProcessInfo.processInfo.thermalState)
        )
    }

    static func makeCropCandidates(from subjectCandidates: [CandidateRect]) -> [CandidateRect] {
        let subjectDriven = subjectCandidates.prefix(2).map { subject in
            CandidateRect(
                rect: expandedNormalizedRect(for: subject.rect),
                source: "\(subject.source)_expanded"
            )
        }
        return deduplicated(subjectDriven + [CandidateRect(rect: CGRect(x: 0, y: 0, width: 1, height: 1), source: "center")])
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

    private static func expandedNormalizedRect(for rect: CGRect) -> CGRect {
        let expanded = rect.insetBy(dx: -rect.width * 0.12, dy: -rect.height * 0.12)
        let minX = max(0, expanded.minX)
        let minY = max(0, expanded.minY)
        let maxX = min(1, expanded.maxX)
        let maxY = min(1, expanded.maxY)
        return CGRect(x: minX, y: minY, width: max(0, maxX - minX), height: max(0, maxY - minY))
    }

    private static func deduplicated(_ candidates: [CandidateRect]) -> [CandidateRect] {
        var seen: Set<String> = []
        return candidates.filter { candidate in
            let key = "\(candidate.source)-\(candidate.rect.origin.x)-\(candidate.rect.origin.y)-\(candidate.rect.size.width)-\(candidate.rect.size.height)"
            return seen.insert(key).inserted
        }
    }
}
