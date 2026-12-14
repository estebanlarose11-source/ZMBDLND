const { chromium } = require('playwright');
const S = '/tmp/claude-0/s/141613032148/scratchpad/';
const ids = (process.argv[2] || 'thompson').split(',');
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 960, height: 540 } });
  p.on('pageerror', (e) => console.log('ERREUR: ' + e.message));
  await p.goto('file:///home/user/zmbland/dist/zmbland.html?debug&nomsaa&lowgrass&' + (process.argv[3] || ''));
  await p.waitForFunction(() => window.__z, null, { timeout: 120000 });
  await p.evaluate(() => { const z = __z; z.startGame(); z.P.x = 0; z.P.z = 2; z.P.yaw = 0; z.P.pitch = 0; });
  for (const id of ids) {
    const ads = id.endsWith('+'); const gid = id.replace('+', '');
    await p.evaluate(([gid, ads]) => { __z.takeGun(gid); __z.I.adsForce = ads; }, [gid, ads]);
    await p.waitForFunction(() => __z.P.swap <= 0, null, { timeout: 120000 });
    await p.evaluate((a) => { __z.I.adsForce = a; }, ads); await p.waitForTimeout(2500);
    console.log(id, await p.evaluate(() => { const m = __z.VM.cur; return JSON.stringify({ vis: m.g.visible, root: __z.VM.root.position.toArray().map((v) => +v.toFixed(3)), ads: __z.P.ads.toFixed(2) }); }));
    await p.screenshot({ path: S + 'vm_' + gid + (ads ? '_ads' : '') + '.png', timeout: 120000 });
  }
  await b.close();
})();
