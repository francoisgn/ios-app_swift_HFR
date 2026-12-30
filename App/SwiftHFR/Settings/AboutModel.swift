// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors and the legacy authors in CREDITS.md

import Foundation
import Observation

/// The app's version, build and git commit, as the Info.plist states them (legacy `AppSettingsView.appVersion`, `:180-184` @ 87fe0d1c).
struct AppVersion: Equatable, Sendable {
    let short: String
    let build: String
    /// Short sha the app was built from (`-dirty` with local changes), `?` when the build did not record it (#970).
    let commit: String

    /// Reads `CFBundleShortVersionString`, `CFBundleVersion` and `HFRGitCommit`; a missing, empty or non-text key is `?`.
    init(info: [String: Any]?) {
        short = Self.text(info, "CFBundleShortVersionString")
        build = Self.text(info, "CFBundleVersion")
        commit = Self.text(info, "HFRGitCommit")
    }

    private static func text(_ info: [String: Any]?, _ key: String) -> String {
        guard let value = info?[key] as? String, !value.isEmpty else { return "?" }
        return value
    }

    /// The version of the running app.
    static var current: AppVersion { AppVersion(info: Bundle.main.infoDictionary) }

    /// `1.0 (42)`.
    var display: String { "\(short) (\(build))" }

    /// `1.0 (42) · cd04954`, the commit only when known: the row never shows a lone `?` commit.
    var rowText: String { commit == "?" ? display : "\(display) · \(commit)" }
}

/// The app's own topics on the HFR forum, linked from About (operator decision 2026-10-28, issue #211). The URLs are in the
/// id form, never with a slug: a slug follows the topic title, which changes at each release (legacy `credits.html:12`
/// carries an outdated one). Both topics sit in the Apple category that is hidden from the forum list (Q-7).
enum AboutTopicLink: CaseIterable, Hashable, Sendable {
    case superHFRPlus
    case beta

    /// Row title.
    var title: String {
        switch self {
        case .superHFRPlus: "[TU] Super HFR+"
        case .beta: "Beta"
        }
    }

    /// The topic's link, as the operator gave it (`forum2.php`, category 25).
    var address: String {
        switch self {
        case .superHFRPlus: "https://forum.hardware.fr/forum2.php?config=hfr.inc&cat=25&post=1711&page=1"
        case .beta: "https://forum.hardware.fr/forum2.php?config=hfr.inc&cat=25&subcat=528&post=8811&page=1"
        }
    }

    /// Where the link leads, read by LOT-095's router (the only link parser, LOT-137): a topic page, never a browser.
    var target: ReaderTarget? { ReaderTarget(link: address) }
}

// Port of SuperHFRplus/Assets/HTML/credits.html (the "Mentions légales" contact block, `:7-12`) @ 87fe0d1c. Differences: a
// section of the About screen instead of a static page; the sentence names this app; the contacts are HFR β's own address and
// repository, not the topic of Super HFR+ (operator, 2026-12-29, #1128, which replaces LOT-159 D1).
/// « Nous contacter » (LOT-159, guideline 1.2 "published contact information"): who makes the app, and the ways to reach them.
/// Neither needs a forum account.
enum AboutContact: CaseIterable, Hashable, Sendable {
    case mail
    case repository

    /// Legacy's sentence above the contact (`credits.html:9`), for this app.
    static let notice = "HFR β n'est pas développé par l'équipe du site hardware.fr, mais de manière bénévole. Pour toute "
        + "question, souci ou bug, tu peux nous contacter :"

    /// Row title. The address is in it, so it can be read on a device with no mail app.
    var title: String {
        switch self {
        case .mail: "hfr@francois-g.com"
        case .repository: "Projet sur GitHub"
        }
    }

    /// What VoiceOver adds after the title: an address alone does not say what a tap does.
    var hint: String {
        switch self {
        case .mail: "Écrit un e-mail"
        case .repository: "Ouvre la page du projet"
        }
    }

    /// SF Symbol of the row.
    var symbol: String {
        switch self {
        case .mail: "envelope"
        case .repository: "chevron.left.forwardslash.chevron.right"
        }
    }

    /// What the row opens.
    var address: String {
        switch self {
        case .mail: "mailto:hfr@francois-g.com"
        case .repository: "https://github.com/francoisgn/ios-app_swift_HFR"
        }
    }

    /// What a tap on the row does: the mail app for the address, the « Navigateur par défaut » setting for the repository.
    func action(defaultBrowser: Bool) -> WebLinkAction {
        guard let url = URL(string: address) else { return .ignored }
        // `openURL` hands `mailto:` to the mail app; the in-app browser cannot open it.
        return self == .mail ? .defaultBrowser(url) : WebLinkAction(url: url, defaultBrowser: defaultBrowser)
    }
}

// Port of HFRswift/Swift/AppSettingsView.swift (aboutSection, appVersion) @ 87fe0d1c. Differences: the topic links and their
// reader have no legacy counterpart (operator decision 2026-10-28, GAP-151, LOT-120 spec).
/// Logic of the About screen (LOT-120): the two topic links and the reader a link opens (the version row is `VersionRow`).
@Observable @MainActor
final class AboutModel {
    /// The topic whose reader is open, nil when none is.
    var selected: AboutTopicLink?

    /// The reader of the selected link (#1537). Not dropped on a selection change: the link stays selected while the page is up,
    /// so a rotation does not reload it.
    private let readerSlot: ReaderSlot<AboutTopicLink>

    /// An About model over the app's topic page source; `renderOptions` are the reader's display choices.
    init(
        topicPages: any TopicPageSource,
        renderOptions: @escaping @Sendable () -> ReaderRenderOptions = { ReaderRenderOptions() }
    ) {
        readerSlot = ReaderSlot(topicPages: topicPages, renderOptions: renderOptions)
    }

    /// The reader of `link`: the same model while the link stays selected, so a rotation does not reload the page. Nil when the
    /// router does not read the link as a topic.
    func reader(for link: AboutTopicLink) -> TopicReaderModel? {
        readerSlot.reader(id: link, title: link.title) { link.target.map { TopicOpening(target: $0) } }
    }
}
