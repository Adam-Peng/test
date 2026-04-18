import CoreGraphics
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
}
