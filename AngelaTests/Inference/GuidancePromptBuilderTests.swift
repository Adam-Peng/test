import XCTest
@testable import Angela

final class GuidancePromptBuilderTests: XCTestCase {
    func testPromptContainsModeMetricsLUTIDsAndSchema() throws {
        let input = FrameAnalysisInput(
            frameID: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            timestamp: Date(timeIntervalSince1970: 0),
            orientation: .portrait,
            mode: .live,
            imageFileURL: URL(fileURLWithPath: "/tmp/frame.jpg"),
            imageSize: CGSize(width: 512, height: 384),
            subjectCandidates: [CandidateRect(rect: CGRect(x: 0.2, y: 0.2, width: 0.4, height: 0.5), source: "vision")],
            cropCandidates: [CandidateRect(rect: CGRect(x: 0.0, y: 0.0, width: 1.0, height: 1.0), source: "center")],
            metrics: FrameMetrics(
                averageLuma: 0.45,
                highlightRatio: 0.05,
                shadowRatio: 0.2,
                contrastScore: 0.35,
                rollDegrees: 2.0,
                histogram16: Array(repeating: 0.0625, count: 16)
            ),
            thermalCondition: .nominal
        )

        let prompt = GuidancePromptBuilder(registry: .v1).buildPrompt(for: input)

        XCTAssertTrue(prompt.contains("mode: live"))
        XCTAssertTrue(prompt.contains("\"average_luma\""))
        XCTAssertTrue(prompt.contains("\"orientation\":\"portrait\""))
        XCTAssertTrue(prompt.contains("\"subject_candidates\""))
        XCTAssertTrue(prompt.contains("\"crop_candidates\""))
        XCTAssertTrue(prompt.contains(#""subject_candidates":[{"bbox":[0.2,0.2,0.4,0.5],"source":"vision"}]"#))
        XCTAssertTrue(prompt.contains(#""crop_candidates":[{"rect":[0.0,0.0,1.0,1.0],"source":"center"}]"#))
        XCTAssertTrue(prompt.contains("0.45"))
        XCTAssertTrue(prompt.contains("neutral_clean"))
        XCTAssertTrue(prompt.contains("\"schema_version\": 1"))
        XCTAssertTrue(prompt.contains("Return one strict JSON object only"))
    }
}
