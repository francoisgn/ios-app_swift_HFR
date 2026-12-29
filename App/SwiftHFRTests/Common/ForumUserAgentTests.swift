// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRNetwork
@testable import SwiftHFR
import Testing

/// #1059: the User-Agent string, from fixed values.
struct ForumUserAgentTests {
    private static let system = OperatingSystemVersion(majorVersion: 26, minorVersion: 1, patchVersion: 3)

    @Test func theBetaConfigurationIsTheBetaChannel() {
        #expect(
            ForumUserAgent.make(channel: "beta", shortVersion: "1.4.2", systemVersion: Self.system)
                == "HFRBeta/1.4.2 (iOS 26.1; beta)"
        )
    }

    @Test func theReleaseConfigurationIsTheAppStoreChannel() {
        #expect(
            ForumUserAgent.make(channel: "appstore", shortVersion: "1.4.2", systemVersion: Self.system)
                == "HFRBeta/1.4.2 (iOS 26.1; appstore)"
        )
    }

    @Test func anyOtherOrMissingChannelIsTheDevChannel() {
        for channel in ["dev", "Beta", "store", "$(APP_CHANNEL)", "", nil] {
            #expect(
                ForumUserAgent.make(channel: channel, shortVersion: "1.4.2", systemVersion: Self.system)
                    == "HFRBeta/1.4.2 (iOS 26.1; dev)",
                "\(String(describing: channel))"
            )
        }
    }

    @Test func aMissingOrUnusableVersionBecomesZero() {
        for version in [nil, "", "  ", "1.4\u{3B2}", "1.4 (2)"] {
            #expect(
                ForumUserAgent.make(channel: nil, shortVersion: version, systemVersion: Self.system)
                    == "HFRBeta/0.0.0 (iOS 26.1; dev)",
                "\(String(describing: version))"
            )
        }
    }

    @Test func theResultIsAlwaysAcceptedByHFRKit() {
        let built = ForumUserAgent.make(channel: "beta", shortVersion: "2.0", systemVersion: Self.system)
        #expect(UserAgent.isValid(built))
        #expect(UserAgent.isValid(ForumUserAgent.current()))
    }

    /// ADR 0018: TestFlight and the App Store ship one bundle id, so the channel comes from the build configuration
    /// (`AppChannel` in the Info.plist), read here from real bundles that share the app's id.
    @Test(arguments: [("beta", "beta"), ("appstore", "appstore"), ("dev", "dev"), ("$(APP_CHANNEL)", "dev"), (nil, "dev")])
    func theChannelComesFromTheBuildConfigurationNotTheBundleID(value: String?, channel: String) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).bundle")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        var info = ["CFBundleIdentifier": "com.francois-g.hfrbeta", "CFBundleShortVersionString": "1.4.2"]
        info["AppChannel"] = value
        let plist = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try plist.write(to: folder.appending(path: "Info.plist"))
        let bundle = try #require(Bundle(url: folder))
        #expect(ForumUserAgent.current(bundle: bundle).hasSuffix("; \(channel))"))
    }

    /// The host is a Debug build: its Info.plist carries the resolved setting, not a missing or raw `$(APP_CHANNEL)`.
    @Test func theHostAppCarriesItsChannel() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "AppChannel") as? String == "dev")
        #expect(ForumUserAgent.current().hasSuffix("; dev)"))
    }

    /// The test host runs `SwiftHFRApp.init`, so HFRKit already holds the app's string: this fails if the launch
    /// stops calling `ForumUserAgent.install()`.
    @Test func theAppHandsItsUserAgentToHFRKitAtLaunch() {
        #expect(UserAgent.current == ForumUserAgent.current())
    }
}
