// Armes en main de 2026 : packs « bras + arme + animations » de Sketchfab (licence CC BY 4.0, auteurs dans CREDITS.md).
//
//   cd godot/tools/sketchfab && npm i && node armes.mjs [id …]      → godot/assets/armes/<id>.glb
//
// Le téléchargement passe par l'API de Sketchfab (jeton : variable SKETCHFAB_TOKEN, ou injecté par le proxy de
// l'environnement de Claude). Chaque pack est allégé : décor du pack enlevé (ciel, fond, viseur d'essai), textures
// ramenées à 2048 px (1024 pour les habits) en WebP, matériaux en métal / rugosité, animations allégées (images
// inutiles enlevées, inspection et rangement de l'arme non utilisés), doublons et restes supprimés.
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { metalRough, prune, dedup, resample, textureCompress } from '@gltf-transform/functions';
import sharp from 'sharp';
import { borrow } from './emprunt.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const OUT = path.resolve(HERE, '../../assets/armes');
const CACHE = path.resolve(HERE, '.cache');

// id du jeu → modèle Sketchfab (uid), auteur
export const PACKS = {
  xd:       ['0d7a343dcb6f401197a73c91aee93f6d', 'Cransh'],        // pistolet Springfield XD
  kdw:      ['ca37ea9148dc4fcc9cc632175d311b23', 'Cransh'],        // pistolet-mitrailleur
  sniper:   ['c15ae8393d824f5b929e3f69691cdd31', 'Cransh'],        // fusil de précision
  ak74:     ['94be8385c402474cacd39bc096c6ca14', 'Cransh'],        // AK-74M
  saiga:    ['8c911e4dbe9145dfaf7b269bb351f6b4', 'Cransh'],        // Saiga-12
  m4a1:     ['662fc74dda2646cfb48fc610705768ef', 'barcodegames'],  // M4A1
  deagle:   ['09a213d8510a42d1b747135e85712eff', '1Matzh'],        // Desert Eagle
  scorpion: ['f2bdfac775344004ad38d0318f0664a4', '1Matzh'],        // CZ Scorpion
  m134:     ['be0238198a6742faaac6055dd24ef90e', '1Matzh'],        // Minigun M134
  spas12:   ['3e5ebbd4ace24f2e92eadb7252927b31', 'DuqueCD7'],      // SPAS-12 (pack « Saps-12 »)
};
// gestes qui manquent à un pack, pris dans un autre pack de Cransh (mêmes bras, voir emprunt.mjs) :
// id → [[uid source, geste source, nom donné, repos source, repos du pack, { os de l'arme source : os de l'arme du pack }]]
const BORROW = {
  xd: [['dad2ee1250054a63adaa81918887c0fe', 'FN_Run', 'Armature|FPS_Pistol_Run', 'FN_Walk', 'FPS_Pistol_Idle', { Main: 'PBody', Mag: 'Pmag' }]],
  saiga: [['74e30b71e4a049b2a82b9d18f58e623c', 'Saiga_Run', 'Armature|Saiga_Run', 'Saiga_Idle', 'Saiga_Idle', {}]],
  sniper: [
    ['5f2d0ed780a94724b36ab505f7564057', 'Arms_FPS_Anim_Run', 'Rig|SRifle_Run', 'Arms_FPS_Anim_Idle', 'SRifle_Idle', { ACRRifle: 'Body', Pmag: 'Mag' }],
    ['5f2d0ed780a94724b36ab505f7564057', 'Arms_FPS_Anim_Draw', 'Rig|SRifle_Draw', 'Arms_FPS_Anim_Idle', 'SRifle_Idle', { ACRRifle: 'Body', Pmag: 'Mag' }]],
};
const DROP = /skybox|background|^aim|aimbottom/i;     // décor du pack, jamais vu dans le jeu
const NOCLIP = /inspect|ispect|unequip/i;              // animations que le jeu ne joue pas
const SMALL = /cloth|sleeve|body|watch|glove|shirt|arms?_|hardknuckle/i;   // habits : 1024 px suffisent
// Desert Eagle : dans la version glb de Sketchfab, l'arme a perdu la transformation de son fichier FBX
// (taille et sens) : sans correction, elle est très loin des mains. [maillages, échelle, décalage, demi-tour autour de X]
const FIX = {
  deagle: [/^Deagle_/, 1e-4, [0, -0.122, -0.04], true],
};
// SPAS-12 : sa crosse repliée passe au-dessus de l'arme et cache la visée : enlevée. Morceaux du maillage (parties
// d'un seul tenant), numérotés du plus gros au plus petit. [maillage, numéros]
const CUT = {
  spas12: [/Saps-12.*Weapon/, [2, 10, 13, 26, 8, 9]],
};
// animations mises bout à bout en une seule (rechargement cartouche par cartouche : entrée, 2 cartouches, sortie),
// puis animations que le jeu ne joue pas
const SEQ = {
  spas12: { Comando_ReloadSeq: ['Comando_IdleToReload', 'Comando_Reload', 'Comando_Reload', 'Comando_ReloadToIdle'] },
};
const NOCLIP_OF = {
  spas12: /Comando_(Hold|Accion_Fire|IdleToReload|Reload|ReloadToIdle)$/,
};

