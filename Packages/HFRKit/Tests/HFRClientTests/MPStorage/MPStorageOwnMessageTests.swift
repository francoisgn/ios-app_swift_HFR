// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import Testing
@testable import HFRClient

/// A message with the storage subject that the account sent to another member is never its storage thread (#1260): the sync
/// uses the real one, and writes nothing where the other member reads.
struct MPStorageOwnMessageTests {
    typealias Fixture = MPStorageSyncFixture
    typealias Thread = PagedMPStorageForum.Thread
    static let notProven = MPStorageSyncError.transport(.recipientNotProven)
    static let own = 3_209_728
    static let storage = MPStorageCapture.post

    /// What the account wrote to user2: a text, or a copy of a storage document.
    static let messages = ["Bonjour", (try? Fixture.text(blocking: ["user8"])) ?? ""]
    /// The account's forms name the recipient (user1's captures), or never do (user2's, `R43a`).
    static let formsNameRecipients = [true, false]

    static func ownMessage(_ text: String, named: Bool) -> Thread {
        Thread(post: own, row: "user2", form: named ? "user2" : nil, text: text)
    }

    static func storageThread(row: String = "MultiMP", named: Bool, blocking names: [String] = []) throws -> Thread {
        Thread(post: storage, row: row, form: named ? "MultiMP" : nil, text: try Fixture.text(blocking: names))
    }

    static func device(
        _ forum: PagedMPStorageForum, copy: MPStorageSyncCopy = MPStorageSyncCopy()
    ) -> (sync: MPStorageSync, persistence: InMemoryMPStorageSyncPersistence) {
        let persistence = InMemoryMPStorageSyncPersistence(copy)
        return (MPStorageSync(remote: PagedMPStorageRemote(forum), persistence: persistence), persistence)
    }

    static func block(_ name: String, with sync: MPStorageSync) async throws {
        #expect(try await sync.edit(now: Fixture.now) { try $0.addBlocklistEntry(username: name, stamp: $1) })
    }

    static func blocked(_ text: String?) throws -> Set<String> {
        Set(try MPStorageCodec.decode(try #require(text)).data.first?.blocklist?.list.map(\.username) ?? [])
    }

    // MARK: The search

    @Test("Both exist: the storage thread is found and written, whatever their order and page",
          arguments: ["before", "after", "page before", "page after"], formsNameRecipients)
    func theStorageThreadIsFound(place: String, named: Bool) async throws {
        for message in Self.messages {
            let own = Self.ownMessage(message, named: named)
            let storage = try Self.storageThread(named: named)
            let forum = switch place {
            case "before": PagedMPStorageForum([own, storage])
            case "after": PagedMPStorageForum([storage, own])
            case "page before": PagedMPStorageForum([own], [storage])
            default: PagedMPStorageForum([storage], [own])
            }
            let (sync, persistence) = Self.device(forum)
            #expect(try await sync.detect(now: Fixture.now) == .found)
            #expect(await persistence.stored.post == Self.storage)
            try await Self.block("user9", with: sync)
            #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: true))
            #expect(try Self.blocked(await forum.text(of: Self.storage)) == ["user9"])
            #expect(await forum.text(of: Self.own) == message)
        }
    }

    @Test("Only the message to another member: it is said, nothing is written nor created, and the search is not repeated",
          arguments: messages, formsNameRecipients)
    func onlyTheOwnMessageIsNotFound(message: String, named: Bool) async throws {
        let forum = PagedMPStorageForum([Self.ownMessage(message, named: named)], [])
        let (sync, persistence) = Self.device(forum)
        await #expect(throws: Self.notProven) { try await sync.detect(now: Fixture.now) }
        #expect(await persistence.stored.post == nil)
        // The two list pages, the message's page and its form.
        #expect(await forum.requests.count == 4)
        await #expect(throws: Self.notProven) { try await sync.sync(now: Fixture.now) }
        #expect(await forum.requests.count == 4)
        await #expect(throws: Self.notProven) { try await sync.create(now: Fixture.now) }
        #expect(await forum.writes.isEmpty)
        #expect(await forum.text(of: Self.own) == message)
    }

    @Test("HFR prints the recipient in lower case in the form (`R60b`): the thread is found and written by either proof",
          arguments: formsNameRecipients)
    func theRecipientInLowerCaseIsTheRecipient(named: Bool) async throws {
        let text = try Fixture.text()
        // By the row with a silent form, or by the form with a row under another name.
        let thread = named
            ? Thread(post: Self.storage, row: "Profil supprimé", form: "multimp", text: text)
            : Thread(post: Self.storage, row: "multimp", form: nil, text: text)
        let forum = PagedMPStorageForum([Self.ownMessage("Bonjour", named: named), thread])
        let (sync, _) = Self.device(forum)
        #expect(try await sync.detect(now: Fixture.now) == .found)
        try await Self.block("user9", with: sync)
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: true))
        #expect(try Self.blocked(await forum.text(of: Self.storage)) == ["user9"])
    }

