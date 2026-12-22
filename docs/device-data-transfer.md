# Moving a user's data to the app's new identity (operator's iPhone)

The app has one identity, `com.francois-g.hfrbeta` (« HFR β », team `6CG7VUW5Q9`; [ADR 0018](adr/0018-one-app-identity.md)). The build the
operator used until then was installed from Xcode under `hfrplus.red.super.testfgu`. iOS gives each bundle id its own
container, so the new app starts empty: `tooling/device-data/transfer-app-data.sh` copies the data across.

The in-app import (`LegacyImportServices`) is a different thing: it runs over the app's own container and carries a
user's data across each upgrade of this app; it is kept.

## What moves, what does not

| Moves | Does not move |
|---|---|
| `Library/Application Support` (drafts, favourites, positions, smiley history, upload history, notification ledger…), `Library/Preferences` (renamed to the new bundle id), `Documents` | the Keychain (session, credentials): log in again, and the delete links of past image uploads are lost (the upload history moves, its delete actions no longer work); everything else in the container: caches, cookies and web view data, launch snapshots, scene state, `SystemData`, `tmp` |

## Steps (on the Mac, iPhone connected and unlocked)

1. Install the new app from Xcode: open `App/SwiftHFR.xcodeproj` on an up-to-date `dev-swift`, scheme `SwiftHFR Beta`
   (the configuration TestFlight ships), destination the iPhone, Run (⌘R). It must be an Xcode install: iOS refuses writes to a TestFlight install's
   container. Then quit it on the iPhone.
2. Find the device id: `xcrun devicectl list devices`.
3. Dry run (reads only, prepares the files in a private folder outside the repository):

   ```sh
   tooling/device-data/transfer-app-data.sh --device <udid> \
     --from hfrplus.red.super.testfgu --to com.francois-g.hfrbeta \
     --work ~/agent-work/$(date +%F)-hfr-data-transfer/run1
   ```

4. Check the file list in `<work>/files-to-copy.txt`, then the same command with `--apply` and a new `--work` folder
   (`run2`). The script first saves the new app's current container to `<work>/before-…`, then writes.
5. Open « HFR β » on the iPhone, log in, check drafts, favourites and reading positions.
6. Install HFR β from TestFlight: it replaces the Xcode install (same bundle id and team) and keeps its container. Do it
   after the transfer, not before: `devicectl` cannot open the container of a TestFlight install.
7. Once checked, delete both work folders, `run1` and `run2`: each holds a full copy of personal data.

A backup of the old app's container taken on 2026-12-11 also exists on the operator's Mac (outside the repository).
