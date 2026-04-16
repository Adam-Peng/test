import CoreGraphics
import Foundation

enum AnalysisMode: String, Codable, Sendable {
    case live
    case postCapture = "post_capture"
}

enum WhiteBalanceShift: String, Codable, Sendable {
    case cooler
    case neutral
    case warmer
}

enum GuidanceCategory: String, Codable, Sendable {
    case exposure
    case composition
    case focus
    case whiteBalance = "white_balance"
    case style
    case risk
}

enum CameraOrientation: String, Codable, Equatable, Sendable {
    case portrait
    case portraitUpsideDown
    case landscapeLeft
    case landscapeRight
    case unknown
}

enum ThermalCondition: String, Codable, Equatable, Sendable {
    case nominal
    case fair
    case serious
    case critical

    init(processInfoState: ProcessInfo.ThermalState) {
        switch processInfoState {
        case .nominal:
            self = .nominal
        case .fair:
            self = .fair
        case .serious:
            self = .serious
        case .critical:
            self = .critical
        @unknown default:
            self = .serious
        }
    }
}

struct CandidateRect: Equatable, Sendable {
    let rect: CGRect
    let source: String
}

struct FrameMetrics: Equatable, Sendable {
    let averageLuma: Double
    let highlightRatio: Double
    let shadowRatio: Double
    let contrastScore: Double
    let rollDegrees: Double
    let histogram16: [Double]
}

struct FrameAnalysisInput: Equatable, Sendable {
    let frameID: UUID
    let timestamp: Date
    let orientation: CameraOrientation
    let mode: AnalysisMode
    let imageFileURL: URL
    let imageSize: CGSize
    let subjectCandidates: [CandidateRect]
    let cropCandidates: [CandidateRect]
    let metrics: FrameMetrics
    let thermalCondition: ThermalCondition
}

struct GuidanceSuggestion: Codable, Equatable, Sendable {
    let category: GuidanceCategory
    let title: String
    let reason: String
    let confidence: Double
}

struct PhotoGuidanceResult: Codable, Equatable, Sendable {
    let schemaVersion: Int
    let sceneType: String
    let subjectBBox: CGRect
    let exposureEVSuggestion: Double
    let whiteBalanceShift: WhiteBalanceShift
    let cropRect: CGRect
    let lutID: String
    let suggestions: [GuidanceSuggestion]
    let confidence: Double
}
