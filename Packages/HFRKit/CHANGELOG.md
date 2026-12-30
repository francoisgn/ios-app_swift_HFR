# HFRKit core changelog

Changes to the versioned core of HFRKit ([ENGINE.md](ENGINE.md) §Scope), in the
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) format; versions follow [SemVer](https://semver.org/) as
ENGINE.md §Version defines it. Each entry: `- <sentence> (#PR, upstream)`, plus `— persisted format` when it changes
one. Theme, Settings and HFRStorage are local to each app and never appear here.

## [Unreleased]

### Added

- Tests only: captures of an own message's rewritten edit link and of its form on a topic without a sub-category
  (`R1174a`, `R1174b`), read by the parser and posting tests; no parser change (#1183, upstream).
- `AccountPageTransport(session:)`: the account session for page reads; an answer that says the session is gone closes the
  60 s window in which gated writes skip the session check (#820, upstream).
- The rewritten edit link of a topic without a sub-category (`/hfr/<forum>/editer-<post>-<numreponse>-<page>.htm`):
  `MessageActionsParser` keeps it, and `HFRURL.editLink(_:names:post:servedAt:)` tells whether an edit link of either
  shape names a message of the page's topic (#1176, upstream).
- Tests only: the captured edit form (`R1174b`) is loaded through the edit link read from its topic page (`R1174a`); no
  code change (#1236, upstream).
- `PostingFlow.loadEditForm(at:of:in:session:)`: an edit form, refused unless its own `cat`, `post` and `numreponse`
  name the expected message (#1176, upstream).
- `HFREndpoint.servedPage(of:)`: the canonical page a list row carries (lists read logged out, search results), to hand to
  `topicPage(topic:page:servedAt:)`, so a page asked from that row is one request instead of `forum2.php` and its
  redirects (#1246, upstream).
- `MessageContent.quotes`: the quote blocks of the content, filled by `MessageContentNormalizer`. A message is now parsed
  once: its quotes and its embeds are read on the normalizer's output tree, not by parsing `MessageContent.html` again. An
  app that calls `MessageQuoteAnalyzer` on that HTML can read this field instead; a content it builds itself has none
  unless it passes them. A content encoded before the field decodes with no quotes (#1235, upstream).
- `PostsPerPageFlow` and `ProfileEditPageParser.postsPerPage(_:)`: the account's posts per page (`topicpp`, profile
  page 3), for the page counts of `RESTFlagBucketClient`; nil when unknown, then `PostsPerPageFlow.whenUnknown` (40).
  `EditProfilePage` gains `display`, which an exhaustive `switch` must handle (#500, upstream).
- `MPStorageMerge.rebase(_:from:onto:stamp:)`: moves local edits to a document that does not come from the one they were
  made on, another storage thread's (#1203, upstream).
- `MPStorageItem.saysNothingNew(since:)`: whether an item met in another document is covered by its removal here. A
  protocol requirement with a default (the same content) (#1203, upstream).

### Changed

- Licence headers say what each Swift file takes from the legacy app: the copyright line names the legacy authors in
  `CREDITS.md` only where legacy code, tables or strings are reused, even adapted; a file that rewrites legacy logic says
  so in a note under the default line; no code change (#1207, #1209, upstream).
- `URLSessionTransport` sends every request through its one `URLSession`: a request that must not follow a redirect
  (every write) refuses it with a delegate of its own task instead of going through a second session, so it can reuse
  the connection or the TLS session of the read before it. Redirect, host and cookie rules are unchanged
  (#1227, upstream).
- Tests only: captures of HFR's preview of six quotes of three kinds one inside the other, with its BBCode source, and of the
  forms of an author quote (`R955a`-`R955c`); no parser or renderer change (#1239, upstream).
- Tests only: `BBCodeRenderer` against HFR's preview of six nested quotes of mixed kinds, and the quote engine on two
  unbalanced quote prefills (#1244, upstream).
- `MPStorageSyncCopy.init` takes `basePost`, with no default value: an app adapter that does not store it no longer
  compiles, since the removals made on other devices would then never reach this one. Store and give back the field;
  `MPStorageSyncCopy()` still makes an empty copy (#1203, upstream) — persisted format: the field is optional, a copy
  saved before decodes unchanged.
- Tests only: the favourites differential test compares the `defaut`-theme list R73b (26 poll rows) instead of parking
  it; the one difference from legacy, whose favourites parser finds a poll only on the `images_forum/1` icon, is asserted
  (LOT-024 D11). The parser's comment names both legacy rules. No behaviour change (#1243, upstream).
- Tests only: the private message list past its last page (`R96a`) and after a delete (`R95j`) is checked to be an empty
  page, not a failure; the `PrivateMessageListParser` doc no longer calls that page uncaptured (#1245, upstream).

### Fixed

- Any answer that says the account's session is gone now closes the 60 s window in which gated writes skip the session
  check: before, only the answers to writes and to the composer and alert forms did, and never the stale-session page. The
  topic search, the forms and the MPStorage reads do it themselves; an app must wrap its own reads in the new
  `AccountPageTransport`, for example `PageFetcher(session: AccountPageTransport(session: session))`, never a probe nor
  a cookie-less transport. A valid check that replaces one held for another `md_user` is now recorded, which saves the
  next write a check. No source break (#820, upstream).
- `MPStorageSync`: a new or another storage thread is no longer merged against the old thread's document, which removed
  from the device every blocked pseudo, bookmark and flag the new thread lacked. `MPStorageSyncCopy.basePost` names the
  thread the base was read from; with another thread, or none recorded, the new `MPStorageMerge.rebase` moves the local
  edits: both sides' items are kept, and what was removed here stays removed (#1203, upstream).
- `TopicPageMetadataParser` (and `TopicPageParser`): when `pageURL` names a message (`numreponse=M`), `currentPage` is the
  pager's bold page (the highest number + 1 when none is bold, 1 without a pager), no longer the URL's: HFR serves a private conversation in place, so a link to a
  message of a later page showed page 1 as current (#1224, upstream).
- `MPStorageMerge.rebase`: a conversation's read position not moved on this device no longer goes back to an earlier one
  held by the other thread; the further one is kept (#1217, upstream).
- `QuoteSelectionFormatter`: an excerpt that shows brackets (a line of a `[fixed]` or code block) is found, so the
  whole prefill no longer stays; in `[code]` and `[cpp]`, the usual inline, link, colour, spoiler and quote tags stay
  tags. Quote blocks are read in one pass, so unclosed openings in a message no longer freeze the caller (#1262,
  upstream).
- The MPStorage search no longer opens another member's message that has the storage subject, which marked it read:
  `MPStorageTransport` fetches only a row that names the storage recipient as its sole interlocutor, or whose only message
  is the account's own. Source break: `MPStoragePageParser.findThread` takes `account`, with no default value, and leaves
  the other rows out of `candidates`. A direct caller passes the account's `md_user`, or nil on purpose: only the rows that
  name `recipient` (new, `MultiMP` by default) are then candidates. `MPStorageTransport` keeps its API (#1256, upstream).
- `MPStorageMerge` without a base keeps the items the app cannot read from both sides (#1203, upstream).
- `MPStorageSync` and `MPStorageTransport`: a message with the storage subject that the account sent to another member
  is no longer taken for its storage thread, which blocked the sync or wrote the account's lists where that member reads
  them. A thread is used only when its MP list row or its edit form names the storage recipient alone; a device that
  remembers the wrong thread leaves it and moves its items to the right one. A remembered thread that nothing proves nor
  disproves is kept and read, not written to: `sync` then throws and keeps the edits. If the storage recipient were
  renamed, its threads would no longer be found. `sync` walks the MP list at most once a day after a search that found
  nothing, unless `searchesAgain` (new, false by default) is true: pass it when the member asks. No thread is created
  beside a message of the account left out of the search. Source breaks:
  `MPStorageSyncCopy.init` takes `confirmedPost`, with no default value (store and give back the field, as `basePost`),
  and `MPStorageTransportError` has new cases, `otherRecipient`, `recipientNotProven` and `unprovenDocument`; `detect`
  and `sync` can throw the second. New: `MPStorageSyncCopy.lastMiss` (nil by default: store
  and give it back too, by its raw value), `MPStorageRemote.searchThread` (with a default), `MPStorageSearchResult`,
  `HopFormLayout.recipients`, `MPStorageThreadSearch.namingRecipient`, `MPStorageSnapshot.namesRecipient` (#1263,
  upstream) — persisted format: the fields are optional, a copy saved before decodes unchanged.
- `MPStorageSync`: a storage document without a `0.1` entry no longer replaces a device copy that has one, which emptied
  the device while `sync` answered `.synced`. `sync` and `create` now throw `transport(.document(.noWritableEntry))`, as
  they did with an edit waiting; `detect` still answers `.found`, keeps the copy's items and does not move `lastSync`. The
  copy then forgets its `basePost`: the next document of that thread with a `0.1` entry is united with the device's, as
  another thread's is, so a removal made elsewhere meanwhile comes back (#1228, upstream).

## [1.0.1] - 2026-12-25

### Changed

- `AQWriteLimit` counts on a `ContinuousClock` instead of the system's uptime, an API that Apple wants declared in the
  privacy manifest; its window now also runs while the device sleeps (#1124, upstream).
- An SPDX licence line and a copyright line at the top of every Swift file; no code change (#1175, upstream).
- Tests only: the cancellation test's request limit and the BBCode scan test's measure (the thread's CPU time) no
  longer depend on how loaded a small runner is (#1152, upstream).

## [1.0.0] - 2026-12-21

### Added

- `UserAgent`: one stable `User-Agent`, handed over by the app at launch, sent on every forum request by
  `URLSessionTransport`, `AnonymousTransport` and the session configuration (#1062, upstream).
- `AQWriteLimit`: at most two AQ writes, creations and additions alike, in any 90 s window, so a device stays one
  short of the AQ service's anti-flood ban; `AQClient.init` takes it (`writeLimit:`, default `.shared`) and refuses a
  write over it with the new case `AQCreateError.tooSoon(retryAfter:)`, which an exhaustive `switch` must handle
  (#1068, upstream).
- `AQFeedItem.reportCount` (« signalée N fois »), read by `AQFeedParser`; `AQClient.isConfirmed(_:)`,
  `confirmedReportCount` and `newCount(in:since:confirmedOnly:)` (#1070, upstream) — persisted format: the new field
  is optional, an item saved before decodes unchanged.
- Capture `T1071a`, an AQ feed with alerts reported twice or more, and its parser tests (#1075, upstream).

## [0.9.0] - 2026-12-11

The core at `fork-base` (`b1655a1`), the commit both HFR β and Super HFR+ start from. No entry: the history before it
is the lots of [docs/LOTS.md](../../docs/LOTS.md).
