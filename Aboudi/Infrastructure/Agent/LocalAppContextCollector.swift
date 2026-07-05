import Foundation

@MainActor
final class LocalAppContextCollector: AppContextCollecting {
    private let recentMessageLimit: Int
    private let now: () -> Date

    init(
        recentMessageLimit: Int = 8,
        now: @escaping () -> Date = Date.init
    ) {
        self.recentMessageLimit = recentMessageLimit
        self.now = now
    }

    func collectContext(
        messages: [ConversationMessage],
        conversationState: ConversationState,
        userName: String,
        assistantName: String
    ) -> AppContextSnapshot {
        AppContextSnapshot(
            capturedAt: now(),
            userName: userName,
            assistantName: assistantName,
            recentMessages: Array(messages.suffix(recentMessageLimit)),
            conversationState: conversationState
        )
    }
}
