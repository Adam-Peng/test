import Foundation

actor VisionModelRunner {
    enum RunnerError: Error, Equatable {
        case imageInputMissing
    }

    private let artifacts: ModelArtifacts
    private let runtime: AngelaLlamaMtmdRuntime
    private var loaded = false

    var isLoaded: Bool { loaded }

    init(artifacts: ModelArtifacts, runtime: AngelaLlamaMtmdRuntime = AngelaLlamaMtmdRuntime()) {
        self.artifacts = artifacts
        self.runtime = runtime
    }

    func infer(imageURL: URL, prompt: String, maxTokens: Int) async throws -> String {
        try Task.checkCancellation()
        if !loaded {
            try runtime.loadModel(atPath: artifacts.modelURL.path, mmprojPath: artifacts.mmprojURL.path)
            loaded = true
        }
        // The ObjC++ llama.cpp call is blocking. The actor intentionally serializes it so only one
        // runtime request can touch llama/mtmd state at a time; FrameAnalysisCoordinator prevents queue buildup.
        let output = try runtime.runImageInference(atPath: imageURL.path, prompt: prompt, maxTokens: maxTokens)
        try Task.checkCancellation()
        return output
    }
}
