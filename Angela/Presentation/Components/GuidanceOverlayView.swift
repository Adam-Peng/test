import SwiftUI

struct GuidanceOverlayView: View {
    let suggestions: [GuidanceSuggestion]
    let guidance: PhotoGuidanceResult?
    let presentationState: CameraPresentationState

    var body: some View {
        VStack(alignment: .trailing, spacing: 12) {
            if presentationState.shouldShowGuidanceCards {
                cards
            } else if let idleBadgeText = presentationState.idleBadgeText {
                idleBadge(text: idleBadgeText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .animation(.smooth(duration: 0.3), value: suggestions.map(\.stableID))
    }

    @ViewBuilder
    private var cards: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: 22) {
                cardStack
            }
        } else {
            cardStack
        }
    }

    private var cardStack: some View {
        VStack(alignment: .trailing, spacing: 12) {
            ForEach(suggestions, id: \.stableID) { suggestion in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(suggestion.category.displayLabel.uppercased())
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(0.8)
                            .foregroundStyle(.white.opacity(0.65))

                        Spacer(minLength: 8)

                        Text("\(Int((suggestion.confidence * 100).rounded()))%")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.75))
                    }

                    Text(suggestion.title)
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)

                    Text(suggestion.reason)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.76))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: 260, alignment: .leading)
                .padding(16)
                .angelaGlassCard(
                    cornerRadius: 26,
                    tint: Color.teal.opacity(0.14),
                    shadowOpacity: 0.2
                )
            }
        }
    }

    private func idleBadge(text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 12, weight: .semibold))

            Text(text)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .angelaGlassCapsule(tint: Color.black.opacity(0.14))
    }
}

private extension GuidanceSuggestion {
    var stableID: String {
        "\(category.rawValue)-\(title)-\(reason)"
    }
}

private extension GuidanceCategory {
    var displayLabel: String {
        switch self {
        case .exposure:
            "Exposure"
        case .composition:
            "Composition"
        case .focus:
            "Focus"
        case .whiteBalance:
            "White Balance"
        case .style:
            "Style"
        case .risk:
            "Risk"
        }
    }
}
