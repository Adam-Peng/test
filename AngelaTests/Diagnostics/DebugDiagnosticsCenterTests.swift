import XCTest
@testable import Angela

final class DebugDiagnosticsCenterTests: XCTestCase {
    func testBootstrapSeedsSessionMetadataAndRuntimeConfig() async {
        let center = DebugDiagnosticsCenter()
        let environment = AppEnvironment(
            runtimeConfig: .v1,
            lutRegistry: .v1,
            modelArtifactResolver: ModelArtifactResolver(bundle: Bundle(for: DebugDiagnosticsCenterTests.self)),
            diagnosticsCenter: center
        )

        await DiagnosticsBootstrapper.bootstrap(
            environment: environment,
            appVersion: "1.2.3",
            buildNumber: "45",
            systemVersion: "26.3.1",
            deviceModel: "iPhone17,1"
        )

        let snapshot = await center.snapshotValue()

        XCTAssertEqual(snapshot.appVersion, "1.2.3")
        XCTAssertEqual(snapshot.buildNumber, "45")
        XCTAssertEqual(snapshot.systemVersion, "26.3.1")
        XCTAssertEqual(snapshot.deviceModel, "iPhone17,1")
        XCTAssertEqual(snapshot.runtimeConfigSummary["liveAnalysisFPS"], "1.0")
    }

    func testFrameReceivedUpdatesSnapshotWithoutAddingAnEvent() async {
        let center = DebugDiagnosticsCenter(now: {
            Date(timeIntervalSinceReferenceDate: 400)
        })

        await center.updateFrameReceived(timestamp: Date(timeIntervalSinceReferenceDate: 401))

        let snapshot = await center.snapshotValue()
        let events = await center.eventsSnapshot()

        XCTAssertEqual(snapshot.lastFrameReceivedAt, Date(timeIntervalSinceReferenceDate: 401))
        XCTAssertTrue(events.isEmpty)
    }

