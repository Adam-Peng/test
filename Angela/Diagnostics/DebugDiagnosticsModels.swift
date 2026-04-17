import Foundation

struct DebugEvent: Equatable, Sendable {
    enum Status: String, Sendable {
        case success
        case failure
    }

    let timestamp: Date
    let subsystem: String
    let name: String
    let status: Status
    let details: [String: String]
}

struct DebugSnapshot: Equatable, Sendable {
    var sessionSummary: String
    var runtimeConfigSummary: String
    var deviceStateSummary: String
    var thermalState: String
    var lowPowerMode: Bool
    var cameraAccessState: String
    var cameraSessionState: String
    var cameraStateSummary: String
    var metricsSummary: String
    var histogramCSV: String
    var inferenceDiagnosticsSummary: String
    var guidanceSummary: String
    var captureURLSummary: String
    var editorStateSummary: String
    var latestRecipeSummary: String
    var saveStateSummary: String
    var latestError: String?

    static let empty = DebugSnapshot(
        sessionSummary: "",
        runtimeConfigSummary: "",
        deviceStateSummary: "",
        thermalState: "",
        lowPowerMode: false,
        cameraAccessState: "",
        cameraSessionState: "",
        cameraStateSummary: "",
        metricsSummary: "",
        histogramCSV: "",
        inferenceDiagnosticsSummary: "",
        guidanceSummary: "",
        captureURLSummary: "",
        editorStateSummary: "",
        latestRecipeSummary: "",
        saveStateSummary: "",
        latestError: nil
    )
}
