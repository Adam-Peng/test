import ImageIO
import SwiftUI
import UIKit

struct EditorPreviewImageLoader {
    func loadImage(at url: URL, maxPixelSize: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(
                source,
                0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceShouldCacheImmediately: true,
                    kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
                ] as CFDictionary
              ) else {
            return nil
        }

        return UIImage(cgImage: cgImage)
    }
}

struct EditorView: View {
    @StateObject var viewModel: EditorViewModel
    @State private var previewImage: UIImage?
    @State private var previewLoadFinished = false
    let photoURL: URL
    let onSave: (EditRecipe) -> Void

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.1, blue: 0.13),
                    Color(red: 0.03, green: 0.04, blue: 0.06)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    Color.teal.opacity(0.16),
                    Color.clear
                ],
                center: .topLeading,
                startRadius: 30,
                endRadius: 420
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    editorHeader
                    photoStage
                    lookPicker
                    adjustmentTray
                }
                .padding(.horizontal, 18)
                .padding(.top, 24)
                .padding(.bottom, 120)
            }
        }
        .task(id: photoURL) {
            let url = photoURL
            previewImage = nil
            previewLoadFinished = false
            let image = await Task.detached(priority: .userInitiated) {
                EditorPreviewImageLoader().loadImage(at: url, maxPixelSize: 1600)
            }.value
            previewImage = image
            previewLoadFinished = true
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Selected Look")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.62))
                    Text(viewModel.selectedProfile.displayName)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                Spacer(minLength: 12)

                Button("Save Edited Photo") {
                    onSave(viewModel.recipe)
                }
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .buttonStyle(.glassProminent)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .angelaGlassCard(cornerRadius: 30, tint: Color.orange.opacity(0.14), shadowOpacity: 0.22)
            .padding(.horizontal, 18)
            .padding(.bottom, 10)
        }
    }

    private var editorHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Finish the Frame")
                .font(.system(size: 32, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)

            Text("Shape the captured scene with a cinematic look, subtle exposure changes, and a warmer or cooler balance.")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var photoStage: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Preview")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.65))

            Group {
                if let previewImage {
                    Image(uiImage: previewImage)
                        .resizable()
                        .scaledToFit()
                } else if FileManager.default.fileExists(atPath: photoURL.path), !previewLoadFinished {
                    ProgressView()
                        .tint(.white)
                        .frame(maxWidth: .infinity, minHeight: 280)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "photo.badge.exclamationmark")
                            .font(.system(size: 34, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.76))
                        Text("Preview unavailable")
                            .font(.system(size: 18, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Angela could not reload the captured photo, but your edit controls are still available.")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.72))
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, minHeight: 280)
                    .padding(24)
                    .background(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(.white.opacity(0.05))
                    )
                }
            }
            .overlay(cropOverlay)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
        }
        .padding(18)
        .angelaGlassCard(cornerRadius: 34, tint: Color.white.opacity(0.04), shadowOpacity: 0.18)
    }

    private var lookPicker: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Looks")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.65))

            ScrollView(.horizontal, showsIndicators: false) {
                if #available(iOS 26, *) {
                    GlassEffectContainer(spacing: 18) {
                        lookChipRow
                    }
                } else {
                    lookChipRow
                }
            }
        }
        .padding(18)
        .angelaGlassCard(cornerRadius: 30, tint: Color.teal.opacity(0.12), shadowOpacity: 0.16)
    }

    private var lookChipRow: some View {
        HStack(spacing: 12) {
            ForEach(viewModel.registry.profiles, id: \.id) { profile in
                let isSelected = profile.id == viewModel.selectedProfile.id

                Button {
                    viewModel.setLUT(profile.id)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(profile.displayName)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                        Text(isSelected ? "Active look" : "Tap to preview")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(isSelected ? 0.78 : 0.6))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .frame(minWidth: 148, alignment: .leading)
                    .angelaGlassCard(
                        cornerRadius: 22,
                        tint: isSelected ? Color.orange.opacity(0.2) : Color.white.opacity(0.04),
                        isInteractive: true,
                        shadowOpacity: isSelected ? 0.22 : 0.12
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(.white.opacity(isSelected ? 0.34 : 0.08), lineWidth: 1)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 2)
    }

    private var adjustmentTray: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Adjustments")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.65))

            EditorSliderRow(
                title: "Exposure",
                value: viewModel.recipe.exposureDelta,
                range: -1 ... 1,
                tint: .orange
            ) { value in
                viewModel.setExposure(value)
            }

            EditorSliderRow(
                title: "Temperature",
                value: viewModel.recipe.temperatureDelta,
                range: -1 ... 1,
                tint: .teal
            ) { value in
                viewModel.setTemperature(value)
            }
        }
        .padding(18)
        .angelaGlassCard(cornerRadius: 30, tint: Color.white.opacity(0.04), shadowOpacity: 0.16)
    }

    private var cropOverlay: some View {
        GeometryReader { proxy in
            let rect = viewModel.recipe.cropRect

            Rectangle()
                .stroke(.white.opacity(0.92), style: StrokeStyle(lineWidth: 2, dash: [10, 8]))
                .frame(width: proxy.size.width * rect.width, height: proxy.size.height * rect.height)
                .position(x: proxy.size.width * rect.midX, y: proxy.size.height * rect.midY)
        }
    }
}

private struct EditorSliderRow: View {
    let title: String
    let value: Double
    let range: ClosedRange<Double>
    let tint: Color
    let onChange: (Double) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)

                Spacer()

                Text(value.formatted(.number.precision(.fractionLength(2))))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.72))
            }

            Slider(value: Binding(get: { value }, set: onChange), in: range)
                .tint(tint)
        }
    }
}
