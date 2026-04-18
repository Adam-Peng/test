@preconcurrency import AVFoundation
import CoreImage
import Foundation

struct PreparedAnalysisImage {
    let url: URL
    let size: CGSize
    let cgImage: CGImage
}

final class FrameImageExporter: @unchecked Sendable {
    enum ExportError: Error {
        case missingPixelBuffer
        case imageLoadFailed
        case cgImageCreationFailed
        case jpegEncodingFailed
    }

    private let context = CIContext()

    func prepare(sampleBuffer: CMSampleBuffer, longEdge: Int) throws -> PreparedAnalysisImage {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            throw ExportError.missingPixelBuffer
        }

        return try prepare(ciImage: CIImage(cvPixelBuffer: pixelBuffer), longEdge: longEdge)
    }

    func prepare(imageURL: URL, longEdge: Int) throws -> PreparedAnalysisImage {
        guard let image = CIImage(contentsOf: imageURL) else {
            throw ExportError.imageLoadFailed
        }

        return try prepare(ciImage: image, longEdge: longEdge)
    }

    private func prepare(ciImage: CIImage, longEdge: Int) throws -> PreparedAnalysisImage {
        let extent = ciImage.extent
        let scale = CGFloat(longEdge) / max(extent.width, extent.height)
        let output = ciImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))

        guard let cgImage = context.createCGImage(output, from: output.extent) else {
            throw ExportError.cgImageCreationFailed
        }

        guard let data = context.jpegRepresentation(
            of: output,
            colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
            options: [:]
        ) else {
            throw ExportError.jpegEncodingFailed
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jpg")
        try data.write(to: url, options: .atomic)
        return PreparedAnalysisImage(url: url, size: output.extent.size, cgImage: cgImage)
    }
}
