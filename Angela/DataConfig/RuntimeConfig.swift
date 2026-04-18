import Foundation

struct RuntimeConfig: Equatable, Sendable {
    let liveAnalysisFPS: Double
    let seriousThermalAnalysisFPS: Double
    let liveImageLongEdge: Int
    let seriousThermalImageLongEdge: Int
    let postCaptureImageLongEdge: Int
    let enableFrameDiagnostics: Bool
    let liveMaxTokens: Int
    let liveRetryMaxTokens: Int
    let postCaptureMaxTokens: Int
    let postCaptureRetryMaxTokens: Int
    let enabledLUTIDs: [String]

    static let v1 = RuntimeConfig(
        liveAnalysisFPS: 1.0,
        seriousThermalAnalysisFPS: 0.33,
        liveImageLongEdge: 512,
        seriousThermalImageLongEdge: 448,
        postCaptureImageLongEdge: 1024,
        enableFrameDiagnostics: false,
        liveMaxTokens: 192,
        liveRetryMaxTokens: 96,
        postCaptureMaxTokens: 256,
        postCaptureRetryMaxTokens: 128,
        enabledLUTIDs: [
            "neutral_clean",
            "soft_film_daylight",
            "warm_indoor",
            "night_clean",
            "landscape_vivid"
        ]
    )
}
