// Builds ../hero.jpg (2400 wide, at most 500 KB) from the App Store product page header (option C2,
// ../appstore/creative/product-page-header.png, 3840×1646), and ../social-preview.png (1280×640) from social.html.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const here = (f) => path.join(__dirname, f);
const out = (f) => path.join(__dirname, '..', f);
const HEADER = out('appstore/creative/product-page-header.png');
const HERO_WIDTH = 2400;
const HERO_MAX_BYTES = 500 * 1000;

async function open(browser, file, width, height, dpr, query = '') {
  const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: dpr });
  await page.goto('file://' + here(file) + query);
  await page.evaluate(() => document.fonts.ready);
  await page.waitForLoadState('networkidle');
  return page;
}

(async () => {
  for (const font of ['inter.woff2', 'inter-greek.woff2', 'jetbrains-mono.woff2']) {
    if (!fs.existsSync(here(font))) throw new Error(`${font} is missing: see README.md for the download line`);
  }
  if (!fs.existsSync(HEADER)) throw new Error(`${HEADER} is missing: the hero is the App Store header`);
  const browser = await chromium.launch();

  // The README hero is the App Store header, scaled down: one image, one source (docs/assets/appstore/README.md).
  const heroHeight = Math.round((HERO_WIDTH * 1646) / 3840);
  const hero = await browser.newPage({ viewport: { width: HERO_WIDTH, height: heroHeight }, deviceScaleFactor: 1 });
  const data = fs.readFileSync(HEADER).toString('base64');
  await hero.setContent(`<html><body style="margin:0"><img id="h" style="display:block;width:${HERO_WIDTH}px;height:${heroHeight}px" src="data:image/png;base64,${data}"></body></html>`);
  const ok = await hero.evaluate(() => { const image = document.getElementById('h'); return image.complete && image.naturalWidth === 3840 && image.naturalHeight === 1646; });
  if (!ok) throw new Error('product-page-header.png did not load at 3840×1646');
  for (let quality = 90; ; quality -= 2) {
    const jpeg = await hero.screenshot({ type: 'jpeg', quality });
    if (jpeg.length <= HERO_MAX_BYTES) {
      fs.writeFileSync(out('hero.jpg'), jpeg);
      console.log(`wrote hero.jpg (${HERO_WIDTH}×${heroHeight}, quality ${quality}, ${jpeg.length} bytes)`);
      break;
    }
    if (quality <= 60) throw new Error('hero.jpg is over 500 KB at quality 60: nothing written');
  }

  const social = await open(browser, 'social.html', 1280, 640, 1);
  await social.screenshot({ path: out('social-preview.png') });
  console.log('wrote social-preview.png', fs.statSync(out('social-preview.png')).size, 'bytes');
  await browser.close();
})().catch((error) => { console.error(error.message); process.exit(1); });
