import Foundation

struct CapturedPhoto: Equatable, Sendable {
    let fileURL: URL
    let createdAt: Date
}
