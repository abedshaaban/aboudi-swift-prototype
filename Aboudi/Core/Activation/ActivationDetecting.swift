import Foundation

nonisolated protocol ActivationDetecting: Sendable {
    func detectActivation(
        transcript: String,
        conversationState: ConversationState?,
        wakeName: String
    ) async -> ActivationDetectionResult
}
