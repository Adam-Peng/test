import SwiftUI
import UIKit

struct CameraView: View {
    @StateObject var viewModel: CameraViewModel
    let onDebugGesture: () -> Void

    init(viewModel: CameraViewModel, onDebugGesture: @escaping () -> Void = {}) {
        _viewModel = StateObject(wrappedValue: viewModel)
        self.onDebugGesture = onDebugGesture
    }

    var body: some View {
        let presentationState = CameraPresentationState(
            accessState: viewModel.accessState,
            modelStatus: viewModel.modelStatus,
            guidance: viewModel.lastGuidance,
            suggestions: viewModel.visibleSuggestions
        )

        ZStack {
            GeometryReader { proxy in
                ZStack {
                    CameraPreviewView(session: viewModel.previewSession)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()

                    CameraAtmosphereOverlay()
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .ignoresSafeArea()

            if presentationState.overlayMode == .liveCamera {
                VStack(spacing: 0) {
                    CameraTopBar(
                        sceneLabel: presentationState.sceneLabel,
                        modelSummary: modelStatusSummary,
                        switchCamera: viewModel.switchCamera,
                        openDebug: onDebugGesture
                    )
                    .padding(.horizontal, 18)
                    .padding(.top, 8)

                    Spacer()

                    GuidanceOverlayView(
                        suggestions: viewModel.visibleSuggestions,
                        guidance: viewModel.lastGuidance,
                        presentationState: presentationState
                    )
                    .padding(.horizontal, 18)
                    .padding(.bottom, 16)

                    CameraCaptureDock(
                        lookLabel: presentationState.suggestedLookLabel,
                        statusLabel: dockStatusSummary,
                        capturePhoto: viewModel.capturePhoto
                    )
                    .padding(.horizontal, 18)
                    .padding(.bottom, 18)
                }
                .transition(.opacity)
            } else {
                PermissionStateView(
                    title: presentationState.statusTitle ?? "Camera Access Needed",
                    message: presentationState.statusMessage ?? "",
                    iconName: statusIconName(for: presentationState),
                    primaryActionTitle: presentationState.primaryActionTitle,
                    onPrimaryAction: handlePrimaryAction(for: presentationState)
                )
                .padding(.horizontal, 24)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            Color.black.ignoresSafeArea()
        }
        .overlay {
            TripleFingerTapCaptureView(onTrigger: onDebugGesture)
                .ignoresSafeArea()
        }
        .onAppear {
            viewModel.startCamera()
        }
    }

    private var modelStatusSummary: String {
        switch viewModel.modelStatus {
        case .checking:
            return "Preparing guidance"
        case .available:
            return viewModel.lastGuidance.map { $0.sceneType.replacingOccurrences(of: "_", with: " ").capitalized }
                ?? "Ready to frame"
        case .unavailable:
            return "Guidance offline"
        }
    }

    private var dockStatusSummary: String {
        switch viewModel.modelStatus {
        case .checking:
            return "Warming up"
        case .available:
            return "Live"
        case .unavailable:
            return "Offline"
        }
    }

    private func statusIconName(for presentationState: CameraPresentationState) -> String {
        switch viewModel.accessState {
        case .denied, .restricted, .notDetermined, .unavailable:
            return "camera.aperture"
        case .authorized:
            return presentationState.statusTitle == "Model Unavailable"
                ? "sparkles.rectangle.stack"
                : "camera.aperture"
        }
    }

    private func handlePrimaryAction(for presentationState: CameraPresentationState) -> (() -> Void)? {
        switch presentationState.primaryActionTitle {
        case "Open Settings":
            return openSettings
        case "Continue":
            return viewModel.startCamera
        default:
            return nil
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
            return
        }

        UIApplication.shared.open(url)
    }
}

private struct CameraAtmosphereOverlay: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.black.opacity(0.18),
                    Color.clear,
                    Color.black.opacity(0.12)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [
                    Color.teal.opacity(0.1),
                    Color.clear
                ],
                center: .topLeading,
                startRadius: 20,
                endRadius: 420
            )

            RadialGradient(
                colors: [
                    Color.orange.opacity(0.08),
                    Color.clear
                ],
                center: .bottomTrailing,
                startRadius: 20,
                endRadius: 360
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

private struct CameraTopBar: View {
    let sceneLabel: String?
    let modelSummary: String
    let switchCamera: () -> Void
    let openDebug: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Angela")
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)

                Text(sceneLabel ?? modelSummary)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.74))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            HStack(spacing: 10) {
                CameraBarButton(systemName: "ladybug.fill", action: openDebug, accessibilityLabel: "Open debug dashboard")
                CameraBarButton(systemName: "arrow.triangle.2.circlepath.camera", action: switchCamera, accessibilityLabel: "Switch camera")
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .angelaGlassCard(cornerRadius: 28, tint: Color.black.opacity(0.12), shadowOpacity: 0.2)
    }
}

private struct CameraBarButton: View {
    let systemName: String
    let action: () -> Void
    let accessibilityLabel: String

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .angelaGlassCapsule(tint: Color.black.opacity(0.12), isInteractive: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

private struct CameraCaptureDock: View {
    let lookLabel: String?
    let statusLabel: String
    let capturePhoto: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                CameraInfoPill(
                    title: "LOOK",
                    value: lookSummary,
                    symbol: "sparkles"
                )

                CameraInfoPill(
                    title: "STATUS",
                    value: statusLabel,
                    symbol: "waveform.path.ecg"
                )
            }

            Button(action: capturePhoto) {
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.12))
                        .overlay {
                            Circle()
                                .stroke(.white.opacity(0.3), lineWidth: 1)
                        }

                    Circle()
                        .fill(.white)
                        .frame(width: 50, height: 50)

                    Circle()
                        .stroke(.white.opacity(0.92), lineWidth: 5)
                }
                .frame(width: 76, height: 76)
            }
            .buttonStyle(CameraShutterButtonStyle())
            .accessibilityLabel("Capture photo")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .angelaGlassCard(cornerRadius: 32, tint: Color.black.opacity(0.14), shadowOpacity: 0.24)
    }

    private var lookSummary: String {
        guard let lookLabel else {
            return "Adaptive"
        }

        let words = lookLabel.split(separator: " ")
        if words.count > 1 {
            return words.prefix(2).joined(separator: " ")
        }

        return lookLabel
    }
}

private struct CameraInfoPill: View {
    let title: String
    let value: String
    let symbol: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.72))
                .frame(width: 28, height: 28)
                .background(.white.opacity(0.08), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.58))
                    .tracking(0.8)

                Text(value)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .angelaGlassCapsule(tint: Color.black.opacity(0.12))
    }
}

private struct CameraShutterButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .brightness(configuration.isPressed ? -0.06 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.72), value: configuration.isPressed)
    }
}
