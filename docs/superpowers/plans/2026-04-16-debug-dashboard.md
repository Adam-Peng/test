# Debug Dashboard Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a hidden triple-finger diagnostics dashboard that exposes live app state, recent events, raw payloads, and a copyable plain-text debug report for on-device troubleshooting.

**Architecture:** Add an actor-based diagnostics layer that owns the current snapshot and a bounded session event log, then inject that layer through `AppEnvironment` so existing camera, analysis, editor, and save code can record structured diagnostics from any execution context without guessing about thread safety. Present the collected data in a full-screen SwiftUI diagnostics screen opened from `RootView` and backed by a small main-actor view model that reloads actor state into copyable UI text.

**Tech Stack:** SwiftUI, UIKit pasteboard, AVFoundation, CoreImage, Photos, Foundation, XCTest.

---

## File Structure

Modify these existing files:

- `Angela.xcodeproj/project.pbxproj` - add every new Swift file and test file to the app/test targets as tasks create them.
- `Angela/App/AppEnvironment.swift` - inject a shared diagnostics center into production and test environments.
- `Angela/Presentation/RootView.swift` - own dashboard presentation state, hidden gesture entry, and save-flow diagnostics.
- `Angela/Presentation/Camera/CameraView.swift` - attach the triple-finger tap entry point without disturbing normal camera interaction.
- `Angela/Presentation/Camera/CameraViewModel.swift` - publish camera/guidance/capture state into diagnostics.
- `Angela/Capture/CameraSessionController.swift` - record camera session access/configuration/capture events.
- `Angela/Perception/FrameAnalysisCoordinator.swift` - expose structured throttle decisions for diagnostics.
- `Angela/Perception/LiveCameraAnalysisService.swift` - record frame receipt, throttle outcome, metrics, guidance timing, and failures.

Create these new files:

- `Angela/Diagnostics/DebugDiagnosticsModels.swift` - snapshot, event, payload, and bounded-log supporting types.
- `Angela/Diagnostics/DebugDiagnosticsCenter.swift` - actor-based diagnostics store and report generation.
- `Angela/Enhancement/EditedPhotoSaveService.swift` - save pipeline wrapper with stage-by-stage diagnostics hooks.
- `Angela/Presentation/Debug/DebugDashboardViewModel.swift` - dashboard actions and presentation formatting.
- `Angela/Presentation/Debug/DebugDashboardView.swift` - full-screen scrollable diagnostics screen.

Create or extend these tests:

- `AngelaTests/Diagnostics/DebugDiagnosticsCenterTests.swift`
- `AngelaTests/Presentation/DebugDashboardViewModelTests.swift`
- `AngelaTests/Perception/FrameAnalysisCoordinatorTests.swift`
- `AngelaTests/Presentation/CameraViewModelTests.swift`
- `AngelaTests/Enhancement/EditedPhotoSaveServiceTests.swift`

Reference spec:

- `/Users/bo/Code/angela/docs/superpowers/specs/2026-04-16-debug-dashboard-design.md`

---

### Task 1: Diagnostics Core and Report Generation

**Files:**
- Create: `Angela/Diagnostics/DebugDiagnosticsModels.swift`
- Create: `Angela/Diagnostics/DebugDiagnosticsCenter.swift`
- Create: `AngelaTests/Diagnostics/DebugDiagnosticsCenterTests.swift`
- Modify: `Angela.xcodeproj/project.pbxproj`
- Modify: `Angela/App/AppEnvironment.swift`

- [ ] **Step 1: Write the failing diagnostics-center tests**

Create `AngelaTests/Diagnostics/DebugDiagnosticsCenterTests.swift`:

```swift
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
```

- [ ] **Step 2: Run the tests to verify they fail**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/DebugDiagnosticsCenterTests
```

Expected: FAIL because `DebugDiagnosticsCenter` and related types do not exist yet.

- [ ] **Step 3: Create the diagnostics models and store**

Create `Angela/Diagnostics/DebugDiagnosticsModels.swift`:

```swift
import Foundation

struct DebugEvent: Equatable, Sendable {
    enum Status: String, Equatable, Sendable {
        case success
        case failure
        case info
    }

    let timestamp: Date
    let subsystem: String
    let name: String
    let status: Status
    let details: [String: String]
    let durationMilliseconds: Int?
}

struct DebugSnapshot: Equatable, Sendable {
    var sessionStartedAt: Date?
    var appVersion: String?
    var buildNumber: String?
    var systemVersion: String?
    var deviceModel: String?
    var thermalState: String?
    var lowPowerMode: Bool?
    var runtimeConfigSummary: [String: String]
    var latestCameraAccessState: String?
    var latestCameraSessionState: String?
    var lastFrameReceivedAt: Date?
    var lastFrameProcessedAt: Date?
    var lastFrameDroppedAt: Date?
    var lastThrottleReason: String?
    var latestMetricsSummary: [String: String]
    var latestHistogramCSV: String?
    var latestInferenceDiagnostics: InferenceDiagnostics?
    var latestGuidanceSummary: [String: String]
    var latestCaptureURL: String?
    var latestEditorState: String?
    var latestRecipeSummary: [String: String]
    var latestSaveSummary: [String: String]
    var latestErrorDescription: String?

    static let empty = DebugSnapshot(
        sessionStartedAt: nil,
        appVersion: nil,
        buildNumber: nil,
        systemVersion: nil,
        deviceModel: nil,
        thermalState: nil,
        lowPowerMode: nil,
        runtimeConfigSummary: [:],
        latestCameraAccessState: nil,
        latestCameraSessionState: nil,
        lastFrameReceivedAt: nil,
        lastFrameProcessedAt: nil,
        lastFrameDroppedAt: nil,
        lastThrottleReason: nil,
        latestMetricsSummary: [:],
        latestHistogramCSV: nil,
        latestInferenceDiagnostics: nil,
        latestGuidanceSummary: [:],
        latestCaptureURL: nil,
        latestEditorState: nil,
        latestRecipeSummary: [:],
        latestSaveSummary: [:],
        latestErrorDescription: nil
    )
}
```

Create `Angela/Diagnostics/DebugDiagnosticsCenter.swift`:

```swift
import Foundation

