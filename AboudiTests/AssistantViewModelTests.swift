import XCTest
@testable import Aboudi

final class AssistantViewModelTests: XCTestCase {
    func testSubmittingDraftStoresTrimmedRequestAndClearsComposer() async {
        await MainActor.run {
            let store = FakeConversationStore()
            let viewModel = AssistantViewModel(
                transcriber: FakeSpeechTranscriber(),
                conversationStore: store,
                activationConfigurationStore: FakeActivationConfigurationStore()
            )
            viewModel.draft = "  Open my project  "

            viewModel.submitDraft()

            XCTAssertEqual(viewModel.latestRequest, "Open my project")
            XCTAssertEqual(viewModel.draft, "")
            XCTAssertEqual(viewModel.messages.map(\.text), ["Open my project"])
            XCTAssertEqual(viewModel.messages.first?.source, .typed)
            XCTAssertEqual(
                viewModel.messages.first?.activationReason,
                .actionableCommand
            )
            XCTAssertEqual(
                store.savedMessages.last?.map(\.text),
                ["Open my project"]
            )
        }
    }

    func testWhitespaceOnlyDraftCannotBeSubmitted() async {
        await MainActor.run {
            let viewModel = AssistantViewModel(
                transcriber: FakeSpeechTranscriber(),
                conversationStore: FakeConversationStore(),
                activationConfigurationStore: FakeActivationConfigurationStore()
            )
            viewModel.draft = "   "

            viewModel.submitDraft()

            XCTAssertNil(viewModel.latestRequest)
            XCTAssertFalse(viewModel.canSubmitDraft)
        }
    }

    @MainActor
    func testActivatedFinalTranscriptsUpdateConversation() async throws {
        let transcriber = FakeSpeechTranscriber()
        let store = FakeConversationStore()
        let agentClient = FakeAgentClient()
        let viewModel = AssistantViewModel(
            transcriber: transcriber,
            conversationStore: store,
            activationConfigurationStore: FakeActivationConfigurationStore(),
            agentClient: agentClient
        )

        viewModel.startTranscribing()
        try await waitUntil { transcriber.startCallCount == 1 }

        transcriber.send(.ready)
        transcriber.send(
            .partial(stableText: "hello", unstableText: "from Aboudi")
        )
        try await waitUntil {
            viewModel.liveTranscript == "hello from Aboudi"
        }

        transcriber.send(.final(text: "Hey Aboudi, open the notes app."))
        try await waitUntil { viewModel.messages.count == 1 }

        XCTAssertEqual(
            viewModel.messages.first?.text,
            "Hey Aboudi, open the notes app."
        )
        XCTAssertEqual(viewModel.messages.first?.source, .microphone)
        XCTAssertEqual(viewModel.messages.first?.activationReason, .wakeName)
        XCTAssertEqual(
            store.savedMessages.last?.map(\.text),
            ["Hey Aboudi, open the notes app."]
        )
        XCTAssertEqual(
            agentClient.sentRequests.map(\.command),
            ["Hey Aboudi, open the notes app."]
        )
        XCTAssertEqual(agentClient.sentRequests.first?.context.userName, "Abed")
        XCTAssertEqual(
            agentClient.sentRequests.first?.context.assistantName,
            "Aboudi"
        )
        XCTAssertEqual(viewModel.liveTranscript, "")
        XCTAssertEqual(viewModel.phase, .listening)

        transcriber.finish()
        try await waitUntil { !viewModel.isTranscribing }
        XCTAssertEqual(viewModel.phase, .ready)
    }

    @MainActor
    func testStoppingWaitsForFinalTranscript() async throws {
        let transcriber = FakeSpeechTranscriber()
        let viewModel = AssistantViewModel(
            transcriber: transcriber,
            conversationStore: FakeConversationStore(),
            activationConfigurationStore: FakeActivationConfigurationStore()
        )

        viewModel.startTranscribing()
        try await waitUntil { transcriber.startCallCount == 1 }
        transcriber.send(.ready)

        viewModel.stopTranscribing()
        XCTAssertTrue(viewModel.isStoppingTranscription)
        XCTAssertEqual(viewModel.phase, .thinking)

        try await waitUntil { transcriber.stopCallCount == 1 }
        transcriber.send(.final(text: "open the last spoken sentence."))
        transcriber.finish()
        try await waitUntil { !viewModel.isTranscribing }

        XCTAssertEqual(
            viewModel.messages.map(\.text),
            ["open the last spoken sentence."]
        )
        XCTAssertEqual(
            viewModel.messages.first?.activationReason,
            .actionableCommand
        )
        XCTAssertFalse(viewModel.isStoppingTranscription)
        XCTAssertEqual(viewModel.phase, .ready)
    }

