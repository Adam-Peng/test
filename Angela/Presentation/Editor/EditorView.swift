import SwiftUI

struct EditorView: View {
    @StateObject var viewModel: EditorViewModel
    let onSave: (EditRecipe) -> Void

    var body: some View {
        VStack(spacing: 16) {
            Rectangle()
                .fill(.black.opacity(0.08))
                .overlay(cropOverlay)
                .aspectRatio(4.0 / 3.0, contentMode: .fit)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(viewModel.registry.ids, id: \.self) { id in
                        Button(id) {
                            viewModel.setLUT(id)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }

            Slider(value: Binding(get: { viewModel.recipe.exposureDelta }, set: viewModel.setExposure), in: -1 ... 1) {
                Text("Exposure")
            }

            Slider(value: Binding(get: { viewModel.recipe.temperatureDelta }, set: viewModel.setTemperature), in: -1 ... 1) {
                Text("Temperature")
            }

            Button("Save Edited Photo") {
                onSave(viewModel.recipe)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }

    private var cropOverlay: some View {
        GeometryReader { proxy in
            let rect = viewModel.recipe.cropRect

            Rectangle()
                .stroke(.yellow, lineWidth: 2)
                .frame(width: proxy.size.width * rect.width, height: proxy.size.height * rect.height)
                .position(x: proxy.size.width * rect.midX, y: proxy.size.height * rect.midY)
        }
    }
}
