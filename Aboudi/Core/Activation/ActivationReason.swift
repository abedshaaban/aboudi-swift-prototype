import Foundation

nonisolated enum ActivationReason: String, Codable, Equatable, Sendable {
    case wakeName
    case actionableCommand
    case continuation
    case none
}
