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
    @Published private(set) var persistenceError: String?
    @Published private(set) var agentError: String?
    @Published private(set) var isConnecting = false
    @Published private(set) var isStoppingTranscription = false
    @Published private(set) var userName: String
    @Published private(set) var wakeName: String
    @Published var identityUserNameDraft: String
    @Published var identityWakeNameDraft: String
    @Published var appearanceMode: AboudiAppearanceMode {
        didSet {
            activationConfigurationStore.saveAppearanceMode(appearanceMode)
        }
    }

    private let transcriber: SpeechTranscribing
    private let conversationStore: ConversationStoring
    private let activationConfigurationStore: ActivationConfigurationStoring
    private let activationDetector: ActivationDetecting
    private let contextCollector: AppContextCollecting
    private let agentClient: AboudiAgentRequestHandling
    private var transcriptionTask: Task<Void, Never>?
    private var conversationState = ConversationState()

    init(
        transcriber: SpeechTranscribing,
        conversationStore: ConversationStoring,
        activationConfigurationStore: ActivationConfigurationStoring =
            UserDefaultsActivationConfigurationStore(),
        activationDetector: ActivationDetecting = LocalActivationDetector(),
        contextCollector: AppContextCollecting = LocalAppContextCollector(),
        agentClient: AboudiAgentRequestHandling = NoOpAboudiAgentClient()
    ) {
        self.transcriber = transcriber
        self.conversationStore = conversationStore
        self.activationConfigurationStore = activationConfigurationStore
        self.activationDetector = activationDetector
        self.contextCollector = contextCollector
        self.agentClient = agentClient
        let storedUserName = Self.normalizedIdentityName(
            activationConfigurationStore.loadUserName()
        )
        let storedWakeName = Self.normalizedWakeName(
            activationConfigurationStore.loadWakeName()
        )
        userName = storedUserName
        wakeName = storedWakeName
        identityUserNameDraft = storedUserName
        identityWakeNameDraft = storedWakeName
        appearanceMode = activationConfigurationStore.loadAppearanceMode()

        do {
            messages = try conversationStore.loadMessages()
            latestRequest = messages.last?.text
        } catch {
            persistenceError = "Saved transcripts could not be loaded: \(error.localizedDescription)"
        }
    }

    var canSubmitDraft: Bool {
        isIdentityConfigured
            && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var canClearConversation: Bool {
        !messages.isEmpty || !liveTranscript.isEmpty || latestRequest != nil
    }

    var isTranscribing: Bool {
        transcriptionTask != nil
    }

    var isIdentityConfigured: Bool {
        !configuredUserName.isEmpty && !configuredWakeName.isEmpty
    }

    var canCompleteIdentity: Bool {
        !draftUserName.isEmpty && !draftWakeName.isEmpty
    }

    var assistantDisplayName: String {
        activeWakeName
    }

    func submitDraft() {
        guard isIdentityConfigured else {
            return
        }

        let request = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !request.isEmpty else {
            return
        }

        latestRequest = request
        messages.append(
            ConversationMessage(
                text: request,
                source: .typed,
                activationReason: .actionableCommand
            )
        )
        conversationState.markActivated(
            at: Date(),
            reason: .actionableCommand
        )
        persistMessages()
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
        guard isIdentityConfigured else {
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
                    await handle(event)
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

    func shutdown(removingConversationHistory: Bool = false) {
        transcriptionTask?.cancel()
        transcriptionTask = nil
        transcriber.cancelTranscribing()
        isConnecting = false
        isStoppingTranscription = false
        liveTranscript = ""
        phase = .ready

        if removingConversationHistory {
            clearConversation()
        }
    }

    func commitIdentity() {
        let normalizedUserName = draftUserName
        let normalizedWakeName = draftWakeName
        guard !normalizedUserName.isEmpty, !normalizedWakeName.isEmpty else {
            return
        }

        userName = normalizedUserName
        wakeName = normalizedWakeName
        identityUserNameDraft = normalizedUserName
        identityWakeNameDraft = normalizedWakeName
        activationConfigurationStore.saveUserName(normalizedUserName)
        activationConfigurationStore.saveWakeName(normalizedWakeName)
    }

    func commitWakeName() {
        commitIdentity()
    }

    func resetIdentityDrafts() {
        identityUserNameDraft = userName
        identityWakeNameDraft = wakeName
    }

    func clearConversation() {
        messages = []
        latestRequest = nil
        liveTranscript = ""
        conversationState = ConversationState()
        do {
            try conversationStore.clearMessages()
            persistenceError = nil
        } catch {
            persistenceError = "Transcripts could not be cleared: \(error.localizedDescription)"
        }
    }

    func toggleAppearanceMode() {
        appearanceMode = appearanceMode == .dark ? .light : .dark
    }

    private func handle(_ event: TranscriptionEvent) async {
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
            await processFinalTranscript(text)
            liveTranscript = ""
            phase = isStoppingTranscription ? .thinking : .listening
        }
    }

    private func processFinalTranscript(_ text: String) async {
        let transcript = text.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        guard !transcript.isEmpty else {
            return
        }

        let activation = await activationDetector.detectActivation(
            transcript: transcript,
            conversationState: conversationState,
            wakeName: activeWakeName
        )
        guard activation.activated else {
            return
        }

        if let lastMessage = messages.last,
           lastMessage.source == .microphone,
           lastMessage.text == transcript {
            return
        }

        messages.append(
            ConversationMessage(
                text: transcript,
                source: .microphone,
                activationReason: activation.reason
            )
        )
        latestRequest = transcript
        conversationState.markActivated(at: Date(), reason: activation.reason)
        persistMessages()

        let context = contextCollector.collectContext(
            messages: messages,
            conversationState: conversationState,
            userName: configuredUserName,
            assistantName: configuredWakeName
        )
        do {
            try await agentClient.send(
                AboudiAgentRequest(
                    command: transcript,
                    activation: activation,
                    context: context
                )
            )
            agentError = nil
        } catch {
            agentError = "Agent request could not be sent: \(error.localizedDescription)"
        }
    }

    private func finishTranscriptionSession() {
        transcriptionTask = nil
        isConnecting = false
        isStoppingTranscription = false
        liveTranscript = ""
        phase = .ready
    }

    private func persistMessages() {
        do {
            try conversationStore.saveMessages(messages)
            persistenceError = nil
        } catch {
            persistenceError = "Transcripts could not be saved: \(error.localizedDescription)"
        }
    }

    private var activeWakeName: String {
        configuredWakeName.isEmpty ? "Aboudi" : configuredWakeName
    }

    private var configuredUserName: String {
        Self.normalizedIdentityName(userName)
    }

    private var configuredWakeName: String {
        Self.normalizedWakeName(wakeName)
    }

    private var draftUserName: String {
        Self.normalizedIdentityName(identityUserNameDraft)
    }

    private var draftWakeName: String {
        Self.normalizedWakeName(identityWakeNameDraft)
    }

    private static func normalizedIdentityName(_ userName: String) -> String {
        userName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func normalizedWakeName(_ wakeName: String) -> String {
        wakeName.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
