import XCTest
@testable import Angela

final class LUTRegistryTests: XCTestCase {
    func testV1RegistryContainsOnlyApprovedIDs() {
        XCTAssertEqual(LUTRegistry.v1.ids, ["neutral_clean", "soft_film_daylight", "warm_indoor", "night_clean", "landscape_vivid"])
    }

    func testUnknownLUTFallsBackToNeutral() {
        XCTAssertEqual(LUTRegistry.v1.resolve("unknown").id, "neutral_clean")
    }
}
