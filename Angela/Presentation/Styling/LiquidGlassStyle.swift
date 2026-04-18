import SwiftUI

struct AngelaGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 24
    var tint: Color? = nil
    var isInteractive = false
    var shadowOpacity = 0.12

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
                .glassEffect(glass, in: .rect(cornerRadius: cornerRadius))
                .shadow(color: .black.opacity(shadowOpacity), radius: 20, y: 10)
        } else {
            content
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .shadow(color: .black.opacity(shadowOpacity), radius: 20, y: 10)
        }
    }

    private var glass: Glass {
        Glass.regular
            .tint(tint)
            .interactive(isInteractive)
    }
}

struct AngelaGlassCapsuleModifier: ViewModifier {
    var tint: Color? = nil
    var isInteractive = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
                .glassEffect(
                    Glass.regular
                        .tint(tint)
                        .interactive(isInteractive),
                    in: Capsule()
                )
        } else {
            content
                .background(.ultraThinMaterial, in: Capsule())
        }
    }
}

extension View {
    func angelaGlassCard(
        cornerRadius: CGFloat = 24,
        tint: Color? = nil,
        isInteractive: Bool = false,
        shadowOpacity: Double = 0.12
    ) -> some View {
        modifier(
            AngelaGlassCardModifier(
                cornerRadius: cornerRadius,
                tint: tint,
                isInteractive: isInteractive,
                shadowOpacity: shadowOpacity
            )
        )
    }

    func angelaGlassCapsule(
        tint: Color? = nil,
        isInteractive: Bool = false
    ) -> some View {
        modifier(
            AngelaGlassCapsuleModifier(
                tint: tint,
                isInteractive: isInteractive
            )
        )
    }
}
