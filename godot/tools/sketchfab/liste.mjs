// La liste « En attente de Sketchfab » (décembre 2026) : pièces du craft, rue, jardins, bâtiments, butin, décor qui raconte,
// ville vivante, métro. Modèles CC BY 4.0 ou CC0 (auteurs dans CREDITS.md), sans texte anglais ni marque.
//
//   cd godot/tools/sketchfab && npm i && node liste.mjs [id …]          → godot/assets/<dossier>/<nom>.glb
//   node liste.mjs --info [id …]   → mesures du modèle brut + planche de ses textures (dossier .cache/info/)
//
// Chaque modèle est remis à sa vraie taille (h = hauteur, l = plus grande longueur, en mètres), posé au sol (y = 0) et
// centré ; trop lourd → simplifié (meshopt) jusqu'à `tri` triangles ; textures en WebP (`tex` px au plus) ;
// objets fixes : maillages de même matière fusionnés (moins d'appels de dessin, le PC du propriétaire n'a pas de carte graphique).
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';
import { NodeIO, getBounds } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { metalRough, prune, dedup, textureCompress, cloneDocument, weld, simplify, flatten, join, compactPrimitive, palette } from '@gltf-transform/functions';
import { MeshoptSimplifier } from 'meshoptimizer';
import sharp from 'sharp';
import { OBJETS } from './objets.mjs';
import { AEROPORT } from './aeroport.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ASSETS = path.resolve(HERE, '../../assets');
const CACHE = path.resolve(HERE, '.cache');

