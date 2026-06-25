import Foundation

@MainActor
final class LocalGatewaySTTClient: GatewaySTTStreaming {
    private let endpoint: URL
    private let session: URLSession

    private var webSocket: URLSessionWebSocketTask?
    private var eventContinuation:
        AsyncThrowingStream<TranscriptionEvent, Error>.Continuation?
    private var receiverTask: Task<Void, Never>?
    private var isFinishing = false

    init(
        endpoint: URL = URL(string: "ws://127.0.0.1:47829/ws/stt")!,
        session: URLSession = .shared
    ) {
        self.endpoint = endpoint
        self.session = session
    }

    func connect(
        sampleRate: Int
    ) async throws -> AsyncThrowingStream<TranscriptionEvent, Error> {
        guard webSocket == nil else {
            throw LocalGatewayError.sessionAlreadyActive
        }

        let eventStream = AsyncThrowingStream<TranscriptionEvent, Error> {
            continuation in
            self.eventContinuation = continuation
        }

        let webSocket = session.webSocketTask(with: endpoint)
        self.webSocket = webSocket
        isFinishing = false
        webSocket.resume()

        do {
            try await sendControlMessage(
                [
                    "type": "start",
                    "request_id": UUID().uuidString,
                    "format": "pcm_s16le",
                    "sample_rate": sampleRate,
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

            eventContinuation?.yield(.ready)
            receiverTask = Task { [weak self] in
                await self?.receiveEvents()
            }
            return eventStream
        } catch {
            let mappedError = mapConnectionError(error)
            complete(with: mappedError)
            throw mappedError
        }
    }

    func sendAudio(_ data: Data) async throws {
        guard let webSocket else {
            throw LocalGatewayError.notConnected
        }
        try await webSocket.send(.data(data))
    }

    func finishAudio() async throws {
        guard webSocket != nil else {
            return
        }
        isFinishing = true
        try await sendControlMessage(["type": "end"])
    }

    func cancel() {
        complete(with: CancellationError())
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
                eventContinuation?.yield(event)

                if case .final = event, isFinishing {
                    complete()
                    return
                }
            }
        } catch {
            guard self.webSocket != nil else {
                return
            }
            complete(with: mapConnectionError(error))
        }
    }

    private func complete(with error: Error? = nil) {
        receiverTask?.cancel()
        receiverTask = nil

        let webSocket = self.webSocket
        self.webSocket = nil
        webSocket?.cancel(with: .normalClosure, reason: nil)
        isFinishing = false

        if let error {
            eventContinuation?.finish(throwing: error)
        } else {
            eventContinuation?.finish()
        }
        eventContinuation = nil
    }

    private func mapConnectionError(_ error: Error) -> Error {
        if let gatewayError = error as? LocalGatewayError {
            return gatewayError
        }
        if error is CancellationError {
            return error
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
                envelope.message
                    ?? "The transcription gateway returned an error."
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
