const { chromium } = require('playwright');
const S = '/tmp/claude-0/s/141613032148/scratchpad/';
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 960, height: 540 } });
  p.on('pageerror', (e) => console.log('ERREUR: ' + e.message));
  await p.goto('file:///home/user/zmbland/dist/zmbland.html?debug&nomsaa&lowgrass&' + (process.argv[2] || ''));
  await p.waitForFunction(() => window.__z, null, { timeout: 120000 });
  await p.evaluate(() => { const z = __z; z.startGame(); z.P.x = 0; z.P.z = 2; z.P.yaw = 0; z.P.pitch = 0; z.P.points = 99999; for (let i = 0; i < 4; i++) z.spawnZombie(1); z.G.zombies.forEach((q, i) => { q.x = -2 + i * 1.4; q.z = -6 - i; q.root.position.x = q.x; q.root.position.z = q.z; q.gy = z.heightAt(q.x, q.z); }); });
  await p.waitForTimeout(5000);
  await p.screenshot({ path: S + 'zt1.png', timeout: 120000 });
  console.log(await p.evaluate(() => __z.G.zombies.map((q) => q.state + ' ' + q.x.toFixed(1) + ',' + q.z.toFixed(1) + ' y' + q.root.position.y.toFixed(2)).join(' | ') + ' P ' + __z.P.hp));
  for (const id of ['thompson', 'mg42', 'stg44', 'ppsh']) {
    await p.evaluate((id) => { __z.takeGun(id); __z.G.zombies.forEach((q) => { q.x = 0; q.z = -30; }); }, id);
    await p.waitForTimeout(2000);
    await p.screenshot({ path: S + 'zt_' + id + '.png', timeout: 120000 });
  }
  console.log(await p.evaluate(() => Object.keys(__z.VM.models).map((k) => k + ' ' + JSON.stringify(new __z.T.Box3().setFromObject(__z.VM.models[k].g).min)).join('\n')));
  await b.close();
})();