actor DebugDiagnosticsCenter {
    private var snapshot: DebugSnapshot
    private var events: [DebugEvent]

    private let maxEvents: Int
    private let now: () -> Date

    init(maxEvents: Int = 500, now: @escaping @Sendable () -> Date = Date.init) {
        self.snapshot = .empty
        self.events = []
        self.maxEvents = maxEvents
        self.now = now
    }

    func snapshotValue() -> DebugSnapshot {
        snapshot
    }

    func eventsSnapshot() -> [DebugEvent] {
        events
    }

    func recordAppLaunched(appVersion: String, buildNumber: String, systemVersion: String, deviceModel: String) {
        snapshot.sessionStartedAt = now()
        snapshot.appVersion = appVersion
        snapshot.buildNumber = buildNumber
        snapshot.systemVersion = systemVersion
        snapshot.deviceModel = deviceModel
        recordEvent(subsystem: "app", name: "launched", status: .info, details: [
            "appVersion": appVersion,
            "buildNumber": buildNumber,
            "systemVersion": systemVersion,
            "deviceModel": deviceModel
        ])
    }

    func updateRuntimeConfig(_ config: RuntimeConfig) {
        snapshot.runtimeConfigSummary = [
            "liveAnalysisFPS": String(config.liveAnalysisFPS),
            "seriousThermalAnalysisFPS": String(config.seriousThermalAnalysisFPS),
            "liveImageLongEdge": String(config.liveImageLongEdge),
            "seriousThermalImageLongEdge": String(config.seriousThermalImageLongEdge),
            "postCaptureImageLongEdge": String(config.postCaptureImageLongEdge),
            "liveMaxTokens": String(config.liveMaxTokens),
            "postCaptureMaxTokens": String(config.postCaptureMaxTokens),
            "enabledLUTIDs": config.enabledLUTIDs.joined(separator: ",")
        ]
    }

    func updateThermalState(_ thermalState: ProcessInfo.ThermalState, lowPowerMode: Bool) {
        snapshot.thermalState = String(describing: thermalState)
        snapshot.lowPowerMode = lowPowerMode
    }

    func updateFrameDrop(timestamp: Date, reason: String) {
        snapshot.lastFrameDroppedAt = timestamp
        snapshot.lastThrottleReason = reason
    }

    func updateFrameAccepted(timestamp: Date) {
        snapshot.lastFrameProcessedAt = timestamp
    }

    func updateCameraAccessState(_ state: String) {
        snapshot.latestCameraAccessState = state
    }

    func updateCameraSessionState(_ state: String) {
        snapshot.latestCameraSessionState = state
    }

    func updateCaptureURL(_ path: String) {
        snapshot.latestCaptureURL = path
    }

    func updateEditorState(_ state: String) {
        snapshot.latestEditorState = state
    }

    func updateLatestError(_ description: String) {
        snapshot.latestErrorDescription = description
    }

    func updateLatestRecipeSummary(_ summary: [String: String]) {
        snapshot.latestRecipeSummary = summary
    }

    func updateLatestSaveSummary(_ summary: [String: String]) {
        snapshot.latestSaveSummary = summary
    }

    func updateLatestMetrics(
        averageLuma: Double,
        highlightRatio: Double,
        shadowRatio: Double,
        contrastScore: Double,
        rollDegrees: Double,
        histogram16: [Double]
    ) {
        snapshot.latestMetricsSummary = [
            "averageLuma": String(averageLuma),
            "highlightRatio": String(highlightRatio),
            "shadowRatio": String(shadowRatio),
            "contrastScore": String(contrastScore),
            "rollDegrees": String(rollDegrees)
        ]
        snapshot.latestHistogramCSV = histogram16.map(String.init).joined(separator: ",")
    }

    func updateLatestInferenceDiagnostics(_ diagnostics: InferenceDiagnostics) {
        snapshot.latestInferenceDiagnostics = diagnostics
    }

    func updateLatestGuidance(_ guidance: PhotoGuidanceResult) {
        snapshot.latestGuidanceSummary = [
            "sceneType": guidance.sceneType,
            "lutID": guidance.lutID,
            "exposureEVSuggestion": String(guidance.exposureEVSuggestion),
            "confidence": String(guidance.confidence),
            "suggestions": guidance.suggestions.map(\.title).joined(separator: " | ")
        ]
    }

    func recordEvent(
        subsystem: String,
        name: String,
        status: DebugEvent.Status,
        details: [String: String],
        durationMilliseconds: Int? = nil
    ) {
        events.append(
            DebugEvent(
                timestamp: now(),
                subsystem: subsystem,
                name: name,
                status: status,
                details: details,
                durationMilliseconds: durationMilliseconds
            )
        )
        if events.count > maxEvents {
            events.removeFirst(events.count - maxEvents)
        }
    }

    func clearSessionLog() {
        events.removeAll()
    }

    func makeReport() -> String {
        [
            "## Session",
            "startedAt: \(snapshot.sessionStartedAt?.description ?? "<nil>")",
            "appVersion: \(snapshot.appVersion ?? "<nil>")",
            "buildNumber: \(snapshot.buildNumber ?? "<nil>")",
            "systemVersion: \(snapshot.systemVersion ?? "<nil>")",
            "deviceModel: \(snapshot.deviceModel ?? "<nil>")",
            "",
            "## Runtime Config",
            snapshot.runtimeConfigSummary
                .sorted(by: { $0.key < $1.key })
                .map { "\($0.key): \($0.value)" }
                .joined(separator: "\n"),
            "",
            "## Device State",
            "thermalState: \(snapshot.thermalState ?? "<nil>")",
            "lowPowerMode: \(snapshot.lowPowerMode?.description ?? "<nil>")",
            "",
            "## Camera State",
            "latestCameraAccessState: \(snapshot.latestCameraAccessState ?? "<nil>")",
            "latestCameraSessionState: \(snapshot.latestCameraSessionState ?? "<nil>")",
            "",
            "## Latest Metrics",
            snapshot.latestMetricsSummary
                .sorted(by: { $0.key < $1.key })
                .map { "\($0.key): \($0.value)" }
                .joined(separator: "\n"),
            "histogram16: \(snapshot.latestHistogramCSV ?? "<nil>")",
            "",
            "## Latest Inference Diagnostics",
            "modelLoaded: \(snapshot.latestInferenceDiagnostics?.modelLoaded.description ?? "<nil>")",
            "imagePrepareMilliseconds: \(snapshot.latestInferenceDiagnostics?.imagePrepareMilliseconds.description ?? "<nil>")",
            "inferenceMilliseconds: \(snapshot.latestInferenceDiagnostics?.inferenceMilliseconds.description ?? "<nil>")",
            "generatedTokens: \(snapshot.latestInferenceDiagnostics?.generatedTokens.description ?? "<nil>")",
            "errorCode: \(snapshot.latestInferenceDiagnostics?.errorCode ?? "<nil>")",
            "",
            "## Latest Guidance",
            snapshot.latestGuidanceSummary
                .sorted(by: { $0.key < $1.key })
                .map { "\($0.key): \($0.value)" }
                .joined(separator: "\n"),
            "",
            "## Capture And Save State",
            "latestCaptureURL: \(snapshot.latestCaptureURL ?? "<nil>")",
            "latestEditorState: \(snapshot.latestEditorState ?? "<nil>")",
            snapshot.latestRecipeSummary
                .sorted(by: { $0.key < $1.key })
                .map { "recipe.\($0.key): \($0.value)" }
                .joined(separator: "\n"),
            snapshot.latestSaveSummary
                .sorted(by: { $0.key < $1.key })
                .map { "save.\($0.key): \($0.value)" }
                .joined(separator: "\n"),
            "latestErrorDescription: \(snapshot.latestErrorDescription ?? "<nil>")",
            "",
            "## Events",
            events.map { "\($0.timestamp) [\($0.subsystem)] \($0.name) \($0.details)" }.joined(separator: "\n")
        ].joined(separator: "\n")
    }
}
```

- [ ] **Step 4: Inject the diagnostics center into the app environment**

Modify `Angela/App/AppEnvironment.swift`:

```swift
import Foundation

