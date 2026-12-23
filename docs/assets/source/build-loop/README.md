# Build-loop diagram sources

- `elements.json` is the **only** source: change the diagram there, then regenerate. Regeneration overwrites `../../build-loop.excalidraw` and `../../build-loop.svg`.
- `../../build-loop.excalidraw` can be opened on <https://excalidraw.com> to look at it. A change made in an editor is lost at the next regeneration, unless it is first carried back into `elements.json`.
- `elements.json` uses the compact element format of the Excalidraw MCP, the same as the architecture and roadmap diagrams.
- `export.html` and `export.js` are the architecture diagram's exporter (`docs/architecture/source`), with the output renamed. They regenerate `build-loop.svg` and `build-loop.excalidraw` with the Virgil font embedded, so GitHub renders the SVG without fetching fonts.

Regenerate (Node + Playwright with Chromium):

```sh
cd docs/assets/source/build-loop
npm pack @excalidraw/utils@0.1.2 && tar -xzf excalidraw-utils-0.1.2.tgz && cp package/dist/excalidraw-utils.min.js .
npm pack @excalidraw/excalidraw@0.18.1 && tar -xzf excalidraw-excalidraw-0.18.1.tgz && cp package/dist/prod/fonts/Virgil/Virgil-Regular.woff2 .
node export.js && mv build-loop.svg build-loop.excalidraw ../..
```

Downloaded files are git-ignored.
