const { chromium } = require('playwright');
const S = '/tmp/claude-0/s/141613032148/scratchpad/';
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 960, height: 540 } });
  p.on('pageerror', (e) => console.log('ERREUR: ' + e.message));
  await p.goto('file:///home/user/zmbland/dist/zmbland.html?debug&nomsaa&lowgrass');
  await p.waitForFunction(() => window.__z, null, { timeout: 120000 });
  await p.evaluate(() => { const z = __z; z.startGame(); z.P.x = 0; z.P.z = 2; z.P.yaw = 0; z.P.pitch = -0.05; z.P.hp = 1e9; for (let i = 0; i < 3; i++) z.spawnZombie(1); z.G.zombies.forEach((q, i) => { q.x = -1.3 + i * 1.3; q.z = -1.5 - i * 1.2; q.root.position.x = q.x; q.root.position.z = q.z; q.gy = z.heightAt(q.x, q.z); }); });
  await p.waitForFunction(() => __z.G.zombies.length && __z.G.zombies.every((q) => q.state !== 'rise'), null, { timeout: 120000 });
  await p.waitForTimeout(800);
  await p.screenshot({ path: S + 'zc1.png', timeout: 120000 });
  console.log(await p.evaluate(() => __z.G.zombies.map((q) => q.state + ' ' + q.x.toFixed(1) + ',' + q.z.toFixed(1)).join(' | ')));
  await p.waitForTimeout(2500);
  await p.screenshot({ path: S + 'zc2.png', timeout: 120000 });
  await b.close();
})();