// id : [uid, réglages] — keep = nœuds gardés (regex sur le nom), drop = nœuds enlevés, h / l = taille réelle,
// tri = triangles au plus (err = écart permis en simplifiant), tex = taille des textures, anim = garder squelette et animations, ry = rotation (degrés),
// efface = rectangles de la texture couleur repeints de leur couleur médiane (texte, marque : [x0, y0, x1, y1] de 0 à 1),
// bout = (min, max, n) => garder ce morceau relié ? (l2 / h2 = taille du morceau seul ; place = le laisser à sa place),
// teinte = [r, g, b, lueur] de la matière, nojoin = garder les morceaux à part (portes qui s'ouvrent)
export const LISTE = {
  ...OBJETS,
  ...AEROPORT,
  // ── 1. le craft : les pièces (≈ 15 à 40 cm, posées sur l'établi)
  'craft/ferraille': ['1e57de80d46442a38c8c5b2fb06888f4', { l: 0.45, tri: 12000 }],   // Scrap Metal, rurre
  'craft/ressort': ['fc3784f48d824164b76693ab01f9d092', { l: 0.16, tri: 8000 }],
  'craft/chassis': ['a22db108f086406ba0deabe35fd4c967', { l: 0.2, tri: 10000 }],      // Skeleton Pistol Grip
  'craft/disque': ['219c51b8284345568e4a5a80156125ef', { l: 0.3, tri: 6000 }],
  'craft/moteur': ['66b2ea9eb6e5468d91d814395036a537', { l: 0.28, tri: 12000, efface: [[0, 0.29, 0.115, 0.38], [0.535, 0.29, 0.66, 0.38]] }],
  'craft/bobine_e': ['22ddb8e02f944fb7b5662f14fdc50e5e', { l: 0.26, tri: 8000 }],     // Cable Spool
  'craft/condo': ['24f534d985f24e9090ae901acfe53add', { l: 0.18, tri: 6000, efface: [[0.42, 0.04, 0.73, 0.36]] }], // Capacitor
  'craft/tube': ['d91a0e517c274641b17f75ae01913336', { l: 0.42, tri: 8000 }],         // 2L Gas Cylinder
  'craft/batterie_l': ['1ec2c58d7a514b5ea779381a5a49e763', { l: 0.3, tri: 10000, efface: [[0, 0.82, 0.315, 1]] }], // Car Battery
  'craft/fiole': ['27c4732f619b4b458638e0405708d4c9', { l: 0.3, tri: 10000 }],        // SciFi Cylinder Canisters
  'craft/pompe': ['76ca12fd7aec4748b96445892b1a5d95', { l: 0.32, tri: 12000 }],       // Water Pump
  'craft/gaz': ['8b34f343620a446db693ffe9eb93449c', { l: 0.4, tri: 8000 }],          // Gas Cylinder, ahmagh2e
  'craft/piezo': ['d593d46b2ad240d5a482ad6944bc3db3', { l: 0.12, tri: 6000 }],        // Lighter (Game Model)
  'craft/tuyau': ['ade8e50bdde04ac6815e7e5f37332515', { l: 0.38, tri: 10000 }],       // Garden Hose - Curled
  'craft/arc': ['6cfcb941316b4ac5a5ba11952c205950', { l: 0.5, tri: 8000 }],          // Recurve Bow
  'craft/charge': ['dab23b02f41f4d67ae06198fe0946c18', { l: 0.26, tri: 8000, efface: [[0.18, 0.94, 0.29, 1]] }], // Pipe Bomb
  'craft/masse_t': ['66b29c557ce04bb0b14bdde2cc204a2f', { l: 0.36, tri: 8000 }],      // Weathered Wrench
  'craft/cuivre': ['d86e390c9d65434ca830fb29ea97b0ad', { l: 0.2, tri: 10000, err: 0.01 }],       // Copper wire
  'craft/cellule': ['251370a5725c41d18e6c507193701fbc', { l: 0.12, tri: 8000 }],      // 18650 cells
  'craft/hampe': ['88e1ab84b33e4a98b69c1c51c24d751a', { l: 0.5, tri: 4000 }],        // Metal Pipe
  'craft/anneau': ['9c7d558004a04d958595470a0173b39e', { l: 0.16, tri: 8000 }],       // 350UH toroidal
  'craft/accu': ['e43322345d39429d82396a8642bb8d70', { l: 0.24, tri: 10000 }],        // Sci-Fi Power Cell Prop
  // ── 4. la rue et les jardins
  'rue/velo': ['5b55b189c3ec4cc3baf427ca937afa84', { l: 1.75, tri: 30000 }],           // Old bicycle, stanislau.see
  'rue/velo2': ['17ab00cb733443a2b552a2b620a68087', { l: 1.75, tri: 30000, err: 0.01 }],
  'rue/boite_lettres': ['d0ca6444213e4c6cbfd754a26d83be32', { h: 1.25, tri: 12000, err: 0.02, efface: [[0.315, 0.875, 0.365, 0.965]] }], // Box letter (France), chabychab
  'rue/abribus': ['2904d92a65b947e7bed44319bc320e84', { h: 2.55, tri: 30000, tex: 2048,   // Modern Bus Stop Shelter, Ottto3ds
    efface: [[0.329, 0.899, 0.559, 0.993], [0.568, 0.899, 0.8, 0.993], [0.827, 0.805, 0.983, 0.896]] }],
  'rue/poubelle_roulettes': ['27ae2319ba184d2588ba015f08058cbc', { keep: 'Bin_01', h: 1.07, tri: 12000 }], // [CC0] Garbage Bin, karlwirbelwind
  'rue/poubelle_roulettes2': ['27ae2319ba184d2588ba015f08058cbc', { keep: 'Bin_02', h: 1.07, tri: 12000 }],
  'rue/hautparleurs': ['ee600f20ed7e48f79deceee2a079941b', { h: 5.5, tri: 20000 }],   // Old Loudspeakers on the Pole, twilightfox
  'rue/sac_sable': ['aff19e0501834ccaaf2c178a0f23751e', { l: 0.62, tri: 3000 }],      // Weathered Sandbag, mark-peters
  'jardin/balancoire': ['d50ec77532da4bb5be9e8445cf4da0f5', { h: 2.3, tri: 20000 }], // Old Swings, crow.bite
  'jardin/toboggan': ['df79bfbdfe06443e8b20ffa35f94a714', { h: 2.1, tri: 20000 }],   // Old Playground Slide, crow.bite
  'jardin/herbe_haute': ['7e2b98aab6064d63bb2fc3fda8450c27', { keep: '^Grass Blade\\.002$', h: 1.1 }],   // Weeds and grass, spoon420
  'jardin/touffe_seche': ['7e2b98aab6064d63bb2fc3fda8450c27', { keep: '^Grass plant brown$' }],
  'jardin/touffe_verte': ['7e2b98aab6064d63bb2fc3fda8450c27', { keep: '^Grass Plant green$' }],
  'jardin/mauvaise_herbe': ['7e2b98aab6064d63bb2fc3fda8450c27', { keep: '^weed\\.001$' }],
  // ── 5. les bâtiments
  'hopital/lit': ['0e974ea6eb9a4c069c56f152ae5162a4', { l: 2.15, tri: 28000 }],       // Hospital Bed, ansh_artis
  'hopital/brancard': ['6ce83644385c46f1968caddf7c9f5715', { l: 2.0, tri: 20000 }],   // Carlos.Maciel
  'hopital/brancard_armee': ['aa9beef8fca84e27a5e34f3f31a9f242', { l: 2.1, tri: 12000 }],
  'hopital/perfusion': ['5cc65c6aed374220b67f7d60e679153e', { drop: '^Crutch', h: 1.9, tri: 10000 }], // Crutch and IV Drip, Matt_LeMoine
  'hopital/housses': ['48d33832605545828f8297b64ddf599d', { l: 6.3, tri: 12000 }],   // body bag, smartinius (5 housses côte à côte)
  'magasin/caisse': ['1efcbed7fd124a89a9265c693d91b655', { tri: 30000 }],            // Cash Register, bretzel44
  'magasin/terminal': ['0691a65af11f41008852691cfebefb1e', { tex: 512, l: 0.17, tri: 6000 }],   // POS-terminal
  'magasin/gondole': ['281dfe46d8cf495c8c6a9649ba344f8c', { keep: 'big_shelve\\.001_', tri: 12000 }],  // General Supermarket - Furniture, leoskateman
  'magasin/gondole_basse': ['281dfe46d8cf495c8c6a9649ba344f8c', { keep: 'big_shelve_general', tri: 8000 }],
  'magasin/congelateur': ['281dfe46d8cf495c8c6a9649ba344f8c', { keep: 'freezer(_door)?\\.001_', tri: 12000 }],
  'magasin/frigo': ['281dfe46d8cf495c8c6a9649ba344f8c', { keep: 'fridge\\.001_', tri: 12000 }],
  'magasin/etal': ['281dfe46d8cf495c8c6a9649ba344f8c', { keep: 'furniture_display\\.001_', tri: 12000 }],
  'magasin/vitrine_frais': ['2b777f898a3d4ee9bf124390f0440b31', { tri: 30000 }],     // Display Case for Groceries
  'magasin/conserves': ['f7562dd4f11f4cbaa2cac58c38a85e1c', { tex: 512, h: 0.11, tri: 6000 }], // Tin can, Yarik16 (sans étiquette)
    'ecole/cartable': ['524d7fc724094ead9f203ed06bae76e1', { h: 0.42, tri: 10000 }],    // School Backpack, MadeByYeshe
  'ecole/tableau': ['34e922aab07a47df9f6032a8ac700cfd', { l: 3.6, tri: 12000, tex: 2048 }], // Blackboard, barism09
  'bureau/armoire_tiroirs': ['d217a4bbdfa2426eb32ebf3b1007a8c3', { keep: '^box_7$', tri: 6000, ry: 180 }], // Filing Cabinet, ahmagh2e
  'bureau/armoire_ouverte': ['d217a4bbdfa2426eb32ebf3b1007a8c3', { keep: '^box_1$', tri: 6000 }],
  'bureau/classeur': ['e46d17161fb349059ce23e9f972e2f67', { tri: 12000 }],
  'bureau/vestiaire': ['cce67ec0e42b417a969869482c5b2d3a', { tri: 20000, nojoin: true }], // Locker Room, ahmagh2e (portes à part)
  'bureau/casiers': ['7f1460adacd346a4a68c3e5f7a5d0d43', { h: 1.8, tri: 20000 }],     // Metal School Lockers
  'bureau/trousse_murale': ['e6177c57f52e4e76970d1349472a21eb', { h: 0.4, tri: 6000 }],
  'camp/lit_camp': ['6c9d6c64d2634ddeabd625d704862175', { l: 1.95, tri: 12000 }],     // Camping bed, Fruitgeoff
  // ── 6. le butin, la caisse mystère
  'butin/trousse': ['9be7228c7dfa4ec08e8dbfea5cbd5b39', { tex: 512, l: 0.3, tri: 6000 }],
  'butin/fusible': ['2c09b1e3e1d6475a99172ebe2f18cd51', { tex: 512, l: 0.14, tri: 6000 }],      // Electronic Fuse
  'butin/badge': ['faef17b5db2845f19847ff6eff6d6a55', { tex: 512, l: 0.4, tri: 6000 }],         // lanyard ID badge
  'butin/caisse_mystere': ['6597d3858df94da698ece8e0038f50b7', { l: 1.2, tri: 12000 }], // Weapons Crate, sousinho
  'butin/cles': ['2dbcae14689b42ba9b55912d8be15326', { tex: 512, l: 0.11, tri: 6000 }],           // Keys, stfuaahil
  'butin/piles': ['d3e533bb1bd948f68bf0a7ead9a5e211', { tex: 512, l: 0.09, tri: 4000, efface: [[0, 0, 0.77, 1]] }],          // AA Battery, HusarL
  // ── 7. le décor qui raconte
  'recit/dictaphone': ['ee1e07ac6f834e8eb0fac87504c4dbb3', { tex: 512, l: 0.14, tri: 7000 }],     // Voice Recorder, zack_taylor
  'recit/porte': ['f2f77bd326c9486eaee65b87e84e9be9', { h: 2.05, tri: 12000 }],      // Old Door, jesperbj
  'recit/papier1': ['7f8b8e5eeb74428f9f326a398baccb5d', { tex: 512, keep: '^Paper_01' }],     // Dirty Crumpled Pieces of Paper
  'recit/papier2': ['7f8b8e5eeb74428f9f326a398baccb5d', { tex: 512, keep: '^Paper_03' }],
  'recit/papier3': ['7f8b8e5eeb74428f9f326a398baccb5d', { tex: 512, keep: '^Paper_05' }],
  'recit/pile_papiers': ['e8b337d31a5a44eaa7265c2dbc63fc1c', { tex: 512, l: 0.32, tri: 4000 }], // Paper Stack
  // ── 8. la ville vivante
  'vivant/corbeau': ['0609852ae9084d8a8643517e4eae68e1', { l: 0.95, anim: true, tri: 4500, err: 0.01 }],    // Animated Crow, emptypen2477
  'vivant/feuilles': ['9b7df4b198854ccb885dd7796011796a', { tri: 20000, err: 0.02 }],            // Leftover tree leaves
  // ── le métro (uid donnés par le propriétaire)
  'souterrain/portillon': ['eed7f05ffcff4251a3f1cbef98342093', { h: 1.05, tri: 20000 }], // Subway Turnstile
  'souterrain/distributeur': ['bd7a03a15df947f6bd40bb89da218e77', { h: 1.85, tri: 20000 }], // train ticket vending machine
  'souterrain/banc': ['af3ba1ecfaa242f3b5eadaa2d5b34932', { l: 1.8, tri: 8000 }],      // Plastic Bench
  'souterrain/ventilation': ['2056ff9f52ec47bcba45c2166e20c84d', { l: 4.5, tri: 30000, anim: true }], // Tunnel ventilation system
};