function cut(root, rx, list) {
  for (const mesh of root.listMeshes()) {
    if (!rx.test(mesh.getName())) continue;
    for (const p of mesh.listPrimitives()) {
      const pos = p.getAttribute('POSITION'), idx = p.getIndices();
      const n = pos.getCount();
      const par = new Int32Array(n).map((_, i) => i);
      const f = (i) => { while (par[i] !== i) { par[i] = par[par[i]]; i = par[i]; } return i; };
      const u = (a, b) => { a = f(a); b = f(b); if (a !== b) par[a] = b; };
      // sommets au même endroit = soudés (coutures des UV)
      const key = new Map(); const v = [0, 0, 0];
      for (let i = 0; i < n; i++) {
        pos.getElement(i, v);
        const k = v.map((x) => Math.round(x * 1e4)).join(',');
        if (key.has(k)) u(i, key.get(k)); else key.set(k, i);
      }
      const ia = idx.getArray();
      for (let t = 0; t < ia.length; t += 3) { u(ia[t], ia[t + 1]); u(ia[t + 1], ia[t + 2]); }
      const cnt = new Map();
      for (let i = 0; i < n; i++) { const r = f(i); cnt.set(r, (cnt.get(r) || 0) + 1); }
      const order = [...cnt.entries()].sort((a, b) => b[1] - a[1]).map((e) => e[0]);
      const dead = new Set(list.map((k) => order[k]));
      const out = [];
      for (let t = 0; t < ia.length; t += 3) if (!dead.has(f(ia[t]))) out.push(ia[t], ia[t + 1], ia[t + 2]);
      idx.setArray(new (ia.constructor)(out));
      console.log(`  ${mesh.getName()} : ${ia.length / 3} → ${out.length / 3} triangles`);
    }
  }
}

function concat(doc, name, parts) {
  const root = doc.getRoot();
  const buf = root.listBuffers()[0];
  const segs = [];
  let t0 = 0;
  for (const p of parts) {
    const a = root.listAnimations().find((x) => x.getName().endsWith(p));
    if (!a) throw new Error(`animation ${p} introuvable`);
    let len = 0;
    for (const s of a.listSamplers()) len = Math.max(len, s.getInput().getMax([])[0]);
    segs.push({ a, t0, len });
    t0 += len + 1 / 60;
  }
  // tous les os animés dans l'une des parties ; un os absent d'une partie garde sa pose de repos pendant celle-ci
  const targets = new Map();
  for (const { a } of segs) for (const c of a.listChannels()) {
    const path = c.getTargetPath();
    if (path === 'weights') continue;
    targets.set(c.getTargetNode().getName() + ':' + path, [c.getTargetNode(), path]);
  }
  const out = doc.createAnimation(name);
  for (const [node, path] of targets.values()) {
    const ts = [], vs = [], e = [];
    for (const { a, t0, len } of segs) {
      const ch = a.listChannels().find((c) => c.getTargetNode() === node && c.getTargetPath() === path);
      if (!ch) {
        const v = path === 'rotation' ? node.getRotation() : path === 'scale' ? node.getScale() : node.getTranslation();
        ts.push(t0, t0 + len); vs.push(...v, ...v);
        continue;
      }
      const inp = ch.getSampler().getInput(), outp = ch.getSampler().getOutput();
      const nk = inp.getCount();
      const first = inp.getElement(0, [])[0], last = inp.getElement(nk - 1, [])[0];
      if (first > 1e-4) { ts.push(t0); vs.push(...outp.getElement(0, e)); }
      for (let i = 0; i < nk; i++) { ts.push(t0 + inp.getElement(i, [])[0]); vs.push(...outp.getElement(i, e)); }
      if (last < len - 1e-4) { ts.push(t0 + len); vs.push(...outp.getElement(nk - 1, e)); }
    }
    const comp = path === 'rotation' ? 4 : 3;
    const i = doc.createAccessor().setType('SCALAR').setArray(new Float32Array(ts)).setBuffer(buf);
    const o = doc.createAccessor().setType(comp === 4 ? 'VEC4' : 'VEC3').setArray(new Float32Array(vs)).setBuffer(buf);
    const s = doc.createAnimationSampler().setInput(i).setOutput(o).setInterpolation('LINEAR');
    out.addSampler(s).addChannel(doc.createAnimationChannel().setTargetNode(node).setTargetPath(path).setSampler(s));
  }
  console.log(`  ${name} : ${parts.length} animations, ${t0.toFixed(2)} s`);
}