    @Test("The storage thread whose row names someone else than `MultiMP` is found by its edit form")
    func aRenamedRowIsFoundByTheForm() async throws {
        let forum = PagedMPStorageForum([
            Self.ownMessage("Bonjour", named: true), try Self.storageThread(row: "Profil supprimé", named: true)
        ])
        let (sync, _) = Self.device(forum)
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: false))
    }

    @Test("The same row when the form names nobody: it cannot be told from a message to a member, so it is not used")
    func aRenamedRowWithoutAFormNameIsLeftOut() async throws {
        let forum = PagedMPStorageForum([try Self.storageThread(row: "Profil supprimé", named: false)])
        await #expect(throws: Self.notProven) { try await Self.device(forum).sync.sync(now: Fixture.now) }
        #expect(await forum.writes.isEmpty)
    }

    // MARK: A device that remembers the wrong thread

    /// The copy an earlier version left after syncing with the message to user2: `user8` read there, `user7` blocked since.
    static func misledCopy(pending: Bool) throws -> MPStorageSyncCopy {
        MPStorageSyncCopy(
            post: own, confirmedPost: nil, base: try Fixture.text(blocking: ["user8"]), basePost: own,
            pending: pending ? try Fixture.text(blocking: ["user8", "user7"]) : nil
        )
    }

    @Test("A device synced with the wrong thread moves to the storage thread with what it holds",
          arguments: [true, false], formsNameRecipients)
    func aMisledDeviceRecovers(pending: Bool, named: Bool) async throws {
        let copied = try Fixture.text(blocking: ["user8"])
        let forum = PagedMPStorageForum([
            Self.ownMessage(copied, named: named), try Self.storageThread(named: named, blocking: ["user5"])
        ])
        let (sync, persistence) = Self.device(forum, copy: try Self.misledCopy(pending: pending))
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: true))
        let expected: Set = pending ? ["user5", "user7", "user8"] : ["user5", "user8"]
        #expect(try Self.blocked(await forum.text(of: Self.storage)) == expected)
        let stored = await persistence.stored
        #expect(try Self.blocked(stored.currentText) == expected)
        #expect([stored.post, stored.confirmedPost, stored.basePost] == [Self.storage, Self.storage, Self.storage])
        #expect(await forum.text(of: Self.own) == copied)
        // From then on the wrong thread is never opened again.
        await forum.forget()
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(await forum.opened(Self.own) == 0)
        #expect(await forum.requests.count == 2)
    }

    @Test("A device stuck on a text that is not a document leaves it", arguments: formsNameRecipients)
    func aDeviceStuckOnATextRecovers(named: Bool) async throws {
        let forum = PagedMPStorageForum([Self.ownMessage("Bonjour", named: named), try Self.storageThread(named: named)])
        let copy = MPStorageSyncCopy(post: Self.own, confirmedPost: nil, basePost: nil)
        #expect(try await Self.device(forum, copy: copy).sync.sync(now: Fixture.now) == .synced(wrote: false))
    }

    @Test("An unreadable document in the real storage thread stays an error, and costs one search only")
    func anUnreadableStorageThreadIsKept() async throws {
        let unreadable = Thread(post: Self.storage, row: "MultiMP", form: nil, text: "{")
        let forum = PagedMPStorageForum([unreadable])
        let copy = MPStorageSyncCopy(post: Self.storage, confirmedPost: nil, basePost: nil)
        let (sync, persistence) = Self.device(forum, copy: copy)
        for requests in [4, 2] {
            await forum.forget()
            await #expect(throws: MPStorageSyncError.transport(.invalidDocument)) { try await sync.sync(now: Fixture.now) }
            #expect(await forum.requests.count == requests)
        }
        #expect(await persistence.stored.post == Self.storage)
    }

    @Test("Without a storage thread the device keeps what it holds, and the wrong thread gets nothing",
          arguments: [true, false], formsNameRecipients)
    func aMisledDeviceWithoutAStorageThreadKeepsItsItems(pending: Bool, named: Bool) async throws {
        let copied = try Fixture.text(blocking: ["user8"])
        let forum = PagedMPStorageForum([Self.ownMessage(copied, named: named)])
        let copy = try Self.misledCopy(pending: pending)
        let (sync, persistence) = Self.device(forum, copy: copy)
        await #expect(throws: Self.notProven) { try await sync.sync(now: Fixture.now) }
        #expect(await persistence.stored.currentText == copy.currentText)
        #expect(await persistence.stored.post == nil)
        #expect(await forum.writes.isEmpty)
        #expect(await forum.text(of: Self.own) == copied)
    }

    // MARK: A device that remembers the storage thread

    @Test("The thread an earlier version cached: proven by its form without a search, or once by the list",
          arguments: formsNameRecipients)
    func aCachedStorageThreadIsProvenOnce(named: Bool) async throws {
        let forum = PagedMPStorageForum([try Self.storageThread(named: named)])
        let base = try Fixture.text()
        let copy = MPStorageSyncCopy(post: Self.storage, confirmedPost: nil, base: base, basePost: Self.storage)
        let (sync, persistence) = Self.device(forum, copy: copy)
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(await persistence.stored.confirmedPost == Self.storage)
        // Page and form; with a silent form, also the list and the page its row leads to.
        #expect(await forum.requests.count == (named ? 2 : 4))
        await forum.forget()
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(await forum.requests.count == 2)
    }

    // MARK: The last guard

    @Test("A save on a form that names someone else, or a group, stops before the POST", arguments: ["user2", "MultiMP, user2"])
    func aSaveToAnotherMemberIsRefused(recipient: String) async throws {
        let theirs = try Fixture.text()
        let ours = try Fixture.document(blocking: ["user9"])
        let location = MPStorageLocation(
            post: Self.storage, numreponse: MPStorageCapture.numreponse, editURL: try MPStorageCapture.editURL()
        )
        let outcome = await MPStorageHarness.run(
            [try MPStorageCapture.editForm(holding: theirs, recipient: recipient)]
        ) { transport, session throws(MPStorageTransportError) in
            try await transport.save(ours, base: nil, at: location, stamp: Fixture.stamp, through: session)
        }
        #expect(outcome.error == .otherRecipient)
        #expect(outcome.posts.isEmpty)
    }
}
