import CryptoKit
import Foundation
import HFRNetwork
@testable import SwiftHFR
import SwiftUI
import Testing
import UIKit

/// #1129: Giphy's « Powered By GIPHY » mark is on screen over every list of the GIF panel, in light and dark, named for VoiceOver
/// and as Giphy ships it. The real panel hosted in a window; the previews are off Giphy's CDN, so no image is requested.
@MainActor
@Suite(.serialized)
struct PoweredByGiphyMarkTests {
    /// The four flat colours of the logo's frame, as in Giphy's file: nothing else of the panel has them.
    private static let logoColors: [[Int]] = [[0, 255, 153], [0, 204, 255], [153, 51, 255], [255, 102, 102]]

    /// The panel in a window of the scene's size, or of `size`.
    private func panel(
        _ model: GifPickerModel, scheme: ColorScheme, text: DynamicTypeSize = .large, size: CGSize? = nil
    ) throws -> UIWindow {
        let scene = try #require(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size ?? scene.effectiveGeometry.coordinateSpace.bounds.size)
        window.overrideUserInterfaceStyle = scheme == .dark ? .dark : .light
        window.rootViewController = UIHostingController(rootView: GifPickerView(model: model) { _ in }.environment(\.dynamicTypeSize, text))
        window.isHidden = false
        window.layoutIfNeeded()
        return window
    }

    /// Full pages of trending and search, no result for « rien »: by word, since a tall screen asks a second page by itself.
    private func fullModel() throws -> GifPickerModel {
        let (_, client) = try GifTestSupport.giphy(.init(edit: { json in
            GifTestSupport.fill(&json, count: GifPickerModel.pageSize)
            GifTestSupport.dropPreviews(&json)
        }, searchesWithoutResult: ["rien"]))
        return GifTestSupport.model(client, accepted: true).0
    }

    /// The mark's frame in the window as VoiceOver sees it, once it is laid out.
    private func markFrame(in window: UIWindow) async -> CGRect? {
        var frame: CGRect?
        _ = await until(every: .milliseconds(50), timeout: .seconds(20)) {
            window.layoutIfNeeded()
            frame = HostedAccessibility.elements(under: window)
                .first { $0.accessibilityLabel == PoweredByGiphyMark.label && !$0.accessibilityFrame.isEmpty }?.accessibilityFrame
            return frame != nil
        }
        return frame
    }

    /// How many of the logo's colours are drawn inside `frame`.
    private func logoColorsDrawn(in window: UIWindow, frame: CGRect) throws -> Int {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.preferredRange = .standard
        let image = UIGraphicsImageRenderer(size: frame.size, format: format).image { _ in
            window.drawHierarchy(
                in: CGRect(origin: CGPoint(x: -frame.minX, y: -frame.minY), size: window.bounds.size), afterScreenUpdates: true
            )
        }
        let drawn = try #require(image.cgImage)
        let (width, height) = (drawn.width, drawn.height)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        bytes.withUnsafeMutableBytes { buffer in
            CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )?.draw(drawn, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return Self.logoColors.filter { color in
            stride(from: 0, to: bytes.count, by: 4).contains { start in
                (0..<3).allSatisfy { abs(Int(bytes[start + $0]) - color[$0]) <= 12 }
            }
        }.count
    }

    /// Trending, a search's results and a search without result, in turn, on one open panel.
    @Test(arguments: [ColorScheme.light, .dark])
    func theMarkIsShownOverEveryList(scheme: ColorScheme) async throws {
        HostedAccessibility.beginAutomation()
        defer { HostedAccessibility.endAutomation() }
        let model = try fullModel()
        let window = try panel(model, scheme: scheme)
        defer { window.isHidden = true }
        #expect(await until(every: .milliseconds(50), timeout: .seconds(20)) { model.phase == .loaded })

        for (query, count) in [("", GifPickerModel.pageSize), ("hello", GifPickerModel.pageSize), ("rien", 0)] {
            if !query.isEmpty {
                model.query = query
                await model.submitSearch()
            }
            #expect(model.items.count == count)
            let frame = try #require(await markFrame(in: window), "no mark over « \(query) »")
            #expect(window.bounds.contains(frame), "\(frame) is off screen")
            #expect(abs(frame.width - PoweredByGiphyMark.width) < 1 && frame.width > frame.height * 4, "\(frame)")
            #expect(try logoColorsDrawn(in: window, frame: frame) == Self.logoColors.count, "the mark is covered or recoloured")
        }
    }

    /// At the largest text size, upright and on its side: the mark and the field below it are whole and apart, and a full row of
    /// GIFs stays in reach above them.
    @Test(arguments: [false, true])
    func thePanelStaysUsableAtTheLargestTextSize(landscape: Bool) async throws {
        HostedAccessibility.beginAutomation()
        defer { HostedAccessibility.endAutomation() }
        let model = try fullModel()
        let scene = try #require(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)
        let screen = scene.effectiveGeometry.coordinateSpace.bounds.size
        let (short, long) = (min(screen.width, screen.height), max(screen.width, screen.height))
        let size = landscape ? CGSize(width: long, height: short) : CGSize(width: short, height: long)
        let window = try panel(model, scheme: .light, text: .accessibility5, size: size)
        defer { window.isHidden = true }

        let mark = try #require(await markFrame(in: window))
        var (field, tiles): (CGRect?, [CGRect]) = (nil, [])
        _ = await until(every: .milliseconds(50), timeout: .seconds(20)) {
            window.layoutIfNeeded()
            field = Self.textField(in: window).map { $0.convert($0.bounds, to: window) }
            tiles = HostedAccessibility.elements(under: window)
                .filter { node in model.items.contains { $0.title == node.accessibilityLabel } && !node.accessibilityFrame.isEmpty }
                .map(\.accessibilityFrame)
            return field != nil && !tiles.isEmpty
        }
        let input = try #require(field, "no search field")
        #expect(window.bounds.contains(mark) && window.bounds.contains(input), "mark \(mark), field \(input) in \(window.bounds)")
        #expect(mark.maxY <= input.minY, "the mark \(mark) covers the field \(input)")
        #expect(input.width >= 160, "no room to type: \(input)")
        #expect(tiles.contains { $0.minY >= 0 && $0.maxY <= mark.minY }, "no whole GIF above the mark \(mark): \(tiles.prefix(4))")
    }

    private static func textField(in view: UIView) -> UITextField? {
        (view as? UITextField) ?? view.subviews.lazy.compactMap(textField).first
    }

    /// The committed file is the one of Giphy's archive, byte for byte (its rules: an approved mark, unmodified).
    @Test func theMarkIsGiphysFileUnmodified() throws {
        let file = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "SwiftHFR/Assets.xcassets/PoweredByGiphy.imageset/Poweredby_640px-White_HorizLogo.png")
        let digest = SHA256.hash(data: try Data(contentsOf: file)).map { String(format: "%02x", $0) }.joined()
        #expect(digest == "c20611752a18f6d6cc60ef51159e8a0ec0597a189244915e3965e61042d854f7")
    }
}