    @MainActor
    func testNonActionableFinalTranscriptIsIgnored() async throws {
        let transcriber = FakeSpeechTranscriber()
        let store = FakeConversationStore()
        let agentClient = FakeAgentClient()
        let viewModel = AssistantViewModel(
            transcriber: transcriber,
            conversationStore: store,
            activationConfigurationStore: FakeActivationConfigurationStore(),
            agentClient: agentClient
        )

        viewModel.startTranscribing()
        try await waitUntil { transcriber.startCallCount == 1 }
        transcriber.send(.ready)
        transcriber.send(.final(text: "The weather is nice today."))
        try await Task.sleep(for: .milliseconds(40))

        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertTrue(store.savedMessages.isEmpty)
        XCTAssertTrue(agentClient.sentRequests.isEmpty)
        XCTAssertNil(viewModel.latestRequest)
    }

    @MainActor
    func testStartFailureShowsGatewayErrorAndResetsState() async throws {
        let transcriber = FakeSpeechTranscriber(
            startError: LocalGatewayError.gatewayUnavailable
        )
        let viewModel = AssistantViewModel(
            transcriber: transcriber,
            conversationStore: FakeConversationStore(),
            activationConfigurationStore: FakeActivationConfigurationStore()
        )

        viewModel.startTranscribing()
        try await waitUntil { !viewModel.isTranscribing }

        XCTAssertEqual(
            viewModel.transcriptionError,
            "The local transcription server is not running at 127.0.0.1:47829."
        )
        XCTAssertEqual(viewModel.phase, .ready)
        XCTAssertFalse(viewModel.isConnecting)
    }

    func testRestoresPersistedMessagesOnInitialization() async {
        await MainActor.run {
            let savedMessage = ConversationMessage(
                text: "Previously transcribed",
                source: .microphone
            )
            let viewModel = AssistantViewModel(
                transcriber: FakeSpeechTranscriber(),
                conversationStore: FakeConversationStore(
                    initialMessages: [savedMessage]
                ),
                activationConfigurationStore: FakeActivationConfigurationStore()
            )

            XCTAssertEqual(viewModel.messages, [savedMessage])
            XCTAssertEqual(viewModel.latestRequest, "Previously transcribed")
        }
    }

    func testClearConversationRemovesMessagesAndSavedHistory() async {
        await MainActor.run {
            let savedMessage = ConversationMessage(
                text: "Previously transcribed",
                source: .microphone
            )
            let store = FakeConversationStore(initialMessages: [savedMessage])
            let viewModel = AssistantViewModel(
                transcriber: FakeSpeechTranscriber(),
                conversationStore: store,
                activationConfigurationStore: FakeActivationConfigurationStore()
            )

            viewModel.clearConversation()

            XCTAssertTrue(viewModel.messages.isEmpty)
            XCTAssertNil(viewModel.latestRequest)
            XCTAssertFalse(viewModel.canClearConversation)
            XCTAssertEqual(store.clearCallCount, 1)
        }
    }

    @MainActor
    func testShutdownCancelsActiveTranscription() async throws {
        let transcriber = FakeSpeechTranscriber()
        let viewModel = AssistantViewModel(
            transcriber: transcriber,
            conversationStore: FakeConversationStore(),
            activationConfigurationStore: FakeActivationConfigurationStore()
        )

        viewModel.startTranscribing()
        try await waitUntil { transcriber.startCallCount == 1 }
        transcriber.send(.ready)

        viewModel.shutdown()

        XCTAssertEqual(transcriber.cancelCallCount, 1)
        XCTAssertFalse(viewModel.isTranscribing)
        XCTAssertEqual(viewModel.phase, .ready)
    }

    func testShutdownCanRemoveConversationHistory() async {
        await MainActor.run {
            let savedMessage = ConversationMessage(
                text: "Previously transcribed",
                source: .microphone
            )
            let store = FakeConversationStore(initialMessages: [savedMessage])
            let viewModel = AssistantViewModel(
                transcriber: FakeSpeechTranscriber(),
                conversationStore: store,
                activationConfigurationStore: FakeActivationConfigurationStore()
            )

            viewModel.shutdown(removingConversationHistory: true)

            XCTAssertTrue(viewModel.messages.isEmpty)
            XCTAssertNil(viewModel.latestRequest)
            XCTAssertEqual(store.clearCallCount, 1)
        }
    }

