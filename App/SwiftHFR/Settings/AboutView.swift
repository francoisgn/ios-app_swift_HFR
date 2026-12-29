// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// UI and logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import SwiftUI

// Port of HFRswift/Swift/AppSettingsView.swift (aboutSection) @ 87fe0d1c. Differences: version, topic links, changelog and
// credits on one screen, opened by the Plus entry "Crédits" (operator decision 2026-10-28, GAP-151, LOT-120 spec).
/// About (LOT-120): the version and build, the app's privacy policy and support pages (#1120), its two HFR topics (opened in the
/// reader), the changelog and the credits.
struct AboutView: View {
    @State private var model: AboutModel
    @State private var external: ExternalLink?
    @Environment(\.openURL) private var openURL
    private let services: ReaderServices
    private let composer: ComposerServices?

    /// About over the environment's topic pages and reader services (the one the open session built, LOT-081).
    init(environment: AppEnvironment) {
        _model = State(initialValue: AboutModel(
            topicPages: environment.topicPages, renderOptions: environment.reader.settings.renderOptions
        ))
        services = environment.reader
        composer = environment.composer
    }

    var body: some View {
        @Bindable var model = model
        List {
            ThemedSection("Version") {
                VersionRow()
            }
            // #1120: the app's own policy and support pages (App Review guideline 5.1.1(i)), signed in or out.
            ThemedSection("Aide et confidentialité") {
                ForEach(AppWebPage.allCases, id: \.self) { page in
                    Button { open(page.action(defaultBrowser: opensInDefaultBrowser)) } label: {
                        HStack {
                            Label(page.title, systemImage: page.symbol).foregroundStyle(Color.primary)
                            Spacer()
                            MenuRowChevron()
                        }
                    }
                }
            }
            ThemedSection("Sujets HFR+") {
                ForEach(AboutTopicLink.allCases, id: \.self) { link in
                    Button { model.selected = link } label: {
                        HStack {
                            Label(link.title, systemImage: "bubble.left.and.text.bubble.right")
                                .foregroundStyle(Color.primary)
                            Spacer()
                            MenuRowChevron()
                        }
                    }
                }
            } footer: {
                Text("Les sujets de l'app sur le forum, ouverts dans l'app.")
            }
            // LOT-159, #1128: legacy's contact block (`credits.html:7-12` @ 87fe0d1c), its sentence above the rows.
            ThemedSection("Nous contacter") {
                Text(AboutContact.notice).scaledFont(.footnote).foregroundStyle(.secondary)
                ForEach(AboutContact.allCases, id: \.self) { contact in
                    Button { open(contact.action(defaultBrowser: opensInDefaultBrowser)) } label: {
                        HStack {
                            Label(contact.title, systemImage: contact.symbol).foregroundStyle(Color.primary)
                            Spacer()
                            MenuRowChevron()
                        }
                    }
                    .accessibilityHint(contact.hint)
                }
            }
            Section {
                ThemedRows {
                    NavigationLink { ChangelogView().appScreenBackground() } label: {
                        Label("Nouveautés", systemImage: "sparkles")
                    }
                    NavigationLink { StaticPageView(page: .credits).appScreenBackground() } label: {
                        Label(StaticPage.credits.title, systemImage: "info.circle")
                    }
                }
            }
        }
        .navigationTitle(StaticPage.credits.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $model.selected) { link in
            if let reader = model.reader(for: link) {
                TopicReaderView(model: reader, services: services, composer: composer)
            } else {
                ReaderUnavailableView(title: "Sujet introuvable")
            }
        }
        .webLinkOpener($external)
    }

    private var opensInDefaultBrowser: Bool { services.settings.opensLinksInDefaultBrowser() }

    private func open(_ action: WebLinkAction) {
        action.open(in: $external, openURL: openURL)
    }
}

/// "Nouveautés": the legacy problems SwiftHFR fixes, per section.
struct ChangelogView: View {
    /// Read once the screen appears, not each time a parent's body is evaluated.
    @State private var changelog: Changelog?

    var body: some View {
        List {
            if let changelog {
                if changelog.entries.isEmpty {
                    ThemedRows { ContentUnavailableView("Aucune nouveauté", systemImage: "sparkles") }
                }
                ForEach(changelog.sections, id: \.self) { section in
                    ThemedSection(verbatim: section.title) {
                        ForEach(Array(changelog.entries(in: section).enumerated()), id: \.offset) { _, entry in
                            Text(entry.summary).scaledFont(.body)
                        }
                    }
                }
            }
        }
        .navigationTitle("Nouveautés")
        .navigationBarTitleDisplayMode(.inline)
        .task { if changelog == nil { changelog = Changelog.bundled() } }
    }
}
