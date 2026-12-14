// node tools/view.js out.png "x,y,z,lx,ly,lz" [flags] [w h]
const { chromium } = require('playwright');
(async () => {
  const [out, v, flags = '', w = 960, h = 540] = process.argv.slice(2);
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: +w, height: +h } });
  p.on('pageerror', (e) => console.log('ERREUR: ' + e.message));
  await p.goto('file:///home/user/zmbland/dist/zmbland.html?debug&nomsaa&' + flags);
  await p.waitForFunction(() => window.__z, null, { timeout: 120000 });
  const views = v.split(';');
  for (let i = 0; i < views.length; i++) {
    await p.evaluate((a) => window.__z.view(...a), views[i].split(',').map(Number));
    await p.waitForTimeout(i ? 4000 : 9000);
    await p.screenshot({ path: views.length > 1 ? out.replace('.png', '_' + i + '.png') : out });
  }
  await b.close();
})();
