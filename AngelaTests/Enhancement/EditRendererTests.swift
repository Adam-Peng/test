import CoreImage
import XCTest
@testable import Angela

final class EditRendererTests: XCTestCase {
    func testRendererProducesCroppedImageExtent() throws {
        let image = CIImage(color: .red).cropped(to: CGRect(x: 0, y: 0, width: 100, height: 80))
        let recipe = EditRecipe(
            lutID: "neutral_clean",
            lutStrength: 0.0,
            exposureDelta: 0.5,
            temperatureDelta: 0.0,
            tintDelta: 0.0,
            highlightsDelta: 0.0,
            shadowsDelta: 0.0,
            cropRect: CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)
        )

        let output = try EditRenderer(registry: .v1).renderPreview(image: image, recipe: recipe)

        XCTAssertEqual(output.extent.width, 50)
        XCTAssertEqual(output.extent.height, 40)
    }

    func testCubeLoaderParsesCubeRowsIntoRGBAFloatData() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("identity-2.cube")
        try """
        TITLE "identity"
        LUT_3D_SIZE 2
        0.0 0.0 0.0
        0.0 0.0 1.0
        0.0 1.0 0.0
        0.0 1.0 1.0
        1.0 0.0 0.0
        1.0 0.0 1.0
        1.0 1.0 0.0
        1.0 1.0 1.0
        """.write(to: url, atomically: true, encoding: .utf8)

        let cube = try CubeLUTLoader().loadCube(at: url)

        XCTAssertEqual(cube.dimension, 2)
        XCTAssertEqual(cube.data.count, 8 * 4 * MemoryLayout<Float>.size)
    }

    func testRendererLoadsLUTFromBundleSubdirectory() throws {
        let bundle = try makeBundleWithNeutralCube()
        let image = CIImage(color: .red).cropped(to: CGRect(x: 0, y: 0, width: 8, height: 8))
        let recipe = EditRecipe(
            lutID: "neutral_clean",
            lutStrength: 1.0,
            exposureDelta: 0.0,
            temperatureDelta: 0.0,
            tintDelta: 0.0,
            highlightsDelta: 0.0,
            shadowsDelta: 0.0,
            cropRect: CGRect(x: 0, y: 0, width: 1, height: 1)
        )

        let output = try EditRenderer(registry: .v1, bundle: bundle).renderPreview(image: image, recipe: recipe)

        XCTAssertEqual(output.extent.width, 8)
        XCTAssertEqual(output.extent.height, 8)
    }

    private func makeBundleWithNeutralCube() throws -> Bundle {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("AngelaEditRendererTests.bundle", isDirectory: true)
        try? FileManager.default.removeItem(at: root)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("LUTs", isDirectory: true), withIntermediateDirectories: true)
        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>CFBundleIdentifier</key>
            <string>com.bo.angela.tests.bundle</string>
            <key>CFBundlePackageType</key>
            <string>BNDL</string>
        </dict>
        </plist>
        """.write(to: root.appendingPathComponent("Info.plist"), atomically: true, encoding: .utf8)
        try identityCubeText.write(to: root.appendingPathComponent("LUTs/neutral_clean.cube"), atomically: true, encoding: .utf8)
        return try XCTUnwrap(Bundle(url: root))
    }

    private var identityCubeText: String {
        """
        TITLE "identity"
        LUT_3D_SIZE 2
        0.0 0.0 0.0
        0.0 0.0 1.0
        0.0 1.0 0.0
        0.0 1.0 1.0
        1.0 0.0 0.0
        1.0 0.0 1.0
        1.0 1.0 0.0
        1.0 1.0 1.0
        """
    }
}
