import Combine
import Foundation

@MainActor
final class AssistantViewModel: ObservableObject {
    @Published private(set) var phase: AgentPhase = .ready
    @Published var draft = ""
    @Published private(set) var latestRequest: String?

    var canSubmitDraft: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func submitDraft() {
        let request = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !request.isEmpty else {
            return
        }

        latestRequest = request
        draft = ""
    }
}

