import XCTest
@testable import Angela

final class FrameChangePolicyTests: XCTestCase {
    func testAcceptsWhenHistogramDistanceExceedsThreshold() {
        let previous = FrameChangeSnapshot(timestamp: Date(timeIntervalSince1970: 0), averageLuma: 0.4, histogram16: Array(repeating: 0.0625, count: 16), rollDegrees: 0)
        var changedHistogram = Array(repeating: 0.0625, count: 16)
        changedHistogram[0] = 0.25
        changedHistogram[1] = 0.0
        let current = FrameChangeSnapshot(timestamp: Date(timeIntervalSince1970: 1), averageLuma: 0.4, histogram16: changedHistogram, rollDegrees: 0)

        XCTAssertTrue(FrameChangePolicy.v1.shouldAccept(current: current, previous: previous))
    }

    func testAcceptsWhenPreviousAnalysisIsOlderThanSixSeconds() {
        let previous = FrameChangeSnapshot(timestamp: Date(timeIntervalSince1970: 0), averageLuma: 0.4, histogram16: Array(repeating: 0.0625, count: 16), rollDegrees: 0)
        let current = FrameChangeSnapshot(timestamp: Date(timeIntervalSince1970: 7), averageLuma: 0.4, histogram16: Array(repeating: 0.0625, count: 16), rollDegrees: 0)

        XCTAssertTrue(FrameChangePolicy.v1.shouldAccept(current: current, previous: previous))
    }

    func testRejectsWhenSnapshotIsWithinAllThresholds() {
        let previous = FrameChangeSnapshot(timestamp: Date(timeIntervalSince1970: 0), averageLuma: 0.4, histogram16: Array(repeating: 0.0625, count: 16), rollDegrees: 1)
        let current = FrameChangeSnapshot(timestamp: Date(timeIntervalSince1970: 1), averageLuma: 0.42, histogram16: Array(repeating: 0.0625, count: 16), rollDegrees: 2)

        XCTAssertFalse(FrameChangePolicy.v1.shouldAccept(current: current, previous: previous))
    }

    func testAcceptsWhenHistogramLengthsMismatch() {
        let previous = FrameChangeSnapshot(timestamp: Date(timeIntervalSince1970: 0), averageLuma: 0.4, histogram16: Array(repeating: 0.0625, count: 16), rollDegrees: 0)
        let current = FrameChangeSnapshot(timestamp: Date(timeIntervalSince1970: 1), averageLuma: 0.4, histogram16: [0.0625], rollDegrees: 0)

        XCTAssertTrue(FrameChangePolicy.v1.shouldAccept(current: current, previous: previous))
    }
}
