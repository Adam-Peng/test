import CoreGraphics
import XCTest
@testable import Angela

final class FrameMetricsEstimatorTests: XCTestCase {
    func testEstimatesAverageLumaShadowAndHighlightRatios() throws {
        let image = try makeTestImage()
        let metrics = try FrameMetricsEstimator().estimate(cgImage: image, rollDegrees: 3)

        XCTAssertEqual(metrics.histogram16.count, 16)
        XCTAssertEqual(metrics.rollDegrees, 3)
        XCTAssertEqual(metrics.highlightRatio, 0.25, accuracy: 0.0001)
        XCTAssertEqual(metrics.shadowRatio, 0.5, accuracy: 0.0001)
        XCTAssertEqual(metrics.averageLuma, 0.3212, accuracy: 0.0001)
        XCTAssertEqual(metrics.contrastScore, 0.31685, accuracy: 0.0001)
        XCTAssertEqual(metrics.histogram16[0], 0.25, accuracy: 0.0001)
        XCTAssertEqual(metrics.histogram16[1], 0.25, accuracy: 0.0001)
        XCTAssertEqual(metrics.histogram16[3], 0.25, accuracy: 0.0001)
        XCTAssertEqual(metrics.histogram16[15], 0.25, accuracy: 0.0001)
    }

    private func makeTestImage() throws -> CGImage {
        let bytes: [UInt8] = [
            0, 0, 0, 255,
            255, 255, 255, 255,
            255, 0, 0, 255,
            0, 0, 255, 255
        ]
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        return CGImage(
            width: 2,
            height: 2,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: 8,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )!
    }
}
