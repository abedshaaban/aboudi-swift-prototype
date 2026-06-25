import Foundation

nonisolated enum TranscriptionEvent: Equatable {
    case ready
    case speechStarted
    case speechStopped
    case partial(stableText: String, unstableText: String)
    case final(text: String)
}

@MainActor
protocol SpeechTranscribing: AnyObject {
    func startTranscribing() async throws
        -> AsyncThrowingStream<TranscriptionEvent, Error>
    func stopTranscribing() async
    func cancelTranscribing()
}
