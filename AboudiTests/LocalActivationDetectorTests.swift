import XCTest
@testable import Aboudi

final class LocalActivationDetectorTests: XCTestCase {
    func testWakeNameDetectionExtractsCommand() async {
        let detector = LocalActivationDetector()

        let result = await detector.detectActivation(
            transcript: "Hey Aboudi, open Safari.",
            conversationState: nil,
            wakeName: "Aboudi"
        )

        XCTAssertTrue(result.activated)
        XCTAssertEqual(result.reason, .wakeName)
        XCTAssertEqual(result.extractedCommand, "open Safari.")
        XCTAssertEqual(result.confidence, 0.98)
    }

    func testWakeNameDetectionHandlesCasingAndPunctuation() async {
        let detector = LocalActivationDetector()

        let result = await detector.detectActivation(
            transcript: "  YO, ABOUDI?? summarize this page  ",
            conversationState: nil,
            wakeName: "Aboudi"
        )

        XCTAssertTrue(result.activated)
        XCTAssertEqual(result.reason, .wakeName)
        XCTAssertEqual(result.extractedCommand, "summarize this page")
    }

    func testWakeNameOnlyActivatesWithoutExtractedCommand() async {
        let detector = LocalActivationDetector()

        let result = await detector.detectActivation(
            transcript: "Aboudi!",
            conversationState: nil,
            wakeName: "Aboudi"
        )

        XCTAssertTrue(result.activated)
        XCTAssertEqual(result.reason, .wakeName)
        XCTAssertNil(result.extractedCommand)
    }

    func testActionableCommandDetectionWithoutWakeName() async {
        let detector = LocalActivationDetector()

        let commands = [
            "open Calendar",
            "search for Swift concurrency notes",
            "summarize this",
            "remind me to call Sam",
            "send a message",
            "create a note",
            "read this out loud",
            "tell me the time",
            "ask what changed",
            "run the build",
            "stop",
            "pause",
            "resume"
        ]

        for command in commands {
            let result = await detector.detectActivation(
                transcript: command,
                conversationState: nil,
                wakeName: "Aboudi"
            )

            XCTAssertTrue(result.activated, command)
            XCTAssertEqual(result.reason, .actionableCommand, command)
            XCTAssertEqual(result.extractedCommand, command)
        }
    }

    func testNonActionableSpeechIsIgnored() async {
        let detector = LocalActivationDetector()

        let result = await detector.detectActivation(
            transcript: "The project window is still open.",
            conversationState: nil,
            wakeName: "Aboudi"
        )

        XCTAssertFalse(result.activated)
        XCTAssertEqual(result.reason, .none)
        XCTAssertEqual(result.confidence, 0)
        XCTAssertNil(result.extractedCommand)
    }

    func testContinuationWithinRecentActivationWindow() async {
        let now = Date(timeIntervalSince1970: 100)
        let detector = LocalActivationDetector(
            continuationWindow: 45,
            now: { now }
        )
        let state = ConversationState(
            lastActivatedAt: now.addingTimeInterval(-20),
            lastActivationReason: .wakeName
        )

        let result = await detector.detectActivation(
            transcript: "make it shorter",
            conversationState: state,
            wakeName: "Aboudi"
        )

        XCTAssertTrue(result.activated)
        XCTAssertEqual(result.reason, .continuation)
        XCTAssertEqual(result.extractedCommand, "make it shorter")
    }

    func testContinuationExpires() async {
        let now = Date(timeIntervalSince1970: 100)
        let detector = LocalActivationDetector(
            continuationWindow: 45,
            now: { now }
        )
        let state = ConversationState(
            lastActivatedAt: now.addingTimeInterval(-60),
            lastActivationReason: .wakeName
        )

        let result = await detector.detectActivation(
            transcript: "make it shorter",
            conversationState: state,
            wakeName: "Aboudi"
        )

        XCTAssertFalse(result.activated)
        XCTAssertEqual(result.reason, .none)
    }

    func testConfiguredWakeNameDetectionExtractsCommand() async {
        let detector = LocalActivationDetector()

        let result = await detector.detectActivation(
            transcript: "Hey Jarvis, open Safari.",
            conversationState: nil,
            wakeName: "Jarvis"
        )

        XCTAssertTrue(result.activated)
        XCTAssertEqual(result.reason, .wakeName)
        XCTAssertEqual(result.extractedCommand, "open Safari.")
    }

    func testConfiguredWakeNameSupportsPunctuationAndSpacing() async {
        let detector = LocalActivationDetector()

        let result = await detector.detectActivation(
            transcript: "Okay A.I. Assistant, search notes.",
            conversationState: nil,
            wakeName: "A.I.   Assistant"
        )

        XCTAssertTrue(result.activated)
        XCTAssertEqual(result.reason, .wakeName)
        XCTAssertEqual(result.extractedCommand, "search notes.")
    }

    func testConfiguredWakeNameDoesNotMatchBuiltInName() async {
        let detector = LocalActivationDetector()

        let result = await detector.detectActivation(
            transcript: "Hey Aboudi, make it shorter.",
            conversationState: nil,
            wakeName: "Jarvis"
        )

        XCTAssertFalse(result.activated)
    }
}
