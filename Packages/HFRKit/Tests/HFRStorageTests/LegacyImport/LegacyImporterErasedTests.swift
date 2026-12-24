import Dispatch
import Foundation
import HFRModels
@testable import HFRStorage
import Synchronization
import Testing

extension Harness {
    /// The importer over this harness, with the erased-accounts list `erased` (LOT-157).
    func importer(erased: any ErasedAccountStore, pending: LegacyPendingStore? = nil) -> LegacyImporter {
        let source = accountsFailure.map { InMemoryLegacyAccountSource(failing: $0) } ?? InMemoryLegacyAccountSource(accounts)
        let container = LegacyContainer(
            documentsDirectory: documents, cachesDirectory: caches, defaults: InMemoryLegacyDefaults(defaults), accounts: source
        )
        var destinations = destinations
        destinations.erasedAccounts = erased
        if let pending { destinations.pending = pending }
        return LegacyImporter(container: container, destinations: destinations, state: statePersistence)
    }
}

@Suite("Legacy import and the accounts erased from the device (LOT-157)")
struct LegacyImporterErasedTests {
    private let now = Date(timeIntervalSinceReferenceDate: 725_800_000)

    @Test("an erased account, its legacy blocklist and the global items it would receive are not imported, nor moved")
    func erasedAccountStaysErased() async throws {
        let harness = try Harness.full()
        defer { harness.remove() }
        let erased = InMemoryErasedAccountStore()
        // `fakeuser2` is legacy's main account, and its blocklist is keyed by its display name "FakeUser2".
        try erased.insert("fakeuser2")

        let report = await harness.importer(erased: erased).run(currentAccount: "fakeuser1", now: now)

        #expect(report.isComplete)
        #expect(report.outcomes[.accounts] == .imported(1))
        #expect(try harness.credentials.load().accounts.map(\.pseudo) == ["fakeuser1"])
        let lists = harness.destinations.pseudoLists
        #expect(await lists.blocklist(for: "fakeuser2").isEmpty)
        #expect(await lists.blocklist(for: "FakeUser2").isEmpty)
        #expect(await lists.blocklist(for: "ghost").map(\.pseudo) == ["fakeblocked2"])
        for account in ["fakeuser1", "fakeuser2"] {
            #expect(await harness.destinations.pending.pendingSuperFavorites(for: account).isEmpty)
            #expect(await harness.destinations.pending.pendingReplyDrafts(for: account).isEmpty)
            #expect(await harness.destinations.smileyFavorites.favorites(for: account).isEmpty)
            #expect(await harness.destinations.drafts.draft(for: .legacyGlobal, account: account) == nil)
        }
        // Items of no account are still imported.
        #expect(report.outcomes[.collapsedSections] == .imported(3))
    }

    @Test("an account erased before the import ran is skipped by the next run")
    func forgetBeforeTheImport() async throws {
        var harness = try Harness.full()
        defer { harness.remove() }
        let erased = InMemoryErasedAccountStore()
        harness.accountsFailure = .sourceUnavailable
        let first = await harness.importer(erased: erased).run(now: now)
        #expect(first.outcomes[.accounts] == .failed(.sourceUnavailable))

        try await harness.importer(erased: erased).forget(account: " FakeUser1 ")
        #expect(try erased.keys() == ["fakeuser1"])

        harness.accountsFailure = nil
        _ = await harness.importer(erased: erased).run(now: now)
        #expect(try harness.credentials.load().accounts.map(\.pseudo) == ["fakeuser2"])
    }

    @Test("once the import is complete, only an account the legacy Keychain still lists is recorded")
    func forgetAfterACompleteImport() async throws {
        let harness = try Harness.full()
        defer { harness.remove() }
        let erased = InMemoryErasedAccountStore()
        let importer = harness.importer(erased: erased)
        #expect(await importer.run(now: now).isComplete)

        try await importer.forget(account: "newuser")
        #expect(try erased.keys().isEmpty)
        try await importer.forget(account: "FAKEUSER1")
        #expect(try erased.keys() == ["fakeuser1"])
    }

