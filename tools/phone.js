// Essai sur un téléphone simulé (en largeur, écran tactile) : node tools/phone.js <sortie>
const { chromium, devices } = require('playwright');
const path = require('path');
const out = process.argv[2] || '/tmp/zmbp';
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const ctx = await b.newContext({ ...devices['Pixel 7 landscape'] });
  const p = await ctx.newPage();
  const logs = [];
  p.on('pageerror', (e) => logs.push('ERREUR: ' + e.message + '\n' + (e.stack || '').split('\n').slice(0, 4).join('\n')));
  p.on('console', (m) => { if (m.type() === 'error') logs.push('console: ' + m.text()); });
  await p.goto((process.env.URL || 'file://' + path.resolve(__dirname, '../dist/zmbland.html')) + '?debug&nomsaa');
  await p.waitForFunction(() => window.__z, null, { timeout: 300000 });
  const vp = p.viewportSize(); console.log('écran', vp);
  await p.waitForTimeout(1500);
  await p.screenshot({ path: out + '_titre.png' });
  await p.tap('#' + (process.env.MODE || 'm_normal'));
  await p.waitForTimeout(2500);
  const cdp = await ctx.newCDPSession(p);
  const touch = (type, pts) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: pts.map(([x, y, id]) => ({ x, y, id })) });
  const before = await p.evaluate(() => ({ x: __z.P.x, z: __z.P.z, yaw: __z.P.yaw, mag: __z.P.guns[0].mag }));
  // pouce gauche : avancer ; doigt droit : tourner
  await touch('touchStart', [[150, 250, 1]]);
  for (let i = 0; i < 6; i++) { await touch('touchMove', [[150, 250 - i * 9, 1]]); await p.waitForTimeout(60); }
  await p.waitForTimeout(1200);
  await touch('touchStart', [[150, 196, 1], [560, 200, 2]]);
  for (let i = 0; i < 8; i++) { await touch('touchMove', [[150, 196, 1], [560 + i * 10, 200, 2]]); await p.waitForTimeout(50); }
  await p.screenshot({ path: out + '_jeu.png' });
  await touch('touchEnd', []);
  const fire = await p.evaluate(() => { const r = document.querySelector('.tb.fire').getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; });
  for (let i = 0; i < 3; i++) { await touch('touchStart', [[fire[0], fire[1], 3]]); await p.waitForTimeout(90); await touch('touchEnd', []); await p.waitForTimeout(300); }
  const after = await p.evaluate(() => ({ x: __z.P.x, z: __z.P.z, yaw: __z.P.yaw, mag: __z.P.guns[0].mag, dev: document.body.className }));
  console.log('avant', JSON.stringify(before), '\naprès', JSON.stringify(after));
  await p.evaluate(() => { __z.threat.cooldown = 999; __z.P.yaw = 0; __z.spawn('brute', 3.2, 'walk', 0, -0.7); __z.spawn('femme', 4.5, 'walk', 0, 1); });
  await p.waitForTimeout(1200);
  await p.screenshot({ path: out + '_zombies.png' });
  const pz = await p.evaluate(() => { const r = document.querySelector('.tb.pause').getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; });
  await touch('touchStart', [[pz[0], pz[1], 4]]); await touch('touchEnd', []);
  await p.waitForTimeout(600);
  await p.screenshot({ path: out + '_pause.png' });
  console.log(logs.join('\n'));
  await b.close();
})();
