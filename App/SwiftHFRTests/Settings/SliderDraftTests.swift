// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRStorage
@testable import SwiftHFR
import Testing

/// #1211: a drag saves once, on release; a change outside a drag (VoiceOver) saves each step.
@MainActor
struct SliderDraftTests {
    @Test func aDragWritesTheStoreOnceOnRelease() {
        let store = CountingStore()
        let model = GeneralSettingsModel(store: store)
        var draft = SliderDraft<Double>()
        // The same two calls `TextSizeRow`'s slider binding and `onEditingChanged` make (#1026: the Legacy theme's brightness
        // slider, this test's first subject, left with it).
        func move(_ value: Double) { draft.move(to: value) { model.textSizePercent = Int($0.rounded()) } }
        func editing(_ isOn: Bool) { draft.editingChanged(isOn) { model.textSizePercent = Int($0.rounded()) } }

        editing(true)
        for tick in 1...39 { move(80 + Double(tick)) }
        move(120)
        #expect(store.writes == 0)
        #expect(draft.shown(saved: Double(model.textSizePercent)) == 120)
        #expect(model.textSizePercent == 100)

        editing(false)
        #expect(store.writes == 1)
        #expect(model.textSizePercent == 120)
        #expect(draft.shown(saved: Double(model.textSizePercent)) == 120)
    }

    @Test func aTapWithoutMovementSavesNothing() {
        var draft = SliderDraft<Double>()
        var saved: [Double] = []
        draft.editingChanged(true) { saved.append($0) }
        draft.editingChanged(false) { saved.append($0) }
        #expect(saved.isEmpty)
    }

    @Test func eachStepOutsideADragIsSavedAtOnce() {
        var draft = SliderDraft<Int>()
        var saved: [Int] = []
        draft.move(to: 101) { saved.append($0) }
        draft.move(to: 102) { saved.append($0) }
        #expect(saved == [101, 102])
        #expect(draft.draft == nil)
    }
}

/// Counts the writes a model makes.
private final class CountingStore: SettingsStore, @unchecked Sendable {
    private let base = InMemorySettingsStore()
    private(set) var writes = 0
    func rawValue(forKey key: String) -> SettingRawValue? { base.rawValue(forKey: key) }
    func setRawValue(_ value: SettingRawValue, forKey key: String) { writes += 1; base.setRawValue(value, forKey: key) }
    func removeValue(forKey key: String) { writes += 1; base.removeValue(forKey: key) }
}
