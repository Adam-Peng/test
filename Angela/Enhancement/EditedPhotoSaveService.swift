import CoreImage
import Foundation

protocol EditedPhotoRendering: Sendable {
    func render(image: CIImage, recipe: EditRecipe) throws -> CIImage
}

protocol PhotoLibrarySaving: Sendable {
    func saveJPEGData(_ data: Data) async throws
}

struct EditRendererAdapter: EditedPhotoRendering {
    private let renderer = EditRenderer(registry: .v1)

    func render(image: CIImage, recipe: EditRecipe) throws -> CIImage {
        try renderer.renderPreview(image: image, recipe: recipe)
    }
}

extension PhotoLibrarySaver: PhotoLibrarySaving {}

enum SaveFlowError: LocalizedError {
    case loadFailed
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .loadFailed:
            return "The captured photo could not be loaded."
        case .encodingFailed:
            return "The edited photo could not be encoded for saving."
        }
    }
}

struct EditedPhotoSaveService: Sendable {
    private let renderer: EditedPhotoRendering
    private let saver: PhotoLibrarySaving
    private let diagnosticsCenter: DebugDiagnosticsCenter
    private let context: CIContext

    init(
        renderer: EditedPhotoRendering = EditRendererAdapter(),
        saver: PhotoLibrarySaving = PhotoLibrarySaver(),
        diagnosticsCenter: DebugDiagnosticsCenter,
        context: CIContext = CIContext()
    ) {
        self.renderer = renderer
        self.saver = saver
        self.diagnosticsCenter = diagnosticsCenter
        self.context = context
    }

    func save(photoURL: URL, recipe: EditRecipe) async throws {
        let startedAt = Date()

        await diagnosticsCenter.updateCaptureURL(photoURL.path)
        await diagnosticsCenter.updateLatestRecipeSummary(recipeSummary(recipe))
        await diagnosticsCenter.recordEvent(
            subsystem: "save",
            name: "save_started",
            status: .info,
            details: [
                "photoURL": photoURL.path,
                "lutID": recipe.lutID
            ],
            timestamp: startedAt
        )

        guard let image = CIImage(contentsOf: photoURL) else {
            await diagnosticsCenter.updateLatestError(SaveFlowError.loadFailed.localizedDescription)
            await diagnosticsCenter.updateLatestSaveSummary([
                "status": "load_failed",
                "photoURL": photoURL.path
            ])
            await diagnosticsCenter.recordEvent(
                subsystem: "save",
                name: "save_load_failed",
                status: .failure,
                details: ["photoURL": photoURL.path]
            )
            throw SaveFlowError.loadFailed
        }

        let rendered: CIImage
        do {
            rendered = try renderer.render(image: image, recipe: recipe)
            await diagnosticsCenter.recordEvent(
                subsystem: "save",
                name: "save_render_completed",
                status: .success,
                details: ["photoURL": photoURL.path]
            )
        } catch {
            await diagnosticsCenter.updateLatestError(error.localizedDescription)
            await diagnosticsCenter.updateLatestSaveSummary([
                "status": "render_failed",
                "photoURL": photoURL.path,
                "error": error.localizedDescription
            ])
            await diagnosticsCenter.recordEvent(
                subsystem: "save",
                name: "save_render_failed",
                status: .failure,
                details: [
                    "photoURL": photoURL.path,
                    "error": error.localizedDescription
                ]
            )
            throw error
        }

        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let data = context.jpegRepresentation(of: rendered, colorSpace: colorSpace, options: [:]) else {
            await diagnosticsCenter.updateLatestError(SaveFlowError.encodingFailed.localizedDescription)
            await diagnosticsCenter.updateLatestSaveSummary([
                "status": "encode_failed",
                "photoURL": photoURL.path
            ])
            await diagnosticsCenter.recordEvent(
                subsystem: "save",
                name: "save_encode_failed",
                status: .failure,
                details: ["photoURL": photoURL.path]
            )
            throw SaveFlowError.encodingFailed
        }

        do {
            try await saver.saveJPEGData(data)
            let finishedAt = Date()
            await diagnosticsCenter.updateLatestSaveSummary([
                "status": "completed",
                "photoURL": photoURL.path,
                "encodedBytes": String(data.count)
            ])
            await diagnosticsCenter.recordEvent(
                subsystem: "save",
                name: "save_completed",
                status: .success,
                details: [
                    "photoURL": photoURL.path,
                    "encodedBytes": String(data.count)
                ],
                durationMilliseconds: max(0, Int(finishedAt.timeIntervalSince(startedAt) * 1000)),
                timestamp: finishedAt
            )
        } catch {
            await diagnosticsCenter.updateLatestError(error.localizedDescription)
            await diagnosticsCenter.updateLatestSaveSummary([
                "status": "photo_library_failed",
                "photoURL": photoURL.path,
                "error": error.localizedDescription
            ])
            await diagnosticsCenter.recordEvent(
                subsystem: "save",
                name: "save_photo_library_failed",
                status: .failure,
                details: [
                    "photoURL": photoURL.path,
                    "error": error.localizedDescription
                ]
            )
            throw error
        }
    }

    private func recipeSummary(_ recipe: EditRecipe) -> [String: String] {
        [
            "lutID": recipe.lutID,
            "lutStrength": String(recipe.lutStrength),
            "exposureDelta": String(recipe.exposureDelta),
            "temperatureDelta": String(recipe.temperatureDelta),
            "tintDelta": String(recipe.tintDelta),
            "highlightsDelta": String(recipe.highlightsDelta),
            "shadowsDelta": String(recipe.shadowsDelta),
            "cropRect": "\(recipe.cropRect.origin.x),\(recipe.cropRect.origin.y),\(recipe.cropRect.size.width),\(recipe.cropRect.size.height)"
        ]
    }
}
