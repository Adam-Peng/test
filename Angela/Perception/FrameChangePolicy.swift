import Foundation

struct FrameChangeSnapshot: Equatable, Sendable {
    let timestamp: Date
    let averageLuma: Double
    let histogram16: [Double]
    let rollDegrees: Double
}

struct FrameChangePolicy: Equatable, Sendable {
    let histogramDistanceThreshold: Double
    let averageLumaDeltaThreshold: Double
    let rollDeltaThreshold: Double
    let maxAge: TimeInterval
    private static let expectedHistogramBinCount = 16

    static let v1 = FrameChangePolicy(
        histogramDistanceThreshold: 0.12,
        averageLumaDeltaThreshold: 0.08,
        rollDeltaThreshold: 5.0,
        maxAge: 6.0
    )

    func shouldAccept(current: FrameChangeSnapshot, previous: FrameChangeSnapshot?) -> Bool {
        guard let previous else {
            return true
        }

        if current.timestamp.timeIntervalSince(previous.timestamp) >= maxAge {
            return true
        }

        if abs(current.averageLuma - previous.averageLuma) >= averageLumaDeltaThreshold {
            return true
        }

        if abs(current.rollDegrees - previous.rollDegrees) >= rollDeltaThreshold {
            return true
        }

        guard current.histogram16.count == Self.expectedHistogramBinCount,
              previous.histogram16.count == Self.expectedHistogramBinCount else {
            return true
        }

        return histogramDistance(current.histogram16, previous.histogram16) >= histogramDistanceThreshold
    }

    private func histogramDistance(_ lhs: [Double], _ rhs: [Double]) -> Double {
        zip(lhs, rhs).map { abs($0 - $1) }.reduce(0, +)
    }
}
