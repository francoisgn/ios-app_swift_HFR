# README diagrams

`functional*.svg` (a member's path through the app) and `architecture*.svg` (what the app is made of), light and
dark, are generated from code in Excalidraw style, with their sources next to them:

- `gen.py OUTDIR`: the layout as code, writes the four `.excalidraw` scenes. Seeds are fixed: a second run gives the
  same files. The scenes open on <https://excalidraw.com>, but the next run overwrites a hand edit: change `gen.py`.
- `render.py OUTDIR NAME...`: exports each scene to a self-contained `.svg` (Excalifont embedded, no external URL) and
  a 2x `.png` preview, through headless Chrome (`$CHROME`, default: the macOS location).

## Regenerate

`render.py` needs a tools folder that is not committed (`$EXCALIDRAW_TOOLS`). Build it once, outside the repository
(Node.js and npm):

```sh
tools=$HOME/.cache/hfr-diagram-tools && mkdir -p "$tools" && cd "$tools"
npm init -y >/dev/null
npm install --no-fund --no-audit --save-exact \
  @excalidraw/excalidraw@0.18.0 react@18.3.1 react-dom@18.3.1 esbuild@0.25.12
printf '%s\n' 'export { exportToSvg } from "@excalidraw/excalidraw";' >entry.js
npx esbuild entry.js --bundle --minify --format=iife --global-name=ExcalidrawLib \
  --define:process.env.NODE_ENV='"production"' --define:import.meta.env='{}' \
  --define:import.meta.url='"http://localhost/"' --loader:.css=empty \
  --outfile=excalidraw.bundle.js
mkdir -p fonts && cp -R node_modules/@excalidraw/excalidraw/dist/prod/fonts/Excalifont fonts/
```

Then, from the root of the repository:

```sh
python3 docs/diagrams/gen.py docs/diagrams
EXCALIDRAW_TOOLS=$HOME/.cache/hfr-diagram-tools python3 docs/diagrams/render.py docs/diagrams \
  functional functional-dark architecture architecture-dark
rm docs/diagrams/*.png   # previews: look at them, do not commit them
```

## Which code each diagram follows

Update a diagram, and the text under it in the [README](../../README.md), in the PR that changes what it shows.

- `functional`: `App/SwiftHFR/` (`Accounts`, `Navigation`, `Reader`, `Composer`, `Notifications`) and the
  flows of `Packages/HFRKit/Sources/HFRClient/` (`Login`, `Posting`, `Session`).
- `architecture`: `Packages/HFRKit/Package.swift`, the folders of the repository, `.github/workflows/`,
  [ARCHITECTURE.md](../ARCHITECTURE.md) and [DELIVERY.md](../DELIVERY.md).
