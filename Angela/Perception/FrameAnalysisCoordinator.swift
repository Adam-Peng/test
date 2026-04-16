import Foundation

actor FrameAnalysisCoordinator {
    private let config: RuntimeConfig
    private let frameChangePolicy: FrameChangePolicy
    private var lastAcceptedSnapshot: FrameChangeSnapshot?
    private var inferenceBusy = false

    init(config: RuntimeConfig, frameChangePolicy: FrameChangePolicy = .v1) {
        self.config = config
        self.frameChangePolicy = frameChangePolicy
    }

    func shouldAccept(snapshot: FrameChangeSnapshot, thermalState: ProcessInfo.ThermalState, lowPowerMode: Bool) -> Bool {
        guard !inferenceBusy else {
            return false
        }

        guard !lowPowerMode else {
            return false
        }

        guard thermalState != .critical else {
            return false
        }

        let accepted = frameChangePolicy.shouldAccept(current: snapshot, previous: lastAcceptedSnapshot)
        if accepted {
            lastAcceptedSnapshot = snapshot
        }
        return accepted
    }

    func markInferenceStarted() {
        inferenceBusy = true
    }

    func markInferenceFinished() {
        inferenceBusy = false
    }

    func setInferenceBusyForTesting(_ value: Bool) {
        inferenceBusy = value
    }

    func shouldAcceptFrameForTesting(snapshot: FrameChangeSnapshot) -> Bool {
        shouldAccept(snapshot: snapshot, thermalState: .nominal, lowPowerMode: false)
    }
}
