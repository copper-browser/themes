// Renders gradient.html to PNGs with headless Chromium.
//   node render.mjs out.png [soft] [seed]
import { chromium } from 'playwright-core';
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';

const [out = 'exowatt-stripe.png', soft = '0.35', seed = '1.7'] = process.argv.slice(2);
const root = path.dirname(new URL(import.meta.url).pathname);
const server = http.createServer((req, res) => {
  const file = path.join(root, decodeURIComponent(req.url.split('?')[0]));
  if (!fs.existsSync(file)) { res.writeHead(404); return res.end(); }
  res.writeHead(200, { 'content-type': file.endsWith('.js') ? 'text/javascript' : 'text/html' });
  fs.createReadStream(file).pipe(res);
}).listen(0);
const port = server.address().port;

const executablePath = `${process.env.HOME}/Library/Caches/ms-playwright/chromium-1243/chrome-mac-arm64/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing`;
const browser = await chromium.launch({ executablePath, args: ['--use-angle=metal', '--enable-gpu'] });
const page = await browser.newPage({ viewport: { width: 900, height: 3200 }, deviceScaleFactor: 1 });
await page.goto(`http://127.0.0.1:${port}/gradient.html?w=900&h=3200&soft=${soft}&seed=${seed}`);
await page.waitForFunction(() => window.__done === true, null, { timeout: 20000 });
await page.locator('canvas').screenshot({ path: out });
await browser.close();
server.close();
console.log('wrote', out);
