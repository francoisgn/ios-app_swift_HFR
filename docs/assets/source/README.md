# Visual sources

Two images are built here with `node render.js` (Node, Playwright with Chromium):

| Output | Source | What it shows |
|---|---|---|
| `../banner.jpg` (2400×1029, at most 500 KB) | `../appstore/creative/product-page-header.png` | The README hero is the App Store product page header, option C2 « H + redface » (operator, 2026-12-15), scaled down: one image, one source. How it is drawn and why: [App Store assets](../appstore/README.md) |
| `../social-preview.png` (1280×640) | `social.html` | « `:o` »: the forum's smiley code as a two-ink typographic poster, with the wordmark (`:o` is a forum smiley code: `/icones/redface.gif` with `alt=":o"`, [HFR-PROTOCOL](../../HFR-PROTOCOL.md), « Smileys »; « U+003A U+006F » are its two characters). The operator uploads it in the repository's Settings › Social preview |

## Regenerate

```sh
cd docs/assets/source
curl -o inter.woff2 https://fonts.gstatic.com/s/inter/v20/UcCo3FwrK3iLTcviYwY.woff2                        # Inter, SIL OFL 1.1
curl -o inter-greek.woff2 https://fonts.gstatic.com/s/inter/v21/UcC73FwrK3iLTeHuS_nVMrMxCp50SjIa1pL7SUc.woff2  # Inter, Greek subset (the β), SIL OFL 1.1
curl -o jetbrains-mono.woff2 https://fonts.gstatic.com/s/jetbrainsmono/v24/tDbV2o-flEEny0FZhsfKu5WU4xD7OwE.woff2   # JetBrains Mono, SIL OFL 1.1
node render.js      # writes ../banner.jpg and ../social-preview.png
```

`render.js` lowers the JPEG quality from 90 until the hero is at most 500 KB, and fails if a font file or the App Store header is missing. Change the hero by changing the header (`../appstore/`), then run `render.js` again. The previous hero, « The lens » (a phone on a printed page of the forum, #1380), was retired on 2026-12-16; its sources (`hero.html`, `app-screen.html`, `hfr.webp`) are in the history, for example `git show 1b5cb639:docs/assets/source/banner.html`.

## Assets and licences

| Asset | Origin | Licence |
|---|---|---|
| Inter (`inter.woff2`, `inter-greek.woff2`), JetBrains Mono (`jetbrains-mono.woff2`) | Google Fonts, downloaded by the lines above, not committed | SIL Open Font License 1.1 |
| Everything else (layout, glyphs, text) | Drawn in `social.html` | This repository's licence |

« Un forum de 1997 » on the social preview and the hero: the copyright line at the bottom of the forum's public home page, captured logged out for the previous hero (`git show 1b5cb639:docs/assets/source/hfr.webp`), reads « Copyright © 1997-2025 ». « Une app prête pour 2027 »: built with the iOS 27 SDK and running on iOS 26 and 27 (AGENTS.md §4). « Dès l’iPhone 11 (2019) »: the oldest model on Apple's « iPhone models compatible with iOS 26 » (support.apple.com guide `iphe3fa5df43`), introduced in 2019 (Apple's « Identify your iPhone model », support.apple.com/en-us/108044).

No real member name, avatar, post or cookie appears in either image. The hero's sources and licences are those of the App Store header ([App Store assets](../appstore/README.md)).

The other files of this folder are the sources of the diagrams (`*.excalidraw`, `roadmap/`, `build-loop/`).
