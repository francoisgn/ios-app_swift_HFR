import SwiftUI

/// Wires a root to what its window's scene keeps of the reading (LOT-145): `ReadingResumeModel` decides, this stores and shows.
struct ReadingResumeFlow: ViewModifier {
    let model: ReadingResumeModel
    let notifications: MPNotificationRouter
    /// Kept by `RootView` across session generations: a root of this window has been on screen.
    @Binding var isSettled: Bool
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            // A view of its own: each write of the scene's storage updates it alone, never the root.
            .background {
                if model.owner != nil { ReadingResumeKeeper(model: model, notifications: notifications) }
            }
            .overlay(alignment: .bottom) { ReadingResumeNotice(model: model) }
            .onChange(of: scenePhase, initial: true) { _, phase in
                if phase == .active { isSettled = true }
            }
    }
}

/// Reads the scene's saved reading once the window is active, then keeps it up to date.
///
/// Written at each change, not when the app leaves the screen: iOS tells an app it ends in the background nothing. `SceneStorage`
/// is per window, saved by the system, and dropped with the window or when the member force-quits the app.
private struct ReadingResumeKeeper: View {
    let model: ReadingResumeModel
    let notifications: MPNotificationRouter
    @SceneStorage("readingResume") private var saved: Data?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .onChange(of: scenePhase, initial: true) { _, phase in
                guard phase == .active else { return }
                model.windowDidBecomeActive(saved: saved, notificationIsPending: notifications.pending != nil)
            }
            .onChange(of: model.record, initial: true) { _, record in keep(record) }
            .onChange(of: model.step) { model.stepDidChange() }
    }

    private func keep(_ record: ReadingResumeModel.Record) {
        guard case .reading(let point) = record else { return }
        // A window torn down in the background shows nothing any more: that is not the member closing the topic.
        if point == nil, scenePhase == .background { return }
        let data = point?.encoded()
        if data != saved { saved = data }
    }
}

/// « Le sujet que tu lisais n’a pas pu être rouvert. », over the start screen. Its time starts once the app lock no longer covers it.
private struct ReadingResumeNotice: View {
    let model: ReadingResumeModel
    @Environment(AppLockModel.self) private var appLock: AppLockModel?

    /// The message on screen and readable, by its count; nil otherwise.
    private var readable: Int? {
        model.notice.text == nil || appLock?.isCovered == true ? nil : model.notice.serial
    }

    var body: some View {
        ZStack {
            if let text = model.notice.text {
                ToastCapsule(text: text) { model.clearNotice() }
                    .padding(.horizontal, 16)
                    // Above the tab bar.
                    .padding(.bottom, 64)
            }
        }
        .onChange(of: readable, initial: true) { _, serial in
            guard serial != nil, let text = model.notice.text else { return }
            AccessibilityNotification.Announcement(text).post()
            model.noticeDidShow()
        }
    }
}
