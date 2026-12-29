// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRClient
import HFRModels
import HFRStorage
@testable import SwiftHFR
import Testing

extension MPStorageSyncModelTests {
    @Test("#1260: a missing thread is searched once a day whatever the edits, and again when the member asks")
    func onlyAResyncSearchesAMissingThreadAgain() async throws {
        let copy = MPStorageCopy(post: 7, base: FakeMPStorageRemote.emptyDocument, basePost: 7)
        let fixture = try await Self.make(thread: nil, state: .on, copy: copy)
        await fixture.model.start()
        #expect(await fixture.remote.calls == [.read(7), .find])
        let changed = await fixture.model.edit(.ignoreList) { document, stamp in
            try document.addBlocklistEntry(username: "user9", stamp: stamp)
        }
        #expect(changed)
        #expect(await fixture.remote.calls == [.read(7), .find])
        #expect(fixture.model.status == .failed("Le MP de stockage est introuvable."))
        await fixture.model.resync()
        #expect(await fixture.remote.calls == [.read(7), .find, .find])
    }

    @Test("#1260: a storage message that is not recognised, or a creation that does not show, is said instead of offering another",
          arguments: [
              (MPStorageTransportError.recipientNotProven, "Un de tes MP a le sujet du stockage sans être reconnu"),
              (MPStorageTransportError.notFoundAfterCreation, "Le MP de stockage a été créé mais n'apparaît pas dans tes MP")
          ])
    func noCreationIsOfferedBesideAnUnrecognisedThread(failure: MPStorageTransportError, sentence: String) async throws {
        let fixture = try await Self.make(thread: nil)
        await fixture.remote.fail(with: failure)
        await fixture.model.setEnabled(true)
        #expect(!fixture.model.asksCreation)
        guard case .failed(let message) = fixture.model.status else {
            Issue.record("expected a failure, got \(fixture.model.status)")
            return
        }
        #expect(message.hasPrefix(sentence))
        #expect(await fixture.remote.calls == [.find])
    }
}
