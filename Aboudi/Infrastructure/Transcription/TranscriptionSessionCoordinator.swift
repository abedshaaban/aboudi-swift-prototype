import Foundation

@MainActor
final class TranscriptionSessionCoordinator: SpeechTranscribing {
    private let audioSource: MicrophoneAudioSource
    private let gatewayClient: GatewaySTTStreaming

    private var eventContinuation:
        AsyncThrowingStream<TranscriptionEvent, Error>.Continuation?
    private var audioSenderTask: Task<Void, Never>?
    private var eventReceiverTask: Task<Void, Never>?

    init(
        audioSource: MicrophoneAudioSource,
        gatewayClient: GatewaySTTStreaming
    ) {
        self.audioSource = audioSource
        self.gatewayClient = gatewayClient
    }

    func startTranscribing() async throws
        -> AsyncThrowingStream<TranscriptionEvent, Error> {
        guard eventContinuation == nil else {
            throw LocalGatewayError.sessionAlreadyActive
        }

        try await audioSource.requestAccess()

        let outputStream = AsyncThrowingStream<TranscriptionEvent, Error> {
            continuation in
            self.eventContinuation = continuation
        }

        do {
            let gatewayEvents = try await gatewayClient.connect(
                sampleRate: audioSource.sampleRate
            )
            let audioStream = try audioSource.startAudioStream()

            audioSenderTask = Task { [weak self] in
                guard let self else {
                    return
                }

                for await audioData in audioStream {
                    guard !Task.isCancelled else {
                        return
                    }

                    do {
                        try await gatewayClient.sendAudio(audioData)
                    } catch {
                        fail(with: error)
                        return
                    }
                }
            }

            eventReceiverTask = Task { [weak self] in
                guard let self else {
                    return
                }

                do {
                    for try await event in gatewayEvents {
                        eventContinuation?.yield(event)
                    }
                    complete()
                } catch {
                    fail(with: error)
                }
            }

            return outputStream
        } catch {
            fail(with: error)
            throw error
        }
    }

    func stopTranscribing() async {
        guard eventContinuation != nil else {
            return
        }

        audioSource.stopAudioStream()
        await audioSenderTask?.value
        audioSenderTask = nil

        do {
            try await gatewayClient.finishAudio()
        } catch {
            fail(with: error)
        }
    }

    func cancelTranscribing() {
        guard let continuation = eventContinuation else {
            audioSource.stopAudioStream()
            gatewayClient.cancel()
            return
        }

        eventContinuation = nil
        audioSource.stopAudioStream()
        audioSenderTask?.cancel()
        audioSenderTask = nil
        eventReceiverTask?.cancel()
        eventReceiverTask = nil
        continuation.finish(throwing: CancellationError())
        gatewayClient.cancel()
    }

    private func complete() {
        guard let continuation = eventContinuation else {
            return
        }
        eventContinuation = nil
        audioSource.stopAudioStream()
        audioSenderTask?.cancel()
        audioSenderTask = nil
        eventReceiverTask?.cancel()
        eventReceiverTask = nil
        continuation.finish()
    }

    private func fail(
        with error: Error,
        cancelGateway: Bool = true
    ) {
        guard let continuation = eventContinuation else {
            return
        }
        eventContinuation = nil
        audioSource.stopAudioStream()
        audioSenderTask?.cancel()
        audioSenderTask = nil
        eventReceiverTask?.cancel()
        eventReceiverTask = nil
        if cancelGateway {
            gatewayClient.cancel()
        }
        continuation.finish(throwing: error)
    }
}
