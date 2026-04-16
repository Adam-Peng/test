import XCTest
@testable import Angela

final class SmokeTests: XCTestCase {
    func testAppNameIsAngela() {
        XCTAssertEqual(AppIdentity.displayName, "Angela")
    }
}
