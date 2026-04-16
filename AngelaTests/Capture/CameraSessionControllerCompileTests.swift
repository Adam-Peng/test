import XCTest
@testable import Angela

final class CameraSessionControllerCompileTests: XCTestCase {
    func testControllerInitialStateIsIdle() {
        let controller = CameraSessionController()
        XCTAssertEqual(controller.accessState, .notDetermined)
        XCTAssertEqual(controller.currentPosition, .back)
    }

    func testSwitchCameraTogglesRequestedPosition() {
        let controller = CameraSessionController()
        controller.switchCamera()
        XCTAssertEqual(controller.currentPosition, .front)
    }
}
