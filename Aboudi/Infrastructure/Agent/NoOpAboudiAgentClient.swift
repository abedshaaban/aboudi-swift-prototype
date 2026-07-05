import Foundation

@MainActor
final class NoOpAboudiAgentClient: AboudiAgentRequestHandling {
    func send(_ request: AboudiAgentRequest) async throws {
    }
}
