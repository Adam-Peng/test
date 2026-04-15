import Foundation

struct ModelArtifacts: Equatable, Sendable {
    let modelURL: URL
    let mmprojURL: URL
}

enum ModelArtifactResolverError: LocalizedError, Equatable {
    case missingArtifacts([String])

    var errorDescription: String? {
        switch self {
        case .missingArtifacts(let filenames):
            "Missing model artifacts: \(filenames.joined(separator: ", "))"
        }
    }
}

struct ModelArtifactResolver: Sendable {
    private static let artifactSubdirectory = "qwen3.5-0.8b"
    private static let modelFilename = "Qwen3.5-0.8B-Q4_K_M.gguf"
    private static let mmprojFilename = "mmproj-F16.gguf"

    private let bundle: Bundle

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    func resolve() throws -> ModelArtifacts {
        let modelURL = resolve(Self.modelFilename)
        let mmprojURL = resolve(Self.mmprojFilename)

        let missingFilenames = [
            (Self.modelFilename, modelURL),
            (Self.mmprojFilename, mmprojURL)
        ].compactMap { filename, url in
            url == nil ? filename : nil
        }

        guard missingFilenames.isEmpty, let modelURL, let mmprojURL else {
            throw ModelArtifactResolverError.missingArtifacts(missingFilenames)
        }

        return ModelArtifacts(modelURL: modelURL, mmprojURL: mmprojURL)
    }

    private func resolve(_ filename: String) -> URL? {
        bundle.url(forResource: filename, withExtension: nil, subdirectory: Self.artifactSubdirectory)
            ?? bundle.url(forResource: filename, withExtension: nil)
    }
}
