import SwiftUI

@MainActor
final class EditorViewModel: ObservableObject {
    @Published private(set) var recipe: EditRecipe
    let registry: LUTRegistry

    init(recipe: EditRecipe, registry: LUTRegistry = .v1) {
        self.recipe = recipe
        self.registry = registry
    }

    var selectedProfile: LUTProfile {
        registry.resolve(recipe.lutID)
    }

    func setExposure(_ value: Double) {
        recipe = EditRecipe(
            lutID: recipe.lutID,
            lutStrength: recipe.lutStrength,
            exposureDelta: value,
            temperatureDelta: recipe.temperatureDelta,
            tintDelta: recipe.tintDelta,
            highlightsDelta: recipe.highlightsDelta,
            shadowsDelta: recipe.shadowsDelta,
            cropRect: recipe.cropRect
        )
    }

    func setTemperature(_ value: Double) {
        recipe = EditRecipe(
            lutID: recipe.lutID,
            lutStrength: recipe.lutStrength,
            exposureDelta: recipe.exposureDelta,
            temperatureDelta: value,
            tintDelta: recipe.tintDelta,
            highlightsDelta: recipe.highlightsDelta,
            shadowsDelta: recipe.shadowsDelta,
            cropRect: recipe.cropRect
        )
    }

    func setLUT(_ id: String) {
        recipe = EditRecipe(
            lutID: registry.resolve(id).id,
            lutStrength: recipe.lutStrength,
            exposureDelta: recipe.exposureDelta,
            temperatureDelta: recipe.temperatureDelta,
            tintDelta: recipe.tintDelta,
            highlightsDelta: recipe.highlightsDelta,
            shadowsDelta: recipe.shadowsDelta,
            cropRect: recipe.cropRect
        )
    }
}
