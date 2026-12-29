// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// Logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import Foundation
import HFRModels

extension MPStorageSync {
    /// The forum copy `locate` read.
    struct Located {
        var snapshot: MPStorageSnapshot
        /// Why nothing proves yet that the thread is sent to the storage recipient (#1260): it may be read, never written to.
        /// Nil once proven.
        var doubt: MPStorageTransportError?
    }

    /// The forum copy: the cached thread, or, when it is unknown or proven wrong, the thread the MP list shows, cached in `copy`.
    /// Nil when the list ends without one: the base stays, and its thread, which may be found again.
    ///
    /// The cached id is dropped only when something proves it wrong: the thread is not the account's (`notAddressed`,
    /// `editLinkMissing`, #1200 P1), or its form or its row names someone else than the storage recipient (#1260). An earlier
    /// version may have cached the account's message to another member, so a thread whose form names nobody is looked up in the
    /// list, once: `confirmedPost` keeps the answer. When the list cannot tell, the thread stays, in doubt.
    ///
    /// The list is not walked again within `searchInterval` of a search that found nothing, unless `searchesAgain`.
    func locate(
        _ copy: inout MPStorageSyncCopy, now: Date, searchesAgain: Bool
    ) async throws(MPStorageSyncError) -> Located? {
        do throws(MPStorageTransportError) {
            let cached = copy.post
            let known = try await readKnownThread(&copy)
            if copy.post != nil, copy.confirmedPost == copy.post, let known {
                return Located(snapshot: try known.get(), doubt: nil)
            }
            let doubt: MPStorageTransportError?
            // A cached thread that just proved wrong says nothing of the last search: the right one is looked for now.
            if !searchesAgain, copy.post == cached, let miss = copy.recentMiss(now: now) {
                doubt = miss.error
            } else {
                let search = await remote.searchThread()
                if let thread = search.thread {
                    let isKnown = copy.post == thread
                    copy.settle(on: thread)
                    if isKnown, let known { return Located(snapshot: try known.get(), doubt: nil) }
                    return Located(snapshot: try await readProven(thread), doubt: nil)
                }
                if let post = copy.post, search.namingOthers.contains(post) { (copy.post, copy.confirmedPost) = (nil, nil) }
                let end = search.failure ?? (search.leftOwnMessageOut ? .recipientNotProven : nil)
                copy.noteSearch(endedWith: end, now: now)
                doubt = end ?? copy.lastMiss?.error
            }
            if copy.post != nil, let known {
                return Located(snapshot: try known.get(), doubt: doubt ?? .recipientNotProven)
            }
            if let doubt { throw doubt }
            return nil
        } catch {
            throw .transport(error)
        }
    }

    /// Reads the cached thread: its copy, or `invalidDocument` when its text is not a document. Nil without a cached thread, and
    /// when the read proves it wrong: `copy` forgets it. A thread its form names the storage recipient of is proven, whatever it
    /// holds.
    private func readKnownThread(
        _ copy: inout MPStorageSyncCopy
    ) async throws(MPStorageTransportError) -> Result<MPStorageSnapshot, MPStorageTransportError>? {
        guard let post = copy.post else { return nil }
        do throws(MPStorageTransportError) {
            let snapshot = try await remote.read(post: post)
            if snapshot.namesRecipient { copy.settle(on: post) }
            return .success(snapshot)
        } catch .notAddressed, .editLinkMissing, .otherRecipient {
            (copy.post, copy.confirmedPost) = (nil, nil)
            return nil
        } catch .invalidDocument {
            copy.settle(on: post)
            return .failure(.invalidDocument)
        } catch .unprovenDocument {
            // Any text can be in a message to another member: the thread's proof decides what this means.
            return .failure(.invalidDocument)
        }
    }

    /// Reads a thread a search proved: its form need not name the recipient again.
    private func readProven(_ post: Int) async throws(MPStorageTransportError) -> MPStorageSnapshot {
        do throws(MPStorageTransportError) {
            return try await remote.read(post: post)
        } catch .unprovenDocument {
            throw .invalidDocument
        }
    }
}