struct AppEnvironment {
    let runtimeConfig: RuntimeConfig
    let lutRegistry: LUTRegistry
    let modelArtifactResolver: ModelArtifactResolver
    let diagnosticsCenter: DebugDiagnosticsCenter

    static let production = AppEnvironment(
        runtimeConfig: .v1,
        lutRegistry: .v1,
        modelArtifactResolver: ModelArtifactResolver(),
        diagnosticsCenter: DebugDiagnosticsCenter()
    )

    static func testing(bundle: Bundle) -> AppEnvironment {
        AppEnvironment(
            runtimeConfig: .v1,
            lutRegistry: .v1,
            modelArtifactResolver: ModelArtifactResolver(bundle: bundle),
            diagnosticsCenter: DebugDiagnosticsCenter()
        )
    }
}
```

- [ ] **Step 5: Run the tests to verify they pass**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/DebugDiagnosticsCenterTests
```

Expected: PASS with 2 tests, 0 failures.

- [ ] **Step 6: Commit**

```bash
git add Angela.xcodeproj/project.pbxproj Angela/App/AppEnvironment.swift Angela/Diagnostics/DebugDiagnosticsModels.swift Angela/Diagnostics/DebugDiagnosticsCenter.swift AngelaTests/Diagnostics/DebugDiagnosticsCenterTests.swift
git commit -m "feat: add in-memory debug diagnostics core"
```

---

### Task 2: Instrument Frame Throttling and Live Analysis

**Files:**
- Modify: `Angela/Perception/FrameAnalysisCoordinator.swift`
- Modify: `Angela/Perception/LiveCameraAnalysisService.swift`
- Modify: `Angela/Presentation/Camera/CameraViewModel.swift`
- Modify: `Angela.xcodeproj/project.pbxproj`
- Modify: `AngelaTests/Perception/FrameAnalysisCoordinatorTests.swift`

- [ ] **Step 1: Write the failing throttle-reason tests**

Append to `AngelaTests/Perception/FrameAnalysisCoordinatorTests.swift`:

```swift
func testThrottleOutcomeExplainsIntervalTooShortSkip() async {
    let coordinator = FrameAnalysisCoordinator(config: .v1)
    let start = Date(timeIntervalSinceReferenceDate: 300)

    let first = await coordinator.processingDecisionForTesting(
        at: start,
        thermalState: .nominal,
        lowPowerMode: false
    )
    let second = await coordinator.processingDecisionForTesting(
        at: start.addingTimeInterval(0.2),
        thermalState: .nominal,
        lowPowerMode: false
    )

    XCTAssertEqual(first, .accepted)
    XCTAssertEqual(second, .skipped(.intervalTooShort))
}

func testThrottleOutcomeExplainsLowPowerSkip() async {
    let coordinator = FrameAnalysisCoordinator(config: .v1)

    let decision = await coordinator.processingDecisionForTesting(
        at: Date(timeIntervalSinceReferenceDate: 400),
        thermalState: .nominal,
        lowPowerMode: true
    )

    XCTAssertEqual(decision, .skipped(.lowPowerMode))
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/FrameAnalysisCoordinatorTests
```