    @MainActor
    func testConfiguredWakeNameActivatesFinalTranscript() async throws {
        let transcriber = FakeSpeechTranscriber()
        let store = FakeConversationStore()
        let agentClient = FakeAgentClient()
        let configurationStore = FakeActivationConfigurationStore(
            initialWakeName: "Jarvis"
        )
        let viewModel = AssistantViewModel(
            transcriber: transcriber,
            conversationStore: store,
            activationConfigurationStore: configurationStore,
            agentClient: agentClient
        )

        viewModel.startTranscribing()
        try await waitUntil { transcriber.startCallCount == 1 }
        transcriber.send(.ready)
        transcriber.send(.final(text: "Hey Jarvis, open Calendar."))
        try await waitUntil { viewModel.messages.count == 1 }

        XCTAssertEqual(viewModel.messages.map(\.text), ["Hey Jarvis, open Calendar."])
        XCTAssertEqual(viewModel.messages.first?.activationReason, .wakeName)
        XCTAssertEqual(
            agentClient.sentRequests.map(\.command),
            ["Hey Jarvis, open Calendar."]
        )
        XCTAssertEqual(agentClient.sentRequests.first?.context.userName, "Abed")
        XCTAssertEqual(
            agentClient.sentRequests.first?.context.assistantName,
            "Jarvis"
        )
    }

    @MainActor
    func testMissingIdentityBlocksUse() async throws {
        let transcriber = FakeSpeechTranscriber()
        let viewModel = AssistantViewModel(
            transcriber: transcriber,
            conversationStore: FakeConversationStore(),
            activationConfigurationStore: FakeActivationConfigurationStore(
                initialUserName: "",
                initialWakeName: ""
            )
        )

        XCTAssertFalse(viewModel.isIdentityConfigured)
        XCTAssertFalse(viewModel.canCompleteIdentity)

        viewModel.draft = "open Safari"
        viewModel.submitDraft()
        viewModel.startTranscribing()
        try await Task.sleep(for: .milliseconds(40))

        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertNil(viewModel.latestRequest)
        XCTAssertEqual(transcriber.startCallCount, 0)
    }

    func testIdentityChangesArePersisted() async {
        await MainActor.run {
            let configurationStore = FakeActivationConfigurationStore()
            let viewModel = AssistantViewModel(
                transcriber: FakeSpeechTranscriber(),
                conversationStore: FakeConversationStore(),
                activationConfigurationStore: configurationStore
            )

            viewModel.identityUserNameDraft = "  Abed  "
            viewModel.identityWakeNameDraft = "  Friday  "
            viewModel.commitIdentity()

            XCTAssertEqual(viewModel.userName, "Abed")
            XCTAssertEqual(viewModel.wakeName, "Friday")
            XCTAssertEqual(viewModel.identityUserNameDraft, "Abed")
            XCTAssertEqual(viewModel.identityWakeNameDraft, "Friday")
            XCTAssertEqual(configurationStore.savedUserNames.last, "Abed")
            XCTAssertEqual(configurationStore.savedWakeNames.last, "Friday")
        }
    }

    func testIdentityDraftChangesAreNotPersistedBeforeCommit() async {
        await MainActor.run {
            let configurationStore = FakeActivationConfigurationStore(
                initialUserName: "",
                initialWakeName: "Aboudi"
            )
            let viewModel = AssistantViewModel(
                transcriber: FakeSpeechTranscriber(),
                conversationStore: FakeConversationStore(),
                activationConfigurationStore: configurationStore
            )

            viewModel.identityUserNameDraft = "A"

            XCTAssertFalse(viewModel.isIdentityConfigured)
            XCTAssertTrue(viewModel.canCompleteIdentity)
            XCTAssertEqual(viewModel.userName, "")
            XCTAssertEqual(viewModel.wakeName, "Aboudi")
            XCTAssertTrue(configurationStore.savedUserNames.isEmpty)
            XCTAssertTrue(configurationStore.savedWakeNames.isEmpty)
        }
    }

