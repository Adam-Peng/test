import XCTest
@testable import Angela

final class ModelArtifactBundleLayoutTests: XCTestCase {
    func testResolverCanFindBundledArtifactsWhenPresent() throws {
        try XCTSkipUnless(
            Bundle.main.url(forResource: "Qwen3.5-0.8B-Q4_K_M", withExtension: "gguf", subdirectory: "qwen3.5-0.8b") != nil
                || Bundle.main.url(forResource: "Qwen3.5-0.8B-Q4_K_M", withExtension: "gguf") != nil,
            "Bundled GGUF artifacts are not present in this simulator build."
        )

        let resolver = ModelArtifactResolver(bundle: .main)
        let artifacts = try resolver.resolve()

        XCTAssertTrue(artifacts.modelURL.lastPathComponent.contains("Qwen3.5-0.8B-Q4_K_M"))
        XCTAssertEqual(artifacts.mmprojURL.lastPathComponent, "mmproj-F16.gguf")
    }
}
