// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRNetwork
@testable import SwiftHFR
import SwiftUI
import Testing
import UIKit

/// #1132: the GIF panel keeps no copy of Giphy's images (its API rules), and still shows every tile when the member scrolls back.
@MainActor
@Suite(.serialized)
struct GifPanelImagesTests {
    /// A media transport: answers a small image, after `gate` when set; `hold` makes every request wait until it is cancelled.
    private actor Media: HTTPTransport {
        private(set) var requested: [URL] = []
        private(set) var cancelled: [URL] = []
        private var hold: Bool
        private let gates: [Int: ReaderGate]
        private let body: Data

        init(hold: Bool = false, gates: [Int: ReaderGate] = [:], body: Data) {
            (self.hold, self.gates, self.body) = (hold, gates, body)
        }

        func answerFromNowOn() { hold = false }

        func perform(_ request: HTTPRequest) async throws(NetworkError) -> HTTPResponse {
            let index = requested.count
            requested.append(request.url)
            if hold {
                try? await Task.sleep(for: .seconds(600))
                cancelled.append(request.url)
                throw .cancelled
            }
            if let gate = gates[index] { await gate.wait() }
            return HTTPResponse(statusCode: 200, headers: ["Content-Type": "image/png"], url: request.url, body: body)
        }
    }

    /// Weak: does the image outlive the view that showed it?
    private struct Shown { weak var image: UIImage? }