    func testResetIdentityDraftsRestoresCommittedIdentity() async {
        await MainActor.run {
            let viewModel = AssistantViewModel(
                transcriber: FakeSpeechTranscriber(),
                conversationStore: FakeConversationStore(),
                activationConfigurationStore: FakeActivationConfigurationStore()
            )

            viewModel.identityUserNameDraft = "Someone else"
            viewModel.identityWakeNameDraft = "Friday"
            viewModel.resetIdentityDrafts()

            XCTAssertEqual(viewModel.identityUserNameDraft, "Abed")
            XCTAssertEqual(viewModel.identityWakeNameDraft, "Aboudi")
        }
    }

    func testAppearanceModeToggleIsPersisted() async {
        await MainActor.run {
            let configurationStore = FakeActivationConfigurationStore(
                initialAppearanceMode: .dark
            )
            let viewModel = AssistantViewModel(
                transcriber: FakeSpeechTranscriber(),
                conversationStore: FakeConversationStore(),
                activationConfigurationStore: configurationStore
            )

            viewModel.toggleAppearanceMode()

            XCTAssertEqual(viewModel.appearanceMode, .light)
            XCTAssertEqual(configurationStore.savedAppearanceModes.last, .light)
        }
    }

    @MainActor
    private func waitUntil(
        timeout: Duration = .seconds(1),
        condition: @escaping @MainActor () -> Bool
    ) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)

        while !condition() {
            if clock.now >= deadline {
                XCTFail("Timed out waiting for asynchronous state change.")
                return
            }
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}

@MainActor
private final class FakeSpeechTranscriber: SpeechTranscribing {
    private let startError: Error?
    private var continuation:
        AsyncThrowingStream<TranscriptionEvent, Error>.Continuation?

    private(set) var startCallCount = 0
    private(set) var stopCallCount = 0
    private(set) var cancelCallCount = 0

    init(startError: Error? = nil) {
        self.startError = startError
    }

    func startTranscribing() async throws
        -> AsyncThrowingStream<TranscriptionEvent, Error> {
        startCallCount += 1
        if let startError {
            throw startError
        }

        return AsyncThrowingStream { continuation in
            self.continuation = continuation
        }
    }

    func stopTranscribing() async {
        stopCallCount += 1
    }

    func cancelTranscribing() {
        cancelCallCount += 1
        finish(throwing: CancellationError())
    }

    func send(_ event: TranscriptionEvent) {
        continuation?.yield(event)
    }

    func finish(throwing error: Error? = nil) {
        if let error {
            continuation?.finish(throwing: error)
        } else {
            continuation?.finish()
        }
        continuation = nil
    }
}

@MainActor
private final class FakeConversationStore: ConversationStoring {
    private let initialMessages: [ConversationMessage]
    private(set) var savedMessages: [[ConversationMessage]] = []
    private(set) var clearCallCount = 0

    init(initialMessages: [ConversationMessage] = []) {
        self.initialMessages = initialMessages
    }

    func loadMessages() throws -> [ConversationMessage] {
        initialMessages
    }

    func saveMessages(_ messages: [ConversationMessage]) throws {
        savedMessages.append(messages)
    }

    func clearMessages() throws {
        clearCallCount += 1
    }
}

@MainActor
private final class FakeActivationConfigurationStore:
    ActivationConfigurationStoring {
    private let initialUserName: String
    private let initialWakeName: String
    private let initialAppearanceMode: AboudiAppearanceMode
    private(set) var savedUserNames: [String] = []
    private(set) var savedWakeNames: [String] = []
    private(set) var savedAppearanceModes: [AboudiAppearanceMode] = []

    init(
        initialUserName: String = "Abed",
        initialWakeName: String = "Aboudi",
        initialAppearanceMode: AboudiAppearanceMode = .dark
    ) {
        self.initialUserName = initialUserName
        self.initialWakeName = initialWakeName
        self.initialAppearanceMode = initialAppearanceMode
    }

    func loadUserName() -> String {
        initialUserName
    }

    func saveUserName(_ userName: String) {
        savedUserNames.append(userName)
    }

    func loadWakeName() -> String {
        initialWakeName
    }

    func saveWakeName(_ wakeName: String) {
        savedWakeNames.append(wakeName)
    }

    func loadAppearanceMode() -> AboudiAppearanceMode {
        initialAppearanceMode
    }

    func saveAppearanceMode(_ appearanceMode: AboudiAppearanceMode) {
        savedAppearanceModes.append(appearanceMode)
    }
}

@MainActor
private final class FakeAgentClient: AboudiAgentRequestHandling {
    private(set) var sentRequests: [AboudiAgentRequest] = []

    func send(_ request: AboudiAgentRequest) async throws {
        sentRequests.append(request)
    }
}
