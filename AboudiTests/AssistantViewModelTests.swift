import XCTest
@testable import Aboudi

final class AssistantViewModelTests: XCTestCase {
    func testSubmittingDraftStoresTrimmedRequestAndClearsComposer() async {
        await MainActor.run {
            let viewModel = AssistantViewModel()
            viewModel.draft = "  Open my project  "

            viewModel.submitDraft()

            XCTAssertEqual(viewModel.latestRequest, "Open my project")
            XCTAssertEqual(viewModel.draft, "")
        }
    }

    func testWhitespaceOnlyDraftCannotBeSubmitted() async {
        await MainActor.run {
            let viewModel = AssistantViewModel()
            viewModel.draft = "   "

            viewModel.submitDraft()

            XCTAssertNil(viewModel.latestRequest)
            XCTAssertFalse(viewModel.canSubmitDraft)
        }
    }
}
