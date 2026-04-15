import XCTest
@testable import Angela

final class ModelArtifactResolverTests: XCTestCase {
    func testMissingArtifactsReportBothExpectedNames() {
        let resolver = ModelArtifactResolver(bundle: .moduleLikeMissingBundle)

        XCTAssertThrowsError(try resolver.resolve()) { error in
            let message = String(describing: error)
            XCTAssertTrue(message.contains("Qwen3.5-0.8B-Q4_K_M.gguf"))
            XCTAssertTrue(message.contains("mmproj-F16.gguf"))
        }
    }
}

private extension Bundle {
    static var moduleLikeMissingBundle: Bundle {
        Bundle(for: ModelArtifactResolverTests.self)
    }
}
