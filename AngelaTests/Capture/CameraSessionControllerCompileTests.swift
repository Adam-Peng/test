@preconcurrency import AVFoundation
import XCTest
@testable import Angela

final class CameraSessionControllerCompileTests: XCTestCase {
    func testConfigurationCommitsBeforeStartingSession() {
        var events: [String] = []

        CameraSessionController.performConfiguration(
            beginConfiguration: { events.append("begin") },
            commitConfiguration: { events.append("commit") },
            isRunning: false,
            startRunning: { events.append("start") },
            configure: { events.append("configure") }
        )

        XCTAssertEqual(events, ["begin", "configure", "commit", "start"])
    }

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

    func testControllerExposesAnnotatedCallbacks() {
        let controller = CameraSessionController()
        XCTAssertTrue(String(reflecting: type(of: controller.onAccessStateChange)).contains("@Swift.MainActor @Sendable"))
        XCTAssertTrue(String(reflecting: type(of: controller.onVideoFrame)).contains("@Sendable"))
    }

    func testPreviewSessionDefaultsToPhotoPreset() {
        let controller = CameraSessionController()
        XCTAssertEqual(controller.previewSession.sessionPreset, .photo)
    }
}
