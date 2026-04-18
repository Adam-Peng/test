import XCTest
@testable import Angela

final class CameraPresentationStateTests: XCTestCase {
    func testUnavailableModelCreatesStatusCardState() {
        let state = CameraPresentationState(
            accessState: .authorized,
            modelStatus: .unavailable("Missing"),
            guidance: nil,
            suggestions: []
        )

        XCTAssertEqual(state.overlayMode, .statusCard)
        XCTAssertEqual(state.statusTitle, "Model Unavailable")
    }

    func testNoGuidanceCreatesIdleBadge() {
        let state = CameraPresentationState(
            accessState: .authorized,
            modelStatus: .available,
            guidance: nil,
            suggestions: []
        )

        XCTAssertEqual(state.overlayMode, .liveCamera)
        XCTAssertEqual(state.idleBadgeText, "Analyzing scene")
    }

    func testDeniedAccessUsesSettingsActionTitle() {
        let state = CameraPresentationState(
            accessState: .denied,
            modelStatus: .checking,
            guidance: nil,
            suggestions: []
        )

        XCTAssertEqual(state.primaryActionTitle, "Open Settings")
    }
}
