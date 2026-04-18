import Foundation

actor LiveGuidancePipeline {
    struct AnalysisResult: Sendable {
        let guidance: PhotoGuidanceResult?
        let generatedTokens: Int
        let failureReason: String?
        let rawResponses: [String]
    }

    typealias InferenceCall = @Sendable (URL, String, Int) async throws -> VisionInferenceResult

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

    func analyze(_ input: FrameAnalysisInput) async throws -> AnalysisResult {
        do {
            let result = try await analyzeWithoutCleanup(input)
            await cleanup(input)
            return result
        } catch {
            await cleanup(input)
            throw error
        }
    }

    private func analyzeWithoutCleanup(_ input: FrameAnalysisInput) async throws -> AnalysisResult {
        // Retry correctness depends on AngelaLlamaMtmdRuntime clearing llama memory and resetting the sampler at the start of every runImageInference call.
        if input.mode == .live, latestAcceptedFrameID == nil {
            latestAcceptedFrameID = input.frameID
        }

        if input.mode == .live, latestAcceptedFrameID != input.frameID {
            return AnalysisResult(guidance: nil, generatedTokens: 0, failureReason: nil, rawResponses: [])
        }

        let prompt = promptBuilder.buildPrompt(for: input)
        let firstBudget = input.mode == .live ? config.liveMaxTokens : config.postCaptureMaxTokens
        let retryBudget = input.mode == .live ? config.liveRetryMaxTokens : config.postCaptureRetryMaxTokens
        let firstRun = try await infer(input.imageFileURL, prompt, firstBudget)

        if input.mode == .live, latestAcceptedFrameID != input.frameID {
            return AnalysisResult(guidance: nil, generatedTokens: 0, failureReason: nil, rawResponses: [firstRun.text])
        }

        do {
            return AnalysisResult(
                guidance: try parser.parse(firstRun.text),
                generatedTokens: firstRun.generatedTokens,
                failureReason: nil,
                rawResponses: [firstRun.text]
            )
        } catch let error as GuidanceParser.ParserError {
            guard input.mode != .live || input.thermalCondition != .serious else {
                return AnalysisResult(
                    guidance: nil,
                    generatedTokens: firstRun.generatedTokens,
                    failureReason: String(describing: error),
                    rawResponses: [firstRun.text]
                )
            }

            let retryPrompt = prompt + "\nPrevious response was invalid. Return only the JSON object."
            let retriedRun = try await infer(input.imageFileURL, retryPrompt, retryBudget)

            if input.mode == .live, latestAcceptedFrameID != input.frameID {
                return AnalysisResult(
                    guidance: nil,
                    generatedTokens: firstRun.generatedTokens + retriedRun.generatedTokens,
                    failureReason: nil,
                    rawResponses: [firstRun.text, retriedRun.text]
                )
            }

            do {
                return AnalysisResult(
                    guidance: try parser.parse(retriedRun.text),
                    generatedTokens: firstRun.generatedTokens + retriedRun.generatedTokens,
                    failureReason: nil,
                    rawResponses: [firstRun.text, retriedRun.text]
                )
            } catch let retryError as GuidanceParser.ParserError {
                return AnalysisResult(
                    guidance: nil,
                    generatedTokens: firstRun.generatedTokens + retriedRun.generatedTokens,
                    failureReason: String(describing: retryError),
                    rawResponses: [firstRun.text, retriedRun.text]
                )
            }
        }
    }

    private func cleanup(_ input: FrameAnalysisInput) async {
        guard let temporaryImageStore else {
            return
        }

        await temporaryImageStore.remove(input.imageFileURL)
    }
}
