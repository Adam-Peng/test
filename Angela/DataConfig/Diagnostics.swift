import Foundation

struct InferenceDiagnostics: Equatable, Sendable {
    let modelLoaded: Bool
    let imagePrepareMilliseconds: Int
    let inferenceMilliseconds: Int
    let generatedTokens: Int
    let errorCode: String?
}
