# FEAT-015 — State restoration

- **Issue:** [#159](https://github.com/ezzz/HFRnow/issues/159) · **Proposed by:** Bybifok ([`moust4ki`](https://github.com/moust4ki), credit kept, see [CREDITS.md](../../CREDITS.md))
- **Lots:** [LOT-090](../lots/LOT-090-reading-position-store.md) (position store), [LOT-172](../lots/LOT-172-icloud-kvs-sync.md) (its iCloud copy), [LOT-145](../lots/LOT-145-state-restoration.md) ([#200](https://github.com/francoisgn/ios-app_swift_HFR/issues/200) here: this spec's behaviour, in several PRs)

## What and why
As a member, I want the app to reopen where I was, so that iOS ending it in the background never costs me my place. iPad readers reported it most ([user feedback](../research/user-feedback-p450-510.md), p. 507-509).

## Screens and states
Delivered by the first PR of LOT-145 (operator, 2026-12-25): **the topic, its page and the message being read**.

- iOS ended the app in the background: the next launch opens that topic, in the Favoris tab, on the same page, with the same message at the top. Back shows Favoris.
- The topic no longer exists, or needs a login the session lacks: the normal start screen, with « Le sujet que tu lisais n’a pas pu être rouvert. »
- No connection, or HFR down: the topic's own reader says so, with « Réessayer »; the next launch tries again until the topic is left.
- The member force-quit the app: normal start screen.
- A notification that opens the app wins.
- After a sign-out, a change of account or an erase of the account's data: nothing comes back.
- A private conversation is never brought back.
- Each window has its own reading.

Already handled elsewhere: iOS emptying only the web page (`ReaderWebController.contentProcessTerminated`), and the Duo or an iPad window changing size class (LOT-147).

Left for later PRs of LOT-145: the forum and its list, the tab the topic was read in, the sidebar mode, the check of several iPad windows after a relaunch.

## HFR facts
None new. Opening a topic page with the session moves its read flag (HFR-PROTOCOL §7, E25); a deleted topic answers 404 (`R92`).

## Edge cases
In the lot spec, with the reason of each choice.

## Engine lots needed
None for this part.

## Legacy settings kept
« Écran de démarrage » (`HFRswiftStartupScreen`): it applies whenever nothing is brought back.
