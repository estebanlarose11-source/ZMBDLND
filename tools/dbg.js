const { chromium } = require('playwright');
const flags = process.argv[2] || '', out = process.argv[3] || '/tmp/claude-0/s/141613032148/scratchpad/d.png', wait = +(process.argv[4] || 30000);
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 640, height: 360 } });
  p.on('console', (m) => { if (!/GL Driver/.test(m.text())) console.log(m.type() + ': ' + m.text().slice(0, 300)); });
  p.on('pageerror', (e) => console.log('ERREUR: ' + e.message));
  await p.goto('file:///home/user/zmbland/dist/zmbland.html?debug&nomsaa&lowgrass&' + flags);
  await p.waitForTimeout(wait);
  await p.evaluate(() => { document.getElementById('title').style.display = 'none'; });
  await p.waitForTimeout(1500);
  await p.screenshot({ path: out });
  console.log(flags, await p.evaluate(() => document.getElementById('fps').textContent));
  await b.close();
})();
