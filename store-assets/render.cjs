// Renders the English App Store screenshots with headless Edge/Chrome.
//   npm install && npm run render            (everything: clears output/promo and output/screens first)
//   node render.cjs promo 1                  (one marketing slide)
//   node render.cjs raw search               (one raw app screen)
//   node render.cjs device product           (App Store previews: device product | device search)
const path = require('path')
const fs = require('fs')
const puppeteer = require('puppeteer-core')

const BROWSER = process.env.BROWSER || [
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
  'C:/Program Files/Google/Chrome/Application/chrome.exe',
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome',
].find((p) => fs.existsSync(p))

// iPhone 6.9" slot (1290×2796). App Store Connect scales it down for every smaller iPhone,
// so no 6.5"/5.5" set is needed. The app is iPhone only, so there is no iPad set either.
const SIZE = { dir: '6.9in_1290x2796', w: 430, h: 932 }
const LANG = 'en'

// Marketing slides in upload order (App Store search results show the first three).
// The number is the slide index in src/app.js SLIDES.
const PROMO = [
  [1, 'home'], [2, 'plaza'], [3, 'now-playing'], [4, 'lyrics'],
  [5, 'search'], [6, 'songs'], [7, 'recognize'],
]
// Full-screen app screens without captions (website, press kit, review notes).
const RAW = ['home', 'search', 'plaza', 'now', 'lyrics', 'songs', 'library', 'recognize']
// App Store previews in output/creative/: a real iPhone showing the AURU MUSIC product page and the
// search results (layouts of Apple's App Store Connect prototypes 01.jpeg / 02.jpeg), each in the three
// creative-asset sizes: 16:9 5244×2950, and 3:2 at 3840×2560 and 1920×1280.
const SIZES = [
  { kind: 'universal', w: 2622, h: 1475, scale: 2, name: '5244x2950' },
  { kind: 'search', w: 1920, h: 1280, scale: 2, name: '3840x2560' },
  { kind: 'search', w: 1920, h: 1280, scale: 1, name: '1920x1280' },
]
const CREATIVE = ['product', 'search'].flatMap((view) => SIZES.map((z) => ({
  mode: 'device', s: view, w: z.w, h: z.h, scale: z.scale,
  query: `&view=${view}&kind=${z.kind}`,
  out: `creative/preview_${view === 'product' ? 'product-page' : 'search-results'}_${z.name}.png`,
})))

async function main() {
  const [onlyMode, onlyS] = process.argv.slice(2)
  const phone = { w: SIZE.w, h: SIZE.h, scale: 3 }
  const jobs = [
    ...PROMO.map(([s, name], i) => ({ ...phone, mode: 'promo', s, out: `promo/${String(i + 1).padStart(2, '0')}-${name}.png` })),
    ...RAW.map((s, i) => ({ ...phone, mode: 'raw', s, out: `screens/${String(i + 1).padStart(2, '0')}-${s}.png` })),
    ...CREATIVE,
  ].filter((j) => (!onlyMode || j.mode === onlyMode) && (!onlyS || String(j.s) === onlyS))
  if (!jobs.length) throw new Error(`nothing matches: ${process.argv.slice(2).join(' ')}`)

  // A full run replaces the old sets, so stale files (other languages, sizes, renamed slides) go away.
  if (!onlyMode) for (const dir of ['promo', 'screens', 'creative', 'search-result']) fs.rmSync(path.join(__dirname, 'output', dir), { recursive: true, force: true })

  const browser = await puppeteer.launch({ executablePath: BROWSER, headless: true, args: ['--allow-file-access-from-files'] })
  const page = await browser.newPage()
  const index = require('url').pathToFileURL(path.resolve(__dirname, 'src/index.html')).href
  for (const j of jobs) {
    await page.setViewport({ width: j.w, height: j.h, deviceScaleFactor: j.scale })
    await page.goto(`${index}?mode=${j.mode}&s=${j.s}&lang=${LANG}&w=${j.w}&h=${j.h}${j.query || ''}`, { waitUntil: 'networkidle0' })
    await page.waitForFunction('window.__ready === true', { timeout: 30000 })
    const out = path.join(__dirname, 'output', j.out)
    fs.mkdirSync(path.dirname(out), { recursive: true })
    await page.screenshot({ path: out, omitBackground: false })
    console.log(`output/${j.out}`)
  }
  await browser.close()
}
main().catch((e) => { console.error(e); process.exit(1) })