const OBJAVERSE = 'https://huggingface.co/datasets/allenai/objaverse/resolve/main/';
let objPaths = null;
function objaversePath(uid) {
  if (!objPaths) {
    const f = path.join(CACHE, 'object-paths.json.gz');
    if (!fs.existsSync(f)) execFileSync('curl', ['-sfL', '-o', f, OBJAVERSE + 'object-paths.json.gz']);
    objPaths = JSON.parse(execFileSync('gzip', ['-dc', f], { maxBuffer: 1 << 28 }).toString());
  }
  return objPaths[uid];
}
export async function download(uid) {
  const raw = path.join(CACHE, uid + '.glb');
  if (fs.existsSync(raw) && fs.statSync(raw).size > 0) return raw;
  fs.mkdirSync(CACHE, { recursive: true });
  const h = process.env.SKETCHFAB_TOKEN ? ['-H', 'Authorization: Token ' + process.env.SKETCHFAB_TOKEN] : [];
  try {
    let j = null;
    for (let k = 0; k < 5 && !j; k++) {   // Sketchfab refuse parfois quelques secondes quand on télécharge beaucoup
      try { j = JSON.parse(execFileSync('curl', ['-sf', ...h, `https://api.sketchfab.com/v3/models/${uid}/download`]).toString()); }
      catch { execFileSync('sleep', [String(10 + 10 * k)]); }
    }
    if (!j) throw new Error('refusé');
    if (!j.glb) throw new Error(`${uid} : pas de version glb`);
    execFileSync('curl', ['-sfL', '-o', raw + '.part', j.glb.url]);
    fs.renameSync(raw + '.part', raw);
  } catch (e) {
    const p = objaversePath(uid);
    if (!p) throw new Error(`${uid} : ni Sketchfab ni Objaverse`);
    console.log(`${uid} : par Objaverse`);
    execFileSync('curl', ['-sfL', '-o', raw, OBJAVERSE + p]);
  }
  return raw;
}

