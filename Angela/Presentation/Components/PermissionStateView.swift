import SwiftUI

struct PermissionStateView: View {
    let title: String
    let message: String
    var iconName = "camera.aperture"
    var primaryActionTitle: String? = nil
    var onPrimaryAction: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: iconName)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .frame(width: 64, height: 64)
                .angelaGlassCapsule(tint: Color.white.opacity(0.08))

            VStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)

                Text(message)
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let primaryActionTitle, let onPrimaryAction {
                Button(primaryActionTitle, action: onPrimaryAction)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .buttonStyle(.glassProminent)
            }
        }
        .padding(24)
        .frame(maxWidth: 340)
        .angelaGlassCard(cornerRadius: 32, tint: Color.white.opacity(0.05))
    }
}
