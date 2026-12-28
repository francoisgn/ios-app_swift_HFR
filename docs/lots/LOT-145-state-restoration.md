# LOT-145 — State restoration

- **Module:** App, and two small types in HFRStorage
- **Difficulty / model:** medium (Opus → Fable)
- **Issue:** [#200](https://github.com/francoisgn/ios-app_swift_HFR/issues/200) (ezzz/HFRnow#235) · implements [FEAT-015](../features/FEAT-015.md), proposed by Bybifok ([`moust4ki`](https://github.com/moust4ki))
- **Depends on:** LOT-082, LOT-083, LOT-090 (done)

**Decided** (operator, 2026-12-25, [#200](https://github.com/francoisgn/ios-app_swift_HFR/issues/200)): private conversations are never reopened at launch; the topic reopens in Favoris, whatever tab it was read in (the original tab belongs to the rest of the issue); after a force quit the app starts normally; a topic read signed out also comes back, until someone signs in.

This spec covers the **first PR** (operator, 2026-12-25): the topic, its page and the message being read, once iOS ended the app in the background. The behaviour is in the feature spec; this file has the choices.

## Legacy
None: legacy keeps the selected tab in a static variable and the scroll position in memory (GAP-013, GAP-185). Nothing is ported.

## What is kept, and where

| Value | Where | Content |
|---|---|---|
| `ReadingResumePoint` | the window's `SceneStorage`, key `readingResume`, JSON | owner token, category, topic number, page, message number |
| `ReadingOwnerStore` | `UserDefaults`, key `reading_resume_owner` | `<token> <account key>` |

**`SceneStorage`, not a store of ours.** It is per window, so two windows cannot read or overwrite each other's value, and the system deletes it exactly when it should: « If the Scene is explicitly destroyed (e.g. the switcher snapshot is destroyed on iPadOS […]), the data is also destroyed » ([SceneStorage](https://developer.apple.com/documentation/swiftui/scenestorage)); « the system automatically deletes its preserved state when the user force quits the app » and « if the app crashes at launch time » ([Restoring your app's state](https://developer.apple.com/documentation/uikit/restoring-your-app-s-state)). So **after a force quit the app starts normally**; that is the system's rule, not code here. Its cost: the app can neither list nor clear the storage of a window that is closed, hence the owner token below.

**Not the reading-position store.** `ReadingPositionStore` (LOT-090) answers another question: the furthest message per topic, forward only, for an account, mirrored to iCloud. It does not say which topic was open, a member who scrolled back would land too far, and a visitor has none. ezzz/HFRnow#1950 removed its recorder there because nothing read the file; here the experimental « MP multiples → dark topic » reads it. This lot neither uses nor extends it, and everything it writes is read at the next launch.

**When.** At each change: a topic opened or left, a page shown, and the message the page reports when scrolling pauses (500 ms, `reader.js`). iOS gives no callback when it ends a suspended app, so nothing waits for one. A scroll followed by a home swipe within half a second keeps the message before it. When SwiftUI writes the value to disk is the system's (« no guarantees as to when and how often »): to check on a device.

**Tolerant reading.** Data that cannot be decoded, a page below 1, an unknown category: no reading, a normal start. A message number out of range costs the message only. New fields must be optional (`ReadingResumePointTests.theFirstVersionsBytesStayReadable` holds the first format).

**Private messages: never kept.** Apple says not to use `SceneStorage` with sensitive data, and which conversation a member was reading is that. The app lock covers the screen, not the storage. With a private conversation on top, nothing is kept, not even the topic under it; a public topic opened from a conversation is kept. Nothing here is logged.

## Whose reading
Each value carries an opaque token. `RootView` asks `ReadingOwnerStore` for the token at each session generation; the store replaces it whenever the current account is not the one it was made for. A value under another token is dropped.

- Sign-out, account change, erase of the account's data (which removes the account first, LOT-157): another token, so every window's value is void, closed windows included. Signing in to the same account again does not bring it back. The previous account's key is overwritten.
- The same while the app was closed (an account another device removed, LOT-173): seen at the next launch, before anything opens. Limit: an account removed and added again elsewhere between two launches is the same account.
- A visitor is an owner too: signed-out reading comes back until someone signs in.
- An expired session keeps its account, hence its reading. The topic loads as the session can; a login wall is « no longer loads » below, and the lists say the session expired as they do today.
- An account store that cannot be read (device locked) has no owner: nothing is kept, brought back or voided. When « Réessayer » reads it, the root built then brings the reading back.

## Order at launch
1. The legacy import, iCloud and the accounts are read first (`RootView` builds no root before).
2. The root is built on the start screen (« Écran de démarrage »).
3. Once the window is **active**, never in the background: a pending notification wins and the reading is dropped; else the reading opens. Both orders of the two handlers give the same result, and a notification that comes while the topic still loads takes its place.
4. Only the window's first root on screen with an owner does this: one rebuilt by a sign-in or a sign-out brings nothing back.

**Links.** No link opens the app today (no URL scheme, no associated domain, no `onOpenURL`). The lot that adds one (FEAT-020) calls `ReadingResumeModel.notificationWillOpen()`, as the notification does.

**App lock.** The topic loads under the cover, as the lists do (LOT-173: the lock is UI only). The « could not be reopened » message starts its 4 s once uncovered.

## Where it opens
In **Favoris**, whatever tab it was read in: it is the one tab with a list under a topic without anything else to restore. Catégories would show « Choisis un forum » behind Back, since the forum list is a later PR. In a collapsed split no row is tapped, so the tab pushes the reader itself (`preferredCompactColumn`, as Messages does) and closes the topic when SwiftUI sets the column back. What is kept does not depend on that: once the reader of a topic brought back leaves the screen, with no composer of its own open, nothing is kept. Limit: a picture opened full screen from « Filtrer les posts » may count as leaving, until it is closed.

The selection has no title and no row: the title comes from the page, « Filtrer les posts » starts from the page on screen, and the list highlights nothing.

What counts as « being read »: the reader of the destination on screen, or the last one its links pushed. A topic left open behind another tab does not count, nor do the readers of À propos.

## Landing
The page is asked for by number (`forum2.php?cat&post&page`), then the reader lands on the message, or on the first one after it on that page, else at the page's top. No `numreponse=` request: what HFR answers for a deleted message is not captured. No « Nouveau » line is drawn: it belongs to a flag. A page past the end becomes the last one (`R24`).

**Read flag.** The reader sends the request any opening sends, once, with the session, and that marks the topic read (E25, `R21`). Accepted: the member had this very page open, and « Actualiser » does the same. If messages were posted on that page meanwhile, the flag may move past them although the reader lands above them, as after a refresh.

## A topic that does not load

| Answer | Result |
|---|---|
| 404 (`R92`), 410, HFR's notice instead of messages, a login wall, a page that is no topic page | the topic is closed, the start screen shows, with the message; nothing is kept |
| no connection, timeout, maintenance, any other status | the reader's own failure screen with « Réessayer »; the reading stays kept until the topic is left |

No loop: while the topic loads nothing is kept, so one that ended the app is not tried again. The price: an app ended during that load starts normally next time. If the member went to another tab meanwhile, a failure does not move them.

## Code
`Root/ReadingResumeModel.swift` (the rules), `Root/ReadingResumeFlow.swift` (storage and message), `Root/RootModel+Reading.swift` (the reader on screen), `TopicReaderModel.topReadingPlace`, `NavigationModel.resume(_:)`, `HFRStorage/ReadingResume/`.

## Fixtures
None needed; `R92`, `R24`, `R21` are cited.

## To check on a device
- The value survives an app ended by iOS in the background (Xcode's « Stop » after a trip to the home screen), and not a force quit.
- iPhone: the reader is pushed over Favoris; Back shows the list, and the next launch does not reopen the topic.
- A reply written full screen over a topic brought back: the topic is still the one kept.
- iPad and Duo unfolded: the topic is in the detail column. Two windows on two topics each find their own.
- A tap on a notification that launches the app opens the conversation, not the topic.

## Left for later PRs
The forum and its list, the original tab, the sidebar mode, restoring several windows as a feature.
