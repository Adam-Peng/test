import CoreGraphics
import XCTest
@testable import Angela

final class LiveGuidancePipelineTests: XCTestCase {
    func testMalformedFirstResponseRetriesWithLiveRetryBudget() async throws {
        let input = Self.input(id: UUID(uuidString: "00000000-0000-0000-0000-000000000010")!)
        var tokenBudgets: [Int] = []
        let pipeline = LiveGuidancePipeline(
            config: .v1,
            promptBuilder: GuidancePromptBuilder(registry: .v1),
            parser: GuidanceParser(registry: .v1),
            infer: { _, _, maxTokens in
                tokenBudgets.append(maxTokens)
                if tokenBudgets.count == 1 {
                    return "not json"
                }
                return Self.validJSON
            }
        )

        let result = try await pipeline.analyze(input)

        XCTAssertEqual(result?.sceneType, "portrait")
        XCTAssertEqual(tokenBudgets, [192, 96])
    }

    func testStaleResultIsDiscardedWhenNewerFrameWasAccepted() async throws {
        let first = Self.input(id: UUID(uuidString: "00000000-0000-0000-0000-000000000011")!)
        let second = Self.input(id: UUID(uuidString: "00000000-0000-0000-0000-000000000012")!)
        let pipeline = LiveGuidancePipeline(
            config: .v1,
            promptBuilder: GuidancePromptBuilder(registry: .v1),
            parser: GuidanceParser(registry: .v1),
            infer: { _, _, _ in Self.validJSON }
        )

        await pipeline.markAcceptedFrame(second.frameID)
        let stale = try await pipeline.analyze(first)

        XCTAssertNil(stale)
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
