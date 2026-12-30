// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import SwiftUI
import UIKit

// New in SwiftHFR (#1754): legacy's panel has no retention choice nor lifetime (`AnswerView.swift:1801-2046` @ 87fe0d1c).
/// The retention choice of the upload section, in the style of « Dimension maximale » (a menu picker), with the warning when a
/// limit is chosen. The warning is all in the label colour, 4.5:1 on every theme's card, and its triangle is what marks it: the
/// system orange measures 2.2:1 on a white card and vanishes on OG gris's.
struct UploaderV2RetentionPicker: View {
    @Binding var retention: RehostRetention

    var body: some View {
        Picker("Conservation", selection: $retention) {
            ForEach(RehostRetention.allCases) { Text($0.label).tag($0) }
        }
        .pickerStyle(.menu)
        if retention != .unlimited {
            StatusLabel(text: UploaderV2.retentionWarning, symbol: "exclamationmark.triangle", tint: Color.primary)
                .font(.footnote)
        }
    }
}

/// The lifetime line of a history row: the bar of remaining life (100 % → 0 %) on half the
/// width and « restant / durée » on the other half; « Sans limite » or « Expirée » alone otherwise. Refreshed every minute.
struct UploaderV2LifetimeLine: View {
    let image: RehostedImage

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let lifetime = image.lifetime(at: context.date)
            HStack(spacing: 8) {
                if case let .remaining(fraction, _, _, _, _) = lifetime {
                    UploaderV2LifetimeBar(fraction: fraction)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
                Text(lifetime.text)
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(lifetime == .expired ? AnyShapeStyle(.accessibleError) : AnyShapeStyle(.secondary))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Self.accessibilityText(lifetime))
        }
    }

    /// VoiceOver reads the remaining time in words.
    static func accessibilityText(_ lifetime: RehostLifetime) -> String {
        switch lifetime {
        case .unlimited: "Conservation sans limite"
        case .expired: "Image expirée"
        case let .remaining(_, _, _, remaining, total): "Reste \(remaining) sur \(total)"
        }
    }
}

/// A capsule filled to `fraction` (1 = the whole life left).
private struct UploaderV2LifetimeBar: View {
    let fraction: Double

    var body: some View {
        Capsule()
            .fill(.quaternary)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(fraction > 0.1 ? AnyShapeStyle(.tint) : AnyShapeStyle(.orange))
                        .frame(width: proxy.size.width * min(max(fraction, 0), 1))
                }
            }
            .frame(height: 6)
    }
}

/// The thumbnail of a history row (#1869): a tap opens the image full size, and a thumbnail that is missing says whether the image
/// expired or cannot be had. Loads through `loader`, like `RemoteThumbnail`.
struct UploaderV2HistoryThumbnail: View {
    let image: RehostedImage
    let loader: SmileyImageLoader
    /// Called with the image to show full size; not called for an expired one.
    let onOpen: (GalleryImage) -> Void
    @State private var thumbnail: UIImage?
    @State private var load = UploaderV2.ThumbnailLoad.loading

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let placeholder = UploaderV2.placeholder(for: image, load: load, at: context.date)
            if let target = UploaderV2.viewerImage(for: image, at: context.date) {
                Button { onOpen(target) } label: { face(placeholder) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(placeholder?.accessibilityLabel ?? "Miniature")
                    .accessibilityHint("Affiche l’image en grand")
            } else {
                face(placeholder).accessibilityLabel(placeholder?.accessibilityLabel ?? "Image expirée")
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(.rect(cornerRadius: 8))
        .task(id: image.url(for: .mini)) {
            let url = image.url(for: .mini)
            thumbnail = loader.cached(url)
            load = thumbnail == nil ? .loading : .loaded
            guard thumbnail == nil else { return }
            let loaded = await loader.image(at: url)
            guard !Task.isCancelled else { return }
            thumbnail = loaded
            load = loaded == nil ? .failed : .loaded
        }
    }

    @ViewBuilder
    private func face(_ placeholder: UploaderV2.ThumbnailPlaceholder?) -> some View {
        if let placeholder {
            VStack(spacing: 2) {
                Image(systemName: "photo.badge.exclamationmark").font(.body)
                Text(placeholder.text).font(.system(size: 9)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(.secondary)
            .frame(width: 56, height: 56)
            .background(Color.secondary.opacity(0.2))
        } else if let thumbnail {
            Image(uiImage: thumbnail).resizable().scaledToFill().frame(width: 56, height: 56)
        } else {
            Color.secondary.opacity(0.2)
        }
    }
}
