import Combine
import Foundation

@MainActor
final class AssistantViewModel: ObservableObject {
    @Published private(set) var phase: AgentPhase = .ready
    @Published var draft = ""
    @Published private(set) var latestRequest: String?
    @Published private(set) var messages: [ConversationMessage] = []
    @Published private(set) var liveTranscript = ""
    @Published private(set) var transcriptionError: String?
    @Published private(set) var isConnecting = false
    @Published private(set) var isStoppingTranscription = false

    private let transcriber: SpeechTranscribing
    private var transcriptionTask: Task<Void, Never>?

    init(
        transcriber: SpeechTranscribing = LocalGatewaySpeechTranscriber()
    ) {
        self.transcriber = transcriber
    }

    var canSubmitDraft: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var isTranscribing: Bool {
        transcriptionTask != nil
    }

    func submitDraft() {
        let request = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !request.isEmpty else {
            return
        }

        latestRequest = request
        messages.append(
            ConversationMessage(text: request, source: .typed)
        )
        draft = ""
    }

    func toggleTranscription() {
        if isTranscribing {
            stopTranscribing()
        } else {
            startTranscribing()
        }
    }

    func startTranscribing() {
        guard transcriptionTask == nil else {
            return
        }

        transcriptionError = nil
        liveTranscript = ""
        isConnecting = true
        phase = .listening

        transcriptionTask = Task { [weak self] in
            guard let self else {
                return
            }

            do {
                let events = try await transcriber.startTranscribing()
                for try await event in events {
                    handle(event)
                }
                finishTranscriptionSession()
            } catch is CancellationError {
                finishTranscriptionSession()
            } catch {
                transcriptionError = error.localizedDescription
                finishTranscriptionSession()
            }
        }
    }

    func stopTranscribing() {
        guard transcriptionTask != nil, !isStoppingTranscription else {
            return
        }

        isStoppingTranscription = true
        phase = .thinking
        Task {
            await transcriber.stopTranscribing()
        }
    }

    private func handle(_ event: TranscriptionEvent) {
        switch event {
        case .ready:
            isConnecting = false
            phase = .listening
        case .speechStarted:
            phase = .listening
        case .speechStopped:
            phase = .thinking
        case let .partial(stableText, unstableText):
            liveTranscript = [stableText, unstableText]
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            phase = .listening
        case let .final(text):
            appendFinalTranscript(text)
            liveTranscript = ""
            phase = isStoppingTranscription ? .thinking : .listening
        }
    }

    private func appendFinalTranscript(_ text: String) {
        let transcript = text.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        guard !transcript.isEmpty else {
            return
        }

        if let lastMessage = messages.last,
           lastMessage.source == .microphone,
           lastMessage.text == transcript {
            return
        }

        messages.append(
            ConversationMessage(text: transcript, source: .microphone)
        )
        latestRequest = transcript
    }

    private func finishTranscriptionSession() {
        transcriptionTask = nil
        isConnecting = false
        isStoppingTranscription = false
        liveTranscript = ""
        phase = .ready
    }
}