async function download(id, uid) {
  // curl : passe par le proxy du réseau s'il y en a un (fetch de Node ne le fait pas)
  const raw = path.join(CACHE, id + '.glb');
  if (fs.existsSync(raw) && fs.statSync(raw).size > 0) return raw;
  fs.mkdirSync(CACHE, { recursive: true });
  const h = process.env.SKETCHFAB_TOKEN ? ['-H', 'Authorization: Token ' + process.env.SKETCHFAB_TOKEN] : [];
  const j = JSON.parse(execFileSync('curl', ['-sf', ...h, `https://api.sketchfab.com/v3/models/${uid}/download`]).toString());
  if (!j.glb) throw new Error(`${uid} : pas de version glb`);
  execFileSync('curl', ['-sfL', '-o', raw, j.glb.url]);
  return raw;
}

async function slim(id, src) {
  const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'sharp': sharp });
  const doc = await io.read(src);
  const root = doc.getRoot();
  for (const n of root.listNodes()) {
    const m = n.getMesh();
    if (DROP.test(n.getName()) || (m && DROP.test(m.getName()))) { n.setMesh(null); n.dispose(); }
  }
  // animations inutiles : leurs canaux et leurs images aussi (sinon leurs données restent dans le fichier)
  if (CUT[id]) cut(root, ...CUT[id]);
  for (const [name, parts] of Object.entries(SEQ[id] || {})) concat(doc, name, parts);
  for (const [uid, clip, name, sRef, dRef, gun] of BORROW[id] || []) {
    await borrow(doc, await download(uid, uid), clip, name, sRef, dRef, gun);
  }
  for (const a of root.listAnimations()) {
    if (!NOCLIP.test(a.getName()) && !(NOCLIP_OF[id] && NOCLIP_OF[id].test(a.getName()))) continue;
    for (const c of a.listChannels()) c.dispose();
    for (const sm of a.listSamplers()) sm.dispose();
    a.dispose();
  }
  if (FIX[id]) {
    // mise à l'échelle des sommets de l'arme, demi-tour autour de X (y, z → −y, −z) s'il le faut, décalage
    const [rx, k, t, flip] = FIX[id];
    const f = flip ? -1 : 1;
    const done = new Set();
    for (const mesh of root.listMeshes()) {
      if (!rx.test(mesh.getName())) continue;
      for (const p of mesh.listPrimitives()) {
        for (const [sem, sc] of [['POSITION', k], ['NORMAL', 1], ['TANGENT', 1]]) {
          const a = p.getAttribute(sem);
          if (!a || done.has(a)) continue;
          done.add(a);
          const e = [];
          for (let i = 0; i < a.getCount(); i++) {
            a.getElement(i, e);
            e[0] *= sc; e[1] *= f * sc; e[2] *= f * sc;
            if (sem === 'POSITION') { e[0] += t[0]; e[1] += t[1]; e[2] += t[2]; }
            a.setElement(i, e);
          }
        }
      }
    }
  }
  // une image par image d'animation sur 736 os : on ne garde que les images utiles (le mouvement reste le même)
  await doc.transform(metalRough(), dedup(), resample({ tolerance: 2e-4 }), prune());
  // habits en 1024 px, arme en 2048 px
  const small = new Set();
  for (const mesh of root.listMeshes()) {
    if (!SMALL.test(mesh.getName())) continue;
    for (const p of mesh.listPrimitives()) {
      const mat = p.getMaterial();
      if (!mat) continue;
      for (const t of [mat.getBaseColorTexture(), mat.getNormalTexture(), mat.getMetallicRoughnessTexture(),
        mat.getOcclusionTexture(), mat.getEmissiveTexture()]) if (t) small.add(t);
    }
  }
  const tex = root.listTextures();
  tex.forEach((t, i) => t.setName(`${small.has(t) ? 's' : 'g'}${i}`));
  await doc.transform(
    textureCompress({ encoder: sharp, targetFormat: 'webp', quality: 86, resize: [1024, 1024], pattern: /^s\d+$/ }),
    textureCompress({ encoder: sharp, targetFormat: 'webp', quality: 88, resize: [2048, 2048], pattern: /^g\d+$/ }),
    prune(),
  );
  // accessoires laissés seuls par resample (anciennes images d'animation) : prune() ne les enlève pas tous
  for (const a of root.listAccessors()) if (a.listParents().every((p) => p === root)) a.dispose();
  fs.mkdirSync(OUT, { recursive: true });
  const out = path.join(OUT, id + '.glb');
  await io.write(out, doc);
  console.log(`${id} : ${(fs.statSync(src).size / 1e6).toFixed(1)} Mo → ${(fs.statSync(out).size / 1e6).toFixed(1)} Mo`);
}

const want = process.argv.slice(2);
for (const [id, [uid]] of Object.entries(PACKS)) {
  if (want.length && !want.includes(id)) continue;
  await slim(id, await download(id, uid));
}
