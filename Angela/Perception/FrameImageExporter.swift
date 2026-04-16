@preconcurrency import AVFoundation
import CoreImage
import Foundation

struct ExportedFrameImage: Equatable, Sendable {
    let url: URL
    let size: CGSize
}

final class FrameImageExporter: @unchecked Sendable {
    enum ExportError: Error {
        case missingPixelBuffer
        case jpegEncodingFailed
    }

    private let context = CIContext()

    func export(sampleBuffer: CMSampleBuffer, longEdge: Int) throws -> ExportedFrameImage {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            throw ExportError.missingPixelBuffer
        }

        let input = CIImage(cvPixelBuffer: pixelBuffer)
        let extent = input.extent
        let scale = CGFloat(longEdge) / max(extent.width, extent.height)
        let output = input.transformed(by: CGAffineTransform(scaleX: scale, y: scale))

        guard let data = context.jpegRepresentation(
            of: output,
            colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
            options: [:]
        ) else {
            throw ExportError.jpegEncodingFailed
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jpg")
        try data.write(to: url, options: .atomic)
        return ExportedFrameImage(url: url, size: output.extent.size)
    }
}
