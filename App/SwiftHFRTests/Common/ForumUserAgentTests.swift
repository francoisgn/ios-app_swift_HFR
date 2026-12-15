import Foundation
import HFRNetwork
@testable import SwiftHFR
import Testing

/// #1059: the User-Agent string, from fixed bundle values and system version.
struct ForumUserAgentTests {
    private static let system = OperatingSystemVersion(majorVersion: 26, minorVersion: 1, patchVersion: 3)

    @Test func theTestFlightBundleIsTheBetaChannel() {
        #expect(
            ForumUserAgent.make(bundleID: "com.francois-g.hfrbeta", shortVersion: "1.4.2", systemVersion: Self.system)
                == "HFRBeta/1.4.2 (iOS 26.1; beta)"
        )
    }

    @Test func theAppStoreBundleIsTheAppStoreChannel() {
        #expect(
            ForumUserAgent.make(bundleID: "com.francois-g.hfr", shortVersion: "1.4.2", systemVersion: Self.system)
                == "HFRBeta/1.4.2 (iOS 26.1; appstore)"
        )
    }

    @Test func anyOtherOrMissingBundleIsTheDevChannel() {
        for bundleID in ["hfrplus.red.super", "com.francois-g.hfrbeta.tests", "com.francois-g.hfrx", "", nil] {
            #expect(
                ForumUserAgent.make(bundleID: bundleID, shortVersion: "1.4.2", systemVersion: Self.system)
                    == "HFRBeta/1.4.2 (iOS 26.1; dev)",
                "\(String(describing: bundleID))"
            )
        }
    }

    @Test func aMissingOrUnusableVersionBecomesZero() {
        for version in [nil, "", "  ", "1.4\u{3B2}", "1.4 (2)"] {
            #expect(
                ForumUserAgent.make(bundleID: nil, shortVersion: version, systemVersion: Self.system)
                    == "HFRBeta/0.0.0 (iOS 26.1; dev)",
                "\(String(describing: version))"
            )
        }
    }

    @Test func theResultIsAlwaysAcceptedByHFRKit() {
        let built = ForumUserAgent.make(bundleID: "com.francois-g.hfrbeta", shortVersion: "2.0", systemVersion: Self.system)
        #expect(UserAgent.isValid(built))
        #expect(UserAgent.isValid(ForumUserAgent.current()))
    }

    /// The test host runs `SwiftHFRApp.init`, so HFRKit already holds the app's string: this fails if the launch
    /// stops calling `ForumUserAgent.install()`.
    @Test func theAppHandsItsUserAgentToHFRKitAtLaunch() {
        #expect(UserAgent.current == ForumUserAgent.current())
    }
}