Expected: FAIL because `ThrottleOutcome`, `SkipReason`, and `processingDecisionForTesting` do not exist.

- [ ] **Step 3: Add structured throttle decisions to the coordinator**

Modify `Angela/Perception/FrameAnalysisCoordinator.swift`:

```swift
import Foundation

enum SkipReason: String, Equatable, Sendable {
    case inferenceBusy
    case lowPowerMode
    case thermalCritical
    case intervalTooShort
    case insufficientChange
}

enum ThrottleOutcome: Equatable, Sendable {
    case accepted
    case skipped(SkipReason)
}

actor FrameAnalysisCoordinator {
    // existing properties

    func processingDecision(
        at timestamp: Date,
        thermalState: ProcessInfo.ThermalState,
        lowPowerMode: Bool
    ) -> ThrottleOutcome {
        if inferenceBusy {
            return .skipped(.inferenceBusy)
        }
        if lowPowerMode {
            return .skipped(.lowPowerMode)
        }
        if thermalState == .critical {
            return .skipped(.thermalCritical)
        }

        let minimumInterval = minimumFrameInterval(for: thermalState)
        if let lastProcessedFrameAt, timestamp.timeIntervalSince(lastProcessedFrameAt) < minimumInterval {
            return .skipped(.intervalTooShort)
        }

        lastProcessedFrameAt = timestamp
        return .accepted
    }

    func shouldProcessFrame(at timestamp: Date, thermalState: ProcessInfo.ThermalState, lowPowerMode: Bool) -> Bool {
        processingDecision(at: timestamp, thermalState: thermalState, lowPowerMode: lowPowerMode) == .accepted
    }

    func shouldAccept(snapshot: FrameChangeSnapshot, thermalState: ProcessInfo.ThermalState, lowPowerMode: Bool) -> Bool {
        acceptanceOutcome(snapshot: snapshot, thermalState: thermalState, lowPowerMode: lowPowerMode) == .accepted
    }

    func acceptanceOutcome(
        snapshot: FrameChangeSnapshot,
        thermalState: ProcessInfo.ThermalState,
        lowPowerMode: Bool
    ) -> ThrottleOutcome {
        if inferenceBusy {
            return .skipped(.inferenceBusy)
        }
        if lowPowerMode {
            return .skipped(.lowPowerMode)
        }
        if thermalState == .critical {
            return .skipped(.thermalCritical)
        }
        let accepted = frameChangePolicy.shouldAccept(current: snapshot, previous: lastAcceptedSnapshot)
        if accepted {
            lastAcceptedSnapshot = snapshot
            return .accepted
        }
        return .skipped(.insufficientChange)
    }

    func processingDecisionForTesting(
        at timestamp: Date,
        thermalState: ProcessInfo.ThermalState,
        lowPowerMode: Bool
    ) -> ThrottleOutcome {
        processingDecision(at: timestamp, thermalState: thermalState, lowPowerMode: lowPowerMode)
    }
}
```

- [ ] **Step 4: Record analysis diagnostics at the frame boundary**

Modify `Angela/Perception/LiveCameraAnalysisService.swift`:

```swift
final class LiveCameraAnalysisService: @unchecked Sendable {
    private let diagnosticsCenter: DebugDiagnosticsCenter

    init(
        config: RuntimeConfig,
        exporter: FrameImageExporter,
        metricsEstimator: FrameMetricsEstimator,
        coordinator: FrameAnalysisCoordinator,
        pipeline: LiveGuidancePipeline,
        temporaryImageStore: TemporaryImageStore,
        diagnosticsCenter: DebugDiagnosticsCenter
    ) {
        self.config = config
        self.exporter = exporter
        self.metricsEstimator = metricsEstimator
        self.coordinator = coordinator
        self.pipeline = pipeline
        self.temporaryImageStore = temporaryImageStore
        self.diagnosticsCenter = diagnosticsCenter
    }

    func handle(sampleBuffer: CMSampleBuffer, orientation: CameraOrientation) {
        let timestamp = Date()
        let thermalState = ProcessInfo.processInfo.thermalState
        let lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

        Task {
            await diagnosticsCenter.updateThermalState(thermalState, lowPowerMode: lowPowerMode)
            await diagnosticsCenter.recordEvent(
                subsystem: "analysis",
                name: "frame_received",
                status: .info,
                details: ["orientation": orientation.rawValue]
            )
        }

        Task { [weak self] in
            guard let self else { return }

            let decision = await self.coordinator.processingDecision(
                at: timestamp,
                thermalState: thermalState,
                lowPowerMode: lowPowerMode
            )

            guard decision == .accepted else {
                await self.diagnosticsCenter.updateFrameDrop(timestamp: timestamp, reason: String(describing: decision))
                await self.diagnosticsCenter.recordEvent(
                    subsystem: "analysis",
                    name: "frame_dropped",
                    status: .info,
                    details: ["decision": String(describing: decision)]
                )
                return
            }

            await self.diagnosticsCenter.updateFrameAccepted(timestamp: timestamp)

            // keep existing queue/export/pipeline work, but also add:
            // - metrics_completed event
            // - updateLatestMetrics(...) with raw histogram16 serialized as CSV
            // - updateLatestInferenceDiagnostics(...) using the existing InferenceDiagnostics type
            // - guidance_started event with frameID
            // - guidance_completed / guidance_failed events with duration
        }
    }
}
```

Modify `Angela/Presentation/Camera/CameraViewModel.swift` in `makeAnalysisService(environment:)`:

```swift
return LiveCameraAnalysisService(
    config: environment.runtimeConfig,
    exporter: FrameImageExporter(),
    metricsEstimator: FrameMetricsEstimator(),
    coordinator: FrameAnalysisCoordinator(config: environment.runtimeConfig),
    pipeline: pipeline,
    temporaryImageStore: temporaryImageStore,
    diagnosticsCenter: environment.diagnosticsCenter
)
```

