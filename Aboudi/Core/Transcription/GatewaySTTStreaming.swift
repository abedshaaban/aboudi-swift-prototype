import Foundation

@MainActor
protocol GatewaySTTStreaming: AnyObject {
    func connect(
        sampleRate: Int
    ) async throws -> AsyncThrowingStream<TranscriptionEvent, Error>
    func sendAudio(_ data: Data) async throws
    func finishAudio() async throws
    func cancel()
}
