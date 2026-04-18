@preconcurrency import AVFoundation
import Foundation
import OSLog

private struct UncheckedSampleBuffer: @unchecked Sendable {
    let value: CMSampleBuffer
}

final class LiveCameraAnalysisService: @unchecked Sendable, PostCaptureAnalyzing {
    private static let logger = Logger(subsystem: "Angela", category: "LiveCameraAnalysis")

    private let queue = DispatchQueue(label: "Angela.LiveCameraAnalysis", qos: .userInitiated)
    private let config: RuntimeConfig
    private let exporter: FrameImageExporter
    private let metricsEstimator: FrameMetricsEstimator
    private let subjectDetector: VisionSubjectDetector
    private let coordinator: FrameAnalysisCoordinator
    private let pipeline: LiveGuidancePipeline
    private let temporaryImageStore: TemporaryImageStore
    private let diagnosticsCenter: DebugDiagnosticsCenter

    var onGuidance: (@MainActor @Sendable (PhotoGuidanceResult) -> Void)?

    init(
        config: RuntimeConfig,
        exporter: FrameImageExporter,
        metricsEstimator: FrameMetricsEstimator,
        subjectDetector: VisionSubjectDetector,
        coordinator: FrameAnalysisCoordinator,
        pipeline: LiveGuidancePipeline,
        temporaryImageStore: TemporaryImageStore,
        diagnosticsCenter: DebugDiagnosticsCenter
    ) {
        self.config = config
        self.exporter = exporter
        self.metricsEstimator = metricsEstimator
        self.subjectDetector = subjectDetector
        self.coordinator = coordinator
        self.pipeline = pipeline
        self.temporaryImageStore = temporaryImageStore
        self.diagnosticsCenter = diagnosticsCenter
    }

    func handle(sampleBuffer: CMSampleBuffer, orientation: CameraOrientation) {
        let entryTimestamp = Date()
        let thermalState = ProcessInfo.processInfo.thermalState
        let lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        let bufferedSample = UncheckedSampleBuffer(value: sampleBuffer)

        if config.enableFrameDiagnostics {
            let diagnosticsCenter = self.diagnosticsCenter
            Task { [diagnosticsCenter, entryTimestamp, thermalState, lowPowerMode, orientation] in
                await diagnosticsCenter.recordEvent(
                    subsystem: "frame",
                    name: "frame_received",
                    status: .info,
                    details: [
                        "orientation": orientation.rawValue,
                        "thermalState": String(describing: thermalState),
                        "lowPowerMode": String(lowPowerMode)
                    ],
                    timestamp: entryTimestamp
                )
                await diagnosticsCenter.updateFrameReceived(timestamp: entryTimestamp)
                await diagnosticsCenter.updateThermalState(thermalState, lowPowerMode: lowPowerMode)
            }
        }

        let processingDecision = coordinator.processingDecision(
            at: entryTimestamp,
            thermalState: thermalState,
            lowPowerMode: lowPowerMode
        )

        guard processingDecision == .accepted else {
            guard config.enableFrameDiagnostics else {
                return
            }

            let diagnosticsCenter = self.diagnosticsCenter
            let reason = skipReasonString(for: processingDecision)
            Task { [diagnosticsCenter, entryTimestamp, reason] in
                await diagnosticsCenter.updateFrameDrop(timestamp: entryTimestamp, reason: reason, recordEvent: true)
            }
            return
        }

        if config.enableFrameDiagnostics {
            let diagnosticsCenter = self.diagnosticsCenter
            Task { [diagnosticsCenter, entryTimestamp] in
                await diagnosticsCenter.updateFrameAccepted(timestamp: entryTimestamp, recordEvent: true)
            }
        }

        queue.async { [weak self, bufferedSample] in
            self?.analyzeAcceptedFrame(
                bufferedSample,
                entryTimestamp: entryTimestamp,
                thermalState: thermalState,
                lowPowerMode: lowPowerMode,
                orientation: orientation
            )
        }
    }

