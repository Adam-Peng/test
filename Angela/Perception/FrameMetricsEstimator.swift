import CoreGraphics
import Foundation

struct FrameMetricsEstimator: Sendable {
    enum EstimatorError: Error {
        case invalidImageDimensions
        case contextCreationFailed
    }

    func estimate(cgImage: CGImage, rollDegrees: Double) throws -> FrameMetrics {
        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0 else {
            throw EstimatorError.invalidImageDimensions
        }

        var pixels = [UInt8](repeating: 0, count: width * height * 4)

        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw EstimatorError.contextCreationFailed
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var histogram = Array(repeating: 0.0, count: 16)
        var lumaSum = 0.0
        var shadowCount = 0
        var highlightCount = 0
        let count = width * height

        for index in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[index]) / 255.0
            let g = Double(pixels[index + 1]) / 255.0
            let b = Double(pixels[index + 2]) / 255.0
            let luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
            lumaSum += luma
            histogram[min(15, Int(luma * 16.0))] += 1.0
            if luma <= 0.12 {
                shadowCount += 1
            }
            if luma >= 0.92 {
                highlightCount += 1
            }
        }

        let normalizedHistogram = histogram.map { $0 / Double(count) }
        let average = lumaSum / Double(count)
        let contrast = normalizedHistogram.enumerated().reduce(0.0) { partial, item in
            let midpoint = (Double(item.offset) + 0.5) / 16.0
            return partial + abs(midpoint - average) * item.element
        }

        return FrameMetrics(
            averageLuma: average,
            highlightRatio: Double(highlightCount) / Double(count),
            shadowRatio: Double(shadowCount) / Double(count),
            contrastScore: contrast,
            rollDegrees: rollDegrees,
            histogram16: normalizedHistogram
        )
    }
}
