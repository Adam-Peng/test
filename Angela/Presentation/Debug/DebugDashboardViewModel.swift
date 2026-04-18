import Foundation
import SwiftUI
import UIKit

struct DebugDashboardSection: Identifiable, Equatable {
    let title: String
    let lines: [String]

    var id: String { title }
}

@MainActor
final class DebugDashboardViewModel: ObservableObject {
    @Published private(set) var snapshot: DebugSnapshot = .empty
    @Published private(set) var events: [DebugEvent] = []
    @Published private(set) var snapshotSections: [DebugDashboardSection] = []
    @Published private(set) var eventRows: [String] = []
    @Published private(set) var copyableReport: String = ""

    private let diagnosticsCenter: DebugDiagnosticsCenter

    init(diagnosticsCenter: DebugDiagnosticsCenter) {
        self.diagnosticsCenter = diagnosticsCenter
        Task { await reload() }
    }

    func reload() async {
        let snapshot = await diagnosticsCenter.snapshotValue()
        let events = await diagnosticsCenter.eventsSnapshot()
        self.snapshot = snapshot
        self.events = events
        snapshotSections = Self.makeSnapshotSections(snapshot)
        eventRows = events.isEmpty ? ["(empty)"] : events.map(Self.describe(event:))
        copyableReport = await diagnosticsCenter.makeReport()
    }

    func copyReport() async {
        await reload()
        UIPasteboard.general.string = copyableReport
    }

    func clearSessionLog() async {
        await diagnosticsCenter.clearSessionLog()
        await reload()
    }

    var snapshotDescription: String {
        snapshotSections
            .map { section in
                ([section.title] + section.lines).joined(separator: "\n")
            }
            .joined(separator: "\n\n")
    }

    var eventsDescription: String {
        eventRows.joined(separator: "\n")
    }

    private static func makeSnapshotSections(_ snapshot: DebugSnapshot) -> [DebugDashboardSection] {
        [
            DebugDashboardSection(
                title: "Session",
                lines: [
                    line("sessionStartedAt", formatDate(snapshot.sessionStartedAt)),
                    line("appVersion", snapshot.appVersion),
                    line("buildNumber", snapshot.buildNumber),
                    line("systemVersion", snapshot.systemVersion),
                    line("deviceModel", snapshot.deviceModel)
                ]
            ),
            DebugDashboardSection(
                title: "Runtime Config",
                lines: sortedLines(snapshot.runtimeConfigSummary)
            ),
            DebugDashboardSection(
                title: "Device State",
                lines: [
                    line("thermalState", snapshot.thermalState),
                    line("lowPowerMode", String(snapshot.lowPowerMode))
                ]
            ),
            DebugDashboardSection(
                title: "Camera State",
                lines: [
                    line("latestCameraAccessState", snapshot.latestCameraAccessState),
                    line("latestCameraSessionState", snapshot.latestCameraSessionState),
                    line("lastFrameReceivedAt", formatDate(snapshot.lastFrameReceivedAt)),
                    line("lastFrameProcessedAt", formatDate(snapshot.lastFrameProcessedAt)),
                    line("lastFrameDroppedAt", formatDate(snapshot.lastFrameDroppedAt)),
                    line("lastThrottleReason", snapshot.lastThrottleReason)
                ]
            ),
            DebugDashboardSection(
                title: "Latest Metrics",
                lines: sortedLines(snapshot.latestMetricsSummary) + [
                    line("latestHistogramCSV", snapshot.latestHistogramCSV)
                ]
            ),
            DebugDashboardSection(
                title: "Latest Inference Diagnostics",
                lines: inferenceLines(snapshot.latestInferenceDiagnostics, output: snapshot.latestInferenceOutput)
            ),
            DebugDashboardSection(
                title: "Latest Guidance",
                lines: sortedLines(snapshot.latestGuidanceSummary)
            ),
            DebugDashboardSection(
                title: "Capture And Save State",
                lines: [
                    line("latestCaptureURL", snapshot.latestCaptureURL),
                    line("latestEditorState", snapshot.latestEditorState),
                    line("latestErrorDescription", snapshot.latestErrorDescription)
                ] + sortedLines(snapshot.latestRecipeSummary)
                    + sortedLines(snapshot.latestSaveSummary)
            )
        ]
    }

    private static func inferenceLines(_ diagnostics: InferenceDiagnostics?, output: String?) -> [String] {
        guard let diagnostics else {
            return [
                line("latestInferenceDiagnostics", "(empty)"),
                line("latestInferenceOutput", output)
            ]
        }

        return [
            line("modelLoaded", String(diagnostics.modelLoaded)),
            line("imagePrepareMilliseconds", String(diagnostics.imagePrepareMilliseconds)),
            line("inferenceMilliseconds", String(diagnostics.inferenceMilliseconds)),
            line("generatedTokens", String(diagnostics.generatedTokens)),
            line("errorCode", diagnostics.errorCode),
            line("latestInferenceOutput", output)
        ]
    }

    private static func sortedLines(_ values: [String: String]) -> [String] {
        if values.isEmpty {
            return ["(empty)"]
        }

        return values.keys.sorted().map { key in
            line(key, values[key])
        }
    }

    private static func describe(event: DebugEvent) -> String {
        var components = [
            "timestamp=\(formatDate(event.timestamp))",
            "subsystem=\(event.subsystem)",
            "name=\(event.name)",
            "status=\(event.status.rawValue)"
        ]

        if let durationMilliseconds = event.durationMilliseconds {
            components.append("durationMilliseconds=\(durationMilliseconds)")
        }

        if !event.details.isEmpty {
            let details = event.details.keys.sorted().map { key in
                "\(key)=\(event.details[key] ?? "")"
            }.joined(separator: ", ")
            components.append("details=\(details)")
        }

        return components.joined(separator: " | ")
    }

    private static func line(_ key: String, _ value: String?) -> String {
        "\(key): \(value ?? "")"
    }

    private static func formatDate(_ date: Date?) -> String {
        guard let date else {
            return ""
        }

        return String(format: "%.3f", date.timeIntervalSinceReferenceDate)
    }
}
