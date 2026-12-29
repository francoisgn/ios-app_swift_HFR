// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRStorage
@testable import SwiftHFR
import Testing

extension MPStorageSyncModelTests {
    @Test("#1219: a forum document without a 0.1 entry is said, once per call, and the flags stay")
    func aDocumentWithoutAnEntryIsSaidAndTheFlagsStay() async throws {
        let base = try Self.flagged([MPStorageMPFlag(topic: 31, pValue: "1", href: "t555", page: 2)])
        let copy = MPStorageCopy(post: 7, base: base, basePost: 7, lastSync: Self.now.addingTimeInterval(-60))
        let fixture = try await Self.make(thread: 7, state: .on, copy: copy, text: #"{"data":[]}"#)
        await fixture.model.start()
        await fixture.model.start()
        #expect(await fixture.remote.calls == [.read(7)])
        #expect(fixture.model.status == .failed("Le document du stockage MP sur le forum est illisible."))
        #expect(fixture.model.lastSync == copy.lastSync)
        #expect(fixture.model.flag(for: messageThread(31, group: true))?.href == "t555")
        #expect(await fixture.copies.copy(for: Self.account) == copy)
    }
}
