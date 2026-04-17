import XCTest
@testable import Angela

final class FrameAnalysisCoordinatorTests: XCTestCase {
    func testThrottleOutcomeExplainsIntervalTooShortSkip() async {
        let coordinator = FrameAnalysisCoordinator(config: .v1)
        let start = Date(timeIntervalSinceReferenceDate: 300)

        let first = await coordinator.processingDecisionForTesting(
            at: start,
            thermalState: .nominal,
            lowPowerMode: false
        )
        let second = await coordinator.processingDecisionForTesting(
            at: start.addingTimeInterval(0.2),
            thermalState: .nominal,
            lowPowerMode: false
        )

        XCTAssertEqual(first, .accepted)
        XCTAssertEqual(second, .skipped(.intervalTooShort))
    }

    func testThrottleOutcomeExplainsLowPowerSkip() async {
        let coordinator = FrameAnalysisCoordinator(config: .v1)

        let decision = await coordinator.processingDecisionForTesting(
            at: Date(timeIntervalSinceReferenceDate: 400),
            thermalState: .nominal,
            lowPowerMode: true
        )

        XCTAssertEqual(decision, .skipped(.lowPowerMode))
    }

    func testProcessingGateRespectsConfiguredLiveFPS() async {
        let coordinator = FrameAnalysisCoordinator(config: .v1)
        let start = Date(timeIntervalSinceReferenceDate: 100)

        let first = await coordinator.shouldProcessFrameForTesting(
            at: start,
            thermalState: .nominal,
            lowPowerMode: false
        )
        let second = await coordinator.shouldProcessFrameForTesting(
            at: start.addingTimeInterval(0.2),
            thermalState: .nominal,
            lowPowerMode: false
        )
        let third = await coordinator.shouldProcessFrameForTesting(
            at: start.addingTimeInterval(1.05),
            thermalState: .nominal,
            lowPowerMode: false
        )

        XCTAssertTrue(first)
        XCTAssertFalse(second)
        XCTAssertTrue(third)
    }

    func testProcessingGateUsesSeriousThermalRate() async {
        let coordinator = FrameAnalysisCoordinator(config: .v1)
        let start = Date(timeIntervalSinceReferenceDate: 200)

        let first = await coordinator.shouldProcessFrameForTesting(
            at: start,
            thermalState: .serious,
            lowPowerMode: false
        )
        let second = await coordinator.shouldProcessFrameForTesting(
            at: start.addingTimeInterval(2.0),
            thermalState: .serious,
            lowPowerMode: false
        )
        let third = await coordinator.shouldProcessFrameForTesting(
            at: start.addingTimeInterval(3.1),
            thermalState: .serious,
            lowPowerMode: false
        )

        XCTAssertTrue(first)
        XCTAssertFalse(second)
        XCTAssertTrue(third)
    }

    func testDropsFrameWhenInferenceIsBusy() async {
        let coordinator = FrameAnalysisCoordinator(config: .v1)
        await coordinator.setInferenceBusyForTesting(true)

        let accepted = await coordinator.shouldAcceptFrameForTesting(
            snapshot: FrameChangeSnapshot(
                timestamp: Date(),
                averageLuma: 0.5,
                histogram16: Array(repeating: 0.0625, count: 16),
                rollDegrees: 0
            )
        )

        XCTAssertFalse(accepted)
    }
}
