// Le bowling, ses esprits et l'Aspire Z : modèles Sketchfab (CC BY 4.0, auteurs dans CREDITS.md).
//   cd godot/tools/sketchfab && npm i && node bowling.mjs [nom …]     → godot/assets/bowling/<nom>.glb
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { weld, prune } from '@gltf-transform/functions';
import fs from 'node:fs';
import { download, make, io } from './liste.mjs';
const OUT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../assets/bowling');
export const DECOR = {
  quille:    { uid: '028ccb945012460aa9056ffda5b53e20', by: 'teriologia', h: 0.38, tri: 900, tex: 512 },
  boule1:    { uid: 'a804776436c24d80823429bc5602d201', by: 'Yanez-Designs', keep: /Ball1/, h: 0.216, tri: 2300, tex: 256 },
  boule2:    { uid: 'a804776436c24d80823429bc5602d201', by: 'Yanez-Designs', keep: /Ball2/, h: 0.216, tri: 2300, tex: 256 },
  boule3:    { uid: 'a804776436c24d80823429bc5602d201', by: 'Yanez-Designs', keep: /Ball3/, h: 0.216, tri: 2300, tex: 256 },
  boule4:    { uid: 'a804776436c24d80823429bc5602d201', by: 'Yanez-Designs', keep: /Ball4/, h: 0.216, tri: 2300, tex: 256 },
  boule5:    { uid: 'a804776436c24d80823429bc5602d201', by: 'Yanez-Designs', keep: /Ball5/, h: 0.216, tri: 2300, tex: 256 },
  canape:    { uid: '74c2ed79edd846418f7bec5759609a0f', by: 'Lazanja', l: 2.1, tri: 9000 },
  borne:     { uid: '69409b165c2c418c8f78a5b32cec5c02', by: 'erdmdgdln', coupe: [/cable|priz|Kablo/, -0.13, -0.13], h: 1.75, tri: 9000 },
  pince:     { uid: '1bb221027d914639907eb6ea7f1551af', by: 'reinhold', h: 1.95, tri: 14000 },
  jukebox:   { uid: '127cd1a00ca143af9db9cf4e58ddd956', by: 'I_Live', h: 1.55, tri: 12000 },
  popcorn:   { uid: '039185662b954bb48dbeb8ea75713b87', by: 'paolo.mercoglia', h: 1.65, tri: 9000 },
  tabouret:  { uid: 'aaf556f40f634719bc80a331d2799e4f', by: 'Saandy', h: 0.78, tri: 2500 },
  ours:      { uid: 'e84b12b4ac20402aaf4d40f2219cd0e2', by: 'hectopod', l: 0.7, tri: 9000 },
  cuve:      { uid: '9043d7516953498ea001f74914e50db8', by: 'snowykov', drop: /Tube|Wheels/, h: 0.5, tri: 4000 },
  esprit:    { uid: '67721fcce38644438b678e6c906e2738', by: 'muppe5', h: 2.0, tri: 11000, err: 0.08, drop: /Torus/, lisse: true },
  chaines:   { uid: '67721fcce38644438b678e6c906e2738', by: 'muppe5', h: 2.0, tri: 15000, err: 0.08, lisse: true },
};
// Sommets séparés à chaque face : on jette les normales, on soude, on refait des normales lisses (sinon rien ne se simplifie).
async function lisser(raw) {
  const doc = await io.read(raw);
  for (const m of doc.getRoot().listMeshes()) for (const p of m.listPrimitives()) for (const a of ['NORMAL', 'TANGENT', 'COLOR_0', 'TEXCOORD_1']) p.setAttribute(a, null);
  await doc.transform(weld());
  for (const m of doc.getRoot().listMeshes()) for (const p of m.listPrimitives()) {
    const pos = p.getAttribute('POSITION').getArray(), ix = p.getIndices().getArray(), cle = new Map(), id = new Int32Array(pos.length / 3), n = [];
    for (let i = 0; i < id.length; i++) {
      const k = [0, 1, 2].map((j) => pos[i * 3 + j].toFixed(5)).join(); if (!cle.has(k)) { cle.set(k, n.length); n.push([0, 0, 0]); } id[i] = cle.get(k);
    }
    for (let t = 0; t < ix.length; t += 3) {
      const [a, b, c] = [ix[t], ix[t + 1], ix[t + 2]].map((i) => [pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2]]);
      const u = b.map((v, j) => v - a[j]), w = c.map((v, j) => v - a[j]), x = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]];
      for (let j = 0; j < 3; j++) for (let k = 0; k < 3; k++) n[id[ix[t + j]]][k] += x[k];
    }
    const out = new Float32Array(pos.length);
    for (let i = 0; i < id.length; i++) { const v = n[id[i]], l = Math.hypot(...v) || 1; for (let j = 0; j < 3; j++) out[i * 3 + j] = v[j] / l; }
    p.setAttribute('NORMAL', doc.createAccessor().setType('VEC3').setArray(out).setBuffer(doc.getRoot().listBuffers()[0]));
  }
  const f = raw.replace('.glb', '.lisse.glb'); await io.write(f, doc); return f;
}
// Retire des matières (le câble, la prise) et les triangles qui dépassent d'un côté, puis recentre.
async function couper(f, [mats, x0, z0]) {
  const doc = await io.read(f), r = doc.getRoot(); let lo = [9, 9, 9], hi = [-9, -9, -9];
  for (const n of r.listNodes()) if (n.getMesh()) for (const p of n.getMesh().listPrimitives()) {
    if (mats.test(p.getMaterial()?.getName() || '')) { n.getMesh().removePrimitive(p); continue; }
    const a = p.getAttribute('POSITION').getArray(), m = n.getWorldMatrix(), ix = p.getIndices().getArray(), out = [];
    const w = (i, k) => m[k] * a[i * 3] + m[4 + k] * a[i * 3 + 1] + m[8 + k] * a[i * 3 + 2] + m[12 + k];
    for (let t = 0; t < ix.length; t += 3) {
      const T = [ix[t], ix[t + 1], ix[t + 2]]; if (T.some((i) => w(i, 0) < x0 || w(i, 2) < z0)) continue;
      out.push(...T); for (const i of T) for (let k = 0; k < 3; k++) { lo[k] = Math.min(lo[k], w(i, k)); hi[k] = Math.max(hi[k], w(i, k)); }
    }
    p.setIndices(doc.createAccessor().setType('SCALAR').setArray(new Uint32Array(out)).setBuffer(r.listBuffers()[0]));
  }
  const sc = r.getDefaultScene() || r.listScenes()[0], W = doc.createNode('W').setTranslation([-(lo[0] + hi[0]) / 2, -lo[1], -(lo[2] + hi[2]) / 2]);
  for (const n of sc.listChildren()) { sc.removeChild(n); W.addChild(n); } sc.addChild(W);
  await doc.transform(prune()); await io.write(f, doc); console.log('coupé', lo, hi);
}
const args = process.argv.slice(2);
for (const [id, o] of Object.entries(DECOR)) if (!args.length || args.includes(id)) {
  try { let raw = await download(o.uid); if (o.lisse) raw = await lisser(raw); await make(id, raw, o, `${OUT}/${id}.glb`); if (o.lisse) fs.rmSync(raw); if (o.coupe) await couper(`${OUT}/${id}.glb`, o.coupe); } catch (e) { console.log(id, 'RATÉ', String(e).slice(0, 200)); }
}
