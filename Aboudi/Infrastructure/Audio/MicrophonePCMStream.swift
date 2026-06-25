@preconcurrency import AVFoundation
import Foundation

@MainActor
final class MicrophonePCMStream: MicrophoneAudioSource {
    static let outputSampleRate = 16_000.0

    private let audioEngine = AVAudioEngine()
    private var audioProcessor: MicrophoneAudioProcessor?
    private var isTapInstalled = false

    var sampleRate: Int {
        Int(Self.outputSampleRate)
    }

    func requestAccess() async throws {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .audio) else {
                throw MicrophoneError.permissionDenied
            }
        case .denied, .restricted:
            throw MicrophoneError.permissionDenied
        @unknown default:
            throw MicrophoneError.permissionDenied
        }
    }

    func startAudioStream() throws -> AsyncStream<Data> {
        stopAudioStream()

        let inputNode = audioEngine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw MicrophoneError.unavailable
        }

        guard let outputFormat = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: Self.outputSampleRate,
            channels: 1,
            interleaved: true
        ) else {
            throw MicrophoneError.formatConversionFailed
        }

        let (stream, continuation) = AsyncStream<Data>.makeStream()
        guard let audioProcessor = MicrophoneAudioProcessor(
            inputFormat: inputFormat,
            outputFormat: outputFormat,
            continuation: continuation
        ) else {
            continuation.finish()
            throw MicrophoneError.formatConversionFailed
        }
        self.audioProcessor = audioProcessor

        inputNode.installTap(
            onBus: 0,
            bufferSize: 2_048,
            format: inputFormat,
            block: MicrophoneTapHandler.make(for: audioProcessor)
        )
        isTapInstalled = true

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            isTapInstalled = false
            continuation.finish()
            self.audioProcessor = nil
            throw error
        }

        return stream
    }

    func stopAudioStream() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        if isTapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            isTapInstalled = false
        }
        audioProcessor?.finish()
        audioProcessor = nil
    }
}

nonisolated enum MicrophoneTapHandler {
    static func make(
        for processor: MicrophoneAudioProcessor
    ) -> AVAudioNodeTapBlock {
        { buffer, _ in
            processor.process(buffer)
        }
    }
}

nonisolated final class MicrophoneAudioProcessor:
    @unchecked Sendable {
    private let converter: AVAudioConverter
    private let outputFormat: AVAudioFormat
    private let continuation: AsyncStream<Data>.Continuation

    init?(
        inputFormat: AVAudioFormat,
        outputFormat: AVAudioFormat,
        continuation: AsyncStream<Data>.Continuation
    ) {
        guard let converter = AVAudioConverter(
            from: inputFormat,
            to: outputFormat
        ) else {
            return nil
        }

        self.converter = converter
        self.outputFormat = outputFormat
        self.continuation = continuation
    }

    func process(_ inputBuffer: AVAudioPCMBuffer) {
        let ratio = outputFormat.sampleRate / inputBuffer.format.sampleRate
        let capacity = AVAudioFrameCount(
            ceil(Double(inputBuffer.frameLength) * ratio) + 16
        )
        guard let outputBuffer = AVAudioPCMBuffer(
            pcmFormat: outputFormat,
            frameCapacity: capacity
        ) else {
            return
        }

        let inputProvider = AudioInputProvider(buffer: inputBuffer)
        var conversionError: NSError?
        let status = converter.convert(
            to: outputBuffer,
            error: &conversionError
        ) { _, inputStatus in
            inputProvider.next(status: inputStatus)
        }

        guard
            conversionError == nil,
            status != .error,
            outputBuffer.frameLength > 0,
            let samples = outputBuffer.int16ChannelData?[0]
        else {
            return
        }

        continuation.yield(
            Data(
                bytes: samples,
                count: Int(outputBuffer.frameLength)
                    * MemoryLayout<Int16>.size
            )
        )
    }

    func finish() {
        continuation.finish()
    }
}

private nonisolated final class AudioInputProvider: @unchecked Sendable {
    private let buffer: AVAudioPCMBuffer
    private var supplied = false

    init(buffer: AVAudioPCMBuffer) {
        self.buffer = buffer
    }

    func next(
        status: UnsafeMutablePointer<AVAudioConverterInputStatus>
    ) -> AVAudioBuffer? {
        guard !supplied else {
            status.pointee = .noDataNow
            return nil
        }

        supplied = true
        status.pointee = .haveData
        return buffer
    }
}

enum MicrophoneError: LocalizedError {
    case permissionDenied
    case unavailable
    case formatConversionFailed

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Microphone access is required. Enable Aboudi in System Settings → Privacy & Security → Microphone."
        case .unavailable:
            return "No microphone input is available."
        case .formatConversionFailed:
            return "The microphone audio format could not be prepared."
        }
    }
}
