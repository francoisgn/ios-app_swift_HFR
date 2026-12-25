// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels

/// The topic a window was showing, its page and the message at the top of the screen, as the window's scene keeps them so a
/// relaunch after iOS ended the app opens there again (LOT-145).
///
/// Numbers only, plus an opaque owner token (`ReadingOwnerStore`): no title, no message text, no pseudo. A private conversation
/// has no resume point: a scene's storage is not meant for sensitive data (Apple, `SceneStorage`).
///
/// Format rule: a point written by a published version stays readable by every later one, so a new field is optional.
public struct ReadingResumePoint: Sendable, Hashable, Codable {
    /// Whose reading it is: `ReadingOwnerStore.token(for:)` when it was written.
    public let owner: String
    /// The topic; never a private conversation.
    public let topic: TopicID
    /// Topic page, from 1.
    public let page: Int
    /// `numreponse` of the message at the top of the screen; nil for the top of the page.
    public let message: Int?

    /// Creates a point; nil for a private conversation or numbers out of range.
    public init?(owner: String, topic: TopicID, page: Int, message: Int? = nil) {
        guard case .forum = topic.category, topic.topic > 0, page >= 1, !owner.isEmpty else { return nil }
        self.owner = owner
        self.topic = topic
        self.page = page
        // A message number that cannot be one costs the message, not the page.
        self.message = message.flatMap { $0 > 0 ? $0 : nil }
    }

    /// Reads what `encoded()` wrote; nil for nothing, for data that cannot be read and for a point `init` refuses.
    public init?(data: Data?) {
        guard let data, let stored = try? JSONDecoder().decode(Self.self, from: data) else { return nil }
        self.init(owner: stored.owner, topic: stored.topic, page: stored.page, message: stored.message)
    }

    /// The point as JSON, keys sorted; nil only if it could not be written.
    public func encoded() -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(self)
    }
}
