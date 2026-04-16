@preconcurrency import AVFoundation
import CoreImage
import Foundation
import OSLog

final class LiveCameraAnalysisService: @unchecked Sendable {
    private static let logger = Logger(subsystem: "Angela", category: "LiveCameraAnalysis")

    private let queue = DispatchQueue(label: "Angela.LiveCameraAnalysis", qos: .userInitiated)
    private let config: RuntimeConfig
    private let exporter: FrameImageExporter
    private let metricsEstimator: FrameMetricsEstimator
    private let coordinator: FrameAnalysisCoordinator
    private let pipeline: LiveGuidancePipeline
    private let temporaryImageStore: TemporaryImageStore
    private let ciContext = CIContext()

    var onGuidance: (@MainActor @Sendable (PhotoGuidanceResult) -> Void)?

    init(
        config: RuntimeConfig,
        exporter: FrameImageExporter,
        metricsEstimator: FrameMetricsEstimator,
        coordinator: FrameAnalysisCoordinator,
        pipeline: LiveGuidancePipeline,
        temporaryImageStore: TemporaryImageStore
    ) {
        self.config = config
        self.exporter = exporter
        self.metricsEstimator = metricsEstimator
        self.coordinator = coordinator
        self.pipeline = pipeline
        self.temporaryImageStore = temporaryImageStore
    }

    func handle(sampleBuffer: CMSampleBuffer, orientation: CameraOrientation) {
        queue.async { [weak self] in
            guard let self,
                  let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
                return
            }

            let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
            guard let cgImage = self.ciContext.createCGImage(ciImage, from: ciImage.extent) else {
                return
            }

            do {
                let metrics = try self.metricsEstimator.estimate(cgImage: cgImage, rollDegrees: 0)
                let snapshot = FrameChangeSnapshot(
                    timestamp: Date(),
                    averageLuma: metrics.averageLuma,
                    histogram16: metrics.histogram16,
                    rollDegrees: metrics.rollDegrees
                )
                let exported = try self.exporter.export(sampleBuffer: sampleBuffer, longEdge: self.config.liveImageLongEdge)

                Task {
                    await self.temporaryImageStore.track(exported.url)

                    let accepted = await self.coordinator.shouldAccept(
                        snapshot: snapshot,
                        thermalState: ProcessInfo.processInfo.thermalState,
                        lowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled
                    )

                    guard accepted else {
                        await self.temporaryImageStore.remove(exported.url)
                        return
                    }

                    let input = FrameAnalysisInput(
                        frameID: UUID(),
                        timestamp: Date(),
                        orientation: orientation,
                        mode: .live,
                        imageFileURL: exported.url,
                        imageSize: exported.size,
                        subjectCandidates: [],
                        cropCandidates: [
                            CandidateRect(rect: CGRect(x: 0, y: 0, width: 1, height: 1), source: "center")
                        ],
                        metrics: metrics,
                        thermalCondition: ThermalCondition(processInfoState: ProcessInfo.processInfo.thermalState)
                    )

                    await self.pipeline.markAcceptedFrame(input.frameID)
                    await self.coordinator.markInferenceStarted()

                    do {
                        let guidance = try await self.pipeline.analyze(input)
                        await self.coordinator.markInferenceFinished()

                        guard let guidance else {
                            return
                        }

                        await MainActor.run {
                            self.onGuidance?(guidance)
                        }
                    } catch {
                        await self.coordinator.markInferenceFinished()
                        Self.logger.error("Live frame analysis failed: \(String(describing: error), privacy: .public)")
                    }
                }
            } catch {
                Self.logger.error("Live frame analysis failed: \(String(describing: error), privacy: .public)")
            }
        }
    }
}
