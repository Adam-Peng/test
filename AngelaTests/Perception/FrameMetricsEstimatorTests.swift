import CoreGraphics
import XCTest
@testable import Angela

final class FrameMetricsEstimatorTests: XCTestCase {
    func testEstimatesAverageLumaShadowAndHighlightRatios() throws {
        let image = try makeTestImage()
        let metrics = try FrameMetricsEstimator().estimate(cgImage: image, rollDegrees: 3)

        XCTAssertEqual(metrics.histogram16.count, 16)
        XCTAssertEqual(metrics.rollDegrees, 3)
        XCTAssertGreaterThan(metrics.highlightRatio, 0)
        XCTAssertGreaterThan(metrics.shadowRatio, 0)
        XCTAssertGreaterThan(metrics.averageLuma, 0)
        XCTAssertLessThan(metrics.averageLuma, 1)
    }

    private func makeTestImage() throws -> CGImage {
        let bytes: [UInt8] = [
            0, 0, 0, 255,
            255, 255, 255, 255,
            128, 128, 128, 255,
            64, 64, 64, 255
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
