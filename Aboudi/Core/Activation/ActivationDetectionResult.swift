import Foundation

nonisolated struct ActivationDetectionResult: Equatable, Sendable {
    let activated: Bool
    let reason: ActivationReason
    let confidence: Double
    let extractedCommand: String?
}
