// Prépare la version PC (Godot) à partir du jeu web : mêmes données, mêmes modèles.
//   node godot/tools/prepare.mjs
// → godot/data/game.json (plan du complexe, réglages, armes, zombies) et copie des modèles / images des zombies.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const G = path.resolve(HERE, '..'), ROOT = path.resolve(G, '..');
const imp = (p) => import(pathToFileURL(path.join(ROOT, p)).href);

const L = await imp('src/world/layout.js');
const C = await imp('src/game/config.js');
const Z = await imp('src/game/zgen.js');

// les 5 zombies (copie de ZTYPES de src/game/puppet.js)
const ZTYPES = {
  civil:    { h: 1.80, hp: 1.0,  speed: 1.0,  dmg: 1.0, weight: 3 },
  femme:    { h: 1.70, hp: 0.9,  speed: 1.08, dmg: 0.9, weight: 2.4 },
  blouse:   { h: 1.78, hp: 1,    speed: 0.95, dmg: 1,   weight: 2.2 },          // PC seulement : scientifique en blouse (zombie.gd, MODELS)
  soldat:   { h: 1.82, hp: 1.1,  speed: 1.0,  dmg: 1.0, weight: 2.6 },
  hazmat:   { h: 1.8,  hp: 1.6,  speed: 0.62, dmg: 1.2, weight: 1.8, slow: true },   // modèle 3D Sketchfab (zombie.gd, MODELS)
  brute:    { h: 2.18, hp: 2.6,  speed: 0.8,  dmg: 1.7, weight: 0, brute: true },
};

const data = {
  BOUNDS: L.BOUNDS, ZONES: L.ZONES, ROOMS: L.ROOMS, DOORS: L.DOORS, OBSTACLES: L.OBSTACLES, STATIONS: L.STATIONS,
  SPAWNS: L.SPAWNS, ITEMS: L.ITEMS, SERUMS: L.SERUMS, PLAN_WALL: L.PLAN_WALL, BOX: L.BOX, START: L.START,
  MODES: C.MODES, THREAT: C.THREAT, POINTS: C.POINTS, TEST_PTS: C.TEST_PTS, TEST_LOW: C.TEST_LOW, WEAPONS: C.WEAPONS,
  BOX_COST: C.BOX_COST, BOX_POOL: C.BOX_POOL, START_WEAPON: C.START_WEAPON, MAX_GUNS: C.MAX_GUNS,
  ZTYPES, ZBONES: Z.ZBONES, ZGEN: Z.ZGEN,
};
fs.writeFileSync(path.join(G, 'data/game.json'), JSON.stringify(data));

const copy = (from, to) => { fs.mkdirSync(path.dirname(to), { recursive: true }); fs.copyFileSync(from, to); };
for (const f of fs.readdirSync(path.join(ROOT, 'assets/models'))) if (f.endsWith('.glb')) copy(path.join(ROOT, 'assets/models', f), path.join(G, 'assets/game/models', f));
for (const f of fs.readdirSync(path.join(ROOT, 'assets/zombies'))) if (f.endsWith('.webp')) copy(path.join(ROOT, 'assets/zombies', f), path.join(G, 'assets/game/zombies', f));
console.log('ok', (fs.statSync(path.join(G, 'data/game.json')).size / 1024).toFixed(0) + ' Ko');
