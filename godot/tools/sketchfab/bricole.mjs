// Établi et armes bricolées : vrais modèles Sketchfab (licence CC BY 4.0, auteurs dans CREDITS.md).
//
//   cd godot/tools/sketchfab && npm i && node bricole.mjs [id …]     → godot/assets/bricole/<id>.glb
//
// Chaque modèle est allégé (textures en WebP, maillages fusionnés par matériau, triangles réduits si besoin), puis
// tourné et mis à l'échelle : l'arme vise -Z, le haut est +Y, en mètres, le centre de sa boîte à l'origine (comme les
// anciens modèles faits en code de bricole.gd). L'établi : en mètres, posé au sol (y = 0), le panneau à outils vers -Z,
// le devant (où se tient le joueur) vers +Z. Les ancres (bout du canon, mire, mains) sont dans SKF de bricole.gd.
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { NodeIO, getBounds } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { metalRough, prune, dedup, textureCompress, flatten, join, weld, simplify } from '@gltf-transform/functions';
import { MeshoptSimplifier } from 'meshoptimizer';
import sharp from 'sharp';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const OUT = path.resolve(HERE, '../../assets/bricole');
const CACHE = path.resolve(HERE, '.cache');

// id du jeu → modèle Sketchfab. rot = rotation (degrés, X puis Y puis Z) pour viser -Z ; len = longueur voulue en mètres
// (le long de Z ; établi : le long de X) ; keep / drop = nœuds gardés / enlevés ; tris = triangles au plus ;
// tex = taille des textures ; hue = teinte des matériaux lumineux tournée (degrés) et couleur de leur lueur ;
// glass = couleur des vitres (matériaux transparents), qui luisent un peu de cette couleur.
export const ITEMS = {
  etabli:    { uid: '9fbc30ba31a546fe9370e6de2dcc0707', by: 'OliverTriplett', name: 'Old Work Bench',
               rot: [0, -90], len: 2.05, bench: true, tex: 1024 },
  riveteuse: { uid: '92469b95a180407e87d2eb7dbc12c6f1', by: 'kutejnikov', name: 'Silent Nail Gun',
               rot: [0, -90], len: 0.40, tex: 1024 },
  lancescie: { uid: '7bb1e97f5f204c449a87fd7305d8aa83', by: 'ajepson', name: 'R.I.P. Saw',
               rot: [0, 180], len: 0.66, tex: 1024 },
  impulsion: { uid: 'e2c072b89454484bace2b7675f7577a2', by: 'ChristianRudorff', name: 'Improvised Lightgun',
               rot: [0, 0], len: 0.62, tex: 1024, tris: 18000 },
  acide:     { uid: '9c46e3ec5a01483ca1000beca4620a93', by: 'PabloDebusschere', name: 'Chemical Launcher',
               rot: [0, 180], len: 0.62, drop: /(^|\|)(round|lenses|scope_rear_plate|scope_front_plate)_lowpoly(\||$)/, tex: 1024, tris: 18000, glass: [0.3, 1.0, 0.2] },
  chalumeau: { uid: '5054829f46a14bf28f70f27424327c71', by: 'skudgee', name: 'Flamethrower',
               rot: [0, 180], len: 0.80, tex: 1024 },
  arbalete:  { uid: 'd480e45befc84d9bb56f52a4b516c122', by: 'Badboy17Aiden', name: 'Crossbow rigged and animated',
               rot: [0, 90], len: 0.78, drop: /arm/i, tex: 1024, tris: 16000 },
  masse:     { uid: '3561fa37547045bbaa663b54ef52fb16', by: 'Lagst', name: 'Electric Melee Weapons',
               rot: [-90, -21, 90], len: 0.80, keep: /Warhammer/, tex: 1024 },
  baton:     { uid: '40539f43c4d247f981b90303406847c8', by: 'KyleMan', name: 'Cyber-Futuristic Staff',
               rot: [-90, 0], len: 1.15, tex: 512, tris: 20000, hue: [185, [0.35, 0.75, 1.0]] },
};

async function download(uid) {
  // curl : passe par le proxy du réseau s'il y en a un (fetch de Node ne le fait pas)
  const raw = path.join(CACHE, uid + '.glb');
  if (fs.existsSync(raw) && fs.statSync(raw).size > 0) return raw;
  fs.mkdirSync(CACHE, { recursive: true });
  const h = process.env.SKETCHFAB_TOKEN ? ['-H', 'Authorization: Token ' + process.env.SKETCHFAB_TOKEN] : [];
  const j = JSON.parse(execFileSync('curl', ['-sf', ...h, `https://api.sketchfab.com/v3/models/${uid}/download`]).toString());
  if (!j.glb) throw new Error(`${uid} : pas de version glb`);
  execFileSync('curl', ['-sfL', '-o', raw, j.glb.url]);
  return raw;
}

const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ sharp });

