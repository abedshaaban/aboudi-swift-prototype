import Foundation

nonisolated struct ConversationMessage: Codable, Identifiable, Equatable {
    enum Source: String, Codable, Equatable {
        case typed
        case microphone
    }

    let id: UUID
    let text: String
    let source: Source
    let activationReason: ActivationReason?
    let createdAt: Date

    init(
        id: UUID = UUID(),
        text: String,
        source: Source,
        activationReason: ActivationReason? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.text = text
        self.source = source
        self.activationReason = activationReason
        self.createdAt = createdAt
    }
}