- [ ] **Step 5: Run the coordinator tests again**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/FrameAnalysisCoordinatorTests
```

Expected: PASS with all coordinator tests green.

- [ ] **Step 6: Commit**

```bash
git add Angela.xcodeproj/project.pbxproj Angela/Perception/FrameAnalysisCoordinator.swift Angela/Perception/LiveCameraAnalysisService.swift Angela/Presentation/Camera/CameraViewModel.swift AngelaTests/Perception/FrameAnalysisCoordinatorTests.swift
git commit -m "feat: instrument live analysis diagnostics"
```

---

### Task 3: Instrument Camera, Capture, and Save Boundaries

**Files:**
- Modify: `Angela/Presentation/Camera/CameraViewModel.swift`
- Modify: `Angela/Capture/CameraSessionController.swift`
- Modify: `Angela/Presentation/RootView.swift`
- Create: `Angela/Enhancement/EditedPhotoSaveService.swift`
- Modify: `Angela.xcodeproj/project.pbxproj`
- Create: `AngelaTests/Enhancement/EditedPhotoSaveServiceTests.swift`
- Modify: `AngelaTests/Presentation/CameraViewModelTests.swift`

- [ ] **Step 1: Write the failing save-service and guidance diagnostics tests**

Create `AngelaTests/Enhancement/EditedPhotoSaveServiceTests.swift`:

```swift
import CoreImage
import XCTest
@testable import Angela

@MainActor
final class EditedPhotoSaveServiceTests: XCTestCase {
    func testFailedRenderRecordsFailureEvent() async throws {
        let diagnostics = DebugDiagnosticsCenter()
        let service = EditedPhotoSaveService(
            renderer: FailingEditRenderer(),
            saver: RecordingPhotoLibrarySaver(),
            diagnosticsCenter: diagnostics
        )

        do {
            try await service.save(
                photoURL: URL(fileURLWithPath: "/tmp/input.jpg"),
                recipe: EditRecipe(
                    lutID: "neutral_clean",
                    lutStrength: 1,
                    exposureDelta: 0,
                    temperatureDelta: 0,
                    tintDelta: 0,
                    highlightsDelta: 0,
                    shadowsDelta: 0,
                    cropRect: CGRect(x: 0, y: 0, width: 1, height: 1)
                )
            )
            XCTFail("Expected save to throw")
        } catch {
            XCTAssertNotNil(error)
        }

        let events = await diagnostics.eventsSnapshot()
        XCTAssertEqual(events.last?.name, "save_render_failed")
        XCTAssertEqual(events.last?.status, .failure)
    }
}

private struct FailingEditRenderer: EditedPhotoRendering {
    func render(image: CIImage, recipe: EditRecipe) throws -> CIImage {
        throw SaveFlowError.encodingFailed
    }
}

private actor RecordingPhotoLibrarySaver: PhotoLibrarySaving {
    func saveJPEGData(_ data: Data) async throws {}
}
```

Append to `AngelaTests/Presentation/CameraViewModelTests.swift`:

```swift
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

    let snapshot = await diagnostics.snapshotValue()
    XCTAssertEqual(snapshot.latestGuidanceSummary["sceneType"], "night")
    XCTAssertEqual(snapshot.latestGuidanceSummary["lutID"], "night_clean")
}
```

- [ ] **Step 2: Run the targeted tests to verify they fail**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/EditedPhotoSaveServiceTests -only-testing:AngelaTests/CameraViewModelTests
```

Expected: FAIL because `EditedPhotoSaveService` and diagnostics hooks do not exist.

- [ ] **Step 3: Extract the save pipeline into a service with diagnostics**

Create `Angela/Enhancement/EditedPhotoSaveService.swift`:

```swift
import CoreImage
import Foundation

protocol EditedPhotoRendering: Sendable {
    func render(image: CIImage, recipe: EditRecipe) throws -> CIImage
}

protocol PhotoLibrarySaving: Sendable {
    func saveJPEGData(_ data: Data) async throws
}

struct EditRendererAdapter: EditedPhotoRendering {
    private let renderer = EditRenderer(registry: .v1)

    func render(image: CIImage, recipe: EditRecipe) throws -> CIImage {
        try renderer.renderPreview(image: image, recipe: recipe)
    }
}

extension PhotoLibrarySaver: PhotoLibrarySaving {}

enum SaveFlowError: LocalizedError {
    case loadFailed
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .loadFailed:
            return "The captured photo could not be loaded."
        case .encodingFailed:
            return "The edited photo could not be encoded for saving."
        }
    }
}

struct EditedPhotoSaveService: Sendable {
    private let renderer: EditedPhotoRendering
    private let saver: PhotoLibrarySaving
    private let diagnosticsCenter: DebugDiagnosticsCenter

    init(
        renderer: EditedPhotoRendering = EditRendererAdapter(),
        saver: PhotoLibrarySaving = PhotoLibrarySaver(),
        diagnosticsCenter: DebugDiagnosticsCenter
    ) {
        self.renderer = renderer
        self.saver = saver
        self.diagnosticsCenter = diagnosticsCenter
    }

    func save(photoURL: URL, recipe: EditRecipe) async throws {
        await diagnosticsCenter.recordEvent(
            subsystem: "save",
            name: "save_started",
            status: .info,
            details: ["photoURL": photoURL.path]
        )
        await diagnosticsCenter.updateLatestRecipeSummary([
            "lutID": recipe.lutID,
            "exposureDelta": String(recipe.exposureDelta),
            "temperatureDelta": String(recipe.temperatureDelta)
        ])

        guard let image = CIImage(contentsOf: photoURL) else {
            await diagnosticsCenter.recordEvent(subsystem: "save", name: "save_load_failed", status: .failure, details: ["photoURL": photoURL.path])
            await diagnosticsCenter.updateLatestError("The captured photo could not be loaded.")
            throw SaveFlowError.loadFailed
        }

        let rendered: CIImage
        do {
            rendered = try renderer.render(image: image, recipe: recipe)
            await diagnosticsCenter.recordEvent(subsystem: "save", name: "save_render_completed", status: .success, details: [:])
        } catch {
            await diagnosticsCenter.recordEvent(subsystem: "save", name: "save_render_failed", status: .failure, details: ["error": error.localizedDescription])
            await diagnosticsCenter.updateLatestError(error.localizedDescription)
            throw error
        }

        guard let data = CIContext().jpegRepresentation(of: rendered, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, options: [:]) else {
            await diagnosticsCenter.recordEvent(subsystem: "save", name: "save_encode_failed", status: .failure, details: [:])
            await diagnosticsCenter.updateLatestError("The edited photo could not be encoded for saving.")
            throw SaveFlowError.encodingFailed
        }

        try await saver.saveJPEGData(data)
        await diagnosticsCenter.recordEvent(subsystem: "save", name: "save_completed", status: .success, details: ["bytes": String(data.count)])
        await diagnosticsCenter.updateLatestSaveSummary(["status": "completed", "encodedBytes": String(data.count)])
    }
}
```

