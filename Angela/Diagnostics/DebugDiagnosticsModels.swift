import Foundation

struct DebugEvent: Equatable, Sendable {
    enum Status: String, Sendable {
        case success
        case failure
        case info
    }

    let timestamp: Date
    let subsystem: String
    let name: String
    let status: Status
    let durationMilliseconds: Int?
    let details: [String: String]
}

struct DebugSnapshot: Equatable, Sendable {
    var sessionStartedAt: Date?
    var appVersion: String?
    var buildNumber: String?
    var systemVersion: String?
    var deviceModel: String?

    var thermalState: String
    var lowPowerMode: Bool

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
    var latestInferenceOutput: String?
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
        thermalState: "",
        lowPowerMode: false,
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
        latestInferenceOutput: nil,
        latestGuidanceSummary: [:],
        latestCaptureURL: nil,
        latestEditorState: nil,
        latestRecipeSummary: [:],
        latestSaveSummary: [:],
        latestErrorDescription: nil
    )
}
