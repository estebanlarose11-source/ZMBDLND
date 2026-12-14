// Captures d'écran du jeu (Chromium sans écran) : node tools/shot.js [sortie] [scénario]
const { chromium } = require('playwright');
const path = require('path');
const out = process.argv[2] || '/tmp/zmb';
const scen = process.argv[3] || 'all';
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 960, height: 540 } });
  const logs = [];
  p.on('console', (m) => logs.push(m.type() + ': ' + m.text()));
  p.on('pageerror', (e) => logs.push('ERREUR: ' + e.message));
  const url = 'file://' + path.resolve(__dirname, '../dist/zmbland.html') + '?debug&nomsaa&lowgrass';
  await p.goto(url);
  const t0 = Date.now();
  await p.waitForFunction(() => window.__z || document.querySelector('#load')?.textContent.includes('Erreur'), null, { timeout: 240000 }).catch(() => {});
  console.log('chargé en', ((Date.now() - t0) / 1000).toFixed(1), 's');
  await p.waitForTimeout(3000);
  const snap = async (n) => { await p.screenshot({ path: `${out}_${n}.png`, timeout: 120000 }); console.log('→', `${out}_${n}.png`); };
  if (scen === 'all' || scen === 'title') await snap('title');
  if (scen !== 'title') {
    await p.evaluate(() => window.__z.startGame());
    await p.waitForTimeout(2500);
    await snap('play');
    for (const [id, n] of [['thompson', 'thompson'], ['mg42', 'mg42'], ['trench', 'trench']]) {
      await p.evaluate((id) => { window.__z.takeGun(id); }, id);
      await p.waitForTimeout(1200);
      await snap(n);
    }
    await p.evaluate(() => { const z = window.__z; z.P.yaw = Math.PI; for (let i = 0; i < 6; i++) z.spawnZombie(5); z.G.zombies.forEach((zz, i) => { zz.x = Math.sin(i) * 3; zz.z = 12 + i * 1.5; }); });
    await p.waitForTimeout(4000);
    await snap('zombies');
    await p.evaluate(() => { const z = window.__z; z.P.x = 12; z.P.z = -2; z.P.yaw = 0.3; z.P.pitch = 0; });
    await p.waitForTimeout(1500);
    await snap('barn');
  }
  console.log(logs.slice(0, 30).join('\n'));
  await b.close();
})();