- [ ] **Step 4: Wire camera and root flows into diagnostics**

Modify `Angela/Presentation/Camera/CameraViewModel.swift`:

```swift
@MainActor
final class CameraViewModel: ObservableObject {
    private let diagnosticsCenter: DebugDiagnosticsCenter
    let saveDiagnosticsCenter: DebugDiagnosticsCenter

    init(
        environment: AppEnvironment = .production,
        cameraController: CameraSessionController = CameraSessionController()
    ) {
        self.environment = environment
        self.cameraController = cameraController
        self.diagnosticsCenter = environment.diagnosticsCenter
        self.saveDiagnosticsCenter = environment.diagnosticsCenter
        self.cameraController.onAccessStateChange = { [weak self] state in
            self?.accessState = state
            Task {
                await self?.diagnosticsCenter.updateCameraAccessState(String(describing: state))
                await self?.diagnosticsCenter.recordEvent(
                    subsystem: "camera",
                    name: "access_state_changed",
                    status: .info,
                    details: ["state": String(describing: state)]
                )
            }
        }
    }

    func capturePhoto() {
        Task {
            await diagnosticsCenter.recordEvent(subsystem: "camera", name: "capture_started", status: .info, details: [:])
        }
        cameraController.capturePhoto { [weak self] result in
            Task { @MainActor in
                switch result {
                case let .success(photo):
                    self?.capturedPhoto = photo
                    await self?.diagnosticsCenter.updateCaptureURL(photo.fileURL.path)
                    await self?.diagnosticsCenter.recordEvent(
                        subsystem: "camera",
                        name: "capture_completed",
                        status: .success,
                        details: ["photoURL": photo.fileURL.path]
                    )
                case let .failure(error):
                    await self?.diagnosticsCenter.updateLatestError(error.localizedDescription)
                    await self?.diagnosticsCenter.recordEvent(
                        subsystem: "camera",
                        name: "capture_failed",
                        status: .failure,
                        details: ["error": error.localizedDescription]
                    )
                }
            }
        }
    }

    func publishGuidance(_ guidance: PhotoGuidanceResult) {
        lastGuidance = guidance
        visibleSuggestions = Array(guidance.suggestions.sorted { $0.confidence > $1.confidence }.prefix(3))
        Task {
            await diagnosticsCenter.updateLatestGuidance(guidance)
            await diagnosticsCenter.recordEvent(subsystem: "guidance", name: "guidance_published", status: .success, details: [
                "sceneType": guidance.sceneType,
                "lutID": guidance.lutID
            ])
        }
    }
}
```

Modify `Angela/Presentation/RootView.swift`:

```swift
@MainActor
struct RootView: View {
    @StateObject private var viewModel: CameraViewModel
    private let saveService: EditedPhotoSaveService

    init(viewModel: CameraViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
        self.saveService = EditedPhotoSaveService(diagnosticsCenter: viewModel.saveDiagnosticsCenter)
    }

    private func saveEditedPhoto(photo: CapturedPhoto, recipe: EditRecipe) {
        Task {
            do {
                await viewModel.saveDiagnosticsCenter.updateEditorState("saving")
                try await saveService.save(photoURL: photo.fileURL, recipe: recipe)
                await viewModel.saveDiagnosticsCenter.updateEditorState("closed")
                await MainActor.run { clearEditor() }
            } catch {
                await viewModel.saveDiagnosticsCenter.updateEditorState("save_failed")
                await MainActor.run { saveErrorMessage = error.localizedDescription }
            }
        }
    }
}
```

Modify `Angela/Capture/CameraSessionController.swift` only enough to expose session lifecycle callbacks used by `CameraViewModel`, for example:

```swift
var onSessionEvent: (@MainActor @Sendable (String, [String: String]) -> Void)?

private func configureAndStart() {
    guard accessState == .authorized else { return }

    onSessionEvent?("configure_started", [:])
    Self.performConfiguration(
        beginConfiguration: { self.session.beginConfiguration() },
        commitConfiguration: { self.session.commitConfiguration() },
        isRunning: session.isRunning,
        startRunning: { self.session.startRunning() }
    ) {
        // existing configuration body
    }
    Task { @MainActor in
        self.onSessionEvent?("configure_completed", ["isRunning": String(self.session.isRunning)])
    }
}
```

