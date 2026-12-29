// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRStorage
import SwiftUI

/// Root screen: the root navigation (tab bar or sidebar), built on the current account's session (LOT-081, LOT-170).
///
/// Shown once the stored accounts are read, so the first load is not made logged out and then redone. The navigation is
/// rebuilt from scratch whenever the current session becomes another object (`currentSessionGeneration`): lists and
/// flags of the previous account never stay on screen.
struct RootView: View {
    @Environment(AccountsModel.self) private var accounts
    @Environment(LegacyImportModel.self) private var legacyImport
    @Environment(\.avatarRefresh) private var avatarRefresh
    @Environment(\.sharedPrivateMessageCounts) private var messageCounts
    /// Only one window presents the import summary (LOT-146).
    private let summaryGate = SceneGate(key: "legacyImportSummary")
    @State private var built: Built?
    /// Where the user was: a new session generation rebuilds the navigation but keeps the tab or destination (legacy keeps it,
    /// `MainWindow.swift:1276-1278`). Nil until the first creation, which applies the start-screen setting.
    @State private var lastDestination: SidebarDestination?
    /// A root of this window, with an owner, has been on screen: the ones after it bring no reading back (LOT-145).
    @State private var readingIsSettled = false

    /// The navigation shown, built for one session generation.
    private struct Built {
        let generation: Int
        let environment: AppEnvironment
        /// Whose reading its window keeps (`readingOwner(of:settings:)`).
        let readingOwner: String?
    }

    /// What the root screen shows.
    enum Content: Equatable {
        case navigation
        /// The launch import runs before the accounts are read (LOT-158); the worker of #754.
        case importProgress
        case loading
    }

    static func content(hasNavigation: Bool, importIsRunning: Bool) -> Content {
        if hasNavigation { return .navigation }
        return importIsRunning ? .importProgress : .loading
    }

    var body: some View {
        Group {
            switch Self.content(hasNavigation: built != nil, importIsRunning: legacyImport.isRunning) {
            case .navigation:
                if let built {
                    RootNavigationView(
                        environment: built.environment, lastDestination: $lastDestination, readingOwner: built.readingOwner,
                        readingIsSettled: $readingIsSettled
                    )
                        .environment(\.memberAvatars, built.environment.memberAvatars)
                        .id(built.generation)
                }
            case .importProgress:
                LegacyImportProgressView()
            case .loading:
                ProgressView()
            }
        }
        .onChange(of: buildKey, initial: true) { rebuild() }
        // What the legacy import took over, shown once it did something or failed (LOT-158).
        .onChange(of: summaryGate.scenePhase, initial: true) { summaryGate.refresh() }
        .onChange(of: summaryGate.owner) { summaryGate.refresh() }
        .onDisappear { summaryGate.release() }
        .sheet(item: Binding(
            get: { summaryGate.isOpen ? legacyImport.summary : nil }, set: { if summaryGate.isOpen { legacyImport.summary = $0 } }
        )) { summary in
            LegacyImportSummaryView(opened: summary, model: legacyImport) {
                Task {
                    if await legacyImport.retry(currentAccount: accounts.current?.id) { await accounts.readStoreAgain() }
                }
            }
        }
    }

    /// Changes when the navigation must be built again.
    private var buildKey: [Int] {
        accounts.hasRestored ? [accounts.currentSessionGeneration] : []
    }

    private func rebuild() {
        guard accounts.hasRestored else { return }
        let generation = accounts.currentSessionGeneration
        built = Built(
            generation: generation,
            environment: AppEnvironment.current(
                of: accounts, avatarRefresh: avatarRefresh, privateMessageCount: messageCounts?.count(forGeneration: generation)
            ),
            readingOwner: Self.readingOwner(of: accounts)
        )
    }

    /// Whose reading this window keeps and may bring back (LOT-145). Asked at each session generation, so a sign-out or another
    /// account voids what every window saved. None while the account store cannot be read: nobody signed out, so nothing is voided.
    static func readingOwner(of accounts: AccountsModel, settings: any SettingsStore = UserDefaultsSettingsStore()) -> String? {
        #if DEBUG
        if CaptureMode.isActive { return nil }
        #endif
        if accounts.current == nil, accounts.storeProblem != nil { return nil }
        return ReadingOwnerStore(settings: settings).token(for: accounts.current?.id)
    }
}

#Preview {
    let accounts = AccountsModel.preview()
    RootView()
        .environment(accounts)
        .environment(AccountDeletionModel(accounts: accounts, eraser: .inMemory()))
        .environment(LegacyImportModel.preview())
        .environment(AppLockModel.preview())
        // As `SwiftHFRApp`: the navigation appears once the (empty) preview store is read.
        .task { await accounts.restore() }
}
