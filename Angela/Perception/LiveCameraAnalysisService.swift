@preconcurrency import AVFoundation
import CoreImage
import Foundation
import OSLog

private struct UncheckedSampleBuffer: @unchecked Sendable {
    let value: CMSampleBuffer
}

final class LiveCameraAnalysisService: @unchecked Sendable {
    private static let logger = Logger(subsystem: "Angela", category: "LiveCameraAnalysis")

    private let queue = DispatchQueue(label: "Angela.LiveCameraAnalysis", qos: .userInitiated)
    private let config: RuntimeConfig
    private let exporter: FrameImageExporter
    private let metricsEstimator: FrameMetricsEstimator
    private let coordinator: FrameAnalysisCoordinator
    private let pipeline: LiveGuidancePipeline
    private let temporaryImageStore: TemporaryImageStore
    private let diagnosticsCenter: DebugDiagnosticsCenter
    private let ciContext = CIContext()

    var onGuidance: (@MainActor @Sendable (PhotoGuidanceResult) -> Void)?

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
        let entryTimestamp = Date()
        let thermalState = ProcessInfo.processInfo.thermalState
        let lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        let bufferedSample = UncheckedSampleBuffer(value: sampleBuffer)
        let diagnosticsCenter = self.diagnosticsCenter

        Task { [weak self, diagnosticsCenter, entryTimestamp, thermalState, lowPowerMode, orientation, bufferedSample] in
            guard let self else {
                return
            }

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

            let processingDecision = await self.coordinator.processingDecision(
                at: entryTimestamp,
                thermalState: thermalState,
                lowPowerMode: lowPowerMode
            )

            guard processingDecision == .accepted else {
                let reason = self.skipReasonString(for: processingDecision)
                await diagnosticsCenter.updateFrameDrop(
                    timestamp: entryTimestamp,
                    reason: reason
                )
                return
            }

            await diagnosticsCenter.updateFrameAccepted(timestamp: entryTimestamp)

            self.queue.async { [weak self, bufferedSample] in
                guard let self,
                      let pixelBuffer = CMSampleBufferGetImageBuffer(bufferedSample.value) else {
                    let failureAt = Date()
                    let imagePrepareMilliseconds = Self.elapsedMilliseconds(from: entryTimestamp, to: failureAt)
                    Task { [diagnosticsCenter] in
                        await diagnosticsCenter.recordEvent(
                            subsystem: "metrics",
                            name: "metrics_failed",
                            status: .failure,
                            details: [
                                "reason": "missingPixelBuffer"
                            ],
                            durationMilliseconds: imagePrepareMilliseconds,
                            timestamp: failureAt
                        )
                        await diagnosticsCenter.updateLatestInferenceDiagnostics(
                            InferenceDiagnostics(
                                modelLoaded: true,
                                imagePrepareMilliseconds: imagePrepareMilliseconds,
                                inferenceMilliseconds: 0,
                                generatedTokens: 0,
                                errorCode: "missingPixelBuffer"
                            )
                        )
                    }
                    return
                }

                let prepStartedAt = Date()
                let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
                guard let cgImage = self.ciContext.createCGImage(ciImage, from: ciImage.extent) else {
                    let failureAt = Date()
                    let imagePrepareMilliseconds = Self.elapsedMilliseconds(from: prepStartedAt, to: failureAt)
                    Task { [diagnosticsCenter] in
                        await diagnosticsCenter.recordEvent(
                            subsystem: "metrics",
                            name: "metrics_failed",
                            status: .failure,
                            details: [
                                "reason": "cgImageCreationFailed"
                            ],
                            durationMilliseconds: imagePrepareMilliseconds,
                            timestamp: failureAt
                        )
                        await diagnosticsCenter.updateLatestInferenceDiagnostics(
                            InferenceDiagnostics(
                                modelLoaded: true,
                                imagePrepareMilliseconds: imagePrepareMilliseconds,
                                inferenceMilliseconds: 0,
                                generatedTokens: 0,
                                errorCode: "cgImageCreationFailed"
                            )
                        )
                    }
                    return
                }

                do {
                    let metricsStartedAt = Date()
                    let metrics = try self.metricsEstimator.estimate(cgImage: cgImage, rollDegrees: 0)
                    let metricsCompletedAt = Date()
                    let metricsDuration = Self.elapsedMilliseconds(from: metricsStartedAt, to: metricsCompletedAt)
                    let metricsImagePrepareMilliseconds = Self.elapsedMilliseconds(from: prepStartedAt, to: metricsCompletedAt)
                    let longEdge = thermalState == .serious ? self.config.seriousThermalImageLongEdge : self.config.liveImageLongEdge
                    let snapshot = FrameChangeSnapshot(
                        timestamp: entryTimestamp,
                        averageLuma: metrics.averageLuma,
                        histogram16: metrics.histogram16,
                        rollDegrees: metrics.rollDegrees
                    )
                    let exported: ExportedFrameImage
                    do {
                        exported = try self.exporter.export(sampleBuffer: bufferedSample.value, longEdge: longEdge)
                    } catch {
                        let failureAt = Date()
                        Task { [diagnosticsCenter] in
                            await diagnosticsCenter.recordEvent(
                                subsystem: "frame",
                                name: "export_failed",
                                status: .failure,
                                details: [
                                    "reason": String(describing: error)
                                ],
                                timestamp: failureAt
                            )
                            await diagnosticsCenter.updateLatestInferenceDiagnostics(
                                InferenceDiagnostics(
                                    modelLoaded: true,
                                    imagePrepareMilliseconds: metricsImagePrepareMilliseconds,
                                    inferenceMilliseconds: 0,
                                    generatedTokens: 0,
                                    errorCode: String(describing: error)
                                )
                            )
                        }
                        return
                    }
                    let preparedAt = Date()
                    let imagePrepareMilliseconds = Self.elapsedMilliseconds(from: prepStartedAt, to: preparedAt)

                    Task { [weak self] in
                        guard let self else {
                            return
                        }

                        await self.temporaryImageStore.track(exported.url)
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

                        let acceptanceOutcome = await self.coordinator.acceptanceOutcome(
                            snapshot: snapshot,
                            thermalState: thermalState,
                            lowPowerMode: lowPowerMode
                        )

                        guard acceptanceOutcome == .accepted else {
                            let reason = self.skipReasonString(for: acceptanceOutcome)
                            let dropTimestamp = Date()
                            await self.temporaryImageStore.remove(exported.url)
                            await self.diagnosticsCenter.updateFrameDrop(
                                timestamp: dropTimestamp,
                                reason: reason
                            )
                            return
                        }

                        let input = FrameAnalysisInput(
                            frameID: UUID(),
                            timestamp: entryTimestamp,
                            orientation: orientation,
                            mode: .live,
                            imageFileURL: exported.url,
                            imageSize: exported.size,
                            subjectCandidates: [],
                            cropCandidates: [
                                CandidateRect(rect: CGRect(x: 0, y: 0, width: 1, height: 1), source: "center")
                            ],
                            metrics: metrics,
                            thermalCondition: ThermalCondition(processInfoState: thermalState)
                        )

                        await self.pipeline.markAcceptedFrame(input.frameID)
                        await self.coordinator.markInferenceStarted()

                        let guidanceStartedAt = Date()
                        await self.diagnosticsCenter.recordEvent(
                            subsystem: "guidance",
                            name: "guidance_started",
                            status: .info,
                            details: [
                                "frameID": input.frameID.uuidString
                            ],
                            timestamp: guidanceStartedAt
                        )

                        do {
                            let analysis = try await self.pipeline.analyze(input)
                            let guidanceCompletedAt = Date()
                            let inferenceMilliseconds = Self.elapsedMilliseconds(
                                from: guidanceStartedAt,
                                to: guidanceCompletedAt
                            )

                            await self.coordinator.markInferenceFinished()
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
                            let inferenceMilliseconds = Self.elapsedMilliseconds(
                                from: guidanceStartedAt,
                                to: guidanceFailedAt
                            )

                            await self.coordinator.markInferenceFinished()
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
                    Task { [diagnosticsCenter] in
                        await diagnosticsCenter.recordEvent(
                            subsystem: "metrics",
                            name: "metrics_failed",
                            status: .failure,
                            details: [
                                "reason": String(describing: error)
                            ],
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
                    Self.logger.error("Live frame analysis failed: \(String(describing: error), privacy: .public)")
                }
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
