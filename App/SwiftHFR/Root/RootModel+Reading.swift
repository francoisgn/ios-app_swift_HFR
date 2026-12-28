// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

// What a relaunch brings back (LOT-145), read from the one selection of the window.
extension RootModel {
    /// The reader of the destination on screen, at the root of its stack; nil when it shows a list, a placeholder or a screen that is
    /// no reader. The readers of À propos (`AboutModel`) belong to that screen and are not seen from here.
    var shownReader: TopicReaderModel? {
        switch selectedDestination {
        case .tab(.categories): categories.shownReader
        case .tab(.favorites): favorites.shownReader
        case .tab(.messages): messages.shownReader
        case .tab(.search), .plus(.search): search.shownReader
        case .plus(let entry): detailReaders[entry]
        case .tab(.more): nil
        }
    }
}

// `readerSlot.model` alone is not observed: the selection and the slot's generation are, so they are what these read. The reader is
// the one the column shows, built by whichever asks first (`ReaderSlot.reader`).
extension NavigationModel {
    /// The reader of the selected topic.
    var shownReader: TopicReaderModel? {
        _ = readerSlot.generation
        return selectedTopic.flatMap { reader(for: $0) }
    }
}

extension MessageListModel {
    /// The reader of the selected conversation.
    var shownReader: TopicReaderModel? {
        _ = readerSlot.generation
        return selected.flatMap { reader(for: $0) }
    }
}

extension ForumSearchModel {
    /// The reader of the selected result.
    var shownReader: TopicReaderModel? {
        _ = readerSlot.generation
        return selected.flatMap { reader(for: $0) }
    }
}
