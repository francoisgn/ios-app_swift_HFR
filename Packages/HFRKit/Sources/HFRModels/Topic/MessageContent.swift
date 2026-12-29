// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

/// Normalised, display-independent content of one message (ADR 0006): sanitised HTML plus typed lists.
public struct MessageContent: Sendable, Hashable, Codable {
    /// Sanitised content HTML, signature excluded.
    public var html: String
    /// Sanitised signature HTML, nil when the message has none.
    public var signatureHTML: String?
    /// Images in document order.
    public var images: [MessageImage]
    /// Smileys in document order.
    public var smileys: [MessageSmiley]
    /// Links in document order.
    public var links: [MessageLink]
    /// Inline-able video links in document order.
    public var embeds: [MessageEmbed]
    /// Quote blocks of `html` in document order, an outer quote before the quotes it contains: one per quote table.
    public var quotes: [MessageQuote]

    /// Creates message content.
    public init(
        html: String,
        signatureHTML: String? = nil,
        images: [MessageImage] = [],
        smileys: [MessageSmiley] = [],
        links: [MessageLink] = [],
        embeds: [MessageEmbed] = [],
        quotes: [MessageQuote] = []
    ) {
        self.html = html
        self.signatureHTML = signatureHTML
        self.images = images
        self.smileys = smileys
        self.links = links
        self.embeds = embeds
        self.quotes = quotes
    }

    /// Reads encoded content; one written before `quotes` existed has none.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        html = try container.decode(String.self, forKey: .html)
        signatureHTML = try container.decodeIfPresent(String.self, forKey: .signatureHTML)
        images = try container.decode([MessageImage].self, forKey: .images)
        smileys = try container.decode([MessageSmiley].self, forKey: .smileys)
        links = try container.decode([MessageLink].self, forKey: .links)
        embeds = try container.decode([MessageEmbed].self, forKey: .embeds)
        quotes = try container.decodeIfPresent([MessageQuote].self, forKey: .quotes) ?? []
    }
}
