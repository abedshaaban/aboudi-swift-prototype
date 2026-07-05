import Foundation

nonisolated struct LocalActivationDetector: ActivationDetecting {
    private let continuationWindow: TimeInterval
    private let now: @Sendable () -> Date

    init(
        continuationWindow: TimeInterval = 45,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.continuationWindow = continuationWindow
        self.now = now
    }

    func detectActivation(
        transcript: String,
        conversationState: ConversationState?,
        wakeName: String
    ) async -> ActivationDetectionResult {
        let trimmedTranscript = transcript.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        guard !trimmedTranscript.isEmpty else {
            return inactiveResult
        }

        if let wakeNameMatch = detectWakeName(
            in: trimmedTranscript,
            wakeName: wakeName
        ) {
            return ActivationDetectionResult(
                activated: true,
                reason: .wakeName,
                confidence: 0.98,
                extractedCommand: wakeNameMatch.command
            )
        }

        if isActionableCommand(trimmedTranscript) {
            return ActivationDetectionResult(
                activated: true,
                reason: .actionableCommand,
                confidence: 0.88,
                extractedCommand: trimmedTranscript
            )
        }

        if isContinuation(
            transcript: trimmedTranscript,
            conversationState: conversationState
        ) {
            return ActivationDetectionResult(
                activated: true,
                reason: .continuation,
                confidence: 0.64,
                extractedCommand: trimmedTranscript
            )
        }

        return inactiveResult
    }

    private var inactiveResult: ActivationDetectionResult {
        ActivationDetectionResult(
            activated: false,
            reason: .none,
            confidence: 0,
            extractedCommand: nil
        )
    }

    private func detectWakeName(
        in transcript: String,
        wakeName: String
    ) -> WakeNameMatch? {
        let cleanedWakeName = wakeName.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        guard !cleanedWakeName.isEmpty else {
            return nil
        }

        let escapedWakeName = cleanedWakeName
            .split(whereSeparator: \.isWhitespace)
            .map { NSRegularExpression.escapedPattern(for: String($0)) }
            .joined(separator: #"\s+"#)
        let wakeRegex = try! NSRegularExpression(
            pattern: #"^\s*(?:(?:hey|yo|ok|okay|hi|hello)[\s,]+)?"#
                + escapedWakeName
                + #"(?=$|[\s,.:;!?\-])[\s,.:;!?\-]*"#,
            options: [.caseInsensitive]
        )
        let range = NSRange(
            transcript.startIndex..<transcript.endIndex,
            in: transcript
        )
        guard let match = wakeRegex.firstMatch(
            in: transcript,
            options: [],
            range: range
        ),
            match.range.location == 0,
            let matchRange = Range(match.range, in: transcript)
        else {
            return nil
        }

        let command = transcript[matchRange.upperBound...]
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return WakeNameMatch(command: command.isEmpty ? nil : command)
    }

    private func isActionableCommand(_ transcript: String) -> Bool {
        let normalized = normalizedForMatching(transcript)
        let command = commandWithoutPolitePrefix(normalized)

        return Self.actionPhrases.contains { phrase in
            command == phrase || command.hasPrefix(phrase + " ")
        }
    }

    private func isContinuation(
        transcript: String,
        conversationState: ConversationState?
    ) -> Bool {
        guard let lastActivatedAt = conversationState?.lastActivatedAt,
              now().timeIntervalSince(lastActivatedAt) <= continuationWindow
        else {
            return false
        }

        let normalized = normalizedForMatching(transcript)
        return !Self.passiveUtterances.contains(normalized)
    }

    private func commandWithoutPolitePrefix(_ normalized: String) -> String {
        for prefix in Self.politePrefixes {
            if normalized == prefix {
                return normalized
            }
            if normalized.hasPrefix(prefix + " ") {
                return String(normalized.dropFirst(prefix.count + 1))
            }
        }
        return normalized
    }

    private func normalizedForMatching(_ transcript: String) -> String {
        transcript
            .folding(
                options: [.caseInsensitive, .diacriticInsensitive],
                locale: .current
            )
            .replacingOccurrences(
                of: #"[\p{Punctuation}]"#,
                with: " ",
                options: .regularExpression
            )
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .lowercased()
    }

    private static let actionPhrases = [
        "open",
        "search",
        "summarize",
        "remind me",
        "send",
        "create",
        "read",
        "tell me",
        "ask",
        "run",
        "stop",
        "pause",
        "resume"
    ]

    private static let politePrefixes = [
        "please",
        "can you",
        "could you",
        "would you"
    ]

    private static let passiveUtterances = [
        "ok",
        "okay",
        "yes",
        "yeah",
        "no",
        "nope",
        "thanks",
        "thank you",
        "cool",
        "great",
        "never mind",
        "nevermind"
    ]

    private struct WakeNameMatch {
        let command: String?
    }
}
