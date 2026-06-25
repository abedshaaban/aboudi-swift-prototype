import Foundation

@MainActor
protocol MicrophoneAudioSource: AnyObject {
    var sampleRate: Int { get }

    func requestAccess() async throws
    func startAudioStream() throws -> AsyncStream<Data>
    func stopAudioStream()
}
