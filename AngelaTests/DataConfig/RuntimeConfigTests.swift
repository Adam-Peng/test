import XCTest
@testable import Angela

final class RuntimeConfigTests: XCTestCase {
    func testDefaultRuntimeConfigMatchesV1Budget() {
        let config = RuntimeConfig.v1
        XCTAssertEqual(config.liveAnalysisFPS, 1.0)
        XCTAssertEqual(config.seriousThermalAnalysisFPS, 0.33, accuracy: 0.001)
        XCTAssertEqual(config.liveImageLongEdge, 512)
        XCTAssertEqual(config.seriousThermalImageLongEdge, 448)
        XCTAssertEqual(config.postCaptureImageLongEdge, 1024)
        XCTAssertFalse(config.enableFrameDiagnostics)
        XCTAssertEqual(config.liveMaxTokens, 192)
        XCTAssertEqual(config.liveRetryMaxTokens, 96)
        XCTAssertEqual(config.postCaptureMaxTokens, 256)
        XCTAssertEqual(config.postCaptureRetryMaxTokens, 128)
        XCTAssertEqual(config.enabledLUTIDs, ["neutral_clean", "soft_film_daylight", "warm_indoor", "night_clean", "landscape_vivid"])
    }
}
