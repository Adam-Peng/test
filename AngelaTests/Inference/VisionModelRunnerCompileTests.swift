import XCTest
@testable import Angela

final class VisionModelRunnerCompileTests: XCTestCase {
    func testRunnerCanBeCreatedWithUnavailableArtifacts() async {
        let runner = VisionModelRunner(
            artifacts: ModelArtifacts(
                modelURL: URL(fileURLWithPath: "/missing/model.gguf"),
                mmprojURL: URL(fileURLWithPath: "/missing/mmproj.gguf")
            )
        )
        let loaded = await runner.isLoaded
        XCTAssertFalse(loaded)
    }
}
