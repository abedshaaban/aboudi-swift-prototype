import Foundation

@MainActor
protocol AboudiAgentRequestHandling: AnyObject {
    func send(_ request: AboudiAgentRequest) async throws
}
