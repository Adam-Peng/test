import SwiftUI

struct EditorView: View {
    let recipe: EditRecipe
    let onSave: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("Review")
                .font(.headline)

            HStack {
                Text("LUT")
                Spacer()
                Text(recipe.lutID)
            }

            Slider(value: .constant(recipe.exposureDelta), in: -1 ... 1) {
                Text("Exposure")
            }

            Slider(value: .constant(recipe.temperatureDelta), in: -1 ... 1) {
                Text("Temperature")
            }

            Button("Save Edited Photo", action: onSave)
        }
        .padding()
    }
}
