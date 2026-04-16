import CoreGraphics
import Foundation

struct EditRecipe: Equatable, Sendable {
    // V1 keeps the source photo URL outside the recipe because the editor works on the just-captured image only.
    // Add a source asset reference here when multi-photo editing is introduced.
    let lutID: String
    let lutStrength: Double
    let exposureDelta: Double
    let temperatureDelta: Double
    let tintDelta: Double
    let highlightsDelta: Double
    let shadowsDelta: Double
    let cropRect: CGRect
}
