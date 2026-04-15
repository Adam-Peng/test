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

    func testPartialMissingArtifactKeepsPrecisePayloadAndReportsFullExpectedSet() throws {
        let bundle = try makeTemporaryBundle(containing: ["Qwen3.5-0.8B-Q4_K_M.gguf"])
        let resolver = ModelArtifactResolver(bundle: bundle)

        XCTAssertThrowsError(try resolver.resolve()) { error in
            XCTAssertEqual(error as? ModelArtifactResolverError, .missingArtifacts(["mmproj-F16.gguf"]))

            let message = error.localizedDescription
            XCTAssertTrue(message.contains("Missing model artifacts: mmproj-F16.gguf"))
            XCTAssertTrue(message.contains("Expected model artifacts: Qwen3.5-0.8B-Q4_K_M.gguf, mmproj-F16.gguf"))
        }
    }

    private func makeTemporaryBundle(containing filenames: [String]) throws -> Bundle {
        let bundleURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathExtension("bundle")
        let artifactDirectoryURL = bundleURL.appendingPathComponent("qwen3.5-0.8b", isDirectory: true)

        try FileManager.default.createDirectory(at: artifactDirectoryURL, withIntermediateDirectories: true)
        let infoPlist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>CFBundleIdentifier</key>
            <string>com.bo.angela.tests.model-artifacts</string>
            <key>CFBundlePackageType</key>
            <string>BNDL</string>
        </dict>
        </plist>
        """
        try Data(infoPlist.utf8).write(to: bundleURL.appendingPathComponent("Info.plist"))
        for filename in filenames {
            try Data().write(to: artifactDirectoryURL.appendingPathComponent(filename))
        }

        addTeardownBlock {
            try? FileManager.default.removeItem(at: bundleURL)
        }

        guard let bundle = Bundle(url: bundleURL) else {
            throw XCTSkip("Temporary bundle could not be created")
        }

        return bundle
    }
}

private extension Bundle {
    static var moduleLikeMissingBundle: Bundle {
        Bundle(for: ModelArtifactResolverTests.self)
    }
}