    func testReportIncludesStructuredSnapshotAndRecentEvents() async {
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
        await center.updateThermalState(.serious, lowPowerMode: true)
        await center.updateCameraAccessState("authorized")
        await center.updateCameraSessionState("running")
        await center.updateFrameReceived(timestamp: Date(timeIntervalSinceReferenceDate: 101))
        await center.updateFrameAccepted(timestamp: Date(timeIntervalSinceReferenceDate: 101))
        await center.updateFrameDrop(timestamp: Date(timeIntervalSinceReferenceDate: 102), reason: "thermal_throttle")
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
        await center.updateLatestInferenceOutput("attempt1: {\"schema_version\":1}")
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
        await center.updateCaptureURL("/tmp/rendered.jpg")
        await center.updateEditorState("editing")
        await center.updateLatestRecipeSummary([
            "lutID": "warm_indoor",
            "crop": "1,1,1,1"
        ])
        await center.updateLatestSaveSummary([
            "outputURL": "/tmp/rendered.jpg",
            "state": "saved"
        ])
        await center.updateLatestError("render pipeline unavailable")
        await center.recordEvent(
            subsystem: "save",
            name: "render_completed",
            status: .success,
            details: ["outputURL": "/tmp/rendered.jpg"],
            durationMilliseconds: 241,
            timestamp: Date(timeIntervalSinceReferenceDate: 103)
        )

        let snapshot = await center.snapshotValue()
        XCTAssertEqual(snapshot.sessionStartedAt, Date(timeIntervalSinceReferenceDate: 100))
        XCTAssertEqual(snapshot.appVersion, "1.0")
        XCTAssertEqual(snapshot.buildNumber, "1")
        XCTAssertEqual(snapshot.systemVersion, "26.3.1")
        XCTAssertEqual(snapshot.deviceModel, "iPhone17,1")
        XCTAssertEqual(snapshot.thermalState, "serious")
        XCTAssertEqual(snapshot.lowPowerMode, true)
        XCTAssertEqual(snapshot.runtimeConfigSummary["liveAnalysisFPS"], "1.0")
        XCTAssertEqual(snapshot.latestCameraAccessState, "authorized")
        XCTAssertEqual(snapshot.latestCameraSessionState, "running")
        XCTAssertEqual(snapshot.lastFrameReceivedAt, Date(timeIntervalSinceReferenceDate: 101))
        XCTAssertEqual(snapshot.lastFrameProcessedAt, Date(timeIntervalSinceReferenceDate: 101))
        XCTAssertEqual(snapshot.lastFrameDroppedAt, Date(timeIntervalSinceReferenceDate: 102))
        XCTAssertEqual(snapshot.lastThrottleReason, "thermal_throttle")
        XCTAssertEqual(snapshot.latestMetricsSummary["averageLuma"], "0.31")
        let expectedHistogramValues: [String] = Array(repeating: 0.0625 as Double, count: 16).map { String($0) }
        let expectedHistogramCSV: String = expectedHistogramValues.joined(separator: ",")
        XCTAssertEqual(snapshot.latestHistogramCSV, expectedHistogramCSV)
        XCTAssertEqual(snapshot.latestInferenceDiagnostics?.generatedTokens, 92)
        XCTAssertEqual(snapshot.latestInferenceOutput, "attempt1: {\"schema_version\":1}")
        XCTAssertEqual(snapshot.latestGuidanceSummary["lutID"], "warm_indoor")
        XCTAssertEqual(snapshot.latestCaptureURL, "/tmp/rendered.jpg")
        XCTAssertEqual(snapshot.latestEditorState, "editing")
        XCTAssertEqual(snapshot.latestRecipeSummary["lutID"], "warm_indoor")
        XCTAssertEqual(snapshot.latestSaveSummary["state"], "saved")
        XCTAssertEqual(snapshot.latestErrorDescription, "render pipeline unavailable")

        let events = await center.eventsSnapshot()
        XCTAssertEqual(events.count, 3)
        XCTAssertEqual(events[0].timestamp, Date(timeIntervalSinceReferenceDate: 101))
        XCTAssertEqual(events[0].status, .info)
        XCTAssertEqual(events[1].timestamp, Date(timeIntervalSinceReferenceDate: 102))
        XCTAssertEqual(events[1].status, .failure)
        XCTAssertEqual(events[2].timestamp, Date(timeIntervalSinceReferenceDate: 103))
        XCTAssertEqual(events[2].durationMilliseconds, 241)
        XCTAssertEqual(events[2].name, "render_completed")
        XCTAssertEqual(events[2].details["outputURL"], "/tmp/rendered.jpg")

        let report = await center.makeReport()

        XCTAssertTrue(report.contains("## Session"))
        XCTAssertTrue(report.contains("sessionStartedAt"))
        XCTAssertTrue(report.contains("appVersion: 1.0"))
        XCTAssertTrue(report.contains("buildNumber: 1"))
        XCTAssertTrue(report.contains("systemVersion: 26.3.1"))
        XCTAssertTrue(report.contains("deviceModel: iPhone17,1"))
        XCTAssertTrue(report.contains("## Runtime Config"))
        XCTAssertTrue(report.contains("liveAnalysisFPS"))
        XCTAssertTrue(report.contains("## Device State"))
        XCTAssertTrue(report.contains("thermalState: serious"))
        XCTAssertTrue(report.contains("lowPowerMode: true"))
        XCTAssertTrue(report.contains("## Camera State"))
        XCTAssertTrue(report.contains("latestCameraAccessState: authorized"))
        XCTAssertTrue(report.contains("latestCameraSessionState: running"))
        XCTAssertTrue(report.contains("## Latest Metrics"))
        XCTAssertTrue(report.contains("averageLuma: 0.31"))
        XCTAssertTrue(report.contains("latestHistogramCSV:"))
        XCTAssertTrue(report.contains("0.0625,0.0625"))
        XCTAssertTrue(report.contains("## Latest Inference Diagnostics"))
        XCTAssertTrue(report.contains("generatedTokens: 92"))
        XCTAssertTrue(report.contains("latestInferenceOutput: attempt1: {\"schema_version\":1}"))
        XCTAssertTrue(report.contains("## Latest Guidance"))
        XCTAssertTrue(report.contains("warm_indoor"))
        XCTAssertTrue(report.contains("## Capture And Save State"))
        XCTAssertTrue(report.contains("latestCaptureURL: /tmp/rendered.jpg"))
        XCTAssertTrue(report.contains("latestEditorState: editing"))
        XCTAssertTrue(report.contains("state: saved"))
        XCTAssertTrue(report.contains("render pipeline unavailable"))
        XCTAssertTrue(report.contains("## Event Summary"))
        XCTAssertTrue(report.contains("frame/frame_dropped/failure reason=thermal_throttle: 1"))
        XCTAssertTrue(report.contains("## Events"))
        XCTAssertTrue(report.contains("/tmp/rendered.jpg"))
        XCTAssertTrue(report.contains("render_completed"))
        XCTAssertTrue(report.contains("timestamp: 103 | subsystem: save | name: render_completed | status: success | durationMilliseconds: 241 | details: outputURL=/tmp/rendered.jpg"))
    }

