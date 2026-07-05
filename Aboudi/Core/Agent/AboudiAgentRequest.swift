import Foundation

nonisolated struct AboudiAgentRequest: Equatable, Sendable {
    let command: String
    let activation: ActivationDetectionResult
    let context: AppContextSnapshot
}
