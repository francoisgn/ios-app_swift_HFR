# App Store visuals (#1381)

The art direction and the composition sources of the App Store screenshots. **State: final screenshots for four sizes** (Mac session, 2026-12-22 and 23; the seasonal cards and the whole `ipad-13` set from a Debug build of dev-swift `fd4e08a9`, the other phone and Duo cards from `cf695a69`: only the version number and docs changed between the two): `iphone-large/`, `iphone-medium/`, `ipad-13/` and `duo-outer/` hold the store cards, rendered from Debug capture-mode captures (#1826); `duo-inner` is not captured (see Captures). `art-direction.jpg` is the iPhone large contact sheet of those cards. The two creative assets (below) need no capture: their final images are in `creative/`.

**Creative assets, option C2 « H + redface » (operator, 2026-12-15).** Of three proposals (classic web theme, redface, app/hero), the operator chose C, « App / hero »: the world of the previous README hero, « The lens » (#1380), and the social preview (since 2026-12-16 the README hero is this header, scaled down), the caption « Un forum de 1997. / Une app prête pour 2027. », and no safe-area frame on the final images. The store icon stays the H (`Icon-GLASS-H`, the App Store build's primary icon, #1663), so the icon next to « HFR β » is the H; the redface, the forum's smiley, is decor outside the safe area, in its classic look: red fill, black line work and a black rim (a tilted disc, never drawn as an icon tile), so it never passes for the app icon. The forum agreed to the redface's use (operator, 2026-12-15). `creative/product-page-header.png` and `creative/search-results.png` are that option. They were rendered with the operator's `appstore-visuals` layout tool (layout as data, exact size, safe-area guard) from `source/option-c2/` (`c2.json`, the `hfr-hero` theme, the H icon rendered flat from `Icon-GLASS-H.icon`, the red fill of `Icon-REDFACE` with its foreground in black). Contrast on the orange: the white H 3.08:1, the gold tile alone under 3:1 (it holds through the H and its shadow); the redface's red is close to the orange (1.15:1), so its black rim (6.81:1) carries the shape. `creative.html`, `creative-direction.jpg` and the `:o` paragraphs below describe the previous creative assets; they still hold for the screenshot cards.

![The iPhone large store cards](art-direction.jpg)

## Art direction (language confirmed by the operator, 2026-12-09)

The language of the `:o` social preview (#1380), not that of the previous README hero, « The lens »: an App Store page is a row of small portrait cards, where a flat poster reads better than a perspective scene, and the screenshot itself already is « the app on a phone ».

| Element | Rule |
|---|---|
| Background | Three flat inks in turn: HFR orange `#F2691C`, paper `#F3EEE4`, ink `#16130F`. No gradient, no texture |
| Caption | French, two short lines, Inter 900, tight; the second line (or its key words) in the accent colour. At most about 15 characters per line: `render.js` refuses a line wider than 94 % of the column at any rendered size |
| Kicker | One monospace line above a rule: `02/08 · CATÉGORIES` (`/09` on `ipad-13`, which has card 9), and the `:o` signature on the right |
| Screenshot | The whole capture, never cropped (the two picker captures of the panorama share one slab that the seam cuts, see below), in a plain dark slab with rounded corners: no maker's detail (no island, button or lens), no device name |
| Hero card | Card 1 only (`layout: hero`): 13 units of type against 12, each sentence wraps on its own, at most 3 lines a sentence and 5 in all; `render.js` refuses more |
| Panorama | Cards 6 and 7 (`span`, operator 2026-12-09): one dark slab holds both captures side by side and straddles the seam, centred on it, so card 6 shows the theme picker and card 7 the icon picker as the two halves of one object. Each capture stays whole; only the slab around them is cut by the seam, through the gap between the two. Each card keeps its own caption. Drop `span` from `screens.json` to give each card its own slab |
| Tone | The forum's own voice: short, concrete, no superlative. A caption says only what its capture shows and the default build does |

## Screens and captions (operator decisions of 2026-12-09, #1381)

The list is `source/screens.json` (`*word*` = accent colour, `|` = line break). The Mac session takes the captures with the Debug capture mode of #1826 (anonymized fixtures, no network).

| # | Capture | Kicker | Caption |
|---|---|---|---|
| 1 | `01-hero` | Forum HFR | Le forum de 1997, après 30 ans… / l'app en Swift, en 2027. (hero layout; the operator accepted the date as is) |
| 2 | `02-categories` | Catégories | HFR en / Swift natif. |
| 3 | `03-topic` | Lecture | Lisibilité revue, / parité gardée. (« conservée » is too wide for the two-line rule at 12 units; same meaning) |
| 4 | `04-messages` | Messages privés | Ergonomie / repensée. |
| 5 | `05-retro-5250` | Thème Rétro 5250 | Rétro / 5250. (the app shown in that theme) |
| 6 | `06-theme-picker` | Thèmes | Nouveaux / thèmes. (panorama, left) |
| 7 | `07-icon-picker` | Icônes | Nouvelles / icônes. (panorama, right) |
| 8 | `08-seasonal` | Thèmes de saison | Saisons auto, / désactivables. Noël abusé with its snow and the sleigh crossing (operator, 2026-12-23). The caption names what the default build does: « Thèmes de saison automatiques » and « Animations de saison » are on by default (`SettingKey.seasonalThemesAutomatic`, `.seasonalAnimations`) and are two toggles of Réglages › Thème; the automatic theme is Noël soft (`SeasonFamily.defaultTheme`), Noël abusé is chosen by hand, so the caption does not say « Noël abusé, auto ». The operator kept this caption on the Noël abusé capture on 2026-12-23 (#622 review), knowing the automatic theme is Noël soft |
| 9 | `09-large-screen` | Grand écran | Grand écran, / deux colonnes. Only at `ipad-13` and `duo-inner`: a phone in portrait shows one column |

Removed by the operator: the composer card and the offline card (offline reading is not in the app).

## Sizes

From Apple's App Store Connect Help, « Screenshot specifications », read 2026-12-09 and again 2026-12-22, values unchanged since 2026-11-27: <https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/>. Re-read it before the final render: these values are Apple's and change. The operator asked for all five sizes (2026-12-09); `duo-inner` has no capture yet, so `screens.json` leaves it out of the default run (`render: false`) and a plain `node render.js` renders the other four.

| Size id (`screens.json`) | Pixels (portrait) | Row of Apple's page | Rendered by default |
|---|---|---|---|
| `iphone-large` | 1320 × 2868 | iPhone with Dynamic Island (large display) | yes |
| `iphone-medium` | 1206 × 2622 | iPhone with Dynamic Island (medium display). « Required device sizes »: « iPhone: At least one screenshot for iPhone with Dynamic Island (medium display) » | yes |
| `ipad-13` | 2064 × 2752 | iPad 13" display: « Required if app runs on iPad » (the app target is `TARGETED_DEVICE_FAMILY = "1,2"`, so it applies unless the listing drops iPad) | yes |
| `duo-outer`, `duo-inner` | 1398 × 2034, 2007 × 2853 | iPhone Duo: « Starting in April 2027, screenshots will be required for any app using the iOS 27.1 SDK or later » | `duo-outer` yes, `duo-inner` no (no capture) |

Also from that page: `.jpeg`, `.jpg` or `.png`; at least one and up to 10 screenshots per device size; « Images can't include alpha channels or transparencies » (`render.js` writes opaque RGB PNGs); « you only need to provide screenshots for the highest required resolution. App Store Connect automatically scales them down for smaller device sizes ».

## Creative assets: product page header and search results (iOS and iPadOS 27 and later)

From Apple's App Store Connect Help, « Creative assets specifications », read 2026-12-09: <https://developer.apple.com/help/app-store-connect/reference/app-information/creative-assets-specifications>; announced in « Showcase your apps with new assets on the App Store », 2026-10-05: <https://developer.apple.com/news/?id=ljpl7kyn>. The product page and search pages of developer.apple.com give no size. The pages read for this section do not name an OS version for these placements; « 27 and later » is the operator's brief. Images only for now: the same page lists a video for each placement (5 to 30 seconds), not made.

| Asset id (`screens.json`, `creative`) | Apple's row | Rendered size | Art safe area (centred) |
|---|---|---|---|
| `product-page-header` | 21:9, 3840 × 1646, `.png` only | 3840 × 1646 | 1646 × 661 at (1097, 493) |
| `search-results` | 3:2, 1920 × 1280 to 3840 × 2560, `.jpeg`, `.jpg` or `.png` | 3840 × 2560, the maximum | « Max: 2168 × 1030 at (836, 765) », which is the centred area of the maximum size |

Also from that page: no alpha channel (`render.js` writes opaque RGB PNGs); « keep key artwork within the safe area of each template »; the page names no rule for text beyond that (« key characters and primary talent » in the safe area, atmospheric art across the whole canvas), and links downloadable templates that I did not fetch. The page has a third image row, « Universal asset » (16:9, 5244 × 2950, `.png`, safe area 1402 × 962 at (1921, 660)), a single image for both placements: not made, since the operator asked for the two others; it can be added the same way. Apple says: « Preview assets to confirm key artwork displays within the safe area on all supported devices » (preview tool of App Store Connect): to do with the final files.

**Artwork only, no capture**: the spec asks for artwork, so these are final images, in `creative/`. They are option C2 (top of this file), rendered with the operator's `appstore-visuals` tool from `source/option-c2/`, not by `render.js`:

```sh
# from the appstore-visuals tool folder (it holds node_modules with @fontsource/inter and @fontsource/jetbrains-mono)
C2=<repo>/docs/assets/appstore/source/option-c2
sed "s#__GFX__#file://$PWD#" "$C2/themes/hfr-hero.css" > themes/hfr-hero.css   # the tool reads its themes from its own folder
python3 build.py "$C2/c2.json" --project "$C2" --out "$PWD/out" && node render.js "$PWD/out"   # --out absolute
# out/png/entete.png → creative/product-page-header.png, out/png/recherche.png → creative/search-results.png
```

Checked on 2026-12-15: this rebuild gives the committed images pixel for pixel.

The tool's safe-area guard stops a build that puts the lockup outside the safe area. « β » is Greek and the tool loads only the latin subset of each font, hence the `__GFX__` placeholder of the theme.

The previous creative assets, the `:o` poster with the hero tagline of card 1, came from `source/creative.html`. `render.js` still renders it, only when the asset ids are named, and always into `../preview/creative/`, never over `creative/`:

```sh
node render.js product-page-header search-results            # the previous poster, into ../preview/creative/
node render.js product-page-header search-results --guides   # the same with the safe area drawn; rewrites ../creative-direction.jpg
```

A plain `node render.js` renders the screenshot sizes only.

## Captures (Mac session)

One PNG per screen and per size, at the simulator's native resolution, in `source/captures/<size id>/<capture>.png` (for example `source/captures/iphone-large/03-topic.png`).

- The current `dev-swift` build, default theme except screens 5 (Rétro 5250) and 8 (Noël abusé); screens 6 and 7 are the pickers; a test account only.
- Invented or anonymized content: no real member name, avatar, signature or post. A capture is reviewed like a fixture before it is committed ([FIXTURES](../../FIXTURES.md)).
- Status bar cleaned with `xcrun simctl status_bar <device> override` (9:41, full signal and battery; see `xcrun simctl status_bar --help` for the flags).
- The capture's pixel size is the one the simulator gives; the frame adapts to its aspect ratio.

How the 2026-12-22 and 23 captures were made (Mac session, Xcode 27.2, iOS 27.2 simulators: iPhone 18 Pro Max for `iphone-large`, iPhone 18 Pro for `iphone-medium`, iPad Pro 13-inch (M5) for `ipad-13`, iPhone Duo screen 1 « LCD » for `duo-outer`):

- `-captureMode` swaps in the fixture pages and the simulated `user1`, and skips the legacy import, the iCloud reconcile, the notification prompt, the background check and the seasonal arrival (`AppLifecycle.capture`); the app has no deep link and the Xcode install has no Simulator.app, so a scratch XCUITest project outside the repository drove the installed Debug app by bundle id (`XCUIApplication(bundleIdentifier: "com.francois-g.hfrbeta")`, launch argument `-captureMode`): it taps the tabs and rows by accessibility label and, at each step to capture, waits while the host runs `xcrun simctl io <device> screenshot`. It needs no change to the app or its project and is not committed (machine-specific paths, a project generated with the `xcodeproj` gem). Any UI-test runner that taps by label does the same.
- Screen choices: 1 the Hardware topic list (on iPad: sidebar, list and topic), 2 Catégories (on iPad the detail column is empty: going back to the root of Catégories closes the topic), 3 the `[TU]` topic (the fixture serves that topic for every row), 4 the private message list (on iPad with the « Montage de samedi » thread), 5 the Hardware list in Rétro 5250, 8 Catégories in Noël abusé (on iPad the detail column is empty: the crossing comes 2 s after launch, before a topic can be opened), 9 (iPad) the private messages in two columns, sidebar hidden.
- Screen 8: Noël abusé sends one crossing 2 s after launch (`CrossingSchedule.noelAbuse`, then every 10–20 min), an item drawn at random among seven (`NoelCrossingItem.crossing`), and there is no launch argument to force it. With « Écran de démarrage » set to Catégories, the app was relaunched and screenshotted in bursts until a frame showed the whole sleigh, with no Dynamic Island cut-out drawn by the simulator (it shows in some simulator screenshots). Theme and start screen were set back to the defaults afterwards.
- `duo-inner` (2007 × 2853) is not captured: the Duo simulator starts folded, its inner screen stays black, and it cannot be unfolded unattended (the hinge is a GUI control, LOT-147). Powering the outer screen off with `simctl io screenConfig` does not unfold it.
- The iPad status bar shows the capture day's date and the app name; `simctl status_bar` cannot override them.
- Known limits of the 2026-12-23 set, kept by the operator: on `ipad-13` 02 and 08 the detail column is empty (« Choisis un sujet »; see the screen choices above), and on 08 the reindeer cross that placeholder; every `ipad-13` card shows iPadOS's window resize handle in its bottom-right corner; `duo-outer` 07 shows the home indicator at the bottom of the capture; the Messages badge reads 9 on some cards and 10 on others; the iPad sidebar title is cut to « Hardwar… »; the theme picker (card 6) says Noël lasts until 26 December.
- The raw captures are committed in `source/captures/<size id>/` (fixtures only, each read before the commit as [FIXTURES](../../FIXTURES.md) asks), so a caption can be changed and the cards rendered again without new captures; card 8 can only be captured again while a Noël theme is on (until 26 December).
- iPad: the simulator attaches a hardware keyboard, and iPadOS then draws its keyboard-focus ring around the selected row (sidebar, topic list). The iPad captures of 2026-12-23 evening were taken with it detached through CoreSimulator's `setHardwareKeyboardEnabled:keyboardType:error:` (what Simulator.app's I/O › Keyboard › Connect Hardware Keyboard does); a touch user never sees the ring.
- Corners: the slab and the capture take a radius of at most 1.8 % of the capture's shown width when the capture is a tablet one (width over 0.72 of the height: iPad), so the clock and battery a few points from the edge are not cut (`frame.html`).

## Render

```sh
cd docs/assets/appstore/source
curl -fo inter.woff2 https://fonts.gstatic.com/s/inter/v20/UcCo3FwrK3iLTcviYwY.woff2                                 # Inter, SIL OFL 1.1
curl -fo jetbrains-mono.woff2 https://fonts.gstatic.com/s/jetbrainsmono/v24/tDbV2o-flEEny0FZhsfKu5WU4xD7OwE.woff2   # JetBrains Mono, SIL OFL 1.1
node render.js                       # the default sizes (all but duo-inner), into ../<size id>/<capture>.png
node render.js ipad-13 duo-inner     # named sizes
node render.js --allow-placeholders  # previews while captures are missing, into ../preview/ (git-ignored)
node render.js iphone-large --allow-placeholders --sheet   # also rewrites ../art-direction.jpg
```

Node and Playwright with Chromium (the 2026-12-23 render: `playwright@1.63.0` installed outside the repository and found through `NODE_PATH`, Chromium 1243). If a capture is missing, nothing is written and the run fails with the list. With `--allow-placeholders` the whole run goes to `../preview/<size id>/` with labelled placeholders, so a placeholder never sits where a store image is expected. Images are rendered into a staging folder and replace the previous ones only when the whole run passed, so a failed run changes nothing; each output folder then holds that run only. The run also stops on a caption line too long for a size, on a pair of picker captures too different in aspect ratio for the shared slab to stay inside its card, and on a font that did not load. `frame.html` is the single template (its query parameters are listed at its top). `art-direction.jpg` is the contact sheet of the first size rendered (the first default size when none is named), written by `--sheet`. It shows the real iPhone large cards since 2026-12-23.

Colour: the iOS 27.2 simulator captures carry an sRGB IEC61966-2.1 profile, not Display P3 (checked 2026-12-23), so Chromium converts nothing; the output PNG carries no colour chunk.

Fonts are downloaded, not committed. Everything else in the frames is drawn in `frame.html`, under this repository's licence; no third-party logo or device artwork.

## Left to do (#1381)

1. The operator approves the captions as fitted (« parité gardée »).
2. Done 2026-12-23: the Mac session captured the screens with the capture mode (#1826) and committed the rendered cards; `duo-inner` is left (needs a Duo unfolded by hand, or a device).
3. Done 2026-12-23 for `iphone-large`, `iphone-medium`, `ipad-13` and `duo-outer`, checked against Apple's page (read 2026-12-22: sizes and rules unchanged); the creative assets are option C2, already in `creative/`. Uploaded to the « HFR β » 1.0.0 listing (fr-FR) on 2026-12-23, 33 images, all processed; not submitted for review. The 9 `ipad-13` cards were captured again on 2026-12-23 evening (no keyboard-focus ring, smaller corner radius on the hero card, #622 review) and uploaded by the operator the same day: this set replaces the first 2026-12-23 upload; the `iphone-large`, `iphone-medium` and `duo-outer` cards are unchanged. The 33 committed cards are the files on the listing.
4. Handoff to ezzz, recorded on #1381 (link or channel, and date).
