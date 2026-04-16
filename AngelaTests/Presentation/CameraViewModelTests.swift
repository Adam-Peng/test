import XCTest
@testable import Angela

@MainActor
final class CameraViewModelTests: XCTestCase {
    func testInitialStateShowsModelLoadingUntilResolved() {
        let viewModel = CameraViewModel(environment: .testing(bundle: Bundle(for: CameraViewModelTests.self)))

        XCTAssertEqual(viewModel.modelStatus, .checking)
        XCTAssertTrue(viewModel.visibleSuggestions.isEmpty)
        XCTAssertEqual(viewModel.cameraPosition, .back)
    }
}
