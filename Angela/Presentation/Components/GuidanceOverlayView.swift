import SwiftUI

struct GuidanceOverlayView: View {
    let suggestions: [GuidanceSuggestion]
    let guidance: PhotoGuidanceResult?

    var body: some View {
        VStack {
            Spacer()

            VStack(alignment: .leading, spacing: 8) {
                ForEach(suggestions, id: \.stableID) { suggestion in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(suggestion.title)
                            .font(.headline)
                        Text(suggestion.reason)
                            .font(.caption)
                    }
                    .padding(10)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
            .padding()
        }
    }
}

private extension GuidanceSuggestion {
    var stableID: String {
        "\(category.rawValue)-\(title)-\(reason)"
    }
}