    private static let png = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).pngData { context in
        UIColor.red.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
    }

    private static func address(_ base: String) throws -> URL {
        try #require(URL(string: "\(base)\(UUID().uuidString).gif"))
    }

    private static let giphy = "https://media.giphy.com/media/x/"
    private static let forum = "https://forum-images.hardware.fr/icones/smilies/"

    // MARK: The cache

    @Test func aGifIsNeverInTheSharedCacheAndASmileyStillIs() async throws {
        let media = Media(body: Self.png)
        let loaders = SmileyThumbnailLoaders(fetcher: ReaderImageFetcher(transport: media))
        let (gif, smiley) = (try Self.address(Self.giphy), try Self.address(Self.forum))

        #expect(await loaders.gif.image(at: gif) != nil)
        #expect(await loaders.smiley.image(at: smiley) != nil)
        // Read through the smileys' loader: the cache is one for all.
        #expect(loaders.smiley.cached(gif) == nil, "a copy of the GIF stayed")
        #expect(loaders.smiley.cached(smiley) != nil)

        #expect(await loaders.gif.image(at: gif) != nil)
        #expect(await loaders.smiley.image(at: smiley) != nil)
        #expect(await media.requested == [gif, smiley, gif])
    }

    /// Even when another loader left an image at the same address, the panel does not read it.
    @Test func theGifLoaderDoesNotReadTheSharedCache() async throws {
        let media = Media(body: Self.png)
        let fetcher = ReaderImageFetcher(transport: media)
        let url = try Self.address(Self.giphy)
        let keeping = SmileyImageLoader(fetcher: fetcher, allowsThirdParty: true)
        #expect(await keeping.image(at: url) != nil)
        #expect(keeping.cached(url) != nil)

        let gif = SmileyImageLoader.gif(fetcher: fetcher)
        #expect(gif.cached(url) == nil)
        #expect(await gif.image(at: url) != nil)
        #expect(await media.requested == [url, url])
    }

    @Test func aRehostThumbnailIsStillCached() async throws {
        let media = Media(body: Self.png)
        let loader = SmileyImageLoader.rehostThumbnails(host: "img.example", fetcher: ReaderImageFetcher(transport: media))
        let url = try Self.address("https://img.example/images/")
        #expect(await loader.image(at: url) != nil)
        #expect(loader.cached(url) != nil)
    }

    // MARK: One thumbnail view

    /// A view that shows A, then B, then A again while the first load still runs: the end of that cancelled load must not make the
    /// view drop the answer of the last one.
    @Test func aCancelledLoadDoesNotBlankTheOneThatFollows() async throws {
        let (first, last) = (ReaderGate(), ReaderGate())
        let media = Media(gates: [0: first, 2: last], body: Self.png)
        let cell = SmileyThumbnailView.Coordinator(loader: .gif(fetcher: ReaderImageFetcher(transport: media)))
        let view = UIImageView()
        let (one, two) = (try Self.address(Self.giphy), try Self.address(Self.giphy))
        for (count, url) in [one, two, one].enumerated() {
            cell.update(view, url: url, hasImage: .constant(false))
            #expect(await until { await media.requested.count == count + 1 })
        }
        await first.open()
        // Lets the first, cancelled load end before the last one answers. Nothing signals that end, so this is a delay: on a loaded
        // machine the order may not hold, and the test then passes without checking anything; it cannot fail wrongly.
        for _ in 0..<50 { await Task.yield() }
        try await Task.sleep(for: .milliseconds(100))
        await last.open()
        #expect(await until { view.image != nil }, "the tile stayed blank")
    }

    /// A view whose load was cancelled when it left, then used again for the same GIF.
    @Test func aViewUsedAgainAfterACancelledLoadLoads() async throws {
        let gate = ReaderGate()
        let media = Media(gates: [0: gate], body: Self.png)
        let cell = SmileyThumbnailView.Coordinator(loader: .gif(fetcher: ReaderImageFetcher(transport: media)))
        let view = UIImageView()
        let url = try Self.address(Self.giphy)
        cell.update(view, url: url, hasImage: .constant(false))
        #expect(await until { await media.requested.count == 1 })
        cell.cancel()
        cell.update(view, url: url, hasImage: .constant(false))
        #expect(await until { view.image != nil }, "the tile stayed blank")
        await gate.open()
    }

    /// Taking the image back says so to the owner, and giving it back too: a spinner under it follows.
    @Test func aReleasedViewNoLongerSaysItHasAnImage() async throws {
        let media = Media(body: Self.png)
        let cell = SmileyThumbnailView.Coordinator(loader: .gif(fetcher: ReaderImageFetcher(transport: media)))
        let view = UIImageView()
        cell.view = view
        var hasImage = false
        cell.update(view, url: try Self.address(Self.giphy), hasImage: Binding { hasImage } set: { hasImage = $0 })
        #expect(await until { hasImage })
        cell.release()
        #expect(view.image == nil)
        #expect(await until { !hasImage }, "still said to be loaded")
        cell.restore()
        #expect(await until { hasImage && view.image != nil })
    }

    // MARK: The panel

    private struct Panel {
        let window: UIWindow
        let grid: UIScrollView
        let model: GifPickerModel
    }

    /// The real panel on 50 GIFs with an address each, in a window of a phone's size whatever the simulator.
    private func panel(_ media: Media) async throws -> Panel {
        let (_, client) = try GifTestSupport.giphy(.init(edit: { json in
            GifTestSupport.fill(&json, count: GifPickerModel.pageSize)
            GifTestSupport.distinctPreviews(&json)
        }))
        let (model, _) = GifTestSupport.model(client, accepted: true)
        let loaders = SmileyThumbnailLoaders(fetcher: ReaderImageFetcher(transport: CoalescingTransport(base: media)))
        let scene = try #require(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 390, height: 700)
        window.rootViewController = UIHostingController(rootView: GifPickerView(model: model, loaders: loaders) { _ in })
        window.isHidden = false
        var found: UIScrollView?
        #expect(await until {
            window.layoutIfNeeded()
            found = Self.views(UIScrollView.self, in: window).first { $0.contentSize.height > window.bounds.height * 1.5 }
            return found != nil
        })
        // The caller hides the window it gets; without a grid it gets none.
        if found == nil { window.isHidden = true }
        return Panel(window: window, grid: try #require(found, "no scrolling grid"), model: model)
    }

    private static func views<Kind: UIView>(_ kind: Kind.Type, in view: UIView) -> [Kind] {
        ((view as? Kind).map { [$0] } ?? []) + view.subviews.flatMap { views(kind, in: $0) }
    }

    /// The frames of the 50 tiles in the grid: three columns at the panel's width (`GifPickerView.columns`, 8 points around).
    private static let frames: [CGRect] = {
        let side: CGFloat = (390 - 2 * 8 - 2 * 6) / 3
        return (0..<GifPickerModel.pageSize).map { index in
            CGRect(x: 8 + CGFloat(index % 3) * (side + 6), y: 8 + CGFloat(index / 3) * (side + 6), width: side, height: side)
        }
    }()

    /// The images of the tiles on screen, nil for a blank one: by the tiles' places, so one without any image view counts as blank.
    private static func images(in grid: UIScrollView) -> [UIImage?] {
        let shown = views(UIImageView.self, in: grid).filter { $0.contentMode == .scaleAspectFill }
        return frames.filter { grid.bounds.intersects($0) }.map { frame in
            let center = CGPoint(x: frame.midX, y: frame.midY)
            return shown.first { $0.convert($0.bounds, to: grid).contains(center) }?.image
        }
    }

    /// Every tile on screen shows an image.
    private static func isFilled(_ grid: UIScrollView, in window: UIWindow) -> Bool {
        window.layoutIfNeeded()
        let images = images(in: grid)
        return images.count >= 12 && images.allSatisfy { $0 != nil }
    }

    /// Scrolls to an end of the grid, by steps as a finger does.
    private func scroll(_ view: UIScrollView, toEnd: Bool) async throws {
        let top = -view.adjustedContentInset.top
        let bottom = view.contentSize.height + view.adjustedContentInset.bottom - view.bounds.height
        for step in 1...10 {
            let progress = CGFloat(toEnd ? step : 10 - step) / 10
            view.contentOffset.y = top + (bottom - top) * progress
            view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(30))
        }
    }

    /// Down and back up three times: each time the tiles on screen are filled again, and the images of the tiles that left are gone.
    @Test func scrollingBackReloadsTheTilesAndKeepsNoImage() async throws {
        let media = Media(body: Self.png)
        let panel = try await panel(media)
        let (window, grid, model) = (panel.window, panel.grid, panel.model)
        defer { window.isHidden = true }
        let first = try #require(model.items.first.flatMap(model.previewURL))
        func filled() async -> Bool { await until { Self.isFilled(grid, in: window) } }
        #expect(await filled(), "a blank tile at the start")

        for pass in 1...3 {
            for toEnd in [true, false] {
                let left = Self.images(in: grid).map { Shown(image: $0) }
                try await scroll(grid, toEnd: toEnd)
                #expect(await filled(), "a blank tile, pass \(pass), \(toEnd ? "bottom" : "top")")
                #expect(
                    await until { left.allSatisfy { $0.image == nil } },
                    "pass \(pass): \(left.count { $0.image != nil }) images of tiles that left are still in memory"
                )
            }
            #expect(await media.requested.count { $0 == first } == pass + 1, "the first GIF was not loaded again")
        }
    }

    /// The confirmation covers the grid: going back shows the same tiles at once, none downloaded a second time.
    @Test func goingBackFromTheConfirmationFindsTheGridFilled() async throws {
        let media = Media(body: Self.png)
        let panel = try await panel(media)
        let (window, grid, model) = (panel.window, panel.grid, panel.model)
        defer { window.isHidden = true }
        let first = try #require(model.items.first.flatMap(model.previewURL))
        #expect(await until { Self.isFilled(grid, in: window) })
        model.selected = model.items.last
        // On a simulator just erased, on a loaded Mac, the first push took 23 to 49 s with a bare text and over 60 s with this screen.
        #expect(await until(timeout: .seconds(240)) { grid.window == nil }, "the confirmation did not cover the grid")
        model.selected = nil
        #expect(await until { grid.window != nil })
        #expect(Self.isFilled(grid, in: window), "a blank tile on the way back")
        #expect(await media.requested.count { $0 == first } == 1)
    }

    /// A tile that leaves before its image came stops its download, and loads when it comes back.
    @Test func aTileThatLeavesStopsItsDownloadAndLoadsWhenItComesBack() async throws {
        let media = Media(hold: true, body: Self.png)
        let panel = try await panel(media)
        let (window, grid, model) = (panel.window, panel.grid, panel.model)
        defer { window.isHidden = true }
        let first = try #require(model.items.first.flatMap(model.previewURL))
        #expect(await until { await media.requested.contains(first) })

        try await scroll(grid, toEnd: true)
        #expect(await until { await media.cancelled.contains(first) }, "the download went on")
        await media.answerFromNowOn()
        try await scroll(grid, toEnd: false)
        #expect(await until { Self.isFilled(grid, in: window) }, "a blank tile after a cancelled load")
    }
}
