import Foundation

actor DebugDiagnosticsCenter {
    private let maxEvents: Int
    private let now: @Sendable () -> Date
    private var snapshot: DebugSnapshot
    private var events: [DebugEvent]

    init(maxEvents: Int = 500, now: @escaping @Sendable () -> Date = { Date() }) {
        self.maxEvents = max(1, maxEvents)
        self.now = now
        snapshot = .empty
        events = []
    }

    func snapshotValue() -> DebugSnapshot {
        snapshot
    }

    func eventsSnapshot() -> [DebugEvent] {
        events
    }

    func recordAppLaunched(
        appVersion: String,
        buildNumber: String,
        systemVersion: String,
        deviceModel: String
    ) {
        snapshot.sessionSummary = [
            "appVersion: \(appVersion)",
            "buildNumber: \(buildNumber)",
            "systemVersion: \(systemVersion)",
            "deviceModel: \(deviceModel)",
            "launchedAt: \(now().timeIntervalSinceReferenceDate)"
        ].joined(separator: "\n")
    }

    func updateRuntimeConfig(_ config: RuntimeConfig) {
        snapshot.runtimeConfigSummary = [
            "liveAnalysisFPS: \(config.liveAnalysisFPS)",
            "seriousThermalAnalysisFPS: \(config.seriousThermalAnalysisFPS)",
            "liveImageLongEdge: \(config.liveImageLongEdge)",
            "seriousThermalImageLongEdge: \(config.seriousThermalImageLongEdge)",
            "postCaptureImageLongEdge: \(config.postCaptureImageLongEdge)",
            "liveMaxTokens: \(config.liveMaxTokens)",
            "liveRetryMaxTokens: \(config.liveRetryMaxTokens)",
            "postCaptureMaxTokens: \(config.postCaptureMaxTokens)",
            "postCaptureRetryMaxTokens: \(config.postCaptureRetryMaxTokens)",
            "enabledLUTIDs: \(config.enabledLUTIDs.joined(separator: ","))"
        ].joined(separator: "\n")
    }

    func updateThermalState(_ thermalState: ProcessInfo.ThermalState, lowPowerMode: Bool) {
        snapshot.thermalState = thermalStateString(thermalState)
        snapshot.lowPowerMode = lowPowerMode
        snapshot.deviceStateSummary = [
            "thermalState: \(snapshot.thermalState)",
            "lowPowerMode: \(lowPowerMode)"
        ].joined(separator: "\n")
    }

    func updateFrameDrop(timestamp: Date, reason: String) {
        recordEvent(
            subsystem: "frame",
            name: "dropped",
            status: .failure,
            details: [
                "timestamp": timestamp.timeIntervalSinceReferenceDate.description,
                "reason": reason
            ]
        )
    }

    func updateFrameAccepted(timestamp: Date) {
        recordEvent(
            subsystem: "frame",
            name: "accepted",
            status: .success,
            details: [
                "timestamp": timestamp.timeIntervalSinceReferenceDate.description
            ]
        )
    }

    func updateCameraAccessState(_ state: String) {
        snapshot.cameraAccessState = state
        snapshot.cameraStateSummary = cameraStateSummary()
    }

    func updateCameraSessionState(_ state: String) {
        snapshot.cameraSessionState = state
        snapshot.cameraStateSummary = cameraStateSummary()
    }

    func updateCaptureURL(_ url: URL?) {
        snapshot.captureURLSummary = "captureURL: \(url?.absoluteString ?? "nil")"
    }

    func updateEditorState(_ state: String?) {
        snapshot.editorStateSummary = "editorState: \(state ?? "nil")"
    }

    func updateLatestError(_ error: String?) {
        snapshot.latestError = error
    }

    func updateLatestRecipeSummary(_ summary: String?) {
        snapshot.latestRecipeSummary = "latestRecipeSummary: \(summary ?? "nil")"
    }

    func updateLatestSaveSummary(_ summary: String?) {
        snapshot.saveStateSummary = "saveState: \(summary ?? "nil")"
    }

    func updateLatestMetrics(
        averageLuma: Double,
        highlightRatio: Double,
        shadowRatio: Double,
        contrastScore: Double,
        rollDegrees: Double,
        histogram16: [Double]
    ) {
        snapshot.metricsSummary = [
            "averageLuma: \(averageLuma)",
            "highlightRatio: \(highlightRatio)",
            "shadowRatio: \(shadowRatio)",
            "contrastScore: \(contrastScore)",
            "rollDegrees: \(rollDegrees)"
        ].joined(separator: "\n")
        snapshot.histogramCSV = histogram16.map { String($0) }.joined(separator: ",")
    }

    func updateLatestInferenceDiagnostics(_ diagnostics: InferenceDiagnostics) {
        snapshot.inferenceDiagnosticsSummary = [
            "modelLoaded: \(diagnostics.modelLoaded)",
            "imagePrepareMilliseconds: \(diagnostics.imagePrepareMilliseconds)",
            "inferenceMilliseconds: \(diagnostics.inferenceMilliseconds)",
            "generatedTokens: \(diagnostics.generatedTokens)",
            "errorCode: \(diagnostics.errorCode ?? "nil")"
        ].joined(separator: "\n")
    }

    func updateLatestGuidance(_ guidance: PhotoGuidanceResult?) {
        guard let guidance else {
            snapshot.guidanceSummary = ""
            return
        }

        let suggestions = guidance.suggestions.map { suggestion in
            "\(suggestion.category.rawValue): \(suggestion.title) (\(suggestion.confidence))"
        }

        snapshot.guidanceSummary = [
            "schemaVersion: \(guidance.schemaVersion)",
            "sceneType: \(guidance.sceneType)",
            "lutID: \(guidance.lutID)",
            "confidence: \(guidance.confidence)",
            "subjectBBox: \(guidance.subjectBBox)",
            "cropRect: \(guidance.cropRect)",
            "suggestions: \(suggestions.joined(separator: " | "))"
        ].joined(separator: "\n")
    }

    func recordEvent(
        subsystem: String,
        name: String,
        status: DebugEvent.Status,
        details: [String: String]
    ) {
        events.append(
            DebugEvent(
                timestamp: now(),
                subsystem: subsystem,
                name: name,
                status: status,
                details: details
            )
        )

        if events.count > maxEvents {
            events.removeFirst(events.count - maxEvents)
        }
    }

    func clearSessionLog() {
        events.removeAll(keepingCapacity: true)
    }

    func makeReport() -> String {
        [
            section("Session", snapshot.sessionSummary),
            section("Runtime Config", snapshot.runtimeConfigSummary),
            section("Device State", snapshot.deviceStateSummary),
            section("Camera State", snapshot.cameraStateSummary),
            section("Latest Metrics", metricsSectionBody()),
            section("Latest Inference Diagnostics", snapshot.inferenceDiagnosticsSummary),
            section("Latest Guidance", snapshot.guidanceSummary),
            section("Capture And Save State", captureAndSaveSectionBody()),
            section("Events", eventsSectionBody())
        ]
        .joined(separator: "\n")
    }

    private func cameraStateSummary() -> String {
        [
            "cameraAccessState: \(snapshot.cameraAccessState)",
            "cameraSessionState: \(snapshot.cameraSessionState)"
        ].joined(separator: "\n")
    }

    private func metricsSectionBody() -> String {
        [
            snapshot.metricsSummary,
            snapshot.histogramCSV.isEmpty ? "" : "histogram16: \(snapshot.histogramCSV)"
        ]
        .filter { !$0.isEmpty }
        .joined(separator: "\n")
    }

    private func captureAndSaveSectionBody() -> String {
        [
            snapshot.captureURLSummary,
            snapshot.editorStateSummary,
            snapshot.latestRecipeSummary,
            snapshot.saveStateSummary,
            snapshot.latestError.map { "latestError: \($0)" } ?? ""
        ]
        .filter { !$0.isEmpty }
        .joined(separator: "\n")
    }

    private func eventsSectionBody() -> String {
        guard !events.isEmpty else {
            return "(empty)"
        }

        return events.map { event in
            let details = event.details
                .sorted(by: { $0.key < $1.key })
                .map { "\($0.key)=\($0.value)" }
                .joined(separator: ", ")

            return [
                "timestamp: \(event.timestamp.timeIntervalSinceReferenceDate)",
                "subsystem: \(event.subsystem)",
                "name: \(event.name)",
                "status: \(event.status.rawValue)",
                details.isEmpty ? nil : "details: \(details)"
            ]
            .compactMap { $0 }
            .joined(separator: " | ")
        }
        .joined(separator: "\n")
    }

    private func section(_ title: String, _ body: String) -> String {
        [
            "## \(title)",
            body.isEmpty ? "(empty)" : body
        ]
        .joined(separator: "\n")
    }

    private func thermalStateString(_ thermalState: ProcessInfo.ThermalState) -> String {
        switch thermalState {
        case .nominal:
            return "nominal"
        case .fair:
            return "fair"
        case .serious:
            return "serious"
        case .critical:
            return "critical"
        @unknown default:
            return "serious"
        }
    }
}
