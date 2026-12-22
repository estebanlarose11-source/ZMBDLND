// Armes de corps à corps et mobilier du clubhouse : modèles Sketchfab (CC BY 4.0, auteurs dans CREDITS.md).
//
//   cd godot/tools/sketchfab && npm i && node melee.mjs [nom …]     → godot/assets/melee/<nom>.glb, assets/club/<nom>.glb
//   node melee.mjs --points <dossier>     écrit les sommets bruts (pour choisir l'orientation)
//
// Une arme : le manche en bas, la main droite à l'origine, la lame vers +Y, le tranchant vers -Z, en mètres.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { getBounds } from '@gltf-transform/core';
import { metalRough, prune, dedup, textureCompress, flatten, join, weld, simplify } from '@gltf-transform/functions';
import { MeshoptSimplifier } from 'meshoptimizer';
import sharp from 'sharp';
import { download, io, tris, make } from './liste.mjs';

const OUT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../assets');
// haut : du manche vers la tête, avant : le côté qui frappe (repère du modèle d'origine) ; len : longueur (m) le long de Y ; main : où se tient la main droite, part de la longueur
export const ARMES = {
  couteau:   { uid: 'couteau', by: 'jeu', haut: [0, 0, -1], avant: [0, -1, 0], len: 0.33, main: 0.07, tri: 6000 },      // assets/game/models/gun_knife.glb
  machette:  { uid: 'e3e3efb43edd4257afca9ee227c5299e', by: 'milacetious', haut: [-1, 0, 0], avant: [0, 0, 1], len: 0.62, main: 0.12, tri: 12000 },
  batte:     { uid: 'dc61bb833e8d497fb18501b613aa210f', by: 'KaiDevvy', haut: [0, 1, 0], avant: [0, 0, -1], len: 0.86, main: 0.10, tri: 16000, err: 0.03 },
  golf:      { uid: '567173a89da94e628a30bacb1ef1469f', by: 'jollygolf', haut: [0, -1, -0.64], avant: [1, 0, 0], len: 0.98, main: 0.10, tri: 9000 },
  hache:     { uid: '81952c47d9484aa09adb5bebc327f3d5', by: 'Slayer4Demons', haut: [1, 0, 0], avant: [0, 0, -1], len: 0.84, main: 0.10, tri: 9000 },
  barre:     { uid: '7be0661092ae444882d19814e5de2853', by: 'Ericwallbank', haut: [0, 0, 1], avant: [0, 1, 0], len: 0.68, main: 0.14, tri: 9000 },
  katana:    { uid: 'aec45be9d79d4c0885c2ec7fb106fd4b', by: 'SuperiorOne', drop: /scabbard|sageo/i, haut: [1, 0, 0], avant: [0, 1, 0], len: 0.98, main: 0.17, tri: 12000 },
  poele:     { uid: 'dbac7c1a1a5f4b79a1cb8bdacdd42aff', by: 'GameDevNick', haut: [-130, -18, -35], avant: [0, -1, 0], len: 0.50, main: 0.14, tri: 9000 },
  pelle:     { uid: '7cf472435d454bbcad276fa4fc7ca832', by: 'tediuminteractive', haut: [0, -1, 0], avant: [0, 0, 1], len: 1.02, main: 0.16, tri: 9000 },
  cle:       { uid: 'bed49123b1f741d5a9ac0fd72deacfd6', by: 'topfrank2013', haut: [0, 0, -1], avant: [1, 0, 0], len: 0.62, main: 0.14, tri: 10000 },
  hachoir:   { uid: '8b3a394b1e6741e187e15b8dc5075b54', by: '3dsofsan', haut: [-0.853, -0.52, 0], avant: [0.52, -0.853, 0], len: 0.36, main: 0.18, tri: 9000 },
  tronco:    { uid: 'c416cedfb5bb4889a3374e01dbd021d5', by: 'EmanuelRestrepoVelez', haut: [0, 0, 1], avant: [0, -1, 0], len: 0.86, main: 0.10, tri: 16000, err: 0.03 },
};
// mobilier : options de liste.mjs (h = hauteur, l = plus grande longueur, en mètres)
export const DECOR = {
  sac_golf:  { uid: '12113d34eca34f619dfcafaf9ae36a2a', by: 'mikethornley', h: 1.12, tri: 14000 },
  voiturette: { uid: 'c47ccbe5107d4d8f92b3caaf93f3d9cc', by: 'mikethornley', h: 1.85, tri: 12000 },
  coupes:    { uid: '07b46238d3d34842af48ad817f38f341', by: 'Mad_Lobster_Workshop', h: 0.42, tri: 9000 },
  bar:       { uid: 'e3fe5390541649a0bb4dee299e3b07e7', by: 'chris_models', l: 3.6, tri: 14000 },
  fauteuil:  { uid: 'b7235310a7a74d10b591b85a1b16437b', by: 'gluma', h: 0.78, tri: 9000 },
};
const norme = (v) => v.map((x) => x / Math.hypot(...v)), vect = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
// rotation qui mène « haut » sur +Y et « avant » sur -Z (matrice par colonnes de glTF)
function matrice(haut, avant) {
  const y = norme(haut); const d = avant[0] * y[0] + avant[1] * y[1] + avant[2] * y[2];
  const z = norme(avant.map((v, i) => -(v - y[i] * d))); const x = vect(y, z);
  return [x[0], y[0], z[0], 0, x[1], y[1], z[1], 0, x[2], y[2], z[2], 0, 0, 0, 0, 1];
}

