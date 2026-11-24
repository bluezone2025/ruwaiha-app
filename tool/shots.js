// Screenshots of the App Studio design options (run by .github/workflows/studio-shots.yml).
const { chromium } = require('playwright');
const http = require('http');
const fs = require('fs');
const path = require('path');

const ROOT = 'build/web';
const TYPES = { '.js': 'application/javascript', '.mjs': 'application/javascript', '.html': 'text/html', '.wasm': 'application/wasm', '.json': 'application/json',
  '.png': 'image/png', '.ttf': 'font/ttf', '.otf': 'font/otf', '.css': 'text/css', '.wav': 'audio/wav', '.ico': 'image/x-icon' };
http.createServer((req, res) => {
  let p = decodeURIComponent(req.url.split('?')[0]);
  if (p === '/' || !path.extname(p)) p = '/index.html';
  fs.readFile(path.join(ROOT, p), (e, d) => {
    if (e) { res.writeHead(404); res.end(); return; }
    res.writeHead(200, { 'Content-Type': TYPES[path.extname(p)] || 'application/octet-stream' });
    res.end(d);
  });
}).listen(8123);

const KEY = 'test15bluezoneoscom';
const API = 'https://test15.bluezoneos.com/api';
const isObj = (v) => v && typeof v === 'object' && !Array.isArray(v);
function merge(a, b) {
  const out = Array.isArray(a) ? a.slice() : { ...a };
  for (const k of Object.keys(b || {})) out[k] = isObj(a && a[k]) && isObj(b[k]) ? merge(a[k], b[k]) : b[k];
  return out;
}
const only = (...types) => types.map((t) => ({ type: t, on: true }));
const FOOT = { about_ar: 'متجر تجريبي لعرض أشكال التطبيق.', whatsapp: '96550000000', instagram: 'bluezone', tiktok: 'bluezone', phone: '+96550000000', email: 'info@example.com' };

(async () => {
  fs.mkdirSync('shots', { recursive: true });
  const base = await (await fetch('https://bluezoneos.com/api/bz/app/' + KEY)).json();
  const cfg0 = base.data.config;
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1 });
  const log = [];
  p.on('console', (m) => { if (m.type() === 'error') log.push('CONSOLE ' + m.text().slice(0, 240)); });
  p.on('pageerror', (e) => log.push('PAGEERR ' + e.message.slice(0, 400)));
  // the store and platform answers get an open CORS header (the page runs on localhost)
  await p.route(/https:\/\/(test15\.bluezoneos\.com|bluezoneos\.com)\//, async (route) => {
    try {
      const r = await route.fetch();
      await route.fulfill({ response: r, headers: { ...r.headers(), 'access-control-allow-origin': '*' } });
    } catch (e) { await route.abort(); }
  });
  await p.goto(`http://localhost:8123/?key=${KEY}&api=${encodeURIComponent(API)}&preview=1`);
  await p.waitForTimeout(15000);
  const send = (over) => p.evaluate(([c, api]) => window.postMessage({ type: 'bz-app-config', config: c, meta: { api_base: api, app_name: 'تست' } }, '*'), [merge(cfg0, over), API]);
  const msg = (m) => p.evaluate((m) => window.postMessage(m, '*'), m);
  async function shot(name, over, after) {
    await send(over);
    await p.waitForTimeout(2500);
    if (after) await after();
    await p.waitForTimeout(3000);
    await p.screenshot({ path: `shots/${name}.png` });
    console.log('shot', name);
  }
  const open = (s) => () => msg({ type: 'bz-sim-open', screen: s });

  for (const s of ['bento', 'circles', 'squares', 'cards', 'strip', 'list']) await shot('cat-' + s, { home: only('categories', 'new_arrivals'), categories: { style: s } });
  for (const s of ['grid2', 'grid3', 'list', 'large']) await shot('catpage-' + s, { categories: { page: s } }, open('categories'));
  for (const c of ['classic', 'overlay', 'minimal', 'horizontal', 'luxe']) await shot('card-' + c, { home: only('new_arrivals', 'curated'), products: { card: c, add: 'circle', cols: 2, ratio: 'auto' } });
  await shot('card-classic-bar-square', { home: only('new_arrivals', 'curated'), products: { card: 'classic', add: 'bar', ratio: 'square' } });
  await shot('card-classic-3cols', { home: only('new_arrivals', 'curated'), products: { card: 'classic', cols: 3 } });
  await shot('card-overlay-bar', { home: only('new_arrivals', 'curated'), products: { card: 'overlay', add: 'bar' } });
  for (const s of ['sheet', 'chips', 'bar', 'off']) await shot('filters-' + s, { filters: { style: s }, products: { card: 'classic' } }, open('products'));
  // the filter sheet opened
  await shot('filters-sheet-open', { filters: { style: 'sheet' } }, async () => {
    await open('products')();
    await p.waitForTimeout(3500);
    await p.mouse.click(155, 128);
    await p.mouse.move(380, 400);
  });
  await shot('home-again', {}, open('home'));
  for (const s of ['fade', 'zoom', 'type', 'image']) {
    await send({ splash: { style: s, image: (cfg0.hero && cfg0.hero.image) || '' } });
    await p.waitForTimeout(1500);
    await msg({ type: 'bz-sim-splash' });
    await p.waitForTimeout(1200);
    await p.screenshot({ path: `shots/splash-${s}.png` });
    await p.waitForTimeout(2500);
  }
  for (const s of ['floating', 'docked', 'icons', 'center']) await shot('nav-' + s, { navbar: { style: s }, home: only('categories') }, open('home'));
  for (const s of ['simple', 'social', 'full']) await shot('footer-' + s, { home: only('footer'), footer: { ...FOOT, style: s } }, open('home'));
  await shot('preset-restaurant', {
    colors: { primary: '#C2410C', hero: '#431407', background: '#FFF7ED', surface: '#FFFFFF', text: '#1C1917', muted: '#78716C', accent: '#F59E0B' },
    fonts: { arabic: 'cairo', english: 'poppins' }, shape: { radius: 22 }, hero: { style: 'minimal' }, home: only('hero', 'categories', 'new_arrivals'),
    categories: { style: 'squares' }, products: { card: 'horizontal', add: 'bar' }, navbar: { style: 'center' } }, open('home'));
  fs.writeFileSync('shots/log.txt', log.join('\n') || 'no errors');
  await b.close();
  process.exit(0);
})().catch((e) => { console.error(e); fs.writeFileSync('shots/log.txt', 'FAILED ' + e.stack); process.exit(0); });