    @Test("an unreadable list holds back every step that writes for an account, and nothing else")
    func unreadableListWaits() async throws {
        let harness = try Harness.full()
        defer { harness.remove() }
        let erased = InMemoryErasedAccountStore(envelope: Data("not json".utf8))

        let report = await harness.importer(erased: erased).run(currentAccount: "fakeuser1", now: now)

        #expect(report.outcomes[.accounts] == .failed(.sourceUnavailable))
        #expect(report.outcomes[.pseudoLists] == .waitingForAccount)
        #expect(report.outcomes[.collapsedSections] == .imported(3))
        #expect(try harness.credentials.load().accounts.isEmpty)
        #expect(await harness.destinations.pseudoLists.allowlist().isEmpty)
    }

    @Test("a list written by a newer version is neither read as empty nor overwritten")
    func newerListIsKept() throws {
        let newer = Data(#"{"keys":[],"version":2}"#.utf8)
        let store = InMemoryErasedAccountStore(envelope: newer)
        #expect(throws: CredentialStoreError.unsupportedVersion(2)) { try store.keys() }
        #expect(throws: CredentialStoreError.unsupportedVersion(2)) { try store.insert("fakeuser1") }
        let keys = try InMemoryErasedAccountStore(envelope: try ErasedAccountsEnvelope.encode(["a"])).keys()
        #expect(keys == ["a"])
    }

    @Test("a blocklist keyed by an erased account's legacy display name, unlike its pseudo, is not brought back")
    func erasedDisplayNameList() async throws {
        var harness = try Harness()
        defer { harness.remove() }
        harness.accounts = [LegacyAccountRecord(
            pseudo: "fake%20user3", displayName: "fake user3", cookies: [Harness.cookie("md_user", "fake%20user3")], isMain: true
        )]
        let renamed = blocklistPlist.replacingOccurrences(of: "<key>FakeUser2</key>", with: "<key>fake user3</key>")
        try harness.write(renamed, to: LegacyKeys.blocklistFile)
        let erased = InMemoryErasedAccountStore()
        try erased.insert("fake%20user3")

        let report = await harness.importer(erased: erased).run(now: now)

        #expect(report.outcomes[.pseudoLists] == .imported(1))
        let lists = harness.destinations.pseudoLists
        #expect(await lists.blocklist(for: "fake user3").isEmpty)
        #expect(await lists.blocklist(for: "fake%20user3").isEmpty)
        #expect(await lists.blocklist(for: "ghost").map(\.pseudo) == ["fakeblocked2"])
    }

    @Test("with an erased account, unreadable legacy accounts hold the blocklist step back")
    func unreadableLegacyAccountsHoldListsBack() async throws {
        var harness = try Harness()
        defer { harness.remove() }
        try harness.write(blocklistPlist, to: LegacyKeys.blocklistFile)
        try harness.statePersistence.save(LegacyImportStateDocument(done: [.accounts]))
        harness.accountsFailure = .sourceUnavailable
        let erased = InMemoryErasedAccountStore()
        try erased.insert("fakeuser2")

        let report = await harness.importer(erased: erased).run(now: now)

        #expect(report.outcomes[.pseudoLists] == .failed(.sourceUnavailable))
        #expect(await harness.destinations.pseudoLists.blocklist(for: "FakeUser2").isEmpty)
        #expect(harness.statePersistence.document?.done.contains(.pseudoLists) == false)
    }

    /// The run is held without holding a thread (#1140, #1004): a save on a thread of its own keeps the pending store busy, so
    /// the run waits for that store's turn, suspended, and the test, the run and `forget` never wait for a thread of the shared
    /// pool; no deadline that a slow runner could pass.
    @Test(
        "forget waits for the run in progress: that run keeps the list it read, the next one skips the account",
        .timeLimit(.minutes(1))
    )
    func forgetIsSerializedWithARun() async throws {
        let harness = try Harness.full()
        defer { harness.remove() }
        let holding = DedicatedThreadExecutor(name: "legacy-import-test.hold")
        let gate = SaveGate(onItsThread: { holding.isCurrent })
        defer {
            gate.open()
            holding.stop()
        }
        let pending = LegacyPendingStore(persistence: GatedPersistence<LegacyPendingDocument>(gate: gate))
        let erased = InMemoryErasedAccountStore()
        let reads = ReadSignallingErasedStore(erased)
        let importer = harness.importer(erased: reads, pending: pending)

        // The pending store is busy until `open()`: the run, which reads the (empty) list first, stops at the
        // super-favourites step, the first that needs that store.
        let hold = Task(executorPreference: holding) {
            _ = try? await pending.addSuperFavorites([1], account: "fakeuser9", at: now)
        }
        await gate.waitUntilEntered()
        #expect(gate.waitedOnItsThread, "the gate held a thread of the shared pool")
        let run = Task { await importer.run(now: now) }
        await reads.waitForTheFirstRead()
        let forget = Task { try await importer.forget(account: "fakeuser1") }
        try await Task.sleep(for: .milliseconds(200))
        #expect(try erased.keys().isEmpty)

        gate.open()
        await hold.value
        #expect(await run.value.outcomes[.accounts] == .imported(2))
        try await forget.value
        #expect(try erased.keys() == ["fakeuser1"])
    }

    @Test("a list with a version below 1 is not a list")
    func versionZeroIsCorrupted() {
        let store = InMemoryErasedAccountStore(envelope: Data(#"{"keys":["a"],"version":0}"#.utf8))
        #expect(throws: CredentialStoreError.corrupted) { try store.keys() }
    }
}

/// Holds the first save of a persistence until `open()`, so a test can act while the store is busy. The save blocks its
/// thread: make it from a task on a `DedicatedThreadExecutor`, never on the shared pool (#1140).
final class SaveGate: Sendable {
    private struct State {
        var entered = false
        var onItsThread = false
        var waiter: CheckedContinuation<Void, Never>?
    }

    private let state = Mutex(State())
    private let semaphore = DispatchSemaphore(value: 0)
    private let onItsThread: @Sendable () -> Bool

    /// `onItsThread` says whether the caller runs on the thread meant to block (`DedicatedThreadExecutor.isCurrent`).
    init(onItsThread: @escaping @Sendable () -> Bool) {
        self.onItsThread = onItsThread
    }

    /// Whether the first save, once reached, waited on the thread meant to block.
    var waitedOnItsThread: Bool { state.withLock { $0.onItsThread } }

    /// Called by the persistence: marks the save as reached, wakes `waitUntilEntered()`, then waits for `open()`.
    func pass() {
        let onItsThread = onItsThread()
        let first: (CheckedContinuation<Void, Never>?)? = state.withLock { state in
            guard !state.entered else { return nil }
            state.entered = true
            state.onItsThread = onItsThread
            defer { state.waiter = nil }
            return .some(state.waiter)
        }
        guard let waiter = first else { return }
        waiter?.resume()
        semaphore.wait()
    }

    /// Lets the first save go on; call it on every path out of the test (a `defer`), or that save never ends.
    func open() {
        semaphore.signal()
    }

    /// Returns once the first save is reached, without polling a clock.
    func waitUntilEntered() async {
        await withCheckedContinuation { (waiter: CheckedContinuation<Void, Never>) in
            let reached = state.withLock { state in
                if !state.entered { state.waiter = waiter }
                return state.entered
            }
            if reached { waiter.resume() }
        }
    }
}

/// The erased-accounts list, which wakes `waitForTheFirstRead()` once it was first read (a run reads it before its first step).
final class ReadSignallingErasedStore: ErasedAccountStore {
    private struct State {
        var read = false
        var waiter: CheckedContinuation<Void, Never>?
    }

    private let inner: any ErasedAccountStore
    private let state = Mutex(State())

    init(_ inner: any ErasedAccountStore) {
        self.inner = inner
    }

    func keys() throws -> Set<String> {
        let waiter = state.withLock { state in
            state.read = true
            defer { state.waiter = nil }
            return state.waiter
        }
        waiter?.resume()
        return try inner.keys()
    }

    func insert(_ pseudo: String) throws {
        try inner.insert(pseudo)
    }

    /// Returns once `keys()` was called, without polling a clock.
    func waitForTheFirstRead() async {
        await withCheckedContinuation { (waiter: CheckedContinuation<Void, Never>) in
            let read = state.withLock { state in
                if !state.read { state.waiter = waiter }
                return state.read
            }
            if read { waiter.resume() }
        }
    }
}

/// An in-memory persistence whose first save waits on `gate`.
final class GatedPersistence<Document: SmallStoreDocument>: SmallStorePersistence {
    private let inner = InMemorySmallStorePersistence<Document>()
    private let gate: SaveGate

    init(gate: SaveGate) {
        self.gate = gate
    }

    func load() throws -> Document? { try inner.load() }

    func save(_ document: Document) throws {
        gate.pass()
        try inner.save(document)
    }

    func quarantineUnreadableData() throws { try inner.quarantineUnreadableData() }
}
