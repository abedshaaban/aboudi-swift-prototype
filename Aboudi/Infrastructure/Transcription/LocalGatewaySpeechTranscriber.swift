import AVFoundation
import Foundation

@MainActor
final class LocalGatewaySpeechTranscriber: SpeechTranscribing {
    private let endpoint: URL
    private let microphone = MicrophonePCMStream()

    private var webSocket: URLSessionWebSocketTask?
    private var streamContinuation:
        AsyncThrowingStream<TranscriptionEvent, Error>.Continuation?
    private var senderTask: Task<Void, Never>?
    private var receiverTask: Task<Void, Never>?
    private var isStopping = false

    init(
        endpoint: URL = URL(string: "ws://127.0.0.1:47829/ws/stt")!
    ) {
        self.endpoint = endpoint
    }

    func startTranscribing() async throws
        -> AsyncThrowingStream<TranscriptionEvent, Error> {
        guard webSocket == nil else {
            throw LocalGatewayError.sessionAlreadyActive
        }

        try await requestMicrophoneAccess()

        let eventStream = AsyncThrowingStream<TranscriptionEvent, Error> {
            continuation in
            self.streamContinuation = continuation
        }

        let webSocket = URLSession.shared.webSocketTask(with: endpoint)
        self.webSocket = webSocket
        isStopping = false
        webSocket.resume()

        do {
            try await sendControlMessage(
                [
                    "type": "start",
                    "request_id": UUID().uuidString,
                    "format": "pcm_s16le",
                    "sample_rate": Int(MicrophonePCMStream.sampleRate),
                    "channels": 1,
                    "realtime": true,
                    "partial_interval_ms": 900,
                    "min_audio_ms": 350,
                    "vad_silence_ms": 700,
                    "rolling_window_ms": 15_000,
                ]
            )

            let firstMessage = try await webSocket.receive()
            let firstEvent = try GatewayTranscriptionEventDecoder.decode(
                firstMessage
            )
            guard firstEvent == .ready else {
                throw LocalGatewayError.invalidHandshake
            }

            let audioStream = try microphone.start()
            streamContinuation?.yield(.ready)

            senderTask = Task { [weak self] in
                for await audioData in audioStream {
                    guard let self, !Task.isCancelled else {
                        return
                    }

                    do {
                        try await self.sendAudio(audioData)
                    } catch {
                        self.finish(with: error)
                        return
                    }
                }
            }

            receiverTask = Task { [weak self] in
                await self?.receiveEvents()
            }

            return eventStream
        } catch {
            finish(with: mappedConnectionError(error))
            throw mappedConnectionError(error)
        }
    }

    func stopTranscribing() async {
        guard webSocket != nil, !isStopping else {
            return
        }

        isStopping = true
        microphone.stop()
        await senderTask?.value
        senderTask = nil

        do {
            try await sendControlMessage(["type": "end"])
        } catch {
            finish(with: error)
        }
    }

    private func requestMicrophoneAccess() async throws {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .audio) else {
                throw LocalGatewayError.microphonePermissionDenied
            }
        case .denied, .restricted:
            throw LocalGatewayError.microphonePermissionDenied
        @unknown default:
            throw LocalGatewayError.microphonePermissionDenied
        }
    }

    private func sendControlMessage(_ payload: [String: Any]) async throws {
        guard let webSocket else {
            throw LocalGatewayError.notConnected
        }

        let data = try JSONSerialization.data(withJSONObject: payload)
        guard let text = String(data: data, encoding: .utf8) else {
            throw LocalGatewayError.invalidControlMessage
        }
        try await webSocket.send(.string(text))
    }

    private func sendAudio(_ data: Data) async throws {
        guard let webSocket else {
            throw LocalGatewayError.notConnected
        }
        try await webSocket.send(.data(data))
    }

    private func receiveEvents() async {
        guard let webSocket else {
            return
        }

        do {
            while !Task.isCancelled {
                let message = try await webSocket.receive()
                let event = try GatewayTranscriptionEventDecoder.decode(
                    message
                )
                streamContinuation?.yield(event)

                if case .final = event, isStopping {
                    finish()
                    return
                }
            }
        } catch {
            if self.webSocket != nil {
                finish(with: mappedConnectionError(error))
            }
        }
    }

    private func finish(with error: Error? = nil) {
        microphone.stop()
        senderTask?.cancel()
        senderTask = nil
        receiverTask?.cancel()
        receiverTask = nil
        webSocket?.cancel(with: .normalClosure, reason: nil)
        webSocket = nil
        isStopping = false

        if let error {
            streamContinuation?.finish(throwing: error)
        } else {
            streamContinuation?.finish()
        }
        streamContinuation = nil
    }

    private func mappedConnectionError(_ error: Error) -> Error {
        if let gatewayError = error as? LocalGatewayError {
            return gatewayError
        }

        let networkError = error as NSError
        if networkError.domain == NSURLErrorDomain {
            return LocalGatewayError.gatewayUnavailable
        }
        return error
    }
}

nonisolated enum GatewayTranscriptionEventDecoder {
    static func decode(
        _ message: URLSessionWebSocketTask.Message
    ) throws -> TranscriptionEvent {
        let data: Data
        switch message {
        case let .string(text):
            data = Data(text.utf8)
        case let .data(binaryData):
            data = binaryData
        @unknown default:
            throw LocalGatewayError.invalidServerResponse
        }

        let envelope = try JSONDecoder().decode(
            GatewayTranscriptionEnvelope.self,
            from: data
        )

        switch envelope.type {
        case "ready":
            return .ready
        case "speech_started":
            return .speechStarted
        case "speech_stopped":
            return .speechStopped
        case "partial_transcript":
            return .partial(
                stableText: envelope.stableText ?? "",
                unstableText: envelope.unstableText ?? envelope.text ?? ""
            )
        case "final_transcript", "transcription":
            return .final(text: envelope.text ?? "")
        case "error":
            throw LocalGatewayError.server(
                envelope.message ?? "The transcription gateway returned an error."
            )
        case "aborted":
            throw CancellationError()
        default:
            throw LocalGatewayError.invalidServerResponse
        }
    }
}

private nonisolated struct GatewayTranscriptionEnvelope: Decodable {
    let type: String
    let text: String?
    let stableText: String?
    let unstableText: String?
    let message: String?

    enum CodingKeys: String, CodingKey {
        case type
        case text
        case stableText = "stable_text"
        case unstableText = "unstable_text"
        case message
    }
}

nonisolated enum LocalGatewayError: LocalizedError, Equatable {
    case gatewayUnavailable
    case microphonePermissionDenied
    case sessionAlreadyActive
    case notConnected
    case invalidHandshake
    case invalidControlMessage
    case invalidServerResponse
    case server(String)

    var errorDescription: String? {
        switch self {
        case .gatewayUnavailable:
            return "The local transcription server is not running at 127.0.0.1:47829."
        case .microphonePermissionDenied:
            return "Microphone access is required. Enable Aboudi in System Settings → Privacy & Security → Microphone."
        case .sessionAlreadyActive:
            return "A transcription session is already active."
        case .notConnected:
            return "The transcription session is not connected."
        case .invalidHandshake, .invalidServerResponse:
            return "The local transcription server returned an unexpected response."
        case .invalidControlMessage:
            return "Aboudi could not prepare the transcription request."
        case let .server(message):
            return message
        }
    }
}
