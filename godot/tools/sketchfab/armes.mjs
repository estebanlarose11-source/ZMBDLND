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
  benelli:  ['225a62190f6043ca975eaa2798ab7e2c', 'Cransh'],        // Benelli M4
  m4a1:     ['662fc74dda2646cfb48fc610705768ef', 'barcodegames'],  // M4A1
  deagle:   ['09a213d8510a42d1b747135e85712eff', '1Matzh'],        // Desert Eagle
  scorpion: ['f2bdfac775344004ad38d0318f0664a4', '1Matzh'],        // CZ Scorpion
  m134:     ['be0238198a6742faaac6055dd24ef90e', '1Matzh'],        // Minigun M134
};
const DROP = /skybox|background|^aim|aimbottom/i;     // décor du pack, jamais vu dans le jeu
const NOCLIP = /inspect|ispect|unequip/i;              // animations que le jeu ne joue pas
const SMALL = /cloth|sleeve|body|watch|glove|arms?_|hardknuckle/i;   // habits : 1024 px suffisent
// Desert Eagle et Benelli : dans la version glb de Sketchfab, l'arme a perdu la transformation de son fichier FBX
// (taille et sens) : sans correction, elle est très loin des mains. [maillages, échelle, décalage, demi-tour autour de X]
const FIX = {
  deagle: [/^Deagle_/, 1e-4, [0, -0.122, -0.04], true],
  benelli: [/TTI_Benelli_M4_0/, 0.01, [0, -0.3, -0.8], false],
};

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
  for (const a of root.listAnimations()) {
    if (!NOCLIP.test(a.getName())) continue;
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
