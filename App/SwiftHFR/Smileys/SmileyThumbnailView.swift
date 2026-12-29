// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors and the legacy authors in CREDITS.md

import SwiftUI
import UIKit

// Port of HFRswift/Swift/AnswerView.swift (SmileyThumbnailView) @ 2440d79. Differences: UIImageView only (no SDWebImage), loads
// through SmileyImageLoader (GAP-087).
/// An animated smiley image (legacy `SmileyThumbnailView`, `HFRswift/Swift/AnswerView.swift:1651` @ 2440d79).
///
/// The cell does no work when its smiley did not change (LESSONS 49): `updateUIView` returns at once for the same URL,
/// so scrolling or a parent update never restarts a download or a decode.
struct SmileyThumbnailView: UIViewRepresentable {
    let url: URL
    var contentMode: UIView.ContentMode = .center
    /// Set once an image is shown; stays false while loading or when it cannot be had.
    var hasImage: Binding<Bool> = .constant(true)
    /// Where the image comes from: smileys (forum host, intrinsic size) or the GIF panel (Giphy's CDN after notice N1, fills its frame).
    var source = Source.smiley
    /// The loaders the cells share; the app's (`live`) unless a test injects its own (#1256).
    var loaders = SmileyThumbnailLoaders.live
    /// Lets the owner take the image back while the view is off screen (the GIF grid).
    var slot: ThumbnailSlot?

    enum Source: Equatable {
        case smiley, gif
    }

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        context.coordinator.view = view
        slot?.coordinator = context.coordinator
        Self.configure(view, contentMode: contentMode, flexible: source == .gif)
        return view
    }

    /// A GIF is hundreds of points wide: with the default priorities the image view keeps its intrinsic size and the sheet crops it
    /// (the buttons below fall out of view). Flexible makes it take whatever the layout proposes. Smileys keep the defaults.
    static func configure(_ view: UIImageView, contentMode: UIView.ContentMode, flexible: Bool) {
        view.contentMode = contentMode
        view.clipsToBounds = true
        view.isAccessibilityElement = false
        guard flexible else { return }
        for axis in [NSLayoutConstraint.Axis.horizontal, .vertical] {
            view.setContentCompressionResistancePriority(.defaultLow, for: axis)
            view.setContentHuggingPriority(.defaultLow, for: axis)
        }
    }

    func updateUIView(_ view: UIImageView, context: Context) {
        context.coordinator.update(view, url: url, hasImage: hasImage)
    }

    static func dismantleUIView(_ view: UIImageView, coordinator: Coordinator) {
        coordinator.cancel()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(loader: loaders.loader(for: source))
    }

    /// Remembers which URL the view shows and the download in flight.
    @MainActor
    final class Coordinator {
        private var current: URL?
        private var task: Task<Void, Never>?
        /// Numbers the loads: one that was replaced or cancelled may end after its successor started, and must not touch its state.
        private var load = 0
        /// The view shown, for `release` and `restore`.
        weak var view: UIImageView?
        /// What the last update asked for, loaded again by `restore`.
        private var wanted: (url: URL, hasImage: Binding<Bool>)?
        /// The image was taken back: nothing loads until `restore`.
        private var isReleased = false
        /// The picker's shared loader for this source (#1256): a cell builds none of its own.
        let loader: SmileyImageLoader

        init(loader: SmileyImageLoader) {
            self.loader = loader
        }

        func update(_ view: UIImageView, url: URL, hasImage: Binding<Bool>) {
            wanted = (url, hasImage)
            guard !isReleased, current != url else { return }
            cancel()
            current = url
            view.image = loader.cached(url)
            if view.image != nil {
                view.startAnimating()
                // Not during the view update: SwiftUI forbids writing state from it.
                Task { hasImage.wrappedValue = true }
                return
            }
            Task { hasImage.wrappedValue = false }
            task = Task { [weak view, loader, load] in
                let image = await loader.image(at: url)
                guard load == self.load else { return }
                guard let image else {
                    // Not remembered as shown: the next update (scroll, reopen) tries again.
                    self.current = nil
                    return
                }
                guard let view else { return }
                view.image = image
                view.startAnimating()
                hasImage.wrappedValue = true
            }
        }

        /// Takes the image back and stops its download, until `restore`.
        func release() {
            isReleased = true
            cancel()
            view?.image = nil
            // Not during a view update, as in `update`.
            if let hasImage = wanted?.hasImage { Task { hasImage.wrappedValue = false } }
        }

        /// Loads again what `release` took; nothing to do otherwise.
        func restore() {
            guard isReleased else { return }
            isReleased = false
            if let view, let wanted { update(view, url: wanted.url, hasImage: wanted.hasImage) }
        }

        /// Stops the load in flight; the URL is forgotten with it, so a view used again loads it instead of staying blank.
        func cancel() {
            task?.cancel()
            task = nil
            load += 1
            current = nil
        }
    }
}

/// The hold a lazy grid's tile keeps on its thumbnail (#1132): SwiftUI no longer updates a tile that scrolled away, though it keeps its
/// view, so taking the image back cannot go through the view's properties.
@MainActor
final class ThumbnailSlot {
    fileprivate(set) weak var coordinator: SmileyThumbnailView.Coordinator?

    /// The tile left the screen: its image and its download go.
    func release() { coordinator?.release() }

    /// The tile is on screen: it loads again if it was released.
    func restore() { coordinator?.restore() }
}

/// The image loaders of the smiley and GIF pickers: one per source, shared by every thumbnail cell (#1256), so a grid of N cells
/// builds no loader, fetcher or transport of its own and all of them go through the app-wide cookie-less transport (#1397).
/// The host rules stay per source: smileys on the forum image host only, the GIF panel on Giphy's CDN only (`GifMediaPolicy`) and
/// without the shared cache (#1132).
struct SmileyThumbnailLoaders: Sendable {
    let smiley: SmileyImageLoader
    let gif: SmileyImageLoader

    /// The loaders of the app, built once on first use.
    static let live = SmileyThumbnailLoaders()

    /// Both loaders over `fetcher` (the shared cookie-less one by default; tests pass a counting transport).
    init(fetcher: ReaderImageFetcher = ReaderImageFetcher()) {
        smiley = SmileyImageLoader(fetcher: fetcher)
        gif = .gif(fetcher: fetcher)
    }

    func loader(for source: SmileyThumbnailView.Source) -> SmileyImageLoader {
        source == .gif ? gif : smiley
    }
}