export const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ sharp });

function subtree(n, set) { set.add(n); for (const c of n.listChildren()) subtree(c, set); }
export function tris(doc) {
  let t = 0;
  for (const m of doc.getRoot().listMeshes()) for (const p of m.listPrimitives()) {
    const i = p.getIndices(), a = p.getAttribute('POSITION');
    t += Math.floor((i ? i.getCount() : a ? a.getCount() : 0) / 3);
  }
  return t;
}
function cut(doc, keep, drop) {
  const nodes = doc.getRoot().listNodes();
  if (keep) {
    const rx = new RegExp(keep), ks = new Set();
    for (const n of nodes) if (rx.test(n.getName())) subtree(n, ks);
    if (!ks.size) throw new Error(`aucun nœud « ${keep} »`);
    for (const n of [...ks]) { let p = n.getParentNode(); while (p) { ks.add(p); p = p.getParentNode(); } }
    for (const n of nodes) if (!ks.has(n)) n.dispose();
  }
  if (drop) {
    const rx = new RegExp(drop);
    for (const n of doc.getRoot().listNodes()) if (rx.test(n.getName()) || rx.test(n.getMesh()?.getName() || '')) n.dispose();
  }
}
// vraie taille, posé au sol, centré : un nœud « racine » porte l'échelle et le décalage
function normalize(doc, o) {
  const scene = doc.getRoot().getDefaultScene() || doc.getRoot().listScenes()[0];
  const b = getBounds(scene);
  const d = [0, 1, 2].map((i) => b.max[i] - b.min[i]);
  let s = 1;
  if (o.h) s = o.h / d[1];
  else if (o.l) s = o.l / Math.max(...d);
  const root = doc.createNode('racine').setScale([s, s, s]);
  if (o.ry) {
    const a = (o.ry * Math.PI) / 360;
    root.setRotation([0, Math.sin(a), 0, Math.cos(a)]);
  }
  for (const c of scene.listChildren()) { scene.removeChild(c); root.addChild(c); }
  scene.addChild(root);
  // recentrer après la rotation
  const b2 = getBounds(scene);
  root.setTranslation([-(b2.min[0] + b2.max[0]) / 2, -b2.min[1], -(b2.min[2] + b2.max[2]) / 2]);
  return d.map((v) => +(v * s).toFixed(3));
}
// texte ou marque effacé : chaque rectangle est repeint de sa couleur médiane, avec un léger grain
async function efface(doc, rects, mat, toutes = false) {
  const tex = new Set();
  if (toutes) for (const t of doc.getRoot().listTextures()) tex.add(t);         // gravé aussi dans le relief et la brillance
  for (const m of doc.getRoot().listMaterials()) { const t = m.getBaseColorTexture(); if (t && (!mat || new RegExp(mat).test(m.getName()))) tex.add(t); }
  for (const t of tex) {
    const img = sharp(Buffer.from(t.getImage()));
    const { width: w, height: h } = await img.metadata();
    const raw = await img.ensureAlpha().raw().toBuffer();
    for (const [x0, y0, x1, y1] of rects) {
      const X0 = Math.floor(x0 * w), X1 = Math.ceil(x1 * w), Y0 = Math.floor(y0 * h), Y1 = Math.ceil(y1 * h);
      const ch = [[], [], []];
      for (let y = Y0; y < Y1; y++) for (let x = X0; x < X1; x++) for (let k = 0; k < 3; k++) ch[k].push(raw[(y * w + x) * 4 + k]);
      const med = ch.map((a) => a.sort((p, q) => p - q)[a.length >> 1]);
      let seed = 7;
      for (let y = Y0; y < Y1; y++) for (let x = X0; x < X1; x++) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        const n = ((seed >> 16) % 9) - 4;
        for (let k = 0; k < 3; k++) raw[(y * w + x) * 4 + k] = Math.max(0, Math.min(255, med[k] + n));
      }
    }
    t.setImage(new Uint8Array(await sharp(raw, { raw: { width: w, height: h, channels: 4 } }).png().toBuffer())).setMimeType('image/png');
  }
}
// ne garder que certains morceaux d'un maillage (couvercle, goutte…) : morceaux reliés, mesurés dans le modèle déjà remis à
// sa taille ; bout(min, max, nTriangles, matière) → vrai = on garde. Puis il est recentré (et remis à la taille `l2` / `h2`).
function morceaux(doc, bout) {
  const scene = doc.getRoot().getDefaultScene() || doc.getRoot().listScenes()[0];
  const vus = new Set(), originaux = new Map(doc.getRoot().listMeshes().map((m) => [m, m.listPrimitives().map((p) => p.clone())]));
  scene.traverse((n) => {
    let me = n.getMesh(); if (!me) return;
    if (vus.has(me)) { const c = doc.createMesh(me.getName()); for (const p of originaux.get(me)) c.addPrimitive(p.clone()); n.setMesh(c); me = c; }   // maillage partagé par deux objets
    vus.add(me);
    const M = n.getWorldMatrix();
    for (const p of me.listPrimitives()) {
      const a = p.getAttribute('POSITION'), N = a.getCount(), I = p.getIndices(), ix = I ? I.getArray() : Uint32Array.from({ length: N }, (_, i) => i);
      const P = [], cle = new Map(), rep = new Int32Array(N), e = [];
      for (let i = 0; i < N; i++) {
        a.getElement(i, e);
        P.push([0, 1, 2].map((k) => M[k] * e[0] + M[4 + k] * e[1] + M[8 + k] * e[2] + M[12 + k]));
        const c = P[i].map((v) => Math.round(v * 1e4)).join(); if (!cle.has(c)) cle.set(c, i); rep[i] = cle.get(c);
      }
      const pere = Int32Array.from({ length: N }, (_, i) => i), f = (i) => { while (pere[i] !== i) i = pere[i] = pere[pere[i]]; return i; };
      for (let t = 0; t < ix.length; t += 3) { const r = f(rep[ix[t]]); pere[f(rep[ix[t + 1]])] = r; pere[f(rep[ix[t + 2]])] = f(r); }
      const B = new Map();
      for (let t = 0; t < ix.length; t += 3) {
        const r = f(rep[ix[t]]); if (!B.has(r)) B.set(r, { mn: [1e9, 1e9, 1e9], mx: [-1e9, -1e9, -1e9], n: 0 }); const b = B.get(r); b.n++;
        for (let j = 0; j < 3; j++) for (let k = 0; k < 3; k++) { const v = P[ix[t + j]][k]; b.mn[k] = Math.min(b.mn[k], v); b.mx[k] = Math.max(b.mx[k], v); }
      }
      const ok = new Map([...B].map(([r, b]) => [r, bout(b.mn, b.mx, b.n, p.getMaterial()?.getName() || '')])), out = [];
      for (let t = 0; t < ix.length; t += 3) if (ok.get(f(rep[ix[t]]))) out.push(ix[t], ix[t + 1], ix[t + 2]);
      if (!out.length) { me.removePrimitive(p); continue; }
      p.setIndices(doc.createAccessor().setType('SCALAR').setArray(new Uint32Array(out)).setBuffer(doc.getRoot().listBuffers()[0]));
      compactPrimitive(p);
    }
  });
}
export async function make(id, raw, o, outFile) {
  const doc = cloneDocument(await io.read(raw));
  cut(doc, o.keep, o.drop);
  if (o.efface) await efface(doc, o.efface, o.effaceMat, o.effaceTout);                 // effaceMat = seulement cette matière
  if (o.effaces) for (const k in o.effaces) await efface(doc, o.effaces[k], k);   // par matière
  if (o.lisse) for (const m of doc.getRoot().listMaterials()) m.setNormalTexture(null).setMetallicRoughnessTexture(null).setRoughnessFactor(0.45).setMetallicFactor(0.6);   // lisse = sans relief (marque gravée)
  if (o.teinte) for (const m of doc.getRoot().listMaterials()) {
    const [r, g, b, e] = o.teinte;
    m.setBaseColorTexture(null).setBaseColorFactor([r, g, b, 1]).setEmissiveFactor([r * e, g * e, b * e]).setRoughnessFactor(0.15).setMetallicFactor(0);
  }
  if (!o.anim) {
    for (const a of doc.getRoot().listAnimations()) a.dispose();
    for (const s of doc.getRoot().listSkins()) s.dispose();
  }
  await doc.transform(metalRough(), dedup(), prune());
  if (o.palette) { for (const m of doc.getRoot().listMaterials()) m.setDoubleSided(false); await doc.transform(palette({ min: 1 })); }
  if (!o.anim) await doc.transform(flatten(), ...(o.nojoin ? [] : [join()]), prune());
  const t0 = tris(doc), max = o.tri || 20000;
  if (t0 > max) {
    await MeshoptSimplifier.ready;
    await doc.transform(weld(), simplify({ simplifier: MeshoptSimplifier, ratio: max / t0, error: o.err || 0.002, lockBorder: false }));
  }
  let dims = normalize(doc, o);
  if (o.bout) {
    morceaux(doc, o.bout); await doc.transform(prune());
    if (!o.place) dims = normalize(doc, { l: o.l2, h: o.h2 });   // place : garder sa place dans le modèle entier
  }
  await doc.transform(textureCompress({ encoder: sharp, targetFormat: 'webp', quality: 86, resize: [o.tex || 1024, o.tex || 1024] }), prune());
  fs.mkdirSync(path.dirname(outFile), { recursive: true });
  if (o.trou) { trouer(doc, o.trou); await doc.transform(prune()); }
  await io.write(outFile, doc);
  console.log(`${id} : ${(fs.statSync(outFile).size / 1e6).toFixed(2)} Mo, ${t0} → ${tris(doc)} tri, ${dims.join(' × ')} m`);
}
// Retire les triangles tout entiers dans une boîte [x0, y0, z0, x1, y1, z1] du modèle fini (l'écusson d'une marque).
function trouer(doc, b) {
  let nb = 0;
  for (const n of doc.getRoot().listNodes()) if (n.getMesh()) for (const p of n.getMesh().listPrimitives()) {
    const a = p.getAttribute('POSITION'), m = n.getWorldMatrix(), ix = p.getIndices().getArray(), out = [], v = [];
    const dans = (i) => { a.getElement(i, v); for (let k = 0; k < 3; k++) { const w = m[k] * v[0] + m[4 + k] * v[1] + m[8 + k] * v[2] + m[12 + k]; if (w < b[k] || w > b[k + 3]) return false; } return true; };
    for (let t = 0; t < ix.length; t += 3) if (dans(ix[t]) && dans(ix[t + 1]) && dans(ix[t + 2])) nb++; else out.push(ix[t], ix[t + 1], ix[t + 2]);
    if (out.length < ix.length) p.setIndices(doc.createAccessor().setType('SCALAR').setArray(new Uint32Array(out)).setBuffer(doc.getRoot().listBuffers()[0]));
  }
  console.log(`  ${nb} triangles retirés`);
}
export async function info(id, raw) {
  const doc = await io.read(raw), r = doc.getRoot();
  const sc = r.getDefaultScene() || r.listScenes()[0], b = getBounds(sc);
  const d = [0, 1, 2].map((i) => +(b.max[i] - b.min[i]).toFixed(3));
  const named = r.listNodes().filter((n) => n.getMesh()).map((n) => n.getName());
  console.log(`${id} : ${tris(doc)} tri, ${d.join(' × ')}, ${r.listMaterials().length} mat, ${r.listTextures().length} tex, ` +
    `anim ${r.listAnimations().map((a) => a.getName()).join(',') || '-'} | ${named.slice(0, 14).join(', ')}${named.length > 14 ? ` … (${named.length})` : ''}`);
  // planche des textures couleur
  const imgs = [];
  for (const m of r.listMaterials()) { const t = m.getBaseColorTexture(); if (t && t.getImage()) imgs.push(t.getImage()); }
  if (!imgs.length) return;
  const T = 256, cols = Math.min(imgs.length, 6), rows = Math.ceil(Math.min(imgs.length, 18) / cols);
  const parts = [];
  for (let i = 0; i < Math.min(imgs.length, 18); i++) {
    try {
      const buf = await sharp(Buffer.from(imgs[i])).resize(T, T, { fit: 'fill' }).png().toBuffer();
      parts.push({ input: buf, left: (i % cols) * T, top: Math.floor(i / cols) * T });
    } catch {}
  }
  const dir = path.join(CACHE, 'info');
  fs.mkdirSync(dir, { recursive: true });
  await sharp({ create: { width: cols * T, height: rows * T, channels: 3, background: '#000' } }).composite(parts).jpeg({ quality: 80 })
    .toFile(path.join(dir, id.replace('/', '_') + '.jpg'));
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2), inf = args.includes('--info');
  const only = args.filter((a) => !a.startsWith('--'));
  for (const [id, [uid, o]] of Object.entries(LISTE)) {
    if (only.length && !only.some((x) => id === x || id.startsWith(x + '/'))) continue;
    try {
      const raw = await download(uid);
      if (inf) await info(id, raw);
      else await make(id, raw, o, path.join(ASSETS, id + '.glb'));
    } catch (e) { console.log(`${id} : ÉCHEC ${e.message}`); }
  }
}