async function lire(o) {
  const doc = await io.read(await download(o.uid)); const r = doc.getRoot();
  for (const n of r.listNodes()) {
    if (!n.getMesh()) continue;
    const noms = []; let p = n; while (p) { noms.push(p.getName()); p = p.getParentNode(); }
    const nm = noms.join('|');
    if ((o.drop && o.drop.test(nm)) || (o.keep && !o.keep.test(nm))) n.setMesh(null);
  }
  for (const a of r.listAnimations()) a.dispose();
  for (const n of r.listNodes()) if (n.getSkin()) n.setSkin(null);
  for (const s of r.listSkins()) s.dispose();
  await doc.transform(metalRough(), dedup(), prune(), flatten(), join(), weld());
  return doc;
}
async function arme(id, o) {
  const doc = await lire(o); const r = doc.getRoot(); const t0 = tris(doc);
  if (t0 > o.tri) { await MeshoptSimplifier.ready; await doc.transform(simplify({ simplifier: MeshoptSimplifier, ratio: o.tri / t0, error: o.err || 0.002 })); }
  await doc.transform(textureCompress({ encoder: sharp, targetFormat: 'webp', quality: 88, resize: [o.tex || 1024, o.tex || 1024] }), prune());
  const sc = r.getDefaultScene() || r.listScenes()[0]; const W = doc.createNode('W');
  for (const n of sc.listChildren()) { sc.removeChild(n); W.addChild(n); }
  sc.addChild(W); W.setMatrix(matrice(o.haut, o.avant));
  let b = getBounds(sc); const k = o.len / (b.max[1] - b.min[1]); W.setScale([k, k, k]); b = getBounds(sc);
  W.setTranslation([-(b.min[0] + b.max[0]) / 2 + (o.dx || 0), -b.min[1] - o.len * o.main, -(b.min[2] + b.max[2]) / 2 + (o.dz || 0)]);
  b = getBounds(sc); const f = `${OUT}/melee/${id}.glb`; fs.mkdirSync(path.dirname(f), { recursive: true }); await io.write(f, doc);
  console.log(`${id} : ${(fs.statSync(f).size / 1e6).toFixed(2)} Mo, ${t0} → ${tris(doc)} tri, ${b.min.map((v) => v.toFixed(2))} → ${b.max.map((v) => v.toFixed(2))}`);
}
const args = process.argv.slice(2);
if (args[0] === '--points') {
  for (const [id, o] of Object.entries({ ...ARMES, ...DECOR })) {
    if (args[2] && !args.slice(2).includes(id)) continue;
    const doc = await io.read(await download(o.uid)); const P = []; const noms = [];
    console.log(id, 'anim', doc.getRoot().listAnimations().map((a) => a.getName()).join(','), 'mat', doc.getRoot().listMaterials().map((m) => m.getName()).join(','));
    let k = 0;
    for (const n of doc.getRoot().listNodes()) { const m = n.getMesh(); if (!m) continue; const M = n.getWorldMatrix(); noms.push(n.getName());
      for (const p of m.listPrimitives()) { const a = p.getAttribute('POSITION'); const v = [0, 0, 0];
        const pas = Math.max(1, Math.floor(a.getCount() / 9000));
        for (let i = 0; i < a.getCount(); i += pas) { a.getElement(i, v); P.push(...[0, 1, 2].map((j) => M[j] * v[0] + M[4 + j] * v[1] + M[8 + j] * v[2] + M[12 + j]), k); } } k++; }
    fs.writeFileSync(`${args[1]}/${id}.bin`, Buffer.from(new Float32Array(P).buffer)); console.log('  ', noms.slice(0, 30).join(' | '));
  }
} else {
  for (const [id, o] of Object.entries(ARMES)) if (!args.length || args.includes(id)) await arme(id, o);
  for (const [id, o] of Object.entries(DECOR)) if (!args.length || args.includes(id)) await make(id, await download(o.uid), o, `${OUT}/club/${id}.glb`);
}
