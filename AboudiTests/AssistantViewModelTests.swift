import XCTest
@testable import Aboudi

final class AssistantViewModelTests: XCTestCase {
    func testSubmittingDraftStoresTrimmedRequestAndClearsComposer() async {
        await MainActor.run {
            let store = FakeConversationStore()
            let viewModel = AssistantViewModel(
                transcriber: FakeSpeechTranscriber(),
                conversationStore: store
            )
            viewModel.draft = "  Open my project  "

            viewModel.submitDraft()

            XCTAssertEqual(viewModel.latestRequest, "Open my project")
            XCTAssertEqual(viewModel.draft, "")
            XCTAssertEqual(viewModel.messages.map(\.text), ["Open my project"])
            XCTAssertEqual(viewModel.messages.first?.source, .typed)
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
                conversationStore: FakeConversationStore()
            )
            viewModel.draft = "   "

            viewModel.submitDraft()

            XCTAssertNil(viewModel.latestRequest)
            XCTAssertFalse(viewModel.canSubmitDraft)
        }
    }

    @MainActor
    func testPartialAndFinalTranscriptsUpdateConversation() async throws {
        let transcriber = FakeSpeechTranscriber()
        let store = FakeConversationStore()
        let viewModel = AssistantViewModel(
            transcriber: transcriber,
            conversationStore: store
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

        transcriber.send(.final(text: "Hello from Aboudi."))
        try await waitUntil { viewModel.messages.count == 1 }

        XCTAssertEqual(viewModel.messages.first?.text, "Hello from Aboudi.")
        XCTAssertEqual(viewModel.messages.first?.source, .microphone)
        XCTAssertEqual(
            store.savedMessages.last?.map(\.text),
            ["Hello from Aboudi."]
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
            conversationStore: FakeConversationStore()
        )

        viewModel.startTranscribing()
        try await waitUntil { transcriber.startCallCount == 1 }
        transcriber.send(.ready)

        viewModel.stopTranscribing()
        XCTAssertTrue(viewModel.isStoppingTranscription)
        XCTAssertEqual(viewModel.phase, .thinking)

        try await waitUntil { transcriber.stopCallCount == 1 }
        transcriber.send(.final(text: "The last spoken sentence."))
        transcriber.finish()
        try await waitUntil { !viewModel.isTranscribing }

        XCTAssertEqual(
            viewModel.messages.map(\.text),
            ["The last spoken sentence."]
        )
        XCTAssertFalse(viewModel.isStoppingTranscription)
        XCTAssertEqual(viewModel.phase, .ready)
    }

    @MainActor
    func testStartFailureShowsGatewayErrorAndResetsState() async throws {
        let transcriber = FakeSpeechTranscriber(
            startError: LocalGatewayError.gatewayUnavailable
        )
        let viewModel = AssistantViewModel(
            transcriber: transcriber,
            conversationStore: FakeConversationStore()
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
                )
            )

            XCTAssertEqual(viewModel.messages, [savedMessage])
            XCTAssertEqual(viewModel.latestRequest, "Previously transcribed")
        }
    }

    @MainActor
    func testShutdownCancelsActiveTranscription() async throws {
        let transcriber = FakeSpeechTranscriber()
        let viewModel = AssistantViewModel(
            transcriber: transcriber,
            conversationStore: FakeConversationStore()
        )

        viewModel.startTranscribing()
        try await waitUntil { transcriber.startCallCount == 1 }
        transcriber.send(.ready)

        viewModel.shutdown()

        XCTAssertEqual(transcriber.cancelCallCount, 1)
        XCTAssertFalse(viewModel.isTranscribing)
        XCTAssertEqual(viewModel.phase, .ready)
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

    init(initialMessages: [ConversationMessage] = []) {
        self.initialMessages = initialMessages
    }

    func loadMessages() throws -> [ConversationMessage] {
        initialMessages
    }

    func saveMessages(_ messages: [ConversationMessage]) throws {
        savedMessages.append(messages)
    }
}
