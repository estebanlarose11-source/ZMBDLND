const { chromium } = require('playwright');
const expr = process.argv[2];
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 320, height: 180 } });
  p.on('pageerror', (e) => console.log('ERREUR: ' + e.message));
  await p.goto('file:///home/user/zmbland/dist/zmbland.html?debug&nomsaa&lowgrass&' + (process.argv[3] || ''));
  await p.waitForFunction(() => window.__z, null, { timeout: 120000 });
  await p.waitForTimeout(3000);
  console.log(await p.evaluate(expr));
  await b.close();
})();
