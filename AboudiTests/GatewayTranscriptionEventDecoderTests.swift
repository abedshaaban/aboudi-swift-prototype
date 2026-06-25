import Foundation
import XCTest
@testable import Aboudi

final class GatewayTranscriptionEventDecoderTests: XCTestCase {
    func testDecodesPartialTranscriptWithStableAndUnstableText() throws {
        let message = URLSessionWebSocketTask.Message.string(
            """
            {
              "type": "partial_transcript",
              "text": "hello local gateway",
              "stable_text": "hello local",
              "unstable_text": "gateway"
            }
            """
        )

        XCTAssertEqual(
            try GatewayTranscriptionEventDecoder.decode(message),
            .partial(stableText: "hello local", unstableText: "gateway")
        )
    }

    func testDecodesFinalTranscript() throws {
        let message = URLSessionWebSocketTask.Message.string(
            """
            {"type":"final_transcript","text":"Finished sentence."}
            """
        )

        XCTAssertEqual(
            try GatewayTranscriptionEventDecoder.decode(message),
            .final(text: "Finished sentence.")
        )
    }

    func testThrowsServerMessageForGatewayError() {
        let message = URLSessionWebSocketTask.Message.string(
            """
            {
              "type": "error",
              "code": "transcription_failed",
              "message": "No STT engine worked."
            }
            """
        )

        XCTAssertThrowsError(
            try GatewayTranscriptionEventDecoder.decode(message)
        ) { error in
            XCTAssertEqual(
                error as? LocalGatewayError,
                .server("No STT engine worked.")
            )
        }
    }
}
