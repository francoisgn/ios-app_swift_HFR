// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

extension AccountsModel {
    /// Reads the store again once the restore in progress (if any) has ended: accounts written meanwhile by another writer
    /// (the legacy import, LOT-158) are then listed. `retryRestore()` alone would only wait for that restore, which may
    /// have read the store before the write.
    func readStoreAgain() async {
        await restore()
        await retryRestore()
    }
}
