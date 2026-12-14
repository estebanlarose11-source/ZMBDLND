// Essai automatique : node tools/play.js <dossier de sortie> [étapes…]
// Ouvre dist/zmbland.html dans Chromium sans écran, relève les erreurs, joue un peu et prend des captures.
// Étapes : title, start[:hard], shot:<nom>, wait:<ms>, eval:<code>, look:<yaw>,<pitch>, tp:<x>,<z>
const { chromium } = require('playwright');
const path = require('path');
const out = process.argv[2] || '/tmp/zmb';
const steps = process.argv.slice(3);
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 960, height: 540 } });
  const logs = [];
  p.on('console', (m) => { if (m.type() !== 'log' || logs.length < 40) logs.push(m.type() + ': ' + m.text()); });
  p.on('pageerror', (e) => logs.push('ERREUR: ' + e.message + '\n' + (e.stack || '').split('\n').slice(0, 4).join('\n')));
  await p.goto('file://' + path.resolve(__dirname, '../dist/zmbland.html') + '?debug&nomsaa');
  const t0 = Date.now();
  await p.waitForFunction(() => window.__z || document.querySelector('#load')?.textContent.includes('Erreur'), null, { timeout: 300000 }).catch(() => {});
  console.log('chargé en', ((Date.now() - t0) / 1000).toFixed(1), 's');
  for (const s of steps) {
    const [k, ...rest] = s.split(':'); const a = rest.join(':');
    if (k === 'shot') { await p.screenshot({ path: `${out}_${a}.png`, timeout: 180000 }); console.log('→', `${out}_${a}.png`); }
    else if (k === 'wait') await p.waitForTimeout(+a);
    else if (k === 'start') await p.evaluate((d) => window.__z.startGame(d || 'normal'), a);
    else if (k === 'eval') console.log('eval:', JSON.stringify(await p.evaluate(a)));
    else if (k === 'look') await p.evaluate(([y, pi]) => { window.__z.P.yaw = y; window.__z.P.pitch = pi; }, a.split(',').map(Number));
    else if (k === 'tp') await p.evaluate(([x, z]) => { window.__z.P.x = x; window.__z.P.z = z; }, a.split(',').map(Number));
  }
  console.log(logs.slice(0, 40).join('\n'));
  await b.close();
})();
