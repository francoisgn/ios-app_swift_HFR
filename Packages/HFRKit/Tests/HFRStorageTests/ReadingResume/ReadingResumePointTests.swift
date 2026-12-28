// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRStorage
import Testing

/// LOT-145: what a window's scene keeps of the topic being read.
struct ReadingResumePointTests {
    private let topic = TopicID(category: .forum(13), topic: 28_563)

    @Test func whatIsWrittenIsReadBack() throws {
        let point = try #require(ReadingResumePoint(owner: "token", topic: topic, page: 4, message: 401))
        #expect(ReadingResumePoint(data: point.encoded()) == point)
        let top = try #require(ReadingResumePoint(owner: "token", topic: topic, page: 4))
        #expect(ReadingResumePoint(data: top.encoded()) == top)
    }

    /// The bytes of the first published version: a later one must still read them.
    @Test func theFirstVersionsBytesStayReadable() throws {
        let bytes = #"{"message":401,"owner":"token","page":4,"topic":{"category":"13","topic":28563}}"#
        let point = try #require(ReadingResumePoint(owner: "token", topic: topic, page: 4, message: 401))
        #expect(point.encoded() == Data(bytes.utf8))
        #expect(ReadingResumePoint(data: Data(bytes.utf8)) == point)
        // A field a later version adds is ignored by this one.
        let later = #"{"forum":"x","message":401,"owner":"token","page":4,"topic":{"category":"13","topic":28563}}"#
        #expect(ReadingResumePoint(data: Data(later.utf8)) == point)
    }

    @Test(arguments: [
        "", "not json", "{}", "[]",
        #"{"owner":"token","page":0,"topic":{"category":"13","topic":28563}}"#,
        #"{"owner":"token","page":4,"topic":{"category":"13","topic":0}}"#,
        #"{"owner":"token","page":4,"topic":{"category":"??","topic":28563}}"#,
        #"{"owner":"","page":4,"topic":{"category":"13","topic":28563}}"#,
        #"{"owner":"token","page":4,"topic":{"category":"prive","topic":28563}}"#
    ])
    func unreadableDataIsNoPoint(stored: String) {
        #expect(ReadingResumePoint(data: Data(stored.utf8)) == nil)
    }

    @Test func nothingStoredIsNoPoint() {
        #expect(ReadingResumePoint(data: nil) == nil)
    }

    @Test func aPrivateConversationHasNoPoint() {
        #expect(ReadingResumePoint(owner: "token", topic: TopicID(category: .privateMessages, topic: 12), page: 1) == nil)
    }

    @Test func aMessageNumberOutOfRangeKeepsThePage() throws {
        let point = try #require(ReadingResumePoint(owner: "token", topic: topic, page: 4, message: 0))
        #expect(point.message == nil)
        #expect(point.page == 4)
    }
}
