// Renders tools/store/art.js scenes to PNGs in tools/store/out/.
//   node tools/store/render.js [fontDir]
// fontDir must hold LuckiestGuy.ttf (Apache 2.0) and Fredoka.ttf (OFL) from github.com/google/fonts.
// Fonts are not committed.
const path = require("path");
const fs = require("fs");
const { chromium } = require("playwright");
const { SCENES } = require("./art.js");

const fontDir = process.argv[2] || path.join(__dirname, "fonts");
const outDir = path.join(__dirname, "out");
fs.mkdirSync(outDir, { recursive: true });

const SIZES = {
  icon: [1024, 1024],
  hero: [1920, 1080],
  stack: [1920, 1080],
  throw: [1920, 1080],
  van: [1920, 1080],
  sneak: [1920, 1080],
};

(async () => {
  const browser = await chromium.launch();
  for (const [name, [w, h]] of Object.entries(SIZES)) {
    const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 1 });
    const b64 = (f) => fs.readFileSync(path.join(fontDir, f)).toString("base64");
    await page.setContent(
      `<html><head><style>
        @font-face{font-family:"Luckiest Guy";src:url(data:font/ttf;base64,${b64("LuckiestGuy.ttf")})}
        @font-face{font-family:"Fredoka";font-weight:300 700;src:url(data:font/ttf;base64,${b64("Fredoka.ttf")})}
        html,body{margin:0;padding:0;overflow:hidden}</style></head>
        <body><div style="font-family:'Luckiest Guy';position:absolute;opacity:0">A</div><div style="font-family:Fredoka;font-weight:700;position:absolute;opacity:0">A</div>${SCENES[name]()}</body></html>`
    );
    await page.evaluate(async () => {
      await document.fonts.load('40px "Luckiest Guy"');
      await document.fonts.load('700 40px "Fredoka"');
      await document.fonts.ready;
    });
    await page.waitForTimeout(150);
    await page.screenshot({ path: path.join(outDir, `${name}.png`) });
    await page.close();
    console.log("rendered", name);
  }
  await browser.close();
})();
