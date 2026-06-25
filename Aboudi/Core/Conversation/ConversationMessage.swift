import Foundation

nonisolated struct ConversationMessage: Identifiable, Equatable {
    enum Source: Equatable {
        case typed
        case microphone
    }

    let id: UUID
    let text: String
    let source: Source
    let createdAt: Date

    init(
        id: UUID = UUID(),
        text: String,
        source: Source,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.text = text
        self.source = source
        self.createdAt = createdAt
    }
}
