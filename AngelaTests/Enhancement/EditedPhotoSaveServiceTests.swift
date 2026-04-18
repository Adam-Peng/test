import CoreImage
import XCTest
@testable import Angela

@MainActor
final class EditedPhotoSaveServiceTests: XCTestCase {
    func testFailedRenderRecordsFailureEvent() async throws {
        let diagnostics = DebugDiagnosticsCenter()
        let inputURL = try makeTestImageURL()
        let service = EditedPhotoSaveService(
            renderer: FailingEditRenderer(),
            saver: RecordingPhotoLibrarySaver(),
            diagnosticsCenter: diagnostics
        )

        do {
            try await service.save(photoURL: inputURL, recipe: sampleRecipe())
            XCTFail("Expected save to throw")
        } catch {
            XCTAssertNotNil(error)
        }

        let events = await diagnostics.eventsSnapshot()
        XCTAssertEqual(events.last?.name, "save_render_failed")
        XCTAssertEqual(events.last?.status, .failure)
    }

    func testSuccessfulSaveRecordsCompletionSummary() async throws {
        let diagnostics = DebugDiagnosticsCenter()
        let saver = RecordingPhotoLibrarySaver()
        let inputURL = try makeTestImageURL()
        let service = EditedPhotoSaveService(
            renderer: PassthroughEditRenderer(),
            saver: saver,
            diagnosticsCenter: diagnostics
        )

        try await service.save(photoURL: inputURL, recipe: sampleRecipe())

        let snapshot = await diagnostics.snapshotValue()
        let events = await diagnostics.eventsSnapshot()
        let savedByteCount = await saver.savedByteCount()
        XCTAssertEqual(snapshot.latestSaveSummary["status"], "completed")
        XCTAssertEqual(events.last?.name, "save_completed")
        XCTAssertEqual(events.last?.status, .success)
        XCTAssertNotNil(savedByteCount)
    }

    private func sampleRecipe() -> EditRecipe {
        EditRecipe(
            lutID: "neutral_clean",
            lutStrength: 1,
            exposureDelta: 0,
            temperatureDelta: 0,
            tintDelta: 0,
            highlightsDelta: 0,
            shadowsDelta: 0,
            cropRect: CGRect(x: 0, y: 0, width: 1, height: 1)
        )
    }

    private func makeTestImageURL() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("jpg")
        let image = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 1, height: 1))
        let context = CIContext()
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let data = context.jpegRepresentation(of: image, colorSpace: colorSpace, options: [:]) else {
            throw XCTSkip("Could not create test JPEG")
        }
        try data.write(to: url, options: [.atomic])
        return url
    }
}

private struct FailingEditRenderer: EditedPhotoRendering {
    func render(image: CIImage, recipe: EditRecipe) throws -> CIImage {
        throw SaveFlowError.encodingFailed
    }
}

private struct PassthroughEditRenderer: EditedPhotoRendering {
    func render(image: CIImage, recipe: EditRecipe) throws -> CIImage {
        image
    }
}

private actor RecordingPhotoLibrarySaver: PhotoLibrarySaving {
    private var savedData: Data?

    func saveJPEGData(_ data: Data) async throws {
        savedData = data
    }

    func savedByteCount() -> Int? {
        savedData?.count
    }
}
