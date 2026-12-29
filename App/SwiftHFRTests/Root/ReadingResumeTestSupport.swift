// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import HFRStorage
@testable import SwiftHFR
import Testing

/// A root whose readers all load through `pages`.
@MainActor
func resumeRoot(pages: FakeTopicPages, initial: SidebarDestination) -> RootModel {
    let source = FakeDataSource()
    let forums = ForumListModel(dataSource: source)
    return RootModel(
        forums: forums,
        categories: NavigationModel(dataSource: source, forums: forums, topicPages: pages),
        favorites: NavigationModel(
            dataSource: source, forums: forums, topicPages: pages, startupSource: TopicSource(mode: .flagsAndFavorites)
        ),
        messages: MessageListModel(source: FakePrivateMessages(), topicPages: pages),
        search: ForumSearchModel(source: UnavailableForumSearch(), topicPages: pages),
        store: InMemorySettingsStore(), initial: initial
    )
}

/// The row of `readerTopic` in a list.
let resumeRow = TopicSummary(topicID: readerTopic, title: "Sujet", path: "")

/// One launch of a window: its root and what keeps its reading.
@MainActor
struct ResumeLaunch {
    let root: RootModel
    let resume: ReadingResumeModel
    let pages: FakeTopicPages
}

/// A window's launches and the reading it keeps, for the suites of LOT-145.
@MainActor
protocol ReadingResumeTesting {}

extension ReadingResumeTesting {
    func launch(
        pages: FakeTopicPages = FakeTopicPages(), owner: String? = "owner", isSettled: Bool = false,
        initial: SidebarDestination = .tab(.categories)
    ) -> ResumeLaunch {
        let root = resumeRoot(pages: pages, initial: initial)
        return ResumeLaunch(root: root, resume: ReadingResumeModel(root: root, owner: owner, isSettled: isSettled), pages: pages)
    }

    func point(page: Int = 3, message: Int? = 301) throws -> ReadingResumePoint {
        try #require(ReadingResumePoint(owner: "owner", topic: readerTopic, page: page, message: message))
    }

    /// The reader the window shows, loaded as its screen would.
    func load(_ launch: ResumeLaunch) async throws -> TopicReaderModel {
        let reader = try #require(launch.root.shownReader)
        await reader.onAppear(viewer: 1)
        launch.resume.stepDidChange()
        return reader
    }
}
