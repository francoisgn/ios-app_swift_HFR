// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRNetwork

/// The User-Agent HFR β sends on every request to the forum (#1059): `HFRBeta/<version> (iOS <major.minor>; <channel>)`.
///
/// The forum's admin asked for it for the tests on the new platform, and HFR β sends it everywhere (HFR-PROTOCOL §5.1),
/// so the name and the version stay stable and readable; it holds no account, device identifier or personal value, and only ASCII (an HTTP
/// header value cannot hold « β »). The rule is pure (`make`), the reads of the bundle and of the system are in the thin
/// overloads (AGENTS.md §11, LOT-119).
enum ForumUserAgent {
    /// The product token, without the Greek letter of the display name.
    static let product = "HFRBeta"
    /// The version when the bundle has none (never the case in a built app).
    static let unknownVersion = "0.0.0"
    /// The Info.plist key of the build's channel: the build setting `APP_CHANNEL`, one value per configuration
    /// (`App/Config`). Not the bundle id: TestFlight and the App Store ship the same one (ADR 0018).
    static let channelKey = "AppChannel"

    /// `beta` (TestFlight, configuration Beta) and `appstore` (Release) as set, `dev` for any other value or none.
    static func channel(_ setting: String?) -> String {
        switch setting {
        case "beta", "appstore": setting ?? "dev"
        default: "dev"
        }
    }

    /// The string for fixed values. A missing, blank or non-ASCII version becomes `0.0.0`, so the result is always valid.
    static func make(channel setting: String?, shortVersion: String?, systemVersion: OperatingSystemVersion) -> String {
        let version = usableVersion(shortVersion) ?? unknownVersion
        let system = "\(systemVersion.majorVersion).\(systemVersion.minorVersion)"
        return "\(product)/\(version) (iOS \(system); \(channel(setting)))"
    }

    /// `version` when it is a plain token: printable ASCII with none of the characters that structure the header value.
    private static func usableVersion(_ version: String?) -> String? {
        guard let version else { return nil }
        let trimmed = version.trimmingCharacters(in: .whitespaces)
        let structural: Set<Character> = [" ", "(", ")", "/", ";"]
        guard UserAgent.isValid(trimmed), !trimmed.contains(where: { structural.contains($0) }) else { return nil }
        return trimmed
    }

    /// The string of this build on this system.
    static func current(bundle: Bundle = .main, process: ProcessInfo = .processInfo) -> String {
        make(
            channel: bundle.object(forInfoDictionaryKey: channelKey) as? String,
            shortVersion: bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
            systemVersion: process.operatingSystemVersion
        )
    }

    /// Hands the string to HFRKit, which puts it on every request. Run first at launch, before any request is built.
    static func install() {
        UserAgent.use(current())
    }
}
