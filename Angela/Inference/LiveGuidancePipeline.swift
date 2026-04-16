import Foundation

actor LiveGuidancePipeline {
    typealias InferenceCall = @Sendable (URL, String, Int) async throws -> String

    private let config: RuntimeConfig
    private let promptBuilder: GuidancePromptBuilder
    private let parser: GuidanceParser
    private let infer: InferenceCall
    private let temporaryImageStore: TemporaryImageStore?
    private var latestAcceptedFrameID: UUID?

    init(
        config: RuntimeConfig,
        promptBuilder: GuidancePromptBuilder,
        parser: GuidanceParser,
        temporaryImageStore: TemporaryImageStore? = nil,
        infer: @escaping InferenceCall
    ) {
        self.config = config
        self.promptBuilder = promptBuilder
        self.parser = parser
        self.temporaryImageStore = temporaryImageStore
        self.infer = infer
    }

    func markAcceptedFrame(_ frameID: UUID) {
        latestAcceptedFrameID = frameID
    }

    func analyze(_ input: FrameAnalysisInput) async throws -> PhotoGuidanceResult? {
        do {
            let result = try await analyzeWithoutCleanup(input)
            await cleanup(input)
            return result
        } catch {
            await cleanup(input)
            throw error
        }
    }

    private func analyzeWithoutCleanup(_ input: FrameAnalysisInput) async throws -> PhotoGuidanceResult? {
        // Retry correctness depends on AngelaLlamaMtmdRuntime clearing llama memory and resetting the sampler at the start of every runImageInference call.
        if latestAcceptedFrameID == nil {
            latestAcceptedFrameID = input.frameID
        }

        guard latestAcceptedFrameID == input.frameID else {
            return nil
        }

        let prompt = promptBuilder.buildPrompt(for: input)
        let firstBudget = input.mode == .live ? config.liveMaxTokens : config.postCaptureMaxTokens
        let retryBudget = input.mode == .live ? config.liveRetryMaxTokens : config.postCaptureRetryMaxTokens
        let raw = try await infer(input.imageFileURL, prompt, firstBudget)

        guard latestAcceptedFrameID == input.frameID else {
            return nil
        }

        do {
            return try parser.parse(raw)
        } catch is GuidanceParser.ParserError {
            guard input.mode != .live || input.thermalCondition != .serious else {
                return nil
            }

            let retryPrompt = prompt + "\nPrevious response was invalid. Return only the JSON object."
            let retriedRaw = try await infer(input.imageFileURL, retryPrompt, retryBudget)

            guard latestAcceptedFrameID == input.frameID else {
                return nil
            }

            return try parser.parse(retriedRaw)
        }
    }

    private func cleanup(_ input: FrameAnalysisInput) async {
        guard let temporaryImageStore else {
            return
        }

        await temporaryImageStore.remove(input.imageFileURL)
    }
}
