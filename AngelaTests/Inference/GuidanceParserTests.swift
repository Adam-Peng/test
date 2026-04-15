import XCTest
@testable import Angela

final class GuidanceParserTests: XCTestCase {
    func testParsesStrictJSONAndClampsRanges() throws {
        let raw = #"{"schema_version":1,"scene_type":"backlit","subject_bbox":[-0.1,0.2,1.4,0.5],"exposure_ev_suggestion":1.8,"wb_shift":"warmer","crop_rect":[0,0,1.2,1],"lut_id":"warm_indoor","suggestions":[{"category":"exposure","title":"Raise exposure","reason":"Subject is backlit","confidence":1.2}],"confidence":-0.3}"#

        let result = try GuidanceParser(registry: .v1).parse(raw)

        XCTAssertEqual(result.schemaVersion, 1)
        XCTAssertEqual(result.sceneType, "backlit")
        XCTAssertEqual(result.exposureEVSuggestion, 1.0)
        XCTAssertEqual(result.lutID, "warm_indoor")
        XCTAssertEqual(result.confidence, 0.0)
        XCTAssertEqual(result.suggestions.first?.confidence, 1.0)
        XCTAssertEqual(result.subjectBBox.origin.x, 0.0)
        XCTAssertEqual(result.cropRect.width, 1.0)
    }

    func testExtractsJSONAfterReasoningAndCodeFence() throws {
        let raw = """
        <think>ignored</think>
        ```json
        {"schema_version":1,"scene_type":"portrait","subject_bbox":[0.1,0.2,0.3,0.4],"exposure_ev_suggestion":0.25,"wb_shift":"neutral","crop_rect":[0,0,1,1],"lut_id":"unknown","suggestions":[{"category":"style","title":"Keep neutral","reason":"Unknown LUT should resolve safely","confidence":0.8}],"confidence":0.7}
        ```
        """

        let result = try GuidanceParser(registry: .v1).parse(raw)

        XCTAssertEqual(result.lutID, "neutral_clean")
    }

    func testRejectsMissingSuggestionReason() {
        let raw = #"{"schema_version":1,"scene_type":"backlit","subject_bbox":[0,0,1,1],"exposure_ev_suggestion":0,"wb_shift":"warmer","crop_rect":[0,0,1,1],"lut_id":"warm_indoor","suggestions":[{"category":"exposure","title":"Raise exposure","reason":"","confidence":0.8}],"confidence":0.9}"#

        XCTAssertThrowsError(try GuidanceParser(registry: .v1).parse(raw)) { error in
            XCTAssertEqual(error as? GuidanceParser.ParserError, .emptySuggestionReason)
        }
    }
}
