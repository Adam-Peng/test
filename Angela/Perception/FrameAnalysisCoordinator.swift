import Foundation

final class FrameAnalysisCoordinator: @unchecked Sendable {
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

    private let config: RuntimeConfig
    private let frameChangePolicy: FrameChangePolicy
    private let stateLock = NSLock()
    private var lastAcceptedSnapshot: FrameChangeSnapshot?
    private var lastProcessedFrameAt: Date?
    private var inferenceDepth = 0

    init(config: RuntimeConfig, frameChangePolicy: FrameChangePolicy = .v1) {
        self.config = config
        self.frameChangePolicy = frameChangePolicy
    }

    func shouldProcessFrame(at timestamp: Date, thermalState: ProcessInfo.ThermalState, lowPowerMode: Bool) -> Bool {
        processingDecision(at: timestamp, thermalState: thermalState, lowPowerMode: lowPowerMode) == .accepted
    }

    func shouldAccept(snapshot: FrameChangeSnapshot, thermalState: ProcessInfo.ThermalState, lowPowerMode: Bool) -> Bool {
        acceptanceOutcome(snapshot: snapshot, thermalState: thermalState, lowPowerMode: lowPowerMode) == .accepted
    }

    func processingDecision(
        at timestamp: Date,
        thermalState: ProcessInfo.ThermalState,
        lowPowerMode: Bool
    ) -> ThrottleOutcome {
        stateLock.withLock {
            guard inferenceDepth == 0 else {
                return .skipped(.inferenceBusy)
            }

            guard !lowPowerMode else {
                return .skipped(.lowPowerMode)
            }

            guard thermalState != .critical else {
                return .skipped(.thermalCritical)
            }

            let minimumInterval = minimumFrameInterval(for: thermalState)
            if let lastProcessedFrameAt, timestamp.timeIntervalSince(lastProcessedFrameAt) < minimumInterval {
                return .skipped(.intervalTooShort)
            }

            lastProcessedFrameAt = timestamp
            return .accepted
        }
    }

    func acceptanceOutcome(
        snapshot: FrameChangeSnapshot,
        thermalState: ProcessInfo.ThermalState,
        lowPowerMode: Bool
    ) -> ThrottleOutcome {
        stateLock.withLock {
            guard inferenceDepth == 0 else {
                return .skipped(.inferenceBusy)
            }

            guard !lowPowerMode else {
                return .skipped(.lowPowerMode)
            }

            guard thermalState != .critical else {
                return .skipped(.thermalCritical)
            }

            let accepted = frameChangePolicy.shouldAccept(current: snapshot, previous: lastAcceptedSnapshot)
            if accepted {
                lastAcceptedSnapshot = snapshot
                return .accepted
            }

            return .skipped(.insufficientChange)
        }
    }

    func markInferenceStarted() {
        stateLock.withLock {
            inferenceDepth += 1
        }
    }

    func markInferenceFinished() {
        stateLock.withLock {
            inferenceDepth = max(0, inferenceDepth - 1)
        }
    }

    func setInferenceBusyForTesting(_ value: Bool) {
        stateLock.withLock {
            inferenceDepth = value ? 1 : 0
        }
    }

    func shouldProcessFrameForTesting(at timestamp: Date, thermalState: ProcessInfo.ThermalState, lowPowerMode: Bool) -> Bool {
        shouldProcessFrame(at: timestamp, thermalState: thermalState, lowPowerMode: lowPowerMode)
    }

    func processingDecisionForTesting(
        at timestamp: Date,
        thermalState: ProcessInfo.ThermalState,
        lowPowerMode: Bool
    ) -> ThrottleOutcome {
        processingDecision(at: timestamp, thermalState: thermalState, lowPowerMode: lowPowerMode)
    }

    func shouldAcceptFrameForTesting(snapshot: FrameChangeSnapshot) -> Bool {
        shouldAccept(snapshot: snapshot, thermalState: .nominal, lowPowerMode: false)
    }

    private func minimumFrameInterval(for thermalState: ProcessInfo.ThermalState) -> TimeInterval {
        let fps = thermalState == .serious ? config.seriousThermalAnalysisFPS : config.liveAnalysisFPS
        guard fps > 0 else {
            return 0
        }

        return 1.0 / fps
    }
}

private extension NSLock {
    func withLock<T>(_ body: () -> T) -> T {
        lock()
        defer { unlock() }
        return body()
    }
}
