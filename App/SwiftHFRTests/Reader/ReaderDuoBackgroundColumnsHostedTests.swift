// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

@testable import SwiftHFR
import SwiftUI
import Testing
import UIKit

/// #1200: on the iPhone Duo's inner screen in portrait, a trip to the background brought the list column back over the topic and its
/// docked composer. Away, iOS lays the app out again for the app switcher, in the cover's compact width (#1404): the split
/// collapsed and wrote `.doubleColumn` over `.detailOnly`, and in portrait all along no rule undid it. The real roots go through
/// those layouts. In the suite of the Duo's columns, which the iOS 26 smoke job runs.
extension ReaderDuoKeyboardColumnsHostedTests {
    typealias DuoLayout = ReaderDuoDockedComposerHostedTests.Layout

    /// The composer over the topic: closed, or open on this text.
    enum Reply: Equatable, Sendable {
        case closed
        case open(String)
    }

    /// A window's layout, what its composer holds, and the layouts iOS gives it while it is away.
    struct Trip: Sendable, CustomTestStringConvertible {
        var layout = DuoLayout.innerPortrait
        var reply = Reply.open("Un brouillon en cours.")
        var away: [DuoLayout] = [.cover]

        var testDescription: String { "\(layout), \(reply), away in \(away)" }
    }

    @Test(.enabled { await TestDevice.isPhone }, arguments: [
        Trip(), Trip(reply: .open("")), Trip(reply: .closed),
        Trip(away: [.innerLandscape]), Trip(away: [.innerLandscape, .cover]), Trip(layout: .innerLandscape)
    ])
    func theScreenIsAsItWasAfterTheBackground(trip: Trip) async throws {
        let phase = DuoWindowPhase()
        let hosted = try await open(trip, phase: phase)
        defer { hosted.window.isHidden = true }
        let before = Self.columns(hosted)
        // In portrait the topic is alone; in landscape its list is beside it.
        try #require(before.contains("supplementary \(trip.layout == .innerLandscape)"), "\(before)")

        try await leave(hosted, phase: phase, layouts: trip.away + [trip.layout])
        let onTheWayBack = Self.columns(hosted)
        await comeBack(hosted, phase: phase)
        print("[1200] \(trip.testDescription): \(before) -> \(onTheWayBack) -> \(Self.columns(hosted))")
        // Before the window is active: the list is not seen closing on return.
        #expect(onTheWayBack == before, "on the way back")
        #expect(Self.columns(hosted) == before)
        #expect(Self.reply(hosted) == trip.reply)
    }

    /// A list column the member opened over the topic stays, and costs neither the composer nor its text.
    @Test(.enabled { await TestDevice.isPhone })
    func aListOpenedOnPurposeKeepsTheComposerAfterTheBackground() async throws {
        let phase = DuoWindowPhase()
        let trip = Trip()
        let hosted = try await open(trip, phase: phase)
        defer { hosted.window.isHidden = true }
        try #require(DuoComposerHost.split(in: hosted.window)).show(.supplementary)
        await Self.pause(hosted.window)
        let opened = Self.columns(hosted)
        try #require(opened.contains("supplementary true"), "\(opened)")

        try await leave(hosted, phase: phase, layouts: [.cover, .innerPortrait])
        await comeBack(hosted, phase: phase)
        #expect(Self.columns(hosted) == opened)
        #expect(Self.reply(hosted) == trip.reply)
    }

    /// A rotation made while away is applied, with no change of the geometry after the return: landscape shows the list again.
    @Test(.enabled { await TestDevice.isPhone })
    func aRotationMadeWhileAwayIsAppliedOnReturn() async throws {
        let phase = DuoWindowPhase()
        let trip = Trip()
        let hosted = try await open(trip, phase: phase)
        defer { hosted.window.isHidden = true }
        try await leave(hosted, phase: phase, layouts: [.cover, .innerLandscape])
        await comeBack(hosted, phase: phase)
        #expect(Self.columns(hosted).contains("supplementary true"), "\(Self.columns(hosted))")
        #expect(Self.reply(hosted) == trip.reply)
    }

    /// A fold made while away is applied on return: the cover screen's tab bar, the topic still open.
    @Test(.enabled { await TestDevice.isPhone })
    func aFoldMadeWhileAwayIsAppliedOnReturn() async throws {
        let phase = DuoWindowPhase()
        let hosted = try await open(Trip(reply: .closed), phase: phase)
        defer { hosted.window.isHidden = true }
        let tabBar = { DuoComposerHost.controllers(in: hosted.window).contains { $0 is UITabBarController } }
        try await leave(hosted, phase: phase, layouts: [.cover])
        #expect(!tabBar(), "the roots were swapped in the background")
        await comeBack(hosted, phase: phase)
        #expect(tabBar())
        #expect(hosted.navigation.selectedTopic.flatMap(hosted.navigation.reader(for:)) === hosted.reader)
    }
}

extension ReaderDuoKeyboardColumnsHostedTests {
    /// The topic open in the trip's layout, with its composer.
    private func open(_ trip: Trip, phase: DuoWindowPhase) async throws -> DuoComposerHost {
        let hosted = try await DuoComposerHost.open(layout: trip.layout, tab: .favorites, phase: phase)
        if case .open(let text) = trip.reply {
            if !text.isEmpty {
                let target = try #require(hosted.reader.replyTarget)
                try await hosted.drafts.save(text, for: target.draftContext, account: ComposerFixture.account)
            }
            await hosted.reader.requestReply()
            _ = try await hosted.settledCard()
        }
        await Self.pause(hosted.window)
        #expect(Self.reply(hosted) == trip.reply)
        return hosted
    }

    private func leave(_ hosted: DuoComposerHost, phase: DuoWindowPhase, layouts: [DuoLayout]) async throws {
        phase.value = .inactive
        phase.value = .background
        await Self.pause(hosted.window)
        for layout in layouts {
            try hosted.layOut(as: layout)
            await Self.pause(hosted.window)
        }
    }

    private func comeBack(_ hosted: DuoComposerHost, phase: DuoWindowPhase) async {
        phase.value = .inactive
        await Self.pause(hosted.window)
        phase.value = .active
        await Self.pause(hosted.window)
    }

    private static func columns(_ hosted: DuoComposerHost) -> String {
        DuoComposerHost.split(in: hosted.window).map { "\(DuoComposerHost.columns($0)) collapsed \($0.isCollapsed)" } ?? "no split"
    }

    /// The composer on screen and the text of its editor.
    private static func reply(_ hosted: DuoComposerHost) -> Reply {
        guard hosted.reader.suspendsPageInteractions else { return .closed }
        let editor = DuoComposerHost.views(in: hosted.window).compactMap { $0 as? UITextView }
            .first { $0.isEditable && $0.window != nil }
        return .open(editor?.text ?? "no editor")
    }

    /// Lays out for 700 ms: what a change starts, its animation included.
    private static func pause(_ window: UIWindow) async {
        for _ in 0..<14 {
            window.layoutIfNeeded()
            try? await Task.sleep(for: .milliseconds(50))
        }
    }
}
