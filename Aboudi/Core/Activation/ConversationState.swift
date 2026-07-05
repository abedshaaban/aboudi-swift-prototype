import Foundation

nonisolated struct ConversationState: Equatable, Sendable {
    private(set) var lastActivatedAt: Date?
    private(set) var lastActivationReason: ActivationReason?

    init(
        lastActivatedAt: Date? = nil,
        lastActivationReason: ActivationReason? = nil
    ) {
        self.lastActivatedAt = lastActivatedAt
        self.lastActivationReason = lastActivationReason
    }

    mutating func markActivated(
        at date: Date,
        reason: ActivationReason
    ) {
        lastActivatedAt = date
        lastActivationReason = reason
    }
}
