import XCTest
@testable import Angela

@MainActor
final class DebugDashboardViewModelTests: XCTestCase {
    func testCopyReportReturnsCurrentSnapshotAndEvents() async {
        let center = DebugDiagnosticsCenter()
        await center.updateCameraAccessState("authorized")
        await center.updateLatestInferenceDiagnostics(
            InferenceDiagnostics(
                modelLoaded: true,
                imagePrepareMilliseconds: 10,
                inferenceMilliseconds: 20,
                generatedTokens: 30,
                errorCode: "invalidData"
            )
        )
        await center.updateLatestInferenceOutput("attempt1: not json")
        await center.recordEvent(
            subsystem: "camera",
            name: "capture_completed",
            status: .success,
            details: ["photoURL": "/tmp/capture.jpg"]
        )

        let viewModel = DebugDashboardViewModel(diagnosticsCenter: center)
        await viewModel.reload()

        XCTAssertFalse(viewModel.snapshotSections.isEmpty)
        XCTAssertTrue(viewModel.snapshotDescription.contains("latestCameraAccessState: authorized"))
        XCTAssertTrue(viewModel.snapshotDescription.contains("latestInferenceOutput: attempt1: not json"))
        XCTAssertTrue(viewModel.eventsDescription.contains("capture_completed"))
        XCTAssertTrue(viewModel.eventsDescription.contains("/tmp/capture.jpg"))
        XCTAssertTrue(viewModel.copyableReport.contains("## Events"))
    }
}