    func analyzeCapturedPhoto(_ photo: CapturedPhoto) async -> PhotoGuidanceResult? {
        let prepared: PreparedAnalysisImage
        let prepStartedAt = Date()

        do {
            prepared = try exporter.prepare(imageURL: photo.fileURL, longEdge: config.postCaptureImageLongEdge)
        } catch {
            await diagnosticsCenter.updateLatestInferenceDiagnostics(
                InferenceDiagnostics(
                    modelLoaded: true,
                    imagePrepareMilliseconds: Self.elapsedMilliseconds(from: prepStartedAt, to: Date()),
                    inferenceMilliseconds: 0,
                    generatedTokens: 0,
                    errorCode: String(describing: error)
                )
            )
            return nil
        }

        do {
            let metrics = try metricsEstimator.estimate(cgImage: prepared.cgImage, rollDegrees: 0)
            let subjectCandidates = subjectDetector.detectCandidates(in: prepared.cgImage)
            let input = PostCaptureAnalysisPipeline.makeInput(
                photo: photo,
                imageSize: prepared.size,
                metrics: metrics,
                analysisImageURL: prepared.url,
                subjectCandidates: subjectCandidates
            )
            await temporaryImageStore.track(prepared.url)

            coordinator.markInferenceStarted()
            let guidanceStartedAt = Date()
            defer { coordinator.markInferenceFinished() }

            let analysis = try await pipeline.analyze(input)
            let latestInferenceOutput = Self.formatInferenceOutput(analysis.rawResponses)
            await diagnosticsCenter.updateLatestInferenceOutput(latestInferenceOutput)
            await diagnosticsCenter.updateLatestInferenceDiagnostics(
                InferenceDiagnostics(
                    modelLoaded: true,
                    imagePrepareMilliseconds: Self.elapsedMilliseconds(from: prepStartedAt, to: guidanceStartedAt),
                    inferenceMilliseconds: Self.elapsedMilliseconds(from: guidanceStartedAt, to: Date()),
                    generatedTokens: analysis.generatedTokens,
                    errorCode: analysis.failureReason
                )
            )
            return analysis.guidance
        } catch {
            await diagnosticsCenter.updateLatestInferenceDiagnostics(
                InferenceDiagnostics(
                    modelLoaded: true,
                    imagePrepareMilliseconds: Self.elapsedMilliseconds(from: prepStartedAt, to: Date()),
                    inferenceMilliseconds: 0,
                    generatedTokens: 0,
                    errorCode: String(describing: error)
                )
            )
            Self.logger.error("Captured photo analysis failed: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    private func analyzeAcceptedFrame(
        _ bufferedSample: UncheckedSampleBuffer,
        entryTimestamp: Date,
        thermalState: ProcessInfo.ThermalState,
        lowPowerMode: Bool,
        orientation: CameraOrientation
    ) {
        let prepStartedAt = Date()
        let longEdge = thermalState == .serious ? config.seriousThermalImageLongEdge : config.liveImageLongEdge
        let prepared: PreparedAnalysisImage

        do {
            prepared = try exporter.prepare(sampleBuffer: bufferedSample.value, longEdge: longEdge)
        } catch {
            let failureAt = Date()
            let imagePrepareMilliseconds = Self.elapsedMilliseconds(from: prepStartedAt, to: failureAt)
            let diagnosticsCenter = self.diagnosticsCenter
            Task { [diagnosticsCenter, failureAt, imagePrepareMilliseconds] in
                await diagnosticsCenter.recordEvent(
                    subsystem: "frame",
                    name: "export_failed",
                    status: .failure,
                    details: ["reason": String(describing: error)],
                    timestamp: failureAt
                )
                await diagnosticsCenter.updateLatestInferenceDiagnostics(
                    InferenceDiagnostics(
                        modelLoaded: true,
                        imagePrepareMilliseconds: imagePrepareMilliseconds,
                        inferenceMilliseconds: 0,
                        generatedTokens: 0,
                        errorCode: String(describing: error)
                    )
                )
            }
            return
        }

        do {
            let metricsStartedAt = Date()
            let metrics = try metricsEstimator.estimate(cgImage: prepared.cgImage, rollDegrees: 0)
            let metricsCompletedAt = Date()
            let metricsDuration = Self.elapsedMilliseconds(from: metricsStartedAt, to: metricsCompletedAt)
            let imagePrepareMilliseconds = Self.elapsedMilliseconds(from: prepStartedAt, to: metricsCompletedAt)
            let subjectCandidates = subjectDetector.detectCandidates(in: prepared.cgImage)
            let snapshot = FrameChangeSnapshot(
                timestamp: entryTimestamp,
                averageLuma: metrics.averageLuma,
                histogram16: metrics.histogram16,
                rollDegrees: metrics.rollDegrees
            )

            Task { [weak self] in
                guard let self else {
                    return
                }

                await self.temporaryImageStore.track(prepared.url)
                await self.diagnosticsCenter.recordEvent(
                    subsystem: "metrics",
                    name: "metrics_completed",
                    status: .success,
                    details: [
                        "averageLuma": String(metrics.averageLuma),
                        "contrastScore": String(metrics.contrastScore)
                    ],
                    durationMilliseconds: metricsDuration,
                    timestamp: metricsCompletedAt
                )
                await self.diagnosticsCenter.updateLatestMetrics(
                    averageLuma: metrics.averageLuma,
                    highlightRatio: metrics.highlightRatio,
                    shadowRatio: metrics.shadowRatio,
                    contrastScore: metrics.contrastScore,
                    rollDegrees: metrics.rollDegrees,
                    histogram16: metrics.histogram16
                )

                let acceptanceOutcome = self.coordinator.acceptanceOutcome(
                    snapshot: snapshot,
                    thermalState: thermalState,
                    lowPowerMode: lowPowerMode
                )

                guard acceptanceOutcome == .accepted else {
                    let reason = self.skipReasonString(for: acceptanceOutcome)
                    let dropTimestamp = Date()
                    await self.temporaryImageStore.remove(prepared.url)
                    if self.config.enableFrameDiagnostics {
                        await self.diagnosticsCenter.updateFrameDrop(timestamp: dropTimestamp, reason: reason, recordEvent: true)
                    }
                    return
                }

                let input = FrameAnalysisInput(
                    frameID: UUID(),
                    timestamp: entryTimestamp,
                    orientation: orientation,
                    mode: .live,
                    imageFileURL: prepared.url,
                    imageSize: prepared.size,
                    subjectCandidates: subjectCandidates,
                    cropCandidates: PostCaptureAnalysisPipeline.makeCropCandidates(from: subjectCandidates),
                    metrics: metrics,
                    thermalCondition: ThermalCondition(processInfoState: thermalState)
                )

                await self.pipeline.markAcceptedFrame(input.frameID)
                self.coordinator.markInferenceStarted()

                let guidanceStartedAt = Date()
                await self.diagnosticsCenter.recordEvent(
                    subsystem: "guidance",
                    name: "guidance_started",
                    status: .info,
                    details: ["frameID": input.frameID.uuidString],
                    timestamp: guidanceStartedAt
                )

                do {
                    let analysis = try await self.pipeline.analyze(input)
                    let guidanceCompletedAt = Date()
                    let inferenceMilliseconds = Self.elapsedMilliseconds(from: guidanceStartedAt, to: guidanceCompletedAt)

                    self.coordinator.markInferenceFinished()
                    let latestInferenceOutput = Self.formatInferenceOutput(analysis.rawResponses)
                    await self.diagnosticsCenter.updateLatestInferenceOutput(latestInferenceOutput)
                    await self.diagnosticsCenter.updateLatestInferenceDiagnostics(
                        InferenceDiagnostics(
                            modelLoaded: true,
                            imagePrepareMilliseconds: imagePrepareMilliseconds,
                            inferenceMilliseconds: inferenceMilliseconds,
                            generatedTokens: analysis.generatedTokens,
                            errorCode: analysis.failureReason
                        )
                    )

                    let eventName = analysis.failureReason == nil ? "guidance_completed" : "guidance_failed"
                    let eventStatus: DebugEvent.Status = analysis.failureReason == nil ? .success : .failure
                    var eventDetails: [String: String] = [
                        "frameID": input.frameID.uuidString,
                        "published": analysis.guidance == nil ? "false" : "true",
                        "generatedTokens": String(analysis.generatedTokens)
                    ]
                    if let failureReason = analysis.failureReason {
                        eventDetails["reason"] = failureReason
                    }
                    if let latestInferenceOutput {
                        eventDetails["rawOutput"] = latestInferenceOutput
                    }
                    await self.diagnosticsCenter.recordEvent(
                        subsystem: "guidance",
                        name: eventName,
                        status: eventStatus,
                        details: eventDetails,
                        durationMilliseconds: inferenceMilliseconds,
                        timestamp: guidanceCompletedAt
                    )

                    guard let guidance = analysis.guidance else {
                        return
                    }

                    await MainActor.run {
                        self.onGuidance?(guidance)
                    }
                } catch {
                    let guidanceFailedAt = Date()
                    let inferenceMilliseconds = Self.elapsedMilliseconds(from: guidanceStartedAt, to: guidanceFailedAt)

                    self.coordinator.markInferenceFinished()
                    await self.diagnosticsCenter.recordEvent(
                        subsystem: "guidance",
                        name: "guidance_failed",
                        status: .failure,
                        details: [
                            "frameID": input.frameID.uuidString,
                            "reason": String(describing: error)
                        ],
                        durationMilliseconds: inferenceMilliseconds,
                        timestamp: guidanceFailedAt
                    )
                    await self.diagnosticsCenter.updateLatestInferenceDiagnostics(
                        InferenceDiagnostics(
                            modelLoaded: true,
                            imagePrepareMilliseconds: imagePrepareMilliseconds,
                            inferenceMilliseconds: inferenceMilliseconds,
                            generatedTokens: 0,
                            errorCode: String(describing: error)
                        )
                    )
                    Self.logger.error("Live frame analysis failed: \(String(describing: error), privacy: .public)")
                }
            }
        } catch {
            let failureAt = Date()
            let imagePrepareMilliseconds = Self.elapsedMilliseconds(from: prepStartedAt, to: failureAt)
            let diagnosticsCenter = self.diagnosticsCenter
            Task { [diagnosticsCenter, failureAt, imagePrepareMilliseconds] in
                await diagnosticsCenter.recordEvent(
                    subsystem: "metrics",
                    name: "metrics_failed",
                    status: .failure,
                    details: ["reason": String(describing: error)],
                    durationMilliseconds: imagePrepareMilliseconds,
                    timestamp: failureAt
                )
                await diagnosticsCenter.updateLatestInferenceDiagnostics(
                    InferenceDiagnostics(
                        modelLoaded: true,
                        imagePrepareMilliseconds: imagePrepareMilliseconds,
                        inferenceMilliseconds: 0,
                        generatedTokens: 0,
                        errorCode: String(describing: error)
                    )
                )
            }
        }
    }

    private static func elapsedMilliseconds(from start: Date, to end: Date) -> Int {
        max(0, Int((end.timeIntervalSince(start) * 1000.0).rounded()))
    }

    private static func formatInferenceOutput(_ responses: [String]) -> String? {
        guard !responses.isEmpty else {
            return nil
        }

        return responses.enumerated()
            .map { index, response in
                "attempt\(index + 1): \(response)"
            }
            .joined(separator: "\n---\n")
    }

    private func skipReasonString(for decision: FrameAnalysisCoordinator.ThrottleOutcome) -> String {
        switch decision {
        case .accepted:
            return "accepted"
        case let .skipped(reason):
            return reason.rawValue
        }
    }
}
