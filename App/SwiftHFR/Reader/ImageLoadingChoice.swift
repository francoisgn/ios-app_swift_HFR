// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import HFRStorage

// New in SwiftHFR (#902, operator 2026-11-14): legacy forces `display_images = "yes"` at every launch with no setting
// (`Classes/HFRplusAppDelegate.m:117-118` at 87fe0d1c).
/// When third-party images load (« Images » in Réglages › Sujets, FEAT-011, policy C point 2): the one place that reads and writes
/// the choice.
///
/// Until francoisgn/ios-app_swift_HFR#1226 the choice (`display_images`) had a switch over it, « Chargement des images »
/// (`experimental.imageLoadingChoice`): off, or never touched, images always loaded, whatever an earlier build had stored. The
/// switch is no longer shown; its key says whether the stored choice is in force. So nothing has to be converted at launch, and an
/// update cannot be interrupted half-way: the first choice made in the new picker puts the stored value in force, for good.
enum ImageLoadingChoice {
    /// The choice in force: the stored one where it is in force, « Toujours » otherwise.
    static func mode(store: any SettingsStore) -> ImageDisplayMode {
        guard store.value(for: SettingKey.experimentalImageLoadingChoice) else { return .always }
        return store.value(for: SettingKey.displayImages)
    }

    /// Stores `mode` and puts it in force. The choice first: the reader reads both off the main actor, and an app killed between the
    /// two writes must keep the mode it had, never apply a stale one.
    static func set(_ mode: ImageDisplayMode, store: any SettingsStore) {
        store.set(mode, for: SettingKey.displayImages)
        store.set(true, for: SettingKey.experimentalImageLoadingChoice)
    }

    /// The reader's image mode, read on every page and image request, off the main actor.
    static func autoLoad(store: any SettingsStore) -> ImageAutoLoad {
        ImageAutoLoad(setting: mode(store: store))
    }
}

extension ImageDisplayMode {
    /// The choices of the picker, in its order.
    static let choices: [ImageDisplayMode] = [.always, .wifiOnly, .never]

    /// Picker label. "Jamais" keeps images behind a tap (the reader's placeholder), it never fetches them by itself.
    var title: String {
        switch self {
        case .always: "Toujours"
        case .wifiOnly: "Wi-Fi uniquement"
        case .never: "Jamais (au toucher)"
        }
    }

    /// The picker label at accessibility sizes, where the row cuts the full one (« Jamai…cher) » on an iPhone): one word, no longer
    /// than « Toujours ». The row's ⓘ says what each mode does.
    var shortTitle: String {
        switch self {
        case .always: "Toujours"
        case .wifiOnly: "Wi-Fi"
        case .never: "Jamais"
        }
    }
}
