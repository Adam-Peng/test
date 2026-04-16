import XCTest
@testable import Angela

final class FrameAnalysisCoordinatorTests: XCTestCase {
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
