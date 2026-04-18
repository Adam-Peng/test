import CoreImage
import Foundation

final class EditRenderer: @unchecked Sendable {
    enum RenderError: Error, Equatable {
        case filterFailed(String)
        case missingLUTResource(String)
    }

    private let context: CIContext
    private let registry: LUTRegistry
    private let loader: CubeLUTLoader
    private let bundle: Bundle

    init(
        registry: LUTRegistry,
        loader: CubeLUTLoader = CubeLUTLoader(),
        bundle: Bundle = .main
    ) {
        self.context = CIContext(options: [.cacheIntermediates: false])
        self.registry = registry
        self.loader = loader
        self.bundle = bundle
    }

    func renderPreview(image: CIImage, recipe: EditRecipe) throws -> CIImage {
        var output = image
        output = try applyExposure(output, delta: recipe.exposureDelta)
        output = try applyTemperatureAndTint(output, temperatureDelta: recipe.temperatureDelta, tintDelta: recipe.tintDelta)
        output = try applyHighlightShadow(output, highlightsDelta: recipe.highlightsDelta, shadowsDelta: recipe.shadowsDelta)
        output = try applyLUT(output, recipe: recipe)
        output = crop(output, to: recipe.cropRect)
        return output
    }

    private func applyExposure(_ image: CIImage, delta: Double) throws -> CIImage {
        try applyFilter("CIExposureAdjust", to: image) { filter in
            filter.setValue(image, forKey: kCIInputImageKey)
            filter.setValue(min(max(delta, -1.0), 1.0), forKey: kCIInputEVKey)
        }
    }

    private func applyTemperatureAndTint(_ image: CIImage, temperatureDelta: Double, tintDelta: Double) throws -> CIImage {
        try applyFilter("CITemperatureAndTint", to: image) { filter in
            filter.setValue(image, forKey: kCIInputImageKey)
            filter.setValue(CIVector(x: 6500, y: 0), forKey: "inputNeutral")
            filter.setValue(
                CIVector(x: 6500 + (temperatureDelta * 1000.0), y: tintDelta * 100.0),
                forKey: "inputTargetNeutral"
            )
        }
    }

    private func applyHighlightShadow(_ image: CIImage, highlightsDelta: Double, shadowsDelta: Double) throws -> CIImage {
        try applyFilter("CIHighlightShadowAdjust", to: image) { filter in
            filter.setValue(image, forKey: kCIInputImageKey)
            filter.setValue(highlightsDelta, forKey: "inputHighlightAmount")
            filter.setValue(shadowsDelta, forKey: "inputShadowAmount")
        }
    }

    private func applyLUT(_ image: CIImage, recipe: EditRecipe) throws -> CIImage {
        let strength = min(max(recipe.lutStrength, 0.0), 1.0)
        guard strength > 0 else {
            return image
        }

        let profile = registry.resolve(recipe.lutID)
        guard let url = lutResourceURL(for: profile.filename) else {
            throw RenderError.missingLUTResource(profile.filename)
        }

        let cube = try loader.loadCube(at: url)
        let lutImage = try applyFilter("CIColorCubeWithColorSpace", to: image) { filter in
            filter.setValue(image, forKey: kCIInputImageKey)
            filter.setValue(cube.data, forKey: "inputCubeData")
            filter.setValue(cube.dimension, forKey: "inputCubeDimension")
            filter.setValue(CGColorSpace(name: CGColorSpace.sRGB)!, forKey: "inputColorSpace")
        }

        guard strength < 1 else {
            return lutImage
        }

        return try applyFilter("CIBlendWithAlphaMask", to: image, foreground: lutImage, alpha: strength)
    }

    private func lutResourceURL(for filename: String) -> URL? {
        guard let resourceURL = bundle.resourceURL else {
            return nil
        }

        let candidates = [
            resourceURL.appendingPathComponent("LUTs", isDirectory: true).appendingPathComponent(filename),
            resourceURL.appendingPathComponent(filename)
        ]

        return candidates.first(where: { FileManager.default.fileExists(atPath: $0.path) })
    }

    private func crop(_ image: CIImage, to normalizedRect: CGRect) -> CIImage {
        let extent = image.extent
        let rect = CGRect(
            x: extent.minX + extent.width * normalizedRect.origin.x,
            y: extent.minY + extent.height * normalizedRect.origin.y,
            width: extent.width * normalizedRect.width,
            height: extent.height * normalizedRect.height
        )
        return image.cropped(to: rect)
    }

    private func applyFilter(_ name: String, to image: CIImage, configure: (CIFilter) throws -> Void) throws -> CIImage {
        guard let filter = CIFilter(name: name) else {
            throw RenderError.filterFailed(name)
        }

        try configure(filter)
        guard let output = filter.outputImage else {
            throw RenderError.filterFailed(name)
        }

        return output
    }

    private func applyFilter(_ name: String, to background: CIImage, foreground: CIImage, alpha: Double) throws -> CIImage {
        try applyFilter(name, to: background) { filter in
            filter.setValue(background, forKey: kCIInputBackgroundImageKey)
            filter.setValue(foreground, forKey: kCIInputImageKey)
            filter.setValue(
                CIImage(color: CIColor(red: 1, green: 1, blue: 1, alpha: alpha)).cropped(to: background.extent),
                forKey: kCIInputMaskImageKey
            )
        }
    }
}
