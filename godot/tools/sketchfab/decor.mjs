// Décor de 2026 : véhicules récents de la ville et objets du labo, modèles Sketchfab (CC BY 4.0, auteurs dans CREDITS.md).
//
//   cd godot/tools/sketchfab && npm i && node decor.mjs [nom …]     → godot/assets/ville/<nom>.glb, godot/assets/labo/<nom>.glb
//
// Un pack qui contient plusieurs véhicules est découpé : un fichier par véhicule (la carrosserie et ses roues).
// Textures ramenées à 1024 px en WebP (2048 pour les grandes pièces), restes supprimés.
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { NodeIO, getBounds } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { metalRough, prune, dedup, textureCompress, cloneDocument } from '@gltf-transform/functions';
import sharp from 'sharp';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ASSETS = path.resolve(HERE, '../../assets');
const CACHE = path.resolve(HERE, '.cache');

// [dossier, uid Sketchfab, { fichier: nœud à garder (null = tout le modèle) }, taille max des textures, roues à rattacher]
const PACKS = [
  ['ville', '20f9af9b8a404d5cb022ac6fe87f21f5', {          // Generic passenger car pack, comrade1280
    berline: 'Sedan Body', suv: 'SUV Body', citadine: 'Hatchback Body', pickup: 'Pickup Body', monospace: 'minivan body',
    familiale: 'Wagon Body', compacte: 'Compact Body', tout_terrain: 'Offroad Body', coupe: 'Coupe Body' }, 1024, true],
  ['ville', '8ff2a13f30914932a70c7950cfa58465', {          // Generic civil service vehicles pack, comrade1280
    police: 'police_sedan', ambulance: 'ambulance', pompiers: 'fire_truck', bus: 'citybus', taxi: 'taxi' }, 1024, false],
  ['ville', 'ad16f7085cb047b494997cf9efed5059', {          // Free Burned Police Cars, kryik1023
    police_brulee: 'Object004', police_retournee: 'Object005' }, 1024, false],
  ['labo', '62f6779cb7e448b19aaf58544c3c7218', { baie_serveurs: null }, 1024, false],        // Server Rack, Spellkaze
  ['labo', '561abc2fc95941609fc7bc6f232895c2', { ordinateur: null }, 1024, false],           // Desktop Computer, tylerhalterman
  ['labo', '675f34f7304e4d92812a41e9750539aa', { chaise_bureau: null }, 1024, false],        // Office Chair Modern, thethieme
  ['labo', '2435e338bf7541a4b919e53df50eeeea', { microscope: null }, 1024, false],           // Microscope, veerubyinc
  ['labo', '4759b716961d4e9d904088ddb5ff8360', { panneaux_virus: null }, 1024, false],       // Warning Signs | Virus Laboratory, nakedsingularity
  ['labo', '6c5d3bde09dd4f55ad973d8429441190', { armoire_labo: null }, 1024, false],         // Laboratory Cabinet Storage, nakedsingularity
  ['labo', '81f4750839c74cb0bb088de8ff79cd11', { masque_gaz: null }, 1024, false],           // Gas Mask "Hamster", DenisKorablyov
  ['labo', 'd5aa2d0ead914e8794a7d46acc12d2d9', { extincteur: null }, 1024, false],           // Modern Fire Extinguisher, louir-muir
  // le souterrain (étape 14 bis e, décembre 2026)
  ['souterrain', 'eeccd33aab144e76937c1ebdbc1faa74', { rame: null }, 1024, false],          // Subway Car (R62A), subink
];

// Objaverse (allenai/objaverse sur Hugging Face) : les modèles Sketchfab publiés sous licence libre, avec la même uid.
// Sert quand l'API de Sketchfab refuse la clé : même modèle, même licence (vérifiée dans ses métadonnées).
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

async function download(uid) {
  // curl : passe par le proxy du réseau s'il y en a un (fetch de Node ne le fait pas)
  const raw = path.join(CACHE, uid + '.glb');
  if (fs.existsSync(raw) && fs.statSync(raw).size > 0) return raw;
  fs.mkdirSync(CACHE, { recursive: true });
  const h = process.env.SKETCHFAB_TOKEN ? ['-H', 'Authorization: Token ' + process.env.SKETCHFAB_TOKEN] : [];
  try {
    const j = JSON.parse(execFileSync('curl', ['-sf', ...h, `https://api.sketchfab.com/v3/models/${uid}/download`]).toString());
    if (!j.glb) throw new Error(`${uid} : pas de version glb`);
    execFileSync('curl', ['-sfL', '-o', raw, j.glb.url]);
  } catch (e) {
    const p = objaversePath(uid);
    if (!p) throw new Error(`${uid} : ni Sketchfab ni Objaverse`);
    console.log(`${uid} : par Objaverse`);
    execFileSync('curl', ['-sfL', '-o', raw, OBJAVERSE + p]);
  }
  return raw;
}

const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ sharp });

function subtree(n, set) { set.add(n); for (const c of n.listChildren()) subtree(c, set); }

async function piece(src, folder, out, want, size, wheels) {
  const doc = cloneDocument(src);
  const root = doc.getRoot();
  if (want) {
    const nodes = root.listNodes();
    const target = nodes.find((n) => n.getName() === want);
    if (!target) throw new Error(`${out} : nœud « ${want} » introuvable`);
    const keep = new Set();
    subtree(target, keep);
    if (wheels) {
      // roues posées à part dans le pack : celles qui sont sous la carrosserie
      const b = getBounds(target);
      for (const n of nodes) {
        if (!/^wheel/i.test(n.getName()) || keep.has(n)) continue;
        const w = getBounds(n);
        const c = [(w.min[0] + w.max[0]) / 2, (w.min[2] + w.max[2]) / 2];
        if (c[0] > b.min[0] - 0.2 && c[0] < b.max[0] + 0.2 && c[1] > b.min[2] - 0.2 && c[1] < b.max[2] + 0.2) subtree(n, keep);
      }
    }
    // garder aussi les parents (leurs transformations)
    for (const n of [...keep]) {
      let p = n.getParentNode();
      while (p) { keep.add(p); p = p.getParentNode(); }
    }
    for (const n of nodes) if (!keep.has(n)) n.dispose();
  }
  await doc.transform(metalRough(), dedup(), prune(),
    textureCompress({ encoder: sharp, targetFormat: 'webp', quality: 86, resize: [size, size] }), prune());
  const dir = path.join(ASSETS, folder);
  fs.mkdirSync(dir, { recursive: true });
  const f = path.join(dir, out + '.glb');
  await io.write(f, doc);
  console.log(`${folder}/${out}.glb : ${(fs.statSync(f).size / 1e6).toFixed(2)} Mo`);
}

const only = process.argv.slice(2);
for (const [folder, uid, pieces, size, wheels] of PACKS) {
  const names = Object.keys(pieces).filter((k) => !only.length || only.includes(k));
  if (!names.length) continue;
  const src = await io.read(await download(uid));
  for (const k of names) await piece(src, folder, k, pieces[k], size, wheels);
}