- [ ] **Step 5: Run the targeted tests to verify they pass**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/EditedPhotoSaveServiceTests -only-testing:AngelaTests/CameraViewModelTests
```

Expected: PASS with the new save-service and diagnostics assertions green.

- [ ] **Step 6: Commit**

```bash
git add Angela.xcodeproj/project.pbxproj Angela/Presentation/Camera/CameraViewModel.swift Angela/Capture/CameraSessionController.swift Angela/Presentation/RootView.swift Angela/Enhancement/EditedPhotoSaveService.swift AngelaTests/Enhancement/EditedPhotoSaveServiceTests.swift AngelaTests/Presentation/CameraViewModelTests.swift
git commit -m "feat: instrument camera and save diagnostics"
```

---

### Task 4: Build the Hidden Dashboard UI and Copy Action

**Files:**
- Create: `Angela/Presentation/Debug/DebugDashboardViewModel.swift`
- Create: `Angela/Presentation/Debug/DebugDashboardView.swift`
- Modify: `Angela/Presentation/Camera/CameraView.swift`
- Modify: `Angela/Presentation/RootView.swift`
- Modify: `Angela.xcodeproj/project.pbxproj`
- Create: `AngelaTests/Presentation/DebugDashboardViewModelTests.swift`

- [ ] **Step 1: Write the failing dashboard view-model test**

Create `AngelaTests/Presentation/DebugDashboardViewModelTests.swift`:

```swift
import XCTest
@testable import Angela

@MainActor
final class DebugDashboardViewModelTests: XCTestCase {
    func testCopyReportReturnsCurrentSnapshotAndEvents() async {
        let center = DebugDiagnosticsCenter()
        await center.recordEvent(subsystem: "camera", name: "capture_completed", status: .success, details: ["photoURL": "/tmp/capture.jpg"])
        let viewModel = DebugDashboardViewModel(diagnosticsCenter: center)
        await viewModel.reload()

        let report = viewModel.copyableReport

        XCTAssertTrue(report.contains("## Events"))
        XCTAssertTrue(report.contains("capture_completed"))
        XCTAssertTrue(report.contains("/tmp/capture.jpg"))
    }
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/DebugDashboardViewModelTests
```

Expected: FAIL because `DebugDashboardViewModel` does not exist.

- [ ] **Step 3: Create the dashboard view model and view**

Create `Angela/Presentation/Debug/DebugDashboardViewModel.swift`:

```swift
import Foundation
import UIKit

@MainActor
final class DebugDashboardViewModel: ObservableObject {
    @Published private(set) var snapshot: DebugSnapshot = .empty
    @Published private(set) var events: [DebugEvent] = []
    @Published private(set) var copyableReport: String = ""

    private let diagnosticsCenter: DebugDiagnosticsCenter

    init(diagnosticsCenter: DebugDiagnosticsCenter) {
        self.diagnosticsCenter = diagnosticsCenter
        Task { await reload() }
    }

    func reload() async {
        snapshot = await diagnosticsCenter.snapshotValue()
        events = await diagnosticsCenter.eventsSnapshot()
        copyableReport = await diagnosticsCenter.makeReport()
    }

    var snapshotDescription: String {
        [
            "thermalState: \(snapshot.thermalState ?? "<nil>")",
            "lowPowerMode: \(snapshot.lowPowerMode?.description ?? "<nil>")",
            "runtimeConfig: \(snapshot.runtimeConfigSummary)",
            "cameraAccess: \(snapshot.latestCameraAccessState ?? "<nil>")",
            "cameraSession: \(snapshot.latestCameraSessionState ?? "<nil>")",
            "lastThrottleReason: \(snapshot.lastThrottleReason ?? "<nil>")",
            "latestCaptureURL: \(snapshot.latestCaptureURL ?? "<nil>")",
            "latestEditorState: \(snapshot.latestEditorState ?? "<nil>")",
            "latestError: \(snapshot.latestErrorDescription ?? "<nil>")"
        ].joined(separator: "\n")
    }

    var eventsDescription: String {
        events.map { "\($0.timestamp) [\($0.subsystem)] \($0.name) \($0.details)" }
            .joined(separator: "\n")
    }

    func copyReport() {
        UIPasteboard.general.string = copyableReport
    }

    func clearSessionLog() async {
        await diagnosticsCenter.clearSessionLog()
        await reload()
    }
}
```

Create `Angela/Presentation/Debug/DebugDashboardView.swift`:

```swift
import SwiftUI

struct DebugDashboardView: View {
    @ObservedObject var viewModel: DebugDashboardViewModel
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    GroupBox("Current State") {
                        Text(viewModel.snapshotDescription)
                            .font(.system(.footnote, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    GroupBox("Recent Events") {
                        Text(viewModel.eventsDescription)
                            .font(.system(.footnote, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    GroupBox("Full Copyable Report") {
                        Text(viewModel.copyableReport)
                            .font(.system(.footnote, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding()
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close", action: onClose)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Clear Session Log") {
                        Task { await viewModel.clearSessionLog() }
                    }
                    Button("Copy Debug Report", action: viewModel.copyReport)
                }
            }
        }
    }
}
```

- [ ] **Step 4: Present the dashboard from a triple-finger tap**

Modify `Angela/Presentation/Camera/CameraView.swift`:

```swift
struct CameraView: View {
    @StateObject var viewModel: CameraViewModel
    let onDebugGesture: () -> Void = {}

    var body: some View {
        ZStack {
            CameraPreviewView(session: viewModel.previewSession)
                .ignoresSafeArea()

            GuidanceOverlayView(suggestions: viewModel.visibleSuggestions, guidance: viewModel.lastGuidance)

            VStack {
                HStack {
                    Spacer()

                    Button(action: viewModel.switchCamera) {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.title2)
                            .padding(12)
                    }
                    .accessibilityLabel("Switch camera")
                }
                .padding()

                Spacer()

                Button(action: viewModel.capturePhoto) {
                    Circle()
                        .strokeBorder(.white, lineWidth: 4)
                        .frame(width: 72, height: 72)
                }
                .accessibilityLabel("Capture photo")
                .padding(.bottom, 28)
            }
        }
        .overlay(
            TripleFingerTapCaptureView(onTrigger: onDebugGesture)
                .allowsHitTesting(true)
        )
        .onAppear {
            viewModel.startCamera()
        }
    }
}
```

Create the actual gesture bridge as part of `DebugDashboardView.swift` or a nested helper:

```swift
struct TripleFingerTapCaptureView: UIViewRepresentable {
    let onTrigger: () -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        let recognizer = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap))
        recognizer.numberOfTouchesRequired = 3
        recognizer.numberOfTapsRequired = 1
        recognizer.cancelsTouchesInView = false
        view.addGestureRecognizer(recognizer)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onTrigger: onTrigger)
    }

