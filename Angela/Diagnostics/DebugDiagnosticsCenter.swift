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
        snapshot.sessionStartedAt = now()
        snapshot.appVersion = appVersion
        snapshot.buildNumber = buildNumber
        snapshot.systemVersion = systemVersion
        snapshot.deviceModel = deviceModel
        recordEvent(
            subsystem: "session",
            name: "app_launched",
            status: .info,
            details: [
                "appVersion": appVersion,
                "buildNumber": buildNumber,
                "systemVersion": systemVersion,
                "deviceModel": deviceModel
            ],
            timestamp: snapshot.sessionStartedAt
        )
    }

    func updateRuntimeConfig(_ config: RuntimeConfig) {
        snapshot.runtimeConfigSummary = [
            "liveAnalysisFPS": String(config.liveAnalysisFPS),
            "seriousThermalAnalysisFPS": String(config.seriousThermalAnalysisFPS),
            "liveImageLongEdge": String(config.liveImageLongEdge),
            "seriousThermalImageLongEdge": String(config.seriousThermalImageLongEdge),
            "postCaptureImageLongEdge": String(config.postCaptureImageLongEdge),
            "enableFrameDiagnostics": String(config.enableFrameDiagnostics),
            "liveMaxTokens": String(config.liveMaxTokens),
            "liveRetryMaxTokens": String(config.liveRetryMaxTokens),
            "postCaptureMaxTokens": String(config.postCaptureMaxTokens),
            "postCaptureRetryMaxTokens": String(config.postCaptureRetryMaxTokens),
            "enabledLUTIDs": config.enabledLUTIDs.joined(separator: ",")
        ]
    }

    func updateThermalState(_ thermalState: ProcessInfo.ThermalState, lowPowerMode: Bool) {
        snapshot.thermalState = thermalStateString(thermalState)
        snapshot.lowPowerMode = lowPowerMode
    }

    func updateFrameDrop(timestamp: Date, reason: String, recordEvent shouldRecordEvent: Bool = true) {
        if updateIfNewer(timestamp, current: &snapshot.lastFrameDroppedAt) {
            snapshot.lastThrottleReason = reason
        }
        if shouldRecordEvent {
            recordEvent(
                subsystem: "frame",
                name: "frame_dropped",
                status: .failure,
                details: ["reason": reason],
                timestamp: timestamp
            )
        }
    }

    func updateFrameReceived(timestamp: Date) {
        _ = updateIfNewer(timestamp, current: &snapshot.lastFrameReceivedAt)
    }

    func updateFrameAccepted(timestamp: Date, recordEvent shouldRecordEvent: Bool = true) {
        _ = updateIfNewer(timestamp, current: &snapshot.lastFrameProcessedAt)
        if shouldRecordEvent {
            recordEvent(
                subsystem: "frame",
                name: "frame_accepted",
                status: .info,
                details: [:],
                timestamp: timestamp
            )
        }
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
        snapshot.latestHistogramCSV = histogramCSV(histogram16)
    }

    func updateLatestInferenceDiagnostics(_ diagnostics: InferenceDiagnostics) {
        snapshot.latestInferenceDiagnostics = diagnostics
    }

    func updateLatestInferenceOutput(_ output: String?) {
        snapshot.latestInferenceOutput = output
    }

    func updateLatestGuidance(_ guidance: PhotoGuidanceResult?) {
        guard let guidance else {
            snapshot.latestGuidanceSummary = [:]
            return
        }

        snapshot.latestGuidanceSummary = [
            "schemaVersion": String(guidance.schemaVersion),
            "sceneType": guidance.sceneType,
            "lutID": guidance.lutID,
            "confidence": String(guidance.confidence),
            "whiteBalanceShift": guidance.whiteBalanceShift.rawValue,
            "subjectBBox": formatRect(guidance.subjectBBox),
            "cropRect": formatRect(guidance.cropRect),
            "suggestions": guidance.suggestions.map { suggestion in
                "\(suggestion.category.rawValue):\(suggestion.title):\(suggestion.reason):\(suggestion.confidence)"
            }.joined(separator: " | ")
        ]
    }

    func recordEvent(
        subsystem: String,
        name: String,
        status: DebugEvent.Status,
        details: [String: String],
        durationMilliseconds: Int? = nil,
        timestamp: Date? = nil
    ) {
        let event = DebugEvent(
            timestamp: timestamp ?? now(),
            subsystem: subsystem,
            name: name,
            status: status,
            durationMilliseconds: durationMilliseconds,
            details: details
        )
        events.append(event)

        if events.count > maxEvents {
            events.removeFirst(events.count - maxEvents)
        }
    }

    func clearSessionLog() {
        events.removeAll(keepingCapacity: true)
    }

    func makeReport() -> String {
        [
            section("Session", sessionLines()),
            section("Runtime Config", keyValueLines(snapshot.runtimeConfigSummary)),
            section("Device State", deviceStateLines()),
            section("Camera State", cameraStateLines()),
            section("Latest Metrics", metricsLines()),
            section("Latest Inference Diagnostics", inferenceDiagnosticsLines()),
            section("Latest Guidance", keyValueLines(snapshot.latestGuidanceSummary)),
            section("Capture And Save State", captureAndSaveLines()),
            section("Event Summary", eventSummaryLines()),
            section("Events", eventLines())
        ]
        .joined(separator: "\n")
    }

    private func sessionLines() -> [String] {
        [
            "sessionStartedAt: \(formatDate(snapshot.sessionStartedAt))",
            "appVersion: \(snapshot.appVersion ?? "")",
            "buildNumber: \(snapshot.buildNumber ?? "")",
            "systemVersion: \(snapshot.systemVersion ?? "")",
            "deviceModel: \(snapshot.deviceModel ?? "")"
        ]
    }

    private func deviceStateLines() -> [String] {
        [
            "thermalState: \(snapshot.thermalState)",
            "lowPowerMode: \(snapshot.lowPowerMode)"
        ]
    }

    private func cameraStateLines() -> [String] {
        [
            "latestCameraAccessState: \(snapshot.latestCameraAccessState ?? "")",
            "latestCameraSessionState: \(snapshot.latestCameraSessionState ?? "")",
            "lastFrameReceivedAt: \(formatDate(snapshot.lastFrameReceivedAt))",
            "lastFrameProcessedAt: \(formatDate(snapshot.lastFrameProcessedAt))",
            "lastFrameDroppedAt: \(formatDate(snapshot.lastFrameDroppedAt))",
            "lastThrottleReason: \(snapshot.lastThrottleReason ?? "")"
        ]
    }

    private func metricsLines() -> [String] {
        let summary = keyValueLines(snapshot.latestMetricsSummary)
        let histogram = snapshot.latestHistogramCSV.map { ["latestHistogramCSV: \($0)"] } ?? []
        return summary + histogram
    }

    private func inferenceDiagnosticsLines() -> [String] {
        guard let diagnostics = snapshot.latestInferenceDiagnostics else {
            return ["latestInferenceDiagnostics: (empty)"]
        }

        return [
            "modelLoaded: \(diagnostics.modelLoaded)",
            "imagePrepareMilliseconds: \(diagnostics.imagePrepareMilliseconds)",
            "inferenceMilliseconds: \(diagnostics.inferenceMilliseconds)",
            "generatedTokens: \(diagnostics.generatedTokens)",
            "errorCode: \(diagnostics.errorCode ?? "")"
        ] + [snapshot.latestInferenceOutput.map { "latestInferenceOutput: \($0)" } ?? "latestInferenceOutput: "]
    }

    private func captureAndSaveLines() -> [String] {
        return [
            "latestCaptureURL: \(snapshot.latestCaptureURL ?? "")",
            "latestEditorState: \(snapshot.latestEditorState ?? "")"
        ] + keyValueLines(snapshot.latestRecipeSummary)
            + keyValueLines(snapshot.latestSaveSummary)
            + ["latestErrorDescription: \(snapshot.latestErrorDescription ?? "")"]
    }

    private func eventLines() -> [String] {
        guard !events.isEmpty else {
            return ["(empty)"]
        }

        return events.map { event in
            var lines = [
                "timestamp: \(formatDate(event.timestamp))",
                "subsystem: \(event.subsystem)",
                "name: \(event.name)",
                "status: \(event.status.rawValue)"
            ]

            if let durationMilliseconds = event.durationMilliseconds {
                lines.append("durationMilliseconds: \(durationMilliseconds)")
            }

            let details = keyValueLine(event.details)
            if !details.isEmpty {
                lines.append("details: \(details)")
            }

            return lines
        }
        .map { $0.joined(separator: " | ") }
    }

    private func eventSummaryLines() -> [String] {
        guard !events.isEmpty else {
            return ["(empty)"]
        }

        let summary = Dictionary(grouping: events) { event in
            var key = "\(event.subsystem)/\(event.name)/\(event.status.rawValue)"
            if let reason = event.details["reason"], !reason.isEmpty {
                key += " reason=\(reason)"
            }
            return key
        }

        return summary
            .map { key, groupedEvents in
                (key: key, count: groupedEvents.count)
            }
            .sorted { lhs, rhs in
                if lhs.count == rhs.count {
                    return lhs.key < rhs.key
                }
                return lhs.count > rhs.count
            }
            .map { "\($0.key): \($0.count)" }
    }

    private func section(_ title: String, _ lines: [String]) -> String {
        [
            "## \(title)",
            lines.joined(separator: "\n")
        ]
        .joined(separator: "\n")
    }

    private func keyValueLines(_ values: [String: String]) -> [String] {
        values.keys.sorted().map { key in
            "\(key): \(values[key] ?? "")"
        }
    }

    private func keyValueLine(_ values: [String: String]) -> String {
        values.keys.sorted().map { key in
            "\(key)=\(values[key] ?? "")"
        }
        .joined(separator: ", ")
    }

    private func histogramCSV(_ histogram16: [Double]) -> String {
        guard histogram16.count == 16 else {
            return "<invalid-count:\(histogram16.count)>"
        }

        return histogram16.map { String($0) }.joined(separator: ",")
    }

    private func formatDate(_ date: Date?) -> String {
        guard let date else { return "" }
        let value = date.timeIntervalSinceReferenceDate
        return value.rounded() == value ? String(Int(value)) : String(value)
    }

    private func formatRect(_ rect: CGRect) -> String {
        "(\(rect.origin.x),\(rect.origin.y),\(rect.size.width),\(rect.size.height))"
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

    private func updateIfNewer(_ timestamp: Date, current: inout Date?) -> Bool {
        guard let existing = current else {
            current = timestamp
            return true
        }

        guard timestamp >= existing else {
            return false
        }

        current = timestamp
        return true
    }
}
