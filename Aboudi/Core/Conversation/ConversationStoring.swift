import Foundation

@MainActor
protocol ConversationStoring {
    func loadMessages() throws -> [ConversationMessage]
    func saveMessages(_ messages: [ConversationMessage]) throws
    func clearMessages() throws
}
