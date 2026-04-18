import CoreGraphics
import XCTest
@testable import Angela

final class LiveGuidancePipelineTests: XCTestCase {
    actor TokenBudgetRecorder {
        private var values: [Int] = []

        func append(_ value: Int) -> Int {
            values.append(value)
            return values.count
        }

        func snapshot() -> [Int] {
            values
        }
    }

    func testMalformedFirstResponseRetriesWithLiveRetryBudget() async throws {
        let input = Self.input(id: UUID(uuidString: "00000000-0000-0000-0000-000000000010")!)
        let tokenBudgets = TokenBudgetRecorder()
        let pipeline = LiveGuidancePipeline(
            config: .v1,
            promptBuilder: GuidancePromptBuilder(registry: .v1),
            parser: GuidanceParser(registry: .v1),
            infer: { _, _, maxTokens in
                let attempt = await tokenBudgets.append(maxTokens)
                if attempt == 1 {
                    return VisionInferenceResult(text: "not json", generatedTokens: maxTokens)
                }
                return VisionInferenceResult(text: Self.validJSON, generatedTokens: maxTokens)
            }
        )

        let result = try await pipeline.analyze(input)

        XCTAssertEqual(result.guidance?.sceneType, "portrait")
        XCTAssertEqual(result.generatedTokens, 288)
        let recordedBudgets = await tokenBudgets.snapshot()
        XCTAssertEqual(recordedBudgets, [192, 96])
    }

    func testStaleResultIsDiscardedWhenNewerFrameWasAccepted() async throws {
        let first = Self.input(id: UUID(uuidString: "00000000-0000-0000-0000-000000000011")!)
        let second = Self.input(id: UUID(uuidString: "00000000-0000-0000-0000-000000000012")!)
        let pipeline = LiveGuidancePipeline(
            config: .v1,
            promptBuilder: GuidancePromptBuilder(registry: .v1),
            parser: GuidanceParser(registry: .v1),
            infer: { _, _, maxTokens in
                VisionInferenceResult(text: Self.validJSON, generatedTokens: maxTokens)
            }
        )

        await pipeline.markAcceptedFrame(second.frameID)
        let stale = try await pipeline.analyze(first)

        XCTAssertNil(stale.guidance)
        XCTAssertEqual(stale.generatedTokens, 0)
    }

    func testInvalidResponsesPreserveFailureReasonTokensAndRawOutputs() async throws {
        let input = Self.input(id: UUID(uuidString: "00000000-0000-0000-0000-000000000013")!)
        let pipeline = LiveGuidancePipeline(
            config: .v1,
            promptBuilder: GuidancePromptBuilder(registry: .v1),
            parser: GuidanceParser(registry: .v1),
            infer: { _, _, maxTokens in
                VisionInferenceResult(text: "no json here", generatedTokens: maxTokens)
            }
        )

        let result = try await pipeline.analyze(input)

        XCTAssertNil(result.guidance)
        XCTAssertEqual(result.generatedTokens, 288)
        XCTAssertEqual(result.failureReason, "invalidData")
        XCTAssertEqual(result.rawResponses, ["no json here", "no json here"])
    }

    private static func input(id: UUID) -> FrameAnalysisInput {
        FrameAnalysisInput(
            frameID: id,
            timestamp: Date(timeIntervalSince1970: 0),
            orientation: .portrait,
            mode: .live,
            imageFileURL: URL(fileURLWithPath: "/tmp/frame.jpg"),
            imageSize: CGSize(width: 512, height: 384),
            subjectCandidates: [],
            cropCandidates: [],
            metrics: FrameMetrics(
                averageLuma: 0.5,
                highlightRatio: 0.1,
                shadowRatio: 0.1,
                contrastScore: 0.2,
                rollDegrees: 0,
                histogram16: Array(repeating: 0.0625, count: 16)
            ),
            thermalCondition: .nominal
        )
    }

    private static let validJSON = """
    {"schema_version":1,"scene_type":"portrait","subject_bbox":[0,0,1,1],"exposure_ev_suggestion":0,"wb_shift":"neutral","crop_rect":[0,0,1,1],"lut_id":"neutral_clean","suggestions":[{"category":"composition","title":"Hold framing","reason":"Subject is centered","confidence":0.8}],"confidence":0.8}
    """
}
