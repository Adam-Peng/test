import XCTest
@testable import Angela

@MainActor
final class CameraViewModelTests: XCTestCase {
    func testInitialStateShowsModelLoadingUntilResolved() {
        let viewModel = CameraViewModel(environment: .testing(bundle: Bundle(for: CameraViewModelTests.self)))

        XCTAssertEqual(viewModel.modelStatus, .checking)
        XCTAssertTrue(viewModel.visibleSuggestions.isEmpty)
        XCTAssertEqual(viewModel.cameraPosition, .back)
    }

    func testMakeEditorSessionUsesGuidanceRecipe() {
        let photo = CapturedPhoto(fileURL: URL(fileURLWithPath: "/tmp/capture.jpg"), createdAt: Date(timeIntervalSinceReferenceDate: 10))
        let guidance = PhotoGuidanceResult(
            schemaVersion: 1,
            sceneType: "backlit",
            subjectBBox: CGRect(x: 0.2, y: 0.2, width: 0.4, height: 0.4),
            exposureEVSuggestion: 0.4,
            whiteBalanceShift: .warmer,
            cropRect: CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.8),
            lutID: "warm_indoor",
            suggestions: [],
            confidence: 0.8
        )

        let session = CameraViewModel.makeEditorSession(for: photo, guidance: guidance)

        XCTAssertEqual(session.photo, photo)
        XCTAssertEqual(session.recipe, PostCaptureAnalysisPipeline.makeRecipe(from: guidance))
    }

    func testMakeEditorSessionFallsBackToNeutralRecipeWithoutGuidance() {
        let photo = CapturedPhoto(fileURL: URL(fileURLWithPath: "/tmp/capture.jpg"), createdAt: Date(timeIntervalSinceReferenceDate: 10))

        let session = CameraViewModel.makeEditorSession(for: photo, guidance: nil)

        XCTAssertEqual(session.photo, photo)
        XCTAssertEqual(session.recipe.lutID, "neutral_clean")
        XCTAssertEqual(session.recipe.exposureDelta, 0)
        XCTAssertEqual(session.recipe.temperatureDelta, 0)
        XCTAssertEqual(session.recipe.cropRect, CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    func testPublishGuidanceUpdatesDiagnosticsSnapshot() async {
        let diagnostics = DebugDiagnosticsCenter()
        let environment = AppEnvironment(
            runtimeConfig: .v1,
            lutRegistry: .v1,
            modelArtifactResolver: ModelArtifactResolver(bundle: Bundle(for: CameraViewModelTests.self)),
            diagnosticsCenter: diagnostics
        )
        let viewModel = CameraViewModel(environment: environment)
        let guidance = PhotoGuidanceResult(
            schemaVersion: 1,
            sceneType: "night",
            subjectBBox: CGRect(x: 0, y: 0, width: 1, height: 1),
            exposureEVSuggestion: 0.1,
            whiteBalanceShift: .cooler,
            cropRect: CGRect(x: 0, y: 0, width: 1, height: 1),
            lutID: "night_clean",
            suggestions: [],
            confidence: 0.7
        )

        viewModel.publishGuidance(guidance)

        var snapshot = await diagnostics.snapshotValue()
        for _ in 0..<10 where snapshot.latestGuidanceSummary["sceneType"] == nil {
            await Task.yield()
            snapshot = await diagnostics.snapshotValue()
        }

        XCTAssertEqual(snapshot.latestGuidanceSummary["sceneType"], "night")
        XCTAssertEqual(snapshot.latestGuidanceSummary["lutID"], "night_clean")
    }

    func testPublishGuidancePublishesTopThreeSuggestionsInConfidenceOrder() {
        let viewModel = CameraViewModel(environment: .testing(bundle: Bundle(for: CameraViewModelTests.self)))
        let guidance = PhotoGuidanceResult(
            schemaVersion: 1,
            sceneType: "portrait",
            subjectBBox: .zero,
            exposureEVSuggestion: 0,
            whiteBalanceShift: .neutral,
            cropRect: CGRect(x: 0, y: 0, width: 1, height: 1),
            lutID: "neutral_clean",
            suggestions: [
                GuidanceSuggestion(category: .style, title: "A", reason: "A", confidence: 0.1),
                GuidanceSuggestion(category: .style, title: "B", reason: "B", confidence: 0.9),
                GuidanceSuggestion(category: .style, title: "C", reason: "C", confidence: 0.4),
                GuidanceSuggestion(category: .style, title: "D", reason: "D", confidence: 0.7)
            ],
            confidence: 0.9
        )

        viewModel.publishGuidance(guidance)

        XCTAssertEqual(viewModel.visibleSuggestions.map(\.title), ["B", "D", "C"])
    }

    func testBuildEditorSessionPrefersCapturedPhotoGuidance() async {
        let photo = CapturedPhoto(fileURL: URL(fileURLWithPath: "/tmp/capture.jpg"), createdAt: Date(timeIntervalSinceReferenceDate: 10))
        let liveGuidance = PhotoGuidanceResult(
            schemaVersion: 1,
            sceneType: "portrait",
            subjectBBox: CGRect(x: 0.2, y: 0.2, width: 0.5, height: 0.5),
            exposureEVSuggestion: 0.1,
            whiteBalanceShift: .neutral,
            cropRect: CGRect(x: 0.05, y: 0.05, width: 0.9, height: 0.9),
            lutID: "neutral_clean",
            suggestions: [],
            confidence: 0.5
        )
        let captureGuidance = PhotoGuidanceResult(
            schemaVersion: 1,
            sceneType: "backlit",
            subjectBBox: CGRect(x: 0.2, y: 0.2, width: 0.4, height: 0.4),
            exposureEVSuggestion: 0.4,
            whiteBalanceShift: .warmer,
            cropRect: CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.8),
            lutID: "warm_indoor",
            suggestions: [],
            confidence: 0.8
        )
        let viewModel = CameraViewModel(
            environment: .testing(bundle: Bundle(for: CameraViewModelTests.self)),
            postCaptureAnalyzer: StubPostCaptureAnalyzer(guidance: captureGuidance)
        )
        viewModel.publishGuidance(liveGuidance)

        let session = await viewModel.buildEditorSession(for: photo)

        XCTAssertEqual(session.photo, photo)
        XCTAssertEqual(session.recipe, PostCaptureAnalysisPipeline.makeRecipe(from: captureGuidance))
    }
}

private struct StubPostCaptureAnalyzer: PostCaptureAnalyzing {
    let guidance: PhotoGuidanceResult?

    func analyzeCapturedPhoto(_ photo: CapturedPhoto) async -> PhotoGuidanceResult? {
        guidance
    }
}