// produit de quaternions [x, y, z, w]
function qmul([a1, b1, c1, d1], [a2, b2, c2, d2]) {
  return [d1 * a2 + a1 * d2 + b1 * c2 - c1 * b2, d1 * b2 - a1 * c2 + b1 * d2 + c1 * a2,
    d1 * c2 + a1 * b2 - b1 * a2 + c1 * d2, d1 * d2 - a1 * a2 - b1 * b2 - c1 * c2];
}
// quaternion d'une rotation X (a) puis Y (b) puis Z (c), en degrés : q = qZ · qY · qX
function quat(ax, by, cz = 0) {
  const h = (d) => (d * Math.PI) / 360;
  const qx = [Math.sin(h(ax)), 0, 0, Math.cos(h(ax))], qy = [0, Math.sin(h(by)), 0, Math.cos(h(by))];
  const qz = [0, 0, Math.sin(h(cz)), Math.cos(h(cz))];
  return qmul(qz, qmul(qy, qx));
}

// matériaux lumineux (cristal, liquide) : teinte de leurs textures tournée, lueur de la couleur voulue
async function recolor(doc, hue, glow) {
  const done = new Set();
  for (const m of doc.getRoot().listMaterials()) {
    const e = m.getEmissiveFactor();
    const lit = Math.max(...e) > 0.05 || m.getAlphaMode() === 'BLEND';
    if (!lit) continue;
    if (Math.max(...e) > 0.05) m.setEmissiveFactor(glow);
    for (const t of [m.getBaseColorTexture(), m.getEmissiveTexture()]) {
      if (!t || done.has(t)) continue;
      done.add(t);
      t.setImage(await sharp(Buffer.from(t.getImage())).modulate({ hue }).png().toBuffer()).setMimeType('image/png');
    }
  }
}

async function build(id, it) {
  const doc = await io.read(await download(it.uid));
  const root = doc.getRoot();
  // nœuds gardés / enlevés (maillages seulement : les parents gardent leurs transformations)
  for (const n of root.listNodes()) {
    const m = n.getMesh();
    if (!m) continue;
    let names = [], p = n;
    while (p) { names.push(p.getName()); p = p.getParentNode(); }
    const nm = names.join('|');
    if ((it.drop && it.drop.test(nm)) || (it.keep && !it.keep.test(nm))) n.setMesh(null);
  }
  // pas d'animation ni de squelette : l'arme reste dans sa pose de départ (le jeu l'anime lui-même)
  for (const a of root.listAnimations()) a.dispose();
  for (const n of root.listNodes()) if (n.getSkin()) n.setSkin(null);
  for (const s of root.listSkins()) s.dispose();
  if (it.hue) await recolor(doc, it.hue[0], it.hue[1]);
  if (it.glass) for (const m of root.listMaterials()) {
    if (m.getAlphaMode() !== 'BLEND') continue;
    m.setBaseColorFactor([...it.glass, 0.7]);
    m.setEmissiveFactor(it.glass.map((v) => v * 0.45));
  }
  await doc.transform(metalRough(), dedup(), prune(), flatten(), join(), weld());
  if (it.tris) {
    let n = 0;
    for (const m of root.listMeshes()) for (const p of m.listPrimitives()) n += (p.getIndices()?.getCount() ?? p.getAttribute('POSITION').getCount()) / 3;
    if (n > it.tris) await doc.transform(simplify({ simplifier: MeshoptSimplifier, ratio: it.tris / n, error: 0.002, lockBorder: true }));
  }
  await doc.transform(textureCompress({ encoder: sharp, targetFormat: 'webp', quality: 86, resize: [it.tex, it.tex] }), prune());
  // un nœud « W » porte toute la scène : rotation, échelle, centrage
  const scene = root.listScenes()[0];
  const W = doc.createNode('W');
  for (const n of scene.listChildren()) { scene.removeChild(n); W.addChild(n); }
  scene.addChild(W);
  W.setRotation(quat(...it.rot));
  let b = getBounds(scene);
  const along = it.bench ? 0 : 2;
  const k = it.len / (b.max[along] - b.min[along]);
  W.setScale([k, k, k]);
  b = getBounds(scene);
  const c = [0, 1, 2].map((i) => (b.min[i] + b.max[i]) / 2);
  if (it.bench) c[1] = b.min[1];                // établi posé au sol
  W.setTranslation([-c[0], -c[1], -c[2]]);
  b = getBounds(scene);
  fs.mkdirSync(OUT, { recursive: true });
  const f = path.join(OUT, id + '.glb');
  await io.write(f, doc);
  let tris = 0, prims = 0;
  for (const m of root.listMeshes()) for (const p of m.listPrimitives()) { prims++; tris += (p.getIndices()?.getCount() ?? 0) / 3; }
  console.log(`bricole/${id}.glb : ${(fs.statSync(f).size / 1e6).toFixed(2)} Mo, ${Math.round(tris)} triangles, ${prims} morceaux,` +
    ` boîte ${b.min.map((v) => v.toFixed(3))} → ${b.max.map((v) => v.toFixed(3))}`);
}

const only = process.argv.slice(2);
for (const [id, it] of Object.entries(ITEMS)) {
  if (only.length && !only.includes(id)) continue;
  await build(id, it);
}
