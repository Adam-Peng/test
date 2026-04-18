import SwiftUI

@MainActor
struct RootView: View {
    @StateObject private var viewModel: CameraViewModel
    @State private var editorSession: EditorSession?
    @State private var showingDebugDashboard = false
    @State private var saveErrorMessage: String?
    private let saveService: EditedPhotoSaveService

    init(viewModel: CameraViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
        saveService = EditedPhotoSaveService(diagnosticsCenter: viewModel.saveDiagnosticsCenter)
    }

    init() {
        let viewModel = CameraViewModel()
        _viewModel = StateObject(wrappedValue: viewModel)
        saveService = EditedPhotoSaveService(diagnosticsCenter: viewModel.saveDiagnosticsCenter)
    }

    var body: some View {
        CameraView(viewModel: viewModel, onDebugGesture: {
            showingDebugDashboard = true
        })
            .fullScreenCover(isPresented: $showingDebugDashboard) {
                DebugDashboardView(
                    viewModel: DebugDashboardViewModel(diagnosticsCenter: viewModel.saveDiagnosticsCenter),
                    onClose: { showingDebugDashboard = false }
                )
            }
            .onChange(of: viewModel.capturedPhoto?.fileURL) { _, _ in
                guard let capturedPhoto = viewModel.capturedPhoto else {
                    return
                }

                editorSession = CameraViewModel.makeEditorSession(for: capturedPhoto, guidance: viewModel.lastGuidance)
                Task {
                    await viewModel.saveDiagnosticsCenter.updateEditorState("editing")
                }
            }
            .fullScreenCover(item: $editorSession, onDismiss: clearEditor) { session in
                EditorView(
                    viewModel: EditorViewModel(recipe: session.recipe),
                    photoURL: session.photo.fileURL
                ) { recipe in
                    saveEditedPhoto(photo: session.photo, recipe: recipe)
                }
            }
            .alert("Save Failed", isPresented: Binding(
                get: { saveErrorMessage != nil },
                set: { presented in
                    if !presented {
                        saveErrorMessage = nil
                    }
                }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveErrorMessage ?? "")
            }
    }

    private func saveEditedPhoto(photo: CapturedPhoto, recipe: EditRecipe) {
        Task {
            do {
                await viewModel.saveDiagnosticsCenter.updateEditorState("saving")
                try await saveService.save(photoURL: photo.fileURL, recipe: recipe)
                await viewModel.saveDiagnosticsCenter.updateEditorState("closed")
                await MainActor.run {
                    clearEditor()
                }
            } catch {
                await viewModel.saveDiagnosticsCenter.updateEditorState("save_failed")
                await viewModel.saveDiagnosticsCenter.updateLatestError(error.localizedDescription)
                await MainActor.run {
                    saveErrorMessage = error.localizedDescription
                }
            }
        }
    }

    private func clearEditor() {
        editorSession = nil
        viewModel.clearCapturedPhoto()
        Task {
            await viewModel.saveDiagnosticsCenter.updateEditorState("closed")
        }
    }
}
