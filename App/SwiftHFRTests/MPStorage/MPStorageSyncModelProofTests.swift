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

    nonisolated static let notProvenSentence = "Un de tes MP a le sujet du stockage sans être reconnu comme adressé à MultiMP : "
        + "rien n'y est écrit, aucun autre n'est créé."

    @Test("#1260: a storage message that is not recognised is said instead of offering to create another")
    func noCreationIsOfferedBesideAnUnrecognisedThread() async throws {
        let fixture = try await Self.make(thread: nil)
        await fixture.remote.fail(with: .recipientNotProven)
        await fixture.model.setEnabled(true)
        #expect(!fixture.model.asksCreation)
        #expect(fixture.model.status == .failed(Self.notProvenSentence))
        #expect(await fixture.remote.calls == [.find])
    }

    nonisolated static let waysOut: [(MPStorageTransportError, String)] = [
        (.searchLimitReached(pages: 50), "Le MP de stockage n'a pas été trouvé dans les 50 premières pages de MP. "
            + "Tes changements restent sur cet appareil : envoie un message dans ce MP depuis le site, puis touche "
            + "« Resynchroniser » dans Réglages."),
        (.recipientNotProven, notProvenSentence + " Tes changements restent sur cet appareil. "
            + "« Resynchroniser », dans Réglages, relance la recherche.")
    ]

    @Test("#1260: an account that syncs also reads that its changes stay on the device, and the way out", arguments: waysOut)
    func theWayOutIsSaidWhileOn(failure: MPStorageTransportError, sentence: String) async throws {
        let fixture = try await Self.make(thread: nil, state: .on)
        await fixture.remote.fail(with: failure)
        await fixture.model.resync()
        #expect(fixture.model.status == .failed(sentence))
    }
}
