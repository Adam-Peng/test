import CoreGraphics
import UIKit
import XCTest
@testable import Angela

@MainActor
final class EditorViewModelTests: XCTestCase {
    func testUpdatesRecipeControls() {
        let viewModel = EditorViewModel(recipe: EditRecipe(
            lutID: "neutral_clean",
            lutStrength: 0.5,
            exposureDelta: 0,
            temperatureDelta: 0,
            tintDelta: 0,
            highlightsDelta: 0,
            shadowsDelta: 0,
            cropRect: CGRect(x: 0, y: 0, width: 1, height: 1)
        ))

        viewModel.setExposure(0.75)
        viewModel.setLUT("warm_indoor")

        XCTAssertEqual(viewModel.recipe.exposureDelta, 0.75)
        XCTAssertEqual(viewModel.recipe.lutID, "warm_indoor")
    }

    func testSelectedProfileNameUsesRegistryDisplayName() {
        let viewModel = EditorViewModel(recipe: EditRecipe(
            lutID: "warm_indoor",
            lutStrength: 0.5,
            exposureDelta: 0,
            temperatureDelta: 0,
            tintDelta: 0,
            highlightsDelta: 0,
            shadowsDelta: 0,
            cropRect: CGRect(x: 0, y: 0, width: 1, height: 1)
        ))

        XCTAssertEqual(viewModel.selectedProfile.displayName, "Warm Indoor")
    }

    func testSelectedProfileFallsBackToNeutralProfile() {
        let viewModel = EditorViewModel(recipe: EditRecipe(
            lutID: "missing",
            lutStrength: 0.5,
            exposureDelta: 0,
            temperatureDelta: 0,
            tintDelta: 0,
            highlightsDelta: 0,
            shadowsDelta: 0,
            cropRect: CGRect(x: 0, y: 0, width: 1, height: 1)
        ))

        XCTAssertEqual(viewModel.selectedProfile.id, "neutral_clean")
    }

    func testEditorPreviewLoaderLoadsDownsampledImage() throws {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1600, height: 1200))
        let image = renderer.image { context in
            UIColor.orange.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1600, height: 1200))
        }
        let data = try XCTUnwrap(image.jpegData(compressionQuality: 1.0))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("jpg")
        try data.write(to: url, options: .atomic)

        let previewImage = try XCTUnwrap(EditorPreviewImageLoader().loadImage(at: url, maxPixelSize: 200))

        XCTAssertLessThanOrEqual(previewImage.cgImage?.width ?? .max, 200)
        XCTAssertLessThanOrEqual(previewImage.cgImage?.height ?? .max, 200)
    }
}
