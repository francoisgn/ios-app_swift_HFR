// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRStorage
import Observation

/// Brings back the topic a window was showing when iOS ended the app, and says what the window has to keep for the next time
/// (LOT-145, FEAT-015 proposed by Bybifok). One per root, over its `RootModel`; the window's scene keeps the value
/// (`ReadingResumeFlow`), so two windows never read or write each other's.
@MainActor
@Observable
final class ReadingResumeModel {
    /// What the window keeps.
    enum Record: Equatable {
        /// The saved reading was not looked at yet (the window was never active, or has no owner): it stays as it is.
        case untouched
        /// This reading, or none.
        case reading(ReadingResumePoint?)
    }

    /// Where the topic brought back stands.
    enum Step: Equatable {
        /// None, or the member left it.
        case idle
        /// Its page is on its way.
        case loading
        /// Its page is shown: a topic like any other.
        case shown
        /// No page for now (no connection, HFR down): its reader offers « Réessayer ».
        case failedForNow
        /// HFR no longer serves it.
        case gone
    }

    private struct Resumed {
        let point: ReadingResumePoint
        let reader: TopicReaderModel
        /// Where the window would have started without it.
        let start: SidebarDestination
    }

    /// Whose reading it is (`ReadingOwnerStore`); nil when nothing is kept nor brought back (previews, tests, the capture mode, an
    /// account store that cannot be read).
    let owner: String?
    private let root: RootModel
    /// The window's one chance to bring a reading back is over.
    /// Never over without an owner: once the accounts can be read again, the next root still has it.
    private(set) var isSettled: Bool
    private var resumed: Resumed?
    /// Why the window is on its start screen after all; nil text when there is nothing to say.
    private(set) var notice = MenuFeedbackState()
    @ObservationIgnored let noticeTimer = ConfirmationAutoDismiss()

    static let goneText = "Le sujet que tu lisais n’a pas pu être rouvert."

    /// `isSettled`: an earlier root of this window was already on screen (a sign-in, a sign-out, another account), so this one only
    /// keeps readings.
    init(root: RootModel, owner: String?, isSettled: Bool) {
        self.root = root
        self.owner = owner
        self.isSettled = isSettled && owner != nil
    }

    // MARK: Bringing back

    /// The window is on screen for the first time: opens `saved` when it is this owner's, unless a notification waits to be opened.
    /// A reading being opened is not kept until its page shows, so a topic that would end the app is never tried twice.
    func windowDidBecomeActive(saved: Data?, notificationIsPending: Bool) {
        guard !isSettled, let owner else { return }
        isSettled = true
        guard !notificationIsPending, let point = ReadingResumePoint(data: saved), point.owner == owner else { return }
        let start = root.selectedDestination
        let place = ReadingPlace(topic: point.topic, page: point.page, message: point.message)
        guard let reader = root.favorites.resume(place) else { return }
        root.selectedDestination = .tab(.favorites)
        resumed = Resumed(point: point, reader: reader, start: start)
    }

    /// A notification is opened in this window: it wins over a reading not on screen yet. One already shown stays in its tab.
    func notificationWillOpen() {
        if owner != nil { isSettled = true }
        if step == .loading || step == .failedForNow { close() }
        resumed = nil
    }

    var step: Step {
        guard let resumed, root.favorites.shownReader === resumed.reader else { return .idle }
        if let page = resumed.reader.page { return page.messages.isEmpty ? .gone : .shown }
        guard let error = resumed.reader.error else { return .loading }
        return Self.isGone(error) ? .gone : .failedForNow
    }

    /// Follows `step`: a topic HFR no longer serves gives way to the start screen, with a message.
    func stepDidChange() {
        switch step {
        case .loading, .failedForNow: break
        case .idle, .shown: resumed = nil
        case .gone:
            close()
            resumed = nil
            notice.show(Self.goneText)
        }
    }

    /// Drops the topic brought back and returns to the start screen, unless the member went elsewhere meanwhile.
    private func close() {
        guard let resumed, root.favorites.shownReader === resumed.reader else { return }
        root.favorites.selectedTopic = nil
        if root.selectedDestination == .tab(.favorites) { root.selectedDestination = resumed.start }
    }

    /// Whether asking again cannot help: a deleted topic answers 404 (`R92`), 410 says the same, a login wall and a page that is no
    /// topic page stay so. Anything else may work later, on the reader's « Réessayer ».
    static func isGone(_ error: ListLoadError) -> Bool {
        switch error {
        case .server(let status): status == 404 || status == 410
        case .notAuthenticated, .unreadable: true
        case .offline, .timedOut, .maintenance, .notSaved, .savedPageUnreadable, .serviceTimedOut, .cancelled, .other: false
        }
    }

    // MARK: Keeping

    /// What the window keeps now: the topic on screen; the one brought back too while it cannot load for now, so the next launch
    /// tries it again; nothing for a list, a private conversation or a screen that is no topic.
    var record: Record {
        guard isSettled, let owner else { return .untouched }
        guard let reader = root.shownReader, !memberLeft(reader) else { return .reading(nil) }
        if let place = reader.topReadingPlace {
            return .reading(ReadingResumePoint(owner: owner, topic: place.topic, page: place.page, message: place.message))
        }
        return .reading(step == .failedForNow && reader === resumed?.reader ? resumed?.point : nil)
    }

    /// What the window's storage holds after `record`, `current` being what it holds. In the background a window torn down shows
    /// nothing any more: that is not the member closing the topic, so nothing is dropped there.
    func stored(replacing current: Data?, isInBackground: Bool) -> Data? {
        guard case .reading(let point) = record else { return current }
        if point == nil, isInBackground { return current }
        return point?.encoded()
    }

    /// The member went back from the topic brought back. No row stands behind its selection, so the list may not clear it, and the
    /// column that does (`FavoritesTabView`) is SwiftUI's to move: its reader leaving the screen says it whatever they do.
    private func memberLeft(_ reader: TopicReaderModel) -> Bool {
        root.favorites.resumedTopicID != nil && reader === root.favorites.shownReader && reader.hasLeftScreen
    }

    // MARK: The message

    /// The message can be read (nothing covers the window): it goes by itself after a while.
    func noticeDidShow() {
        let serial = notice.serial
        noticeTimer.arm { [weak self] in self?.clearNotice(serial: serial) }
    }

    /// Hides the message.
    func clearNotice() { clearNotice(serial: notice.serial) }

    private func clearNotice(serial: Int) {
        if notice.clear(serial: serial) { noticeTimer.cancel() }
    }
}