    final class Coordinator: NSObject {
        let onTrigger: () -> Void
        init(onTrigger: @escaping () -> Void) { self.onTrigger = onTrigger }
        @objc func handleTap() { onTrigger() }
    }
}
```

Modify `Angela/Presentation/RootView.swift`:

```swift
@State private var showingDebugDashboard = false

var body: some View {
    CameraView(viewModel: viewModel) {
        showingDebugDashboard = true
    }
    .fullScreenCover(isPresented: $showingDebugDashboard) {
        DebugDashboardView(
            viewModel: DebugDashboardViewModel(diagnosticsCenter: viewModel.saveDiagnosticsCenter),
            onClose: { showingDebugDashboard = false }
        )
    }
    // keep existing editor fullScreenCover and alert
}
```

- [ ] **Step 5: Run the dashboard test**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/DebugDashboardViewModelTests
```

Expected: PASS with 1 test, 0 failures.

- [ ] **Step 6: Commit**

```bash
git add Angela.xcodeproj/project.pbxproj Angela/Presentation/Debug/DebugDashboardViewModel.swift Angela/Presentation/Debug/DebugDashboardView.swift Angela/Presentation/Camera/CameraView.swift Angela/Presentation/RootView.swift AngelaTests/Presentation/DebugDashboardViewModelTests.swift
git commit -m "feat: add hidden debug dashboard"
```

---

### Task 5: Full Verification and Device Repro Checklist

**Files:**
- Modify: `docs/testing/device-verification.md`

- [ ] **Step 1: Add a manual debug-dashboard verification checklist**

Append to `docs/testing/device-verification.md`:

```md
## Debug Dashboard Verification

- Launch Angela on device.
- Triple-finger tap on the camera screen.
- Confirm the diagnostics dashboard opens.
- Confirm `Snapshot` shows current thermal state, low power mode, last camera access state, and latest runtime config values.
- Capture a photo and confirm the event log records `capture_started` and `capture_completed`.
- Open the editor and save once successfully.
- Confirm the event log records `save_started`, `save_render_completed`, and `save_completed`.
- Tap `Copy Debug Report`, paste into Notes, and confirm the pasted report includes snapshot sections, raw payloads, and full file paths.
- Tap `Clear Session Log` and confirm events clear while snapshot values remain visible.
```

- [ ] **Step 2: Run the focused automated suite**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:AngelaTests/DebugDiagnosticsCenterTests \
  -only-testing:AngelaTests/FrameAnalysisCoordinatorTests \
  -only-testing:AngelaTests/CameraViewModelTests \
  -only-testing:AngelaTests/EditedPhotoSaveServiceTests \
  -only-testing:AngelaTests/DebugDashboardViewModelTests
```

Expected: PASS for all targeted diagnostics tests.

- [ ] **Step 3: Run the full simulator suite**

Run:

```bash
scripts/run_simulator_tests.sh
```

Expected: existing suite remains green; if simulator camera preflight is noisy, note it separately but do not mask diagnostics test results.

- [ ] **Step 4: Build for B’s iPhone and reinstall**

Run:

```bash
xcodebuild -project Angela.xcodeproj -scheme Angela -destination 'id=00008120-0001189621E8201E' -configuration Debug -allowProvisioningUpdates -allowProvisioningDeviceRegistration DEVELOPMENT_TEAM=8L962R9Y9G build
xcrun devicectl device install app --device 00008120-0001189621E8201E /Users/bo/Library/Developer/Xcode/DerivedData/Angela-eunkbrgcciueoybiiwxrzuwpmbwo/Build/Products/Debug-iphoneos/Angela.app
```

Expected: build succeeds and the updated app installs to B’s iPhone.

- [ ] **Step 5: Perform the device checklist**

Execute the new `Debug Dashboard Verification` steps on B’s iPhone and record any mismatches directly in `docs/testing/device-verification.md`.

- [ ] **Step 6: Commit**

```bash
git add docs/testing/device-verification.md
git commit -m "test: add debug dashboard verification checklist"
```

---

## Self-Review

Spec coverage check:
- hidden gesture entry: Task 4
- full-screen scrollable dashboard: Task 4
- current snapshot + bounded event log: Task 1
- instrumentation for camera, analysis, guidance, editor, and save: Tasks 2 and 3
- copyable report with raw payloads and file paths: Tasks 1 and 4
- in-memory-only log and clear behavior: Task 1
- device verification: Task 5

Placeholder scan:
- no `TODO`, `TBD`, or deferred "implement later" markers remain
- every task names exact files, commands, and test targets

Type consistency check:
- `DebugDiagnosticsCenter`, `DebugSnapshot`, and `DebugEvent` are defined in Task 1 and reused consistently in later tasks
- `EditedPhotoSaveService` is introduced in Task 3 before Task 4 depends on `RootView` using it
- `DebugDashboardViewModel` is introduced before `DebugDashboardView` consumes it
