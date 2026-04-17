import XCTest
@testable import Angela

final class DebugDiagnosticsCenterTests: XCTestCase {
    func testReportIncludesSnapshotAndRecentEvents() async {
        let center = DebugDiagnosticsCenter(maxEvents: 3, now: {
            Date(timeIntervalSinceReferenceDate: 100)
        })

        await center.recordAppLaunched(
            appVersion: "1.0",
            buildNumber: "1",
            systemVersion: "26.3.1",
            deviceModel: "iPhone17,1"
        )
        await center.updateRuntimeConfig(.v1)
        await center.updateCameraAccessState("authorized")
        await center.updateCameraSessionState("running")
        await center.updateLatestMetrics(
            averageLuma: 0.31,
            highlightRatio: 0.14,
            shadowRatio: 0.22,
            contrastScore: 0.48,
            rollDegrees: 1.5,
            histogram16: Array(repeating: 0.0625, count: 16)
        )
        await center.updateLatestInferenceDiagnostics(
            InferenceDiagnostics(
                modelLoaded: true,
                imagePrepareMilliseconds: 14,
                inferenceMilliseconds: 177,
                generatedTokens: 92,
                errorCode: nil
            )
        )
        await center.updateLatestGuidance(
            PhotoGuidanceResult(
                schemaVersion: 1,
                sceneType: "backlit",
                subjectBBox: CGRect(x: 0.2, y: 0.2, width: 0.4, height: 0.4),
                exposureEVSuggestion: 0.4,
                whiteBalanceShift: .warmer,
                cropRect: CGRect(x: 0, y: 0, width: 1, height: 1),
                lutID: "warm_indoor",
                suggestions: [
                    GuidanceSuggestion(category: .exposure, title: "Lower exposure", reason: "Protect highlights", confidence: 0.9)
                ],
                confidence: 0.87
            )
        )
        await center.recordEvent(
            subsystem: "save",
            name: "render_completed",
            status: .success,
            details: ["outputURL": "/tmp/rendered.jpg"]
        )

        let report = await center.makeReport()

        XCTAssertTrue(report.contains("## Session"))
        XCTAssertTrue(report.contains("## Runtime Config"))
        XCTAssertTrue(report.contains("liveAnalysisFPS"))
        XCTAssertTrue(report.contains("## Camera State"))
        XCTAssertTrue(report.contains("## Latest Guidance"))
        XCTAssertTrue(report.contains("## Latest Inference Diagnostics"))
        XCTAssertTrue(report.contains("warm_indoor"))
        XCTAssertTrue(report.contains("0.0625,0.0625"))
        XCTAssertTrue(report.contains("/tmp/rendered.jpg"))
        XCTAssertTrue(report.contains("render_completed"))
    }

    func testClearSessionLogPreservesSnapshotAndCapsEvents() async {
        let center = DebugDiagnosticsCenter(maxEvents: 2, now: {
            Date(timeIntervalSinceReferenceDate: 200)
        })

        await center.updateThermalState(.serious, lowPowerMode: true)
        await center.recordEvent(subsystem: "camera", name: "event_1", status: .success, details: [:])
        await center.recordEvent(subsystem: "camera", name: "event_2", status: .success, details: [:])
        await center.recordEvent(subsystem: "camera", name: "event_3", status: .success, details: [:])

        let eventsBeforeClear = await center.eventsSnapshot()
        XCTAssertEqual(eventsBeforeClear.count, 2)
        XCTAssertEqual(eventsBeforeClear.map(\.name), ["event_2", "event_3"])

        await center.clearSessionLog()

        let eventsAfterClear = await center.eventsSnapshot()
        let snapshot = await center.snapshotValue()
        XCTAssertTrue(eventsAfterClear.isEmpty)
        XCTAssertEqual(snapshot.thermalState, "serious")
        XCTAssertEqual(snapshot.lowPowerMode, true)
    }
}
