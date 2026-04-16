import SwiftUI

struct CameraView: View {
    @StateObject var viewModel: CameraViewModel

    var body: some View {
        ZStack {
            CameraPreviewView(session: viewModel.previewSession)
                .ignoresSafeArea()

            GuidanceOverlayView(suggestions: viewModel.visibleSuggestions, guidance: viewModel.lastGuidance)

            VStack {
                HStack {
                    Spacer()

                    Button(action: viewModel.switchCamera) {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.title2)
                            .padding(12)
                    }
                    .accessibilityLabel("Switch camera")
                }
                .padding()

                Spacer()

                Button(action: viewModel.capturePhoto) {
                    Circle()
                        .strokeBorder(.white, lineWidth: 4)
                        .frame(width: 72, height: 72)
                }
                .accessibilityLabel("Capture photo")
                .padding(.bottom, 28)
            }
        }
        .onAppear {
            viewModel.startCamera()
        }
    }
}
