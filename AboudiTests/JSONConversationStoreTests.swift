import Foundation
import XCTest
@testable import Aboudi

final class JSONConversationStoreTests: XCTestCase {
    func testRoundTripsConversationMessages() async throws {
        let directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fileURL = directoryURL.appendingPathComponent("conversation.json")
        let messages = [
            ConversationMessage(
                text: "Typed note",
                source: .typed,
                createdAt: Date(timeIntervalSince1970: 100)
            ),
            ConversationMessage(
                text: "Spoken note",
                source: .microphone,
                activationReason: .wakeName,
                createdAt: Date(timeIntervalSince1970: 200)
            ),
        ]

        defer {
            try? FileManager.default.removeItem(at: directoryURL)
        }

        try await MainActor.run {
            let store = JSONConversationStore(fileURL: fileURL)
            try store.saveMessages(messages)
            XCTAssertEqual(try store.loadMessages(), messages)
        }
    }

    func testClearMessagesRemovesSavedConversationFile() async throws {
        let directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fileURL = directoryURL.appendingPathComponent("conversation.json")

        defer {
            try? FileManager.default.removeItem(at: directoryURL)
        }

        try await MainActor.run {
            let store = JSONConversationStore(fileURL: fileURL)
            try store.saveMessages([
                ConversationMessage(text: "Old chat", source: .typed)
            ])

            try store.clearMessages()

            XCTAssertEqual(try store.loadMessages(), [])
            XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
        }
    }
}
