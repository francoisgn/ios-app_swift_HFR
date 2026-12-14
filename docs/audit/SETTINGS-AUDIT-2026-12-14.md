# Settings audit: legacy's Réglages vs HFR β (2026-12-14)

Issue [#1031](https://github.com/francoisgn/ios-app_swift_HFR/issues/1031) (operator's plan, step B7). Question: which settings does HFR β have that the legacy app does not, and which of them should it keep? Under [ADR 0017](../adr/0017-app-identity-and-direction.md) HFR β is its own modern app: the legacy app stays the oracle of the engine (parsing, protocol, flows), not of the UI.

Every proposal below is a proposal: the operator decides. Nothing in the app is changed by this audit.

## Sources and method

| | Reading |
|---|---|
| Legacy | `legacy/duo-inner-cover` @ `87fe0d1c` (AGENTS.md §2), read with `git show` / `git grep` without a checkout. The live screen is `HFRswift/Swift/AppSettingsView.swift` (SwiftUI, « migrated from InAppSettings »); the older ObjC screen is `PlusSettingsViewController` over `SuperHFRplus/InAppSettings.bundle/*.plist`. Both are inventoried. |
| HFR β | `fork-base` (`b1655a1`, ezzz `dev-swift` @ 2026-12-11) for the base list, and `origin/dev-swift` @ `e68b27a` (6 commits later, docs/CI/identity only): `git diff fork-base origin/dev-swift` touches no file under `App/` or `Packages/`, so every `file:line` below holds at both. Sources: the catalogue `Packages/HFRKit/Sources/HFRStorage/Settings/SettingKey.swift` (+ `SettingKey+Seasons.swift`) and the Réglages views under `App/SwiftHFR/Settings/`, `Notifications/`, `MPStorage/`, `Experimental/`. |
| In flight, not merged | [#1038](https://github.com/francoisgn/ios-app_swift_HFR/pull/1038) (#1034): adds `composer.opensFullScreen` (« Ouvrir en plein écran par défaut », new section « Rédaction ») and retires `experimental.modernComposer`. [#1040](https://github.com/francoisgn/ios-app_swift_HFR/pull/1040) (#1026): removes the Legacy theme and its settings (accent hue, dark style and brightness sliders, the « Legacy » section, `season.legacyRestored`, `season.<family>.<year>.autoSwitched`). Read from their diffs; not part of the counts of the two inventories unless said. |

A « setting » is a value the member can choose (a Réglages row, a picker inside a feature, a list the member edits) or a persisted key that carries such a choice. Lists and stores the member edits (super-favourites, collapsed sections, smiley favourites, upload history) and internal state (one-time notices, last-run and migration markers) are counted too, and sit in part (a) or in the table, so that the acceptance criterion holds: every setting of HFR β is either in legacy (cited) or in the table.

## 1. Legacy inventory @ `87fe0d1c`

`AS` = `HFRswift/Swift/AppSettingsView.swift`, `CM` = `HFRswift/Swift/Common.swift`, `IASK` = `SuperHFRplus/InAppSettings.bundle/Root.inApp.plist`, `TS` = `…/ThemeSettings.plist`, `ADV` = `…/Advanced.plist` (`IASK`, `TS`, `ADV` line numbers are those of the `<key>Key</key>` value).

### 1.1 The live screen (`AppSettingsView`)

| Id | Section › label | Key | Default | Citation |
|---|---|---|---|---|
| L1 | Général › Écran de démarrage | `HFRswiftStartupScreen` | `tab:favorites` | AS:88, 377; CM:32-37 |
| L2 | Général › Favoris (« Drapeaux & Favoris » / « Favoris uniquement ») | `vos_sujets` | `"0"` | AS:89, 383, 129-132 |
| L3 | Général › Favoris triés par catégories | `sujets_avec_cat` | true | AS:90, 389 |
| L4 | Général › Actualisation automatique des favoris | `favorites_auto_refresh` | false | AS:91, 390 |
| L5 | Général › Mode compact | `compact_mode` | false | AS:92, 391; CM:245-247 |
| L6 | Général › Réduire la tab bar au scroll | `tabbar_minimize_on_scroll` | true | AS:93, 392; CM:249-251 |
| L7 | Général › Taille du texte (100, +10, +20, +30 %) | `text_size_scale` | 100 | AS:96, 394; CM:283-304 |
| L8 | Général › Retours haptiques | `haptics` | true | AS:97, 400 |
| L9 | Général › Rotation d’écran | `landscape_mode` (`galerie_message` / `none`) | `galerie_message` | AS:98, 401; CM:167-170 |
| L10 | Général › Navigateur par défaut | `open_links_in_default_browser` | false | AS:95, 402; CM:257-259 |
| L11 | Général › Icône (8 choices) | `icon` | `superblue` | AS:33-41, 99, 411 |
| L12 | Thème › Changement de thème (Automatique iOS / Manuel) | `auto_theme` | 3 | AS:14-15, 101, 423 |
| L13 | Thème › Luminosité du thème (Clair / Sombre; shown in Manuel only) | `theme` | 0 | AS:102, 429-435 |
| L14 | Thème › Teinte d'accent (slider) | `theme_day_color_action`, `theme_night_color_action` (derived from one hue) | hue 190/360 | AS:16, 437-446, 326-334 |
| L15 | Thème › Luminosité du thème sombre (slider, 0 to 150 %) | `theme_night_brightness` | 1.0 | AS:17-18, 448-464, 345-350 |
| L16 | Sujets › Style des messages (Classique / Moderne) | `theme_style` | 1 | AS:103, 471, 150-153 |
| L17 | Sujets › Masquer les pseudos blacklistés | `blacklist_hide_pseudo` | false | AS:105, 477 |
| L18 | Sujets › Swipe changement de page | `topic_page_swipe_navigation` | true | AS:94, 479; CM:253-255 |
| L19 | Sujets › Bouton + (rapide / forum / aucun) | `reply_button_behavior` | `quick` | AS:106, 481; CM:261-281 |
| L20 | Sujets › Liste noire (list editor) | per-account list | empty | AS:487-491, 649-720 |
| L21 | Sujets › Liste blanche (list editor) | global list | empty | AS:493-497, 649-720 |
| L22 | Sujets › Afficher les signatures | `display_sig` (`yes` / `no`) | `no` | AS:110, 505, 160-163 |
| L23 | Filtrer les posts › Minimum de citations (3, 4, 5, 7, 10) | `filter_posts_min_quotes` | 3 | AS:108, 516, 165-171 |
| L24 | Filtrer les posts › Inclure les pseudos whitelistés | `filter_posts_quotes` (`wl_pseudo` / `pseudo`) | `wl_pseudo` | AS:107, 522, 173-178 |
| L25 | Notifications MP › Badge messages non lus | `mp_badge_enabled` | true | AS:114, 529 |
| L26 | Stockage MP › Activer le stockage MP | `mpstorage_active` | false | AS:112, 536 |
| L27 | Stockage MP › Dernier accès (read-only value) | `mpstorage_last_rw` | `-` | AS:113, 538 |
| L28 | Stockage MP › Resynchroniser MP storage (action) | none | n/a | AS:539 |
| L29 | Maintenance › Caches de l’app / Pages HTML (read-only), Ouvrir les réglages système (action) | none | n/a | AS:549-576 |
| L30 | À propos › Version (read-only) | none | n/a | AS:582 |
| L31 | Taille des smileys (commented out, not shown) | `size_smileys` (`default` / `double`) | `double` | AS:109, 499-503 (comment block); IASK:327 |

28 items with a setting (L1-L27 and L31; L27 is a display value); L28-L30 are actions or read-only rows. The alert « Vider le cache ? » (AS:637-644, `clearCaches` AS:272-286) is declared but no row in the form sets `showClearCacheConfirmation`: not counted.

### 1.2 Older ObjC screen (InAppSettings bundle), keys the live screen does not show

| Id | Label | Key | Default | Citation |
|---|---|---|---|---|
| L32 | Onglet par défaut | `default_tab` | 0 | IASK:17 (superseded by L1) |
| L33 | Taille du texte des listes de topics | `size_text_topics` | 110 | IASK:245; AS:354-372 (migration into L7) |
| L34 | Taille du texte des messages | `size_text` | `default` | IASK:277; AS:354-360 |
| L35 | Taille du texte de réponse | `size_text_reply` | 15 | IASK:297; AS:354-360 |
| L36 | Certificats auto-signés | `adv_ssl` | false | ADV:23; read at `SuperHFRplus/Vendor/ASIHTTPRequest/ASIHTTPRequest.m:304` |
| L37 | Ajuster le thème clair | `theme_day_adjust` | false | TS:21 |
| L38 | Thème clair › teinte d'accent | `theme_day_tintcolor` | 33 | TS:31 |
| L39 | Thème clair › couleur des topics super favoris | `theme_day_color_superfavori` | 33 | TS:45 |
| L40 | Thème clair › love color | `theme_day_color_love` | 33 | TS:59 |
| L41 | Ajuster le thème sombre | `theme_night_adjust` | false | TS:89 |
| L42 | Thème sombre › teinte d'accent | `theme_night_tintcolor` | 33 | TS:113 |
| L43 | Thème sombre › couleur des topics super favoris | `theme_night_color_superfavori` | 33 | TS:127 |
| L44 | Thème sombre › love color | `theme_night_color_love` | 33 | TS:141 |
| L45 | Réinitialiser le MP de stockage (button) | none (`mpstorage_reset`) | n/a | IASK:397 |
| L46 | Noël theme off switch (no plist row; cells hidden or shown by code) | `theme_noel_disabled` | set to true at every launch | `Classes/PlusSettingsViewController.m:112-115`; `Classes/HFRNavigationController.m:85`; `Classes/HFRplusAppDelegate.m:103, 365, 382`. Forced to true at every launch (:103) and in `setTheme` (:365); the Noël window is hard-coded 24-12-2022 to 09-01-2023 (:633-655), so `theme_noel_period` stays false and the cell stays hidden |

Also in the bundle and covered by L17, L20, L21, L2, L3, L25, L26 above: `blacklist_hide_pseudo` (IASK:227), « Liste noire » and « Love list » child panes (IASK:14, 16), `vos_sujets` (IASK:43), `sujets_avec_cat` (IASK:63), `open_links_in_default_browser` (IASK:73), `haptics` (IASK:83), `tabbar_minimize_on_scroll` (IASK:93), `icon` (IASK:103), `auto_theme` (IASK:141), `theme` (IASK:161), `theme_style` (IASK:181), `display_sig` (IASK:347), `mpstorage_active` (IASK:377), `mpstorage_last_rw` (IASK:385). 15 additional items (L32-L46: 13 keys, one button, one code-only key), `theme_night_brightness` being counted in L15.

### 1.3 Preferences the legacy app keeps outside Réglages

These have no Réglages row at `87fe0d1c` but are choices the member makes elsewhere; HFR β keeps several in its catalogue, so they are cited here to place them on the legacy side.

| Id | Where the member chooses | Key | Default | Citation |
|---|---|---|---|---|
| L47 | Reply composer, image upload: « Dimension maximale » | `rehost_resize_before_upload` | 1200 | `HFRswift/Swift/AnswerView.swift:2859`; `Classes/RehostImageViewController.m:84-85`; `Classes/RehostImage.m:130` |
| L48 | Reply composer, uploaded images: « Type de bbcode » | `rehost_use_link` | image with link | `AnswerView.swift:2875`; `RehostImageViewController.m:81-82`; `RehostImage.m:421` |
| L49 | Search form: last category | `recherche_categorie` | `"13"` | `HFRswift/Swift/ForumSearchView.swift:105` |
| L50 | Favoris menu: show collapsed sections | `FavoritesShowCollapsedSections` | false (never registered) | `HFRswift/Swift/Favorites.swift:448` |
| L51 | Topic lists: last Tous / Favoris / Suivis / Lus | `HFRswiftGlobalTopicListFlag` | all | `HFRswift/Swift/MainWindow.swift:305` |
| L52 | Alertes Qualitay: last visit (« new since ») | `last_check_aq` | unset | `HFRswift/Swift/AQPlusView.swift:42, 313` |
| L53 | Image loading: no choice, forced to `yes` at every launch | `display_images` | `yes` | `Classes/HFRplusAppDelegate.m:119` |
| L54 | Reader smiley sheet: compact image | `MessageSmileySheetCompactImage` | false | `HFRswift/Swift/MessagesView.swift:6134` |
| L55 | Smiley picker: fold state of 3 sections (basic, forum favourites, app favourites) | `AnswerView.smileys.basic.expanded`, `…forumFavorites.expanded`, `…appFavorites.expanded` | true | `AnswerView.swift:2030-2032` |
| L56 | Smiley picker: « Tous les mots clés » | `AnswerView.smileys.search.allKeywords` | false | `AnswerView.swift:2033, 2235` |
| L57 | Favoris: super-favourite topics (list) | `SuperFavoritesIds` | empty | `HFRswift/Swift/Favorites.swift:132-133` |
| L58 | Favoris: collapsed sections (list) | `CollapsedFavoriteSectionIDs` | empty | `Favorites.swift:159-160` |
| L59 | Smiley picker: the app's own favourite smileys (list) | file `Documents/smiley_favorites_cache2` | empty | `Classes/SmileyCache.m:350-439` |
| L60 | Composer: uploaded images history (list) | file `Documents/rehostImagesSwiftUI.json` (older: `rehostImages.plist`, `Classes/Constants.h:88`) | empty | `HFRswift/Swift/ReplyService.swift:1935-1965` |
| L61 | Smiley search: recent searches (list) | `smileySearchHistory_v1` | empty | `HFRswift/Swift/SmileySearchService.swift:78-140`; used at `AnswerView.swift:2327` |

Legacy total: 28 (live screen) + 15 (ObjC-only) + 15 (outside Réglages, L47-L61) = **58** items. Legacy has no `embedded_videos`, `mp_check_interval`, app lock, theme gallery, season keys or per-account MP storage state (`git grep` at `87fe0d1c` over `HFRswift/*.swift` and `Classes/*.m`: no hit).

## 2. HFR β inventory

At `fork-base`, the catalogue `SettingKey.all` holds **64 keys** (`SettingKey.swift:12-264`). Beyond it: the Noël and Samain per-year keys, the 14 July and Legacy-restore keys (`SettingKey+Seasons.swift`), `mp_list_segment.<account>` (`MPListSegmentStore.swift:8`), the per-account `mpstorage.<account>` state, three one-time notice flags, six smiley UI keys, two member-edited lists, the five member-edited stores (super-favourites, collapsed sections, smiley favourites, smiley search history, upload history), the notification ledger, `defaults.look.v1`, `memberAvatarMisses`, and the iCloud account sync (no key: Keychain). HFR β's Réglages screen is `SettingsView.swift:81-157`; its sections are Général, Affichage, Filtrer les posts, Notifications MP, Stockage MP, (Hors ligne, unreachable), Sujets, Comptes, Sécurité, Maintenance, À propos, Expérimental.

Counting rule: the 64 catalogue keys, plus 27 others (the 2 lists, the 5 stores, the notification ledger, `defaults.look.v1`, `memberAvatarMisses`, the account sync, the 3 notice flags, the 6 smiley UI keys, `mp_list_segment.<account>`, `mpstorage.<account>`, and 5 season families counted once each: Noël per year, Samain per year, 14 July per year, `season.legacyRestored`, `season.<family>.<year>.autoSwitched`) = **91** HFR β settings. Left out as content or credentials, not settings: drafts (`Drafts/`), reading positions, offline topics (`Offline/`, disabled), the avatar and temporary caches (`Caches/`), credentials (`Accounts/`, `AccountSync/`, counted once as the account sync switch), and the sync plumbing (`Sync/`). `PseudoLists/` is L20/L21 and `MPStorage/` is row 12, `LegacyImport/` is import state and `Pseudos/` is a helper with no persistence.

## 3. Part (a): HFR β settings that legacy also has

`HFR β key` is the `SettingKey` symbol or the key. « Differs » names only what differs from legacy.

| Legacy | HFR β setting | HFR β key (`SettingKey.swift` line) | Differs |
|---|---|---|---|
| L1 | Écran de démarrage | `HFRswiftStartupScreen` (`startupScreen`, :98) | none |
| L2 | Favoris | `vos_sujets` (`favoritesSource`, :12) | none |
| L3 | Favoris triés par catégories | `sujets_avec_cat` (:20) | none |
| L4 | Actualisation automatique des favoris | `favorites_auto_refresh` (:22) | none |
| L50 | Afficher les sections repliées et vides | `FavoritesShowCollapsedSections` (:25) | now a Réglages row (`SettingsView.swift:94`) |
| L51 | Last Tous / Favoris / Suivis / Lus | `HFRswiftGlobalTopicListFlag` (`topicListFlag`, :33) | none |
| L5 | Mode compact | `compact_mode` (:38) | none |
| L6 | Réduire la tab bar au scroll | `tabbar_minimize_on_scroll` (:40) | none |
| L7 | Taille du texte (4 steps) | `text_size_scale` (:42) | no row any more: read only as the starting point of `text_size_percent` (`textSizePercent(from:)`, :57) |
| L18 | Swipe changement de page | `topic_page_swipe_navigation` (`topicPageSwipe`, :64) | none |
| L8 | Retours haptiques | `haptics` (:66) | none |
| L9 | Rotation d’écran | `landscape_mode` (`landscapeMode`, :68) | none |
| L11 | Icône | `icon` (`appIconName`, :75) | default `glass-h` (#1663) not `superblue`; 41 icons in 5 packs, a sub-screen (`AppIconSettingsView.swift`) |
| L25 | Badge messages non lus | `mp_badge_enabled` (`privateMessageBadge`, :83) | none |
| L10 | Navigateur par défaut | `open_links_in_default_browser` (`opensLinksInDefaultBrowser`, :108) | none |
| L19 | Bouton + | `reply_button_behavior` (:105) | default `forum`, legacy `quick` |
| L12 | Changement de thème | `auto_theme` (:114) | row is the appearance tiles (`ThemeModeTiles`), same two values |
| L13 | Luminosité du thème | `theme` (`manualTheme`, :116) | same, via the tiles |
| L16 | Style des messages | `theme_style` (:118) | none |
| L14 | Teinte d'accent | `theme_day_color_action`, `theme_night_color_action` (:120, :122) | HFR β shows it only while the Legacy theme is on (`ThemeSettingsView.swift:77-92`); removed with the Legacy theme by #1040 |
| L40, L44 | Love color (IASK only) | `theme_day_color_love`, `theme_night_color_love` (:124, :126) | no row in HFR β yet; read only by `DefaultLookMigration`. #937 (open, planned, wave 3 of #1037) reads them in the Swift and OG themes: **keep** |
| L39, L43 | Super-favourite colour (IASK only) | `theme_day_color_superfavori`, `theme_night_color_superfavori` (:128, :130) | no row in HFR β yet; read only by `DefaultLookMigration`. #937 (open, planned, wave 3 of #1037) reads them in the Swift and OG themes: **keep** |
| L15 | Luminosité du thème sombre | `theme_night_brightness` (`nightBrightness`, :132) | only under the Legacy theme (`ThemeSettingsView.swift:104-115`); removed by #1040 |
| L17 | Masquer les pseudos blacklistés | `blacklist_hide_pseudo` (`hideBlocklistedPosts`, :146) | none |
| L20, L21 | Liste noire, Liste blanche | lists in `PseudoListManager` | rows `SettingsView.swift:139-144` |
| L24 | Inclure les pseudos whitelistés | `filter_posts_quotes` (`quoteFilterExceptions`, :148) | stored as a set of exceptions, `wl_pseudo` / `pseudo` stay readable |
| L23 | Minimum de citations | `filter_posts_min_quotes` (:155) | none |
| L31 | Taille des smileys | `size_smileys` (`doubleSizeSmileys`, :157) | catalogue key, no row and no reader in the app: `git grep doubleSizeSmileys` finds only the catalogue |
| L22 | Afficher les signatures | `display_sig` (`displaySignatures`, :166) | none |
| L53 | Image loading | `display_images` (`displayImages`, :176) | legacy forces `yes`; read only behind the Expérimental « Chargement des images » picker (`ImageLoadingChoice.swift:15, 53-54`) |
| L26 | Stockage MP (switch) | `mpstorage_active` (:181) | the key is read once by the legacy import (`LegacyImporter+Steps.swift:257`); the live switch is a per-account state (`mpstorage.<account>`, `MPStorageSettingsSection.swift:27`) |
| L27, L28 | Dernier accès, Resynchroniser | `mpstorage_last_rw` (`mpStorageLastSync`, :183) | catalogue key with no reader; the row shows the per-account state (`MPStorageSettingsSection.swift:39-40`) |
| L29 | Maintenance (caches, system settings) | none | `MaintenanceSection.swift:55-82` |
| L30 | Version | none | `SettingsView.swift:151-153` |
| L52 | Alertes Qualitay « new since » | `last_check_aq` (`aqLastCheck`, :196) | stores seconds, legacy stored a `Date` |
| L49 | Search form: last category | `recherche_categorie` (`searchCategory`, :209) | none |
| L48 | Uploaded images: type of BBCode | `rehost_use_link` (`rehostLinkMode`, :216) | none |
| L47 | Image upload: maximum dimension | `rehost_resize_before_upload` (`rehostMaxDimension`, :218) | none |
| L54 | Smiley sheet: compact image | `MessageSmileySheetCompactImage` | `ReaderSmileySheet.swift:38` (`@AppStorage`) |
| L55 | Smiley picker: section fold state (3 legacy sections + « Mes smileys », new) | `AnswerView.smileys.{basic,forumFavorites,appFavorites,own}.expanded` | `SmileyPickerView.swift:21-24`; `own` has no legacy counterpart |
| L56 | Smiley picker: all keywords | `AnswerView.smileys.search.allKeywords` | default `true` in HFR β (`SmileySearchOptions.swift:7-11`, operator 2026-12-07, #1684), legacy's is `false` (`AnswerView.swift:2033`); a value already stored is kept |
| L57 | Super-favourite topics (list) | `SuperFavoritesStore` (`HFRStorage/SmallStores/SuperFavorites/SuperFavoritesStore.swift:9`) | one list per account, in a local file; the iCloud copy (`SyncedListsStore`, LOT-172) has no app caller yet (`UploadHistoryEraser.swift:16` passes `synced: nil`), so the list is not synced today |
| L58 | Collapsed favourite sections (list) | `FavoritesLayoutStore` (`SmallStores/FavoritesLayout/FavoritesLayoutStore.swift:8`) | per account |
| L59 | The app's favourite smileys (list) | `AppSmileyFavoritesStore` (`SmallStores/AppSmileyFavorites/AppSmileyFavoritesStore.swift:9`) | per account; legacy's one global dictionary |
| L60 | Uploaded images history (list) | `RehostUploadHistoryStore` (`SmallStores/RehostUploadHistory/RehostUploadHistoryStore.swift:10`) | JSON with removal memory (#966); cleared by « Effacer l'historique » in the experimental uploader |
| L61 | Smiley search history (list) | `SmileySearchHistoryStore` (`SmallStores/SmileySearchHistory/SmileySearchHistoryStore.swift:8`) | one device-wide JSON file, like legacy's global key `smileySearchHistory_v1` (`ReplyPosting.swift:324-328`) |

Legacy items with **no HFR β counterpart** (dropped or never ported): L32 `default_tab`, L33-L35 `size_text_topics` / `size_text` / `size_text_reply` (only `size_text_topics` is read, once, by the migration: `legacyTopicTextSizeKey`), L36 `adv_ssl` (« Certificats auto-signés »: nothing in HFR β), L37, L38, L41, L42 (the « Ajuster le thème » switches and tint sliders of the IASK screen), L45 `mpstorage_reset` (HFR β's « Resynchroniser » plays that role), L46 `theme_noel_disabled` (superseded by the `season.*` family). None of them is an HFR β setting, so they need no row in part (b); they are listed so that the legacy side is closed. (L33 `size_text_topics` is read once by the migration, not a setting.)

## 4. Part (b): HFR β settings absent from legacy

`Key` is the `UserDefaults` key. Lines are at `fork-base` and `origin/dev-swift` alike. Proposal: **keep** or **drop**, one line of reason under ADR 0017 (HFR β is its own modern app; legacy data does not carry over to its bundle ids, so key compatibility with legacy is not a reason to keep a key). « Drop » for a key means retire its UI and reader; the catalogue entry may stay one release so a store written by a build that had it still decodes (the repository's persistence rule).

| # | What it does | Key | Default | Code path | Proposal |
|---|---|---|---|---|---|
| 1 | « Taille du texte »: a slider, 70 to 130 % in steps of 5, on top of Dynamic Type | `text_size_percent` | 100 | `SettingKey.swift:46`; `GeneralSettingsModel.swift:35`; `SettingsView.swift:106, 200-217` | keep: the modern replacement of legacy's four steps (LOT-119) |
| 2 | Favoris « Non lus / Tous » filter button | `favorites_unread_only` | false | `SettingKey.swift:29`; `FavoritesOptionsModel.swift:75` | keep: a plain member convenience, device-only state |
| 3 | « Vérifier les messages »: minimum delay between two background MP checks (15 min to 4 h, or never) | `mp_check_interval` | 30 min | `SettingKey.swift:86`; `MPNotificationSettingsSection.swift:28-30`; `MPBackgroundCheck.swift:41` | keep: background check is HFR β's own feature (LOT-140), the member needs the dial |
| 4 | « Notifications »: MP notifications on or off, with the iOS permission prompt and a link to iOS settings | `mp_notifications_enabled` | true | `SettingKey.swift:89`; `MPNotificationSettingsSection.swift:20, 36` | keep: notifications are expected in a modern iOS app |
| 5 | « Verrouiller l’app (Face ID / code) » | `app_lock_enabled` | false | `SettingKey.swift:92`; `SecuritySettingsSections.swift:37-40`; `AppLockModel.swift:129, 153` | keep: security the platform offers, device-only (LOT-173) |
| 6 | « Verrouiller »: delay before the lock applies again (now, 1 min, 5 min) | `app_lock_grace_seconds` | 0 | `SettingKey.swift:95`; `SecuritySettingsSections.swift:42`; `AppLockModel.swift:8-17, 95` | keep: part of row 5 |
| 7 | Synchro des comptes dans iCloud (Keychain) | none (Keychain, `AccountSyncState`) | off | `SecuritySettingsSections.swift:15, 55-66`; `AccountsModel+Sync.swift:80, 100` | keep: opt-in and useful on several devices; its own ADR (0013 §9) |
| 8 | Icon the app set by itself for a dated icon, to offer the way back | `icon_previous` | none | `SettingKey.swift:78`; `AppIconSeasonModel.swift:63, 86` | keep as state, not a setting: belongs to row 24 (seasonal icons); drop with them if row 24 is dropped |
| 9 | Season of the dated icon whose end the question was already asked for | `icon_revert_asked` | none | `SettingKey.swift:81`; `AppIconSeasonModel.swift:62, 92` | keep as state, same as row 8 |
| 10 | Retired: Messages « Tout en un » / « Deux listes », read only to seed `mp_list_segment` | `mp_list_display` | `single` | `SettingKey.swift:101`; `MPListSegmentStore.swift:28` | drop: retired by #899, the key only seeds the new state, and legacy data does not carry over |
| 11 | Last Messages switch position, one key per account | `mp_list_segment.<account>` | absent reads Tous (`.all`); an earlier `split` of the retired `mp_list_display` seeds MP (`.oneToOne`) | `MPListSegmentStore.swift:8-19, 24-32` | keep as UI state (a modern app remembers it) |
| 12 | Per-account MP storage switch and sync state (legacy had one global switch, L26) | `mpstorage.<account>` | absent reads `unasked`, not `off`: with `unasked`, `MPStorageSyncModel` looks for an existing storage thread (read-only) and switches on if it finds one; `off` skips that search | `MPStorageSettingsSection.swift:27, 57-59`; `MPStorageSyncStateStore.swift:35-38, 67`; `MPStorageSyncModel.swift:137-153` | keep: multi-account correctness (it replaces the global switch) |
| 13 | « Style du thème sombre »: Standard, Plus sombre, Noir OLED | `theme_dark_style` | standard | `SettingKey.swift:135`; `ThemeSettingsView.swift:100-103`; `ThemeSettingsModel.swift:100` | drop: shown only under the Legacy theme; removed by #1040 (in flight) |
| 14 | Light look « Blanc » or « Doux » | `theme_light_style` | blanc | `SettingKey.swift:138`; `ThemeSettingsModel.swift:105-107`; `ThemeAppearance+LightStyle.swift` | drop: no row at `fork-base` (the Legacy theme excludes it, AGENTS.md §4, #1842); #1040 keeps the key stored and undrawn. Bring a row back only if the operator wants Doux |
| 15 | Theme gallery: the chosen theme (Swift, OG, Rétro, Noël, Spooktober, Legacy) | `theme_id` | none reads as « OG clair » | `SettingKey.swift:141`; `ThemeGallery.swift`; `ThemeSettingsModel.swift:123, 169` | keep: ADR 0017 stream C builds on the gallery |
| 16 | « Vidéos »: Intégrée or Lien (the third stored value `both` has no row) | `embedded_videos` | `yes` (inline player) | `SettingKey.swift:164`; `SettingsView.swift:133-136`; `TopicsSettingsModel.swift:25` | keep: a legacy setting at `2440d79` (`AppSettingsView.swift:104`, `Root.inApp.plist:337`, raw values are legacy's), removed before `87fe0d1c`, so absent from legacy at the reference; the inline player with a link choice is worth keeping, and the unused `both` value can go |
| 17 | « Thèmes de saison automatiques » | `season.automatic` | true | `SettingKey.swift:223`; `SeasonalThemesSection.swift:24` | keep: a switch that lets a member turn the seasons off; successor of legacy's hard-coded Noël (L46) |
| 18 | « Animations de saison » (off counts as Reduce Motion) | `season.animations` | true | `SettingKey.swift:225`; `SeasonalThemesSection.swift:25` | keep: accessibility and battery |
| 19 | Retired « Sapin et cadeau » switch | `season.fir` | true | `SettingKey.swift:228` | drop: removed from the UI and the reader by #1652; the key only stays to decode |
| 20 | Season whose Noël theme is on (so an old one is restored) | `season.noel.activeYear` | none | `SettingKey.swift:230`; `SeasonFamily.swift:70` | keep as state of the seasons (row 17) |
| 21 | Season whose Spooktober theme is on | `season.samain.activeYear` | none | `SettingKey.swift:235`; `SeasonFamily.swift:71` | keep as state of the seasons (row 17) |
| 22 | Per-year Noël and Samain state: arrival shown or pending, opted out, previous theme, theme id, packing shown (6 + 6 keys per season) | `season.noel.<year>.*`, `season.samain.<year>.*` | false / none | `SettingKey+Seasons.swift:1-72` | keep as state of the seasons; grows by 12 keys a year, to be pruned (see Proposals) |
| 23 | 14 July overlay played that year | `event.fete-nationale.<year>` | false | `SettingKey+Seasons.swift:18` | keep as state (one key a year, to be pruned) |
| 24 | App icons chosen by date (packs, dated windows, « Revenir à l'icône précédente ? ») | `icon`, rows 8-9 | n/a | `AppIconOption.swift` (41 cases), `AppIconSeasonModel.swift` | keep: a modern app's icon gallery; the dated icons are the optional part |
| 25 | One-time return to Legacy after the Noël auto-switch of an earlier build | `season.legacyRestored` | false | `SettingKey+Seasons.swift:26` | drop: only for the Legacy theme; removed by #1040 |
| 26 | The seasonal theme was switched on by the scheduler, not picked | `season.<family>.<year>.autoSwitched` | false | `SettingKey+Seasons.swift:31` | drop: only to drop a seasonal theme when Legacy returns; removed by #1040 |
| 27 | « Composer moderne » (compact card on the keyboard) | `experimental.modernComposer` | false | `SettingKey.swift:243`; `ExperimentalFeature.swift:8`; `ModernComposer/` | drop: retired by #1034 / #1038 (in flight): the modern composer is the only one |
| 28 | « Recherche dans la barre »: a fifth tab | `experimental.searchTab` | false | `SettingKey.swift:245`; `ExperimentalFeature.swift:10`; `SearchRootTab.swift` | keep: modern tab-bar search, decide at the end of the experiments (#903) whether it becomes the default |
| 29 | « MP multiples → dark topic »: the page read in the MP list from the storage thread | `experimental.mpDarkTopic` | false | `SettingKey.swift:249`; `ExperimentalFeature.swift:12`; `MPDarkTopic/` | keep: new capability tied to MP storage; promote or remove at the end of #903 |
| 30 | « Lignes denses » for topics and MP | `experimental.denseRows` | false | `SettingKey.swift:251`; `ExperimentalFeature.swift:11`; `DenseRows/` | keep: overlaps « Mode compact » (L5), consider merging them into one density setting |
| 31 | « Chargement des images »: Toujours / Wi-Fi uniquement / Jamais, behind the experiment switch | `experimental.imageLoadingChoice`, `display_images` | false, `yes` | `SettingKey.swift:254, 176`; `ImageLoadingChoice.swift:15-54` | keep: a data-saving choice a modern app should have; promote out of Expérimental |
| 32 | Its « already turned on once » marker (first activation resets the choice to Toujours) | `experimental.imageLoadingChoice.started` | false | `SettingKey.swift:264`; `ImageLoadingChoice.swift:25-27` | drop with row 31's promotion: it exists only to reset a value an earlier build stored |
| 33 | « Pastille de page » (« N / M » bubble); on by default on the Duo | `experimental.pageBubble` | false (true on the Duo) | `SettingKey.swift:257`; `ExperimentalFeature.swift:34-40`; `PageBubble.swift:10` | keep: the thumb-reach bar of a Duo-first app; decide default at the end of #903 |
| 34 | « Uploader img3 v2 »: retention chosen at upload, remaining lifetime, delete through the host, and « Effacer l'historique » | `experimental.uploaderV2` | false | `SettingKey.swift:260`; `ExperimentalFeature.swift:9`; `UploaderV2/` | keep: the retention (not persisted: each opening of the image panel starts at « Sans limite », and a choice stays for the later uploads while that panel stays open, `UploaderV2.swift:94`, `ImageUploadModel.swift:86-88`) is a modern uploader feature |
| 35 | « Ouvrir en plein écran par défaut » (composer opens at full height) | `composer.opensFullScreen` | false | **pending**: PR #1038 (`SettingKey.swift` section « Composer (#1034) »; `SettingsView.swift` « Rédaction ») | keep: operator's own decision (#1034), listed for completeness |
| 36 | « Sujets enregistrés » (offline reading) | none | n/a | `SettingsView.swift:119-126`; `OfflineSaveAvailability.swift:7` (`isReachable = false`) | drop the row, keep the feature code only if #846 is still planned: disabled by #822, never visible, and legacy never had working offline reading (LOT-068) |
| 37 | One-time notice: image-rehost terms accepted | `rehost_notice_accepted` | false | `ImageUploadModel.swift:19, 65` | keep as state (a consent) |
| 38 | One-time notice: GIF host terms accepted | `giphy_notice_accepted` | false | `GifPickerModel.swift:16, 60` | keep as state (a consent) |
| 39 | One-time notice: quality-alert terms accepted | `aq_notice_accepted` | false | `QualityAlertActionModel.swift:21, 77` | keep as state (a consent) |
| 40 | Smiley picker: « Mes smileys » section folded or not | `AnswerView.smileys.own.expanded` | true | `SmileyPickerView.swift:23` | keep as UI state (it follows the three legacy sections, L55) |
| 41 | Marker that the one-time default-look choice was made (first launch after the old look) | `defaults.look.v1` | none | `DefaultLookMigration.swift:19` (not a catalogue key) | drop: only for the Legacy theme; `DefaultLookMigration` goes with #1040 (in flight) |
| 42 | « No avatar » answers per pseudo, to avoid refetching for 24 h (JSON, device-only) | `memberAvatarMisses` | `{}` | `MemberAvatarPrefetcher.swift:87` | keep as state: a cache marker, not a choice |
| 43 | Per-account notification ledger: when the background MP check last ran and what was already notified, so no news is notified twice (device-only) | none (small store, not `UserDefaults`) | empty | `NotificationLedgerStore.swift:10`, `markCheckedIfDue` :51 | keep as state: it makes row 3's checks and row 4's notifications correct, not a choice |

43 rows. Rows 8, 9, 11, 20-23, 32, 37-43 are state rather than choices; the member-facing settings among the 43 are rows 1-7, 12, 13-18, 24, 27-31, 33-36.

Not in the table because legacy has them: every row of part (a), including keys that now have no reader (`size_smileys`, `mpstorage_last_rw`, `mpstorage_active`), the love and super-favourite colour keys (#937 will read them), and the Legacy-theme sliders (`theme_night_brightness`, `theme_day_color_action`, `theme_night_color_action`).

## 5. Counts

| | |
|---|---|
| Settings and items in legacy (§1) | 58 (28 live screen, 15 ObjC only, 15 outside Réglages) |
| Settings in HFR β (§2) | 91 (64 catalogue keys + 27 others) |
| Part (a): HFR β settings with a legacy counterpart | 50 settings, in 46 table rows (a row can group the day and night keys, or the two lists; two rows, Maintenance and Version, have no key) |
| Part (b): HFR β settings absent from legacy | 41 settings (26 catalogue keys + 15 others), in 43 table rows (row 24 sums up the icon gallery and row 36 is a UI row with no key) |
| Proposals in part (b) | by row: keep 33, drop 10 (rows 10, 13, 14, 19, 25, 26, 27, 32, 36, 41) |
| Legacy items with no HFR β counterpart | 11 (L32-L38, L41, L42, L45, L46) |

(a) 50 + (b) 41 = 91 = the HFR β total. Per-year season keys count once per family, as in §2.

## 6. Could not trace

- **Whether the ObjC screen (§1.2) is still reachable in the legacy build** the operator runs: `PlusTableViewController.m:75` creates it, but the Swift app's Plus tab may bypass it. The keys are cited as legacy either way.
- **`size_smileys` in HFR β**: the catalogue key has no reader (`git grep doubleSizeSmileys` outside the catalogue). Unclear whether the reader or the reader's CSS uses it under another path; I found none.
- **Debug-only or hidden rows** (environment flags, launch arguments) were not searched for in either app.

## 7. Proposals for the operator

Each is a proposal for a separate issue. None is opened by this audit.

1. **Drop the Legacy-only settings once #1040 lands**: `theme_dark_style`, `theme_light_style`, `season.legacyRestored`, `season.<family>.<year>.autoSwitched` (rows 13, 14, 25, 26). #1040 already removes their rows; the catalogue entries and `ThemeAppearance` dark/light code can go in the follow-up it lists.
2. **Retire keys that earlier builds wrote or that only served the legacy import**: `mp_list_display`, `season.fir`, `experimental.imageLoadingChoice.started`, `mpstorage_last_rw`, `mpstorage_active`, `size_smileys`, `size_text_topics` (rows 10, 19, 32; part (a) rows for L26, L27, L31). ADR 0017 says legacy data does not carry over to the new bundle ids, so keys that only served the legacy import protect nobody. Not `text_size_scale`: earlier HFR β builds wrote it (a 4-step picker, +20 % stored as `120`), and `textSizePercent(from:)` (`SettingKey.swift:56-60`) is the fallback for a member who never moved the current slider, so removing it would reset them to 100 %. If the operator wants it gone, first copy a stored `text_size_scale` into `text_size_percent` once, on read, then retire the key. Likewise `season.fir` and `experimental.imageLoadingChoice.started` were written by earlier builds: retire their UI and readers, keep decoding. A single catalogue-pruning issue with a source test.
3. **Merge « Lignes denses » (row 30) and « Mode compact » (L5)** into one density setting and promote it out of Expérimental.
4. **Promote or remove each Expérimental option** (rows 28-31, 33, 34) at the end of #903, and rename the page: an app whose identity is « HFR β » needs a rule for how long an option stays experimental.
5. **Prune the per-year season keys** (rows 22, 23): 15 keys a year (13 after #1040) accumulate with no reader after the season ends. Keep only the current and previous year.
6. **Offline reading** (row 36): decide #846 (build it or delete the disabled code and its section).
7. **A way to see the surface**: a test that every `SettingKey.all` key is either shown in Réglages, listed as state, or marked retired, so this audit does not go stale. Not written here (no app code in this change).
8. **Love and super-favourite colour keys** (`theme_*_color_love`, `theme_*_color_superfavori`): keep. #937 is planned to read them in the Swift and OG themes; nothing to decide here.
