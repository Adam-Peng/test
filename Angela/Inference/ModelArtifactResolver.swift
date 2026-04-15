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
            let missing = filenames.joined(separator: ", ")
            let expected = ModelArtifactFilenames.expected.joined(separator: ", ")
            return "Missing model artifacts: \(missing). Expected model artifacts: \(expected)"
        }
    }
}

struct ModelArtifactResolver: Sendable {
    private static let artifactSubdirectory = "qwen3.5-0.8b"

    private let bundle: Bundle

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    func resolve() throws -> ModelArtifacts {
        let modelURL = resolve(ModelArtifactFilenames.model)
        let mmprojURL = resolve(ModelArtifactFilenames.mmproj)

        let missingFilenames = [
            (ModelArtifactFilenames.model, modelURL),
            (ModelArtifactFilenames.mmproj, mmprojURL)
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

private enum ModelArtifactFilenames {
    static let model = "Qwen3.5-0.8B-Q4_K_M.gguf"
    static let mmproj = "mmproj-F16.gguf"
    static let expected = [model, mmproj]
}
