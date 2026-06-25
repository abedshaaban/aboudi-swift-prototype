@preconcurrency import AVFoundation
import XCTest
@testable import Aboudi

final class MicrophoneTapIsolationTests: XCTestCase {
    func testTapCallbackCanExecuteOffMainQueue() throws {
        let inputFormat = try XCTUnwrap(
            AVAudioFormat(
                commonFormat: .pcmFormatFloat32,
                sampleRate: 48_000,
                channels: 1,
                interleaved: false
            )
        )
        let outputFormat = try XCTUnwrap(
            AVAudioFormat(
                commonFormat: .pcmFormatInt16,
                sampleRate: 16_000,
                channels: 1,
                interleaved: true
            )
        )
        let inputBuffer = try XCTUnwrap(
            AVAudioPCMBuffer(
                pcmFormat: inputFormat,
                frameCapacity: 480
            )
        )
        inputBuffer.frameLength = 480

        let (stream, continuation) = AsyncStream<Data>.makeStream()
        let processor = try XCTUnwrap(
            MicrophoneAudioProcessor(
                inputFormat: inputFormat,
                outputFormat: outputFormat,
                continuation: continuation
            )
        )
        let callback = MicrophoneTapHandler.make(for: processor)
        let callbackContext = AudioCallbackContext(
            callback: callback,
            buffer: inputBuffer
        )
        let callbackFinished = expectation(
            description: "Audio callback completed off the main queue"
        )

        DispatchQueue(label: "AboudiTests.AudioTap").async {
            callbackContext.invoke()
            callbackFinished.fulfill()
        }

        wait(for: [callbackFinished], timeout: 1)
        processor.finish()

        var iterator = stream.makeAsyncIterator()
        let convertedData = expectation(
            description: "Converted PCM data was emitted"
        )
        Task {
            if let data = await iterator.next(), !data.isEmpty {
                convertedData.fulfill()
            }
        }
        wait(for: [convertedData], timeout: 1)
    }
}

private nonisolated final class AudioCallbackContext: @unchecked Sendable {
    private let callback: AVAudioNodeTapBlock
    private let buffer: AVAudioPCMBuffer

    init(
        callback: @escaping AVAudioNodeTapBlock,
        buffer: AVAudioPCMBuffer
    ) {
        self.callback = callback
        self.buffer = buffer
    }

    func invoke() {
        callback(buffer, AVAudioTime(sampleTime: 0, atRate: 48_000))
    }
}
