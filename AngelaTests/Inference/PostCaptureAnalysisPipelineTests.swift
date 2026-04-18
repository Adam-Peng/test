import CoreGraphics
import XCTest
@testable import Angela

final class PostCaptureAnalysisPipelineTests: XCTestCase {
    func testMapsGuidanceToEditRecipe() {
        let guidance = PhotoGuidanceResult(
            schemaVersion: 1,
            sceneType: "landscape",
            subjectBBox: CGRect(x: 0, y: 0, width: 1, height: 1),
            exposureEVSuggestion: 0.4,
            whiteBalanceShift: .warmer,
            cropRect: CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.8),
            lutID: "landscape_vivid",
            suggestions: [],
            confidence: 0.8
        )

        let recipe = PostCaptureAnalysisPipeline.makeRecipe(from: guidance)

        XCTAssertEqual(recipe.lutID, "landscape_vivid")
        XCTAssertEqual(recipe.exposureDelta, 0.4)
        XCTAssertEqual(recipe.temperatureDelta, 0.35)
        XCTAssertEqual(recipe.cropRect.width, 0.8)
    }

    func testMakesPostCaptureFrameInput() {
        let photo = CapturedPhoto(
            fileURL: URL(fileURLWithPath: "/tmp/capture.jpg"),
            createdAt: Date(timeIntervalSince1970: 10)
        )
        let metrics = FrameMetrics(
            averageLuma: 0.4,
            highlightRatio: 0.1,
            shadowRatio: 0.2,
            contrastScore: 0.3,
            rollDegrees: 0,
            histogram16: Array(repeating: 0.0625, count: 16)
        )

        let input = PostCaptureAnalysisPipeline.makeInput(photo: photo, imageSize: CGSize(width: 1024, height: 768), metrics: metrics)

        XCTAssertEqual(input.mode, .postCapture)
        XCTAssertEqual(input.imageFileURL, photo.fileURL)
        XCTAssertEqual(input.imageSize.width, 1024)
    }

    func testMakesSubjectLedCropCandidatesForPostCaptureInput() {
        let photo = CapturedPhoto(
            fileURL: URL(fileURLWithPath: "/tmp/capture.jpg"),
            createdAt: Date(timeIntervalSince1970: 10)
        )
        let metrics = FrameMetrics(
            averageLuma: 0.4,
            highlightRatio: 0.1,
            shadowRatio: 0.2,
            contrastScore: 0.3,
            rollDegrees: 0,
            histogram16: Array(repeating: 0.0625, count: 16)
        )
        let subject = CandidateRect(
            rect: CGRect(x: 0.25, y: 0.2, width: 0.4, height: 0.5),
            source: "saliency"
        )

        let input = PostCaptureAnalysisPipeline.makeInput(
            photo: photo,
            imageSize: CGSize(width: 1024, height: 768),
            metrics: metrics,
            subjectCandidates: [subject]
        )

        XCTAssertEqual(input.subjectCandidates, [subject])
        XCTAssertEqual(input.cropCandidates.count, 2)
        XCTAssertEqual(input.cropCandidates.first?.source, "saliency_expanded")
        XCTAssertEqual(input.cropCandidates.last?.source, "center")
        XCTAssertGreaterThan(input.cropCandidates[0].rect.width, subject.rect.width)
        XCTAssertGreaterThan(input.cropCandidates[0].rect.height, subject.rect.height)
    }
}
