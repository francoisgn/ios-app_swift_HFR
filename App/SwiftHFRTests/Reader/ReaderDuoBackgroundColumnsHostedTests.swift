@testable import SwiftHFR
import SwiftUI
import Testing
import UIKit

/// #1200: on the iPhone Duo's inner screen in portrait, a trip to the background brought the list column back over the topic and its
/// docked composer. While the app is away iOS lays it out again for the app-switcher snapshots, in other sizes (#1404). In the
/// suite of the Duo's columns, which the iOS 26 smoke job runs.
extension ReaderDuoKeyboardColumnsHostedTests {
    /// What the window goes through between the two portrait layouts; `late`: portrait comes back only once the window is active.
    enum Trip: String, CaseIterable, Sendable {
        case none, landscape, cover, landscapeThenCover, landscapeLate, coverLate

        var layouts: [ReaderDuoDockedComposerHostedTests.Layout] {
            switch self {
            case .none: []
            case .landscape, .landscapeLate: [.innerLandscape]
            case .cover, .coverLate: [.cover]
            case .landscapeThenCover: [.innerLandscape, .cover]
            }
        }

        var isLate: Bool { self == .landscapeLate || self == .coverLate }
    }

    /// MEASUREMENT (#1200): every trip, without a fix and with each candidate.
    @Test(
        .enabled { await TestDevice.isPhone }, arguments: Trip.allCases,
        ["", "shape", "classes", "shape classes", "visibility", "shape classes visibility"]
    )
    func measureTheTripToTheBackground(trip: Trip, fixes: String) async throws {
        let phase = DuoWindowPhase()
        phase.fixes = Set(fixes.split(separator: " ").map(String.init))
        let hosted = try await DuoComposerHost.open(layout: .innerPortrait, tab: .favorites, phase: phase)
        defer { hosted.window.isHidden = true }
        let what = "\(trip.rawValue) [\(fixes)]"
        await hosted.reader.requestReply()
        _ = try await hosted.settledCard()
        await Self.pause(hosted.window)
        let before = Self.state(hosted)
        print("[1200] \(what): before \(before)")
        phase.value = .inactive
        await Self.pause(hosted.window, frames: 3)
        phase.value = .background
        await Self.pause(hosted.window)
        for layout in trip.layouts {
            try hosted.layOut(as: layout)
            await Self.pause(hosted.window)
            print("[1200] \(what): \(layout) \(Self.state(hosted))")
        }
        if !trip.isLate {
            try hosted.layOut(as: .innerPortrait)
            await Self.pause(hosted.window)
            print("[1200] \(what): portrait, away \(Self.state(hosted))")
        }
        phase.value = .inactive
        await Self.pause(hosted.window, frames: 3)
        phase.value = .active
        await Self.pause(hosted.window)
        if trip.isLate {
            try hosted.layOut(as: .innerPortrait)
            await Self.pause(hosted.window)
        }
        await Self.pause(hosted.window)
        let after = Self.state(hosted)
        print("[1200] \(what): after \(after) \(after == before ? "SAME" : "CHANGED")")
        #expect(after == before, "\(what): \(before) -> \(after)")
    }

    private static func state(_ hosted: DuoComposerHost) -> String {
        let columns = DuoComposerHost.split(in: hosted.window).map { "\(DuoComposerHost.columns($0)) collapsed \($0.isCollapsed)" }
        return "\(columns ?? "no split"), composer \(hosted.reader.suspendsPageInteractions)"
    }

    /// Lays out for `frames` of 50 ms, what a change starts and its animation.
    private static func pause(_ window: UIWindow, frames: Int = 14) async {
        for _ in 0..<frames {
            window.layoutIfNeeded()
            try? await Task.sleep(for: .milliseconds(50))
        }
    }
}