    func testClearSessionLogPreservesSnapshotAndCapsEvents() async {
        let center = DebugDiagnosticsCenter(maxEvents: 2, now: {
            Date(timeIntervalSinceReferenceDate: 200)
        })

        await center.updateThermalState(.serious, lowPowerMode: true)
        await center.recordEvent(subsystem: "camera", name: "event_1", status: .success, details: [:], timestamp: Date(timeIntervalSinceReferenceDate: 201))
        await center.recordEvent(subsystem: "camera", name: "event_2", status: .success, details: [:], timestamp: Date(timeIntervalSinceReferenceDate: 202))
        await center.recordEvent(subsystem: "camera", name: "event_3", status: .success, details: [:], timestamp: Date(timeIntervalSinceReferenceDate: 203))

        let eventsBeforeClear = await center.eventsSnapshot()
        XCTAssertEqual(eventsBeforeClear.count, 2)
        XCTAssertEqual(eventsBeforeClear.map(\.name), ["event_2", "event_3"])
        XCTAssertEqual(eventsBeforeClear.map(\.timestamp), [
            Date(timeIntervalSinceReferenceDate: 202),
            Date(timeIntervalSinceReferenceDate: 203)
        ])

        await center.clearSessionLog()

        let eventsAfterClear = await center.eventsSnapshot()
        let snapshot = await center.snapshotValue()
        XCTAssertTrue(eventsAfterClear.isEmpty)
        XCTAssertEqual(snapshot.thermalState, "serious")
        XCTAssertEqual(snapshot.lowPowerMode, true)
    }

    func testInvalidHistogramCountIsMarkedExplicitly() async {
        let center = DebugDiagnosticsCenter(now: {
            Date(timeIntervalSinceReferenceDate: 300)
        })

        await center.updateLatestMetrics(
            averageLuma: 0.5,
            highlightRatio: 0.1,
            shadowRatio: 0.2,
            contrastScore: 0.3,
            rollDegrees: 0.4,
            histogram16: Array(repeating: 1.0, count: 15)
        )

        let snapshot = await center.snapshotValue()
        XCTAssertEqual(snapshot.latestHistogramCSV, "<invalid-count:15>")

        let report = await center.makeReport()
        XCTAssertTrue(report.contains("latestHistogramCSV: <invalid-count:15>"))
    }

    func testFrameReceivedSnapshotAdvancesWithoutAcceptance() async {
        let center = DebugDiagnosticsCenter(now: {
            Date(timeIntervalSinceReferenceDate: 400)
        })

        let receivedAt = Date(timeIntervalSinceReferenceDate: 401)
        let droppedAt = Date(timeIntervalSinceReferenceDate: 402)

        await center.updateFrameReceived(timestamp: receivedAt)
        await center.updateFrameDrop(timestamp: droppedAt, reason: "intervalTooShort")

        let snapshot = await center.snapshotValue()
        XCTAssertEqual(snapshot.lastFrameReceivedAt, receivedAt)
        XCTAssertEqual(snapshot.lastFrameDroppedAt, droppedAt)
        XCTAssertEqual(snapshot.lastThrottleReason, "intervalTooShort")

        let events = await center.eventsSnapshot()
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events[0].name, "frame_dropped")
        XCTAssertEqual(events[0].timestamp, droppedAt)
    }

    func testFrameTimestampsDoNotRegressWhenOlderWorkFinishesLater() async {
        let center = DebugDiagnosticsCenter(now: {
            Date(timeIntervalSinceReferenceDate: 500)
        })

        await center.updateFrameReceived(timestamp: Date(timeIntervalSinceReferenceDate: 502))
        await center.updateFrameReceived(timestamp: Date(timeIntervalSinceReferenceDate: 501))
        await center.updateFrameAccepted(timestamp: Date(timeIntervalSinceReferenceDate: 503))
        await center.updateFrameAccepted(timestamp: Date(timeIntervalSinceReferenceDate: 502))
        await center.updateFrameDrop(timestamp: Date(timeIntervalSinceReferenceDate: 504), reason: "newer")
        await center.updateFrameDrop(timestamp: Date(timeIntervalSinceReferenceDate: 503), reason: "older")

        let snapshot = await center.snapshotValue()
        XCTAssertEqual(snapshot.lastFrameReceivedAt, Date(timeIntervalSinceReferenceDate: 502))
        XCTAssertEqual(snapshot.lastFrameProcessedAt, Date(timeIntervalSinceReferenceDate: 503))
        XCTAssertEqual(snapshot.lastFrameDroppedAt, Date(timeIntervalSinceReferenceDate: 504))
        XCTAssertEqual(snapshot.lastThrottleReason, "newer")
    }

    func testFrameSnapshotUpdatesCanSkipEventRecording() async {
        let center = DebugDiagnosticsCenter(now: {
            Date(timeIntervalSinceReferenceDate: 600)
        })

        await center.updateFrameAccepted(
            timestamp: Date(timeIntervalSinceReferenceDate: 601),
            recordEvent: false
        )
        await center.updateFrameDrop(
            timestamp: Date(timeIntervalSinceReferenceDate: 602),
            reason: "intervalTooShort",
            recordEvent: false
        )

        let snapshot = await center.snapshotValue()
        let events = await center.eventsSnapshot()

        XCTAssertEqual(snapshot.lastFrameProcessedAt, Date(timeIntervalSinceReferenceDate: 601))
        XCTAssertEqual(snapshot.lastFrameDroppedAt, Date(timeIntervalSinceReferenceDate: 602))
        XCTAssertEqual(snapshot.lastThrottleReason, "intervalTooShort")
        XCTAssertTrue(events.isEmpty)
    }
}
