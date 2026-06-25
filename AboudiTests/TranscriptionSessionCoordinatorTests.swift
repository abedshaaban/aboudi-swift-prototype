import Foundation
import XCTest
@testable import Aboudi

final class TranscriptionSessionCoordinatorTests: XCTestCase {
    @MainActor
    func testCoordinatesPermissionAudioAndGatewayEvents() async throws {
        let audioSource = FakeMicrophoneAudioSource()
        let gatewayClient = FakeGatewaySTTClient()
        let coordinator = TranscriptionSessionCoordinator(
            audioSource: audioSource,
            gatewayClient: gatewayClient
        )

        let events = try await coordinator.startTranscribing()
        XCTAssertEqual(audioSource.requestAccessCallCount, 1)
        XCTAssertEqual(audioSource.startCallCount, 1)
        XCTAssertEqual(gatewayClient.connectedSampleRate, 16_000)

        audioSource.sendAudio(Data([0x01, 0x02]))
        try await waitUntil {
            gatewayClient.sentAudio == [Data([0x01, 0x02])]
        }

        gatewayClient.send(
            .partial(stableText: "hello", unstableText: "world")
        )
        var iterator = events.makeAsyncIterator()
        let readyEvent = try await iterator.next()
        let partialEvent = try await iterator.next()
        XCTAssertEqual(readyEvent, .ready)
        XCTAssertEqual(
            partialEvent,
            .partial(stableText: "hello", unstableText: "world")
        )

        await coordinator.stopTranscribing()
        XCTAssertEqual(audioSource.stopCallCount, 1)
        XCTAssertEqual(gatewayClient.finishCallCount, 1)
    }

    @MainActor
    func testCancellationStopsAudioAndGatewayImmediately() async throws {
        let audioSource = FakeMicrophoneAudioSource()
        let gatewayClient = FakeGatewaySTTClient()
        let coordinator = TranscriptionSessionCoordinator(
            audioSource: audioSource,
            gatewayClient: gatewayClient
        )

        _ = try await coordinator.startTranscribing()
        coordinator.cancelTranscribing()

        XCTAssertEqual(audioSource.stopCallCount, 1)
        XCTAssertEqual(gatewayClient.cancelCallCount, 1)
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
private final class FakeMicrophoneAudioSource: MicrophoneAudioSource {
    let sampleRate = 16_000

    private var continuation: AsyncStream<Data>.Continuation?
    private(set) var requestAccessCallCount = 0
    private(set) var startCallCount = 0
    private(set) var stopCallCount = 0

    func requestAccess() async throws {
        requestAccessCallCount += 1
    }

    func startAudioStream() throws -> AsyncStream<Data> {
        startCallCount += 1
        return AsyncStream { continuation in
            self.continuation = continuation
        }
    }

    func stopAudioStream() {
        stopCallCount += 1
        continuation?.finish()
        continuation = nil
    }

    func sendAudio(_ data: Data) {
        continuation?.yield(data)
    }
}

@MainActor
private final class FakeGatewaySTTClient: GatewaySTTStreaming {
    private var continuation:
        AsyncThrowingStream<TranscriptionEvent, Error>.Continuation?

    private(set) var connectedSampleRate: Int?
    private(set) var sentAudio: [Data] = []
    private(set) var finishCallCount = 0
    private(set) var cancelCallCount = 0

    func connect(
        sampleRate: Int
    ) async throws -> AsyncThrowingStream<TranscriptionEvent, Error> {
        connectedSampleRate = sampleRate
        return AsyncThrowingStream { continuation in
            self.continuation = continuation
            continuation.yield(.ready)
        }
    }

    func sendAudio(_ data: Data) async throws {
        sentAudio.append(data)
    }

    func finishAudio() async throws {
        finishCallCount += 1
    }

    func cancel() {
        cancelCallCount += 1
        continuation?.finish(throwing: CancellationError())
        continuation = nil
    }

    func send(_ event: TranscriptionEvent) {
        continuation?.yield(event)
    }
}
