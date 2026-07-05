import Foundation

nonisolated struct AppContextSnapshot: Equatable, Sendable {
    let capturedAt: Date
    let userName: String
    let assistantName: String
    let recentMessages: [ConversationMessage]
    let conversationState: ConversationState
}
