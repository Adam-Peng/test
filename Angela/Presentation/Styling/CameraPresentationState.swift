import Foundation

enum CameraOverlayMode: Equatable {
    case liveCamera
    case statusCard
}

struct CameraPresentationState: Equatable {
    private let accessState: CameraAccessState
    private let modelStatus: ModelStatus
    private let guidance: PhotoGuidanceResult?
    private let suggestions: [GuidanceSuggestion]

    let overlayMode: CameraOverlayMode
    let statusTitle: String?
    let idleBadgeText: String?

    init(
        accessState: CameraAccessState,
        modelStatus: ModelStatus,
        guidance: PhotoGuidanceResult?,
        suggestions: [GuidanceSuggestion]
    ) {
        self.accessState = accessState
        self.modelStatus = modelStatus
        self.guidance = guidance
        self.suggestions = suggestions

        if accessState != .authorized {
            overlayMode = .statusCard
            statusTitle = "Camera Access Needed"
            idleBadgeText = nil
            return
        }

        if case .unavailable = modelStatus {
            overlayMode = .statusCard
            statusTitle = "Model Unavailable"
            idleBadgeText = nil
            return
        }

        overlayMode = .liveCamera
        statusTitle = nil
        idleBadgeText = guidance == nil || suggestions.isEmpty ? "Analyzing scene" : nil
    }

    var statusMessage: String? {
        switch accessState {
        case .notDetermined:
            return "Allow camera access to start framing shots and receive live guidance."
        case .denied, .restricted:
            return "Angela needs camera access in Settings before it can open the live preview."
        case .unavailable:
            return "This device cannot provide a camera feed right now."
        case .authorized:
            if case let .unavailable(message) = modelStatus {
                return message.isEmpty ? "The on-device model is currently unavailable." : message
            }

            return nil
        }
    }

    var primaryActionTitle: String? {
        switch accessState {
        case .denied, .restricted:
            return "Open Settings"
        case .notDetermined:
            return "Continue"
        case .authorized, .unavailable:
            return nil
        }
    }

    var shouldShowGuidanceCards: Bool {
        overlayMode == .liveCamera && !suggestions.isEmpty
    }

    var sceneLabel: String? {
        guidance?.sceneType
            .replacingOccurrences(of: "_", with: " ")
            .capitalized
    }

    var suggestedLookLabel: String? {
        guidance.map { LUTRegistry.v1.resolve($0.lutID).displayName }
    }
}
