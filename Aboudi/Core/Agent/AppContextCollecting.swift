import Foundation

@MainActor
protocol AppContextCollecting: AnyObject {
    func collectContext(
        messages: [ConversationMessage],
        conversationState: ConversationState,
        userName: String,
        assistantName: String
    ) -> AppContextSnapshot
}
