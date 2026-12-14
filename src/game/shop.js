// Économie : points (touches, kills), postes d'achat d'armes au mur, portes blindées payantes.
import * as T from 'three';
import { scene } from '../core/engine.js';
import { ctex } from '../core/assets.js';
import { on, emit } from '../core/events.js';
import { dev } from '../core/input.js';
import * as SND from '../core/audio.js';
import { POINTS, WEAPONS, TEST_PTS, TEST_LOW } from './config.js';
import { tOn } from '../core/settings.js';
import { P, G } from './state.js';
import { takeGun, gunInstance } from './weapons.js';
import { spike } from './director.js';
import { STATIONS, DOORS, ZONES } from '../world/layout.js';
import { openDoorCells, closeDoorCells, invalidateNav } from '../world/grid.js';

// ------------------------------------------------------------------ points
export function addPts(n) { P.points += n; emit('points', n); }
on('hit', () => addPts(POINTS.hit));
on('kill', ({ z, head, how }) => addPts((how === 'knife' ? POINTS.knife : head ? POINTS.head : POINTS.kill) + (z.type === 'brute' ? POINTS.brute : 0)));

export function pay(cost) {
  if (tOn('pts') && P.points - cost < TEST_LOW) P.points = TEST_PTS + cost;   // mode test : points illimités
  if (P.points < cost) { SND.deny(); emit('message', { text: 'PAS ASSEZ DE POINTS', color: '#ff6450' }); return false; }
  addPts(-cost); return true;
}

// ------------------------------------------------------------------ postes d'achat au mur
const WALLDIR = { N: [0, -1], S: [0, 1], E: [1, 0], O: [-1, 0] };
export function buildStations() {
  for (const s of STATIONS) {
    const [dx, dz] = WALLDIR[s.wall];
    // le panneau est collé au mur, côté pièce ; le joueur l'utilise depuis la case devant
    const cx = s.x + 0.5 + dx * 0.48, cz = s.z + 0.5 + dz * 0.48;
    const g = new T.Group(); g.position.set(cx, 1.5, cz); g.rotation.y = Math.atan2(-dx, -dz); scene.add(g);
    const w = WEAPONS[s.gun];
    const board = ctex(512, 256, (c) => {
      c.fillStyle = '#15181b'; c.fillRect(0, 0, 512, 256);
      c.strokeStyle = '#3c4246'; c.lineWidth = 10; c.strokeRect(5, 5, 502, 246);
      c.fillStyle = '#2b2f33'; for (let x = 30; x < 512; x += 60) c.fillRect(x, 60, 6, 130);      // râtelier
      c.font = 'bold 38px Impact,Arial Narrow,sans-serif'; c.textAlign = 'center'; c.fillStyle = '#e3ddcc'; c.fillText(w.name.toUpperCase(), 256, 230);
      c.fillStyle = '#ffd84a'; c.font = 'bold 32px Impact,sans-serif'; c.fillText(s.cost + ' POINTS', 256, 46);
    });
    const p = new T.Mesh(new T.PlaneGeometry(1.7, 0.85), new T.MeshStandardMaterial({ map: board, roughness: 0.7, emissive: 0xffffff, emissiveMap: board, emissiveIntensity: 0.3 }));
    p.position.z = 0.01; g.add(p); s.board = p.material;
    const m = gunInstance(s.gun, false); m.g.scale.setScalar(1.2); m.g.rotation.y = Math.PI / 2; m.g.position.set(0, -0.02, 0.09); g.add(m.g);
    s.use = { x: s.x + 0.5, z: s.z + 0.5 };
  }
}

// ------------------------------------------------------------------ portes
export function openDoor(d) {
  d.open = true; d.anim = 0;
  openDoorCells(d); invalidateNav();
  for (const z of d.zones) if (!ZONES[z].open) { ZONES[z].open = true; emit('zoneOpened', z); }
  for (const s of [1, -1]) d['led' + s].material.color.setHex(0x30ff60);
  SND.door();
  spike(1.2, 'porte');                // ouvrir une zone réveille ce qu'il y a derrière
}
export function resetShop() {
  for (const k in ZONES) ZONES[k].open = k === 'sas';
  for (const d of DOORS) {
    if (!d.open) continue;
    d.open = false; d.anim = 0; closeDoorCells(d);
    d.mesh.slab.visible = true; d.mesh.slab.position.y = d.h / 2;
    for (const s of [1, -1]) d['led' + s].material.color.setHex(0xffb020);
  }
  invalidateNav();
}

// ------------------------------------------------------------------ que peut-on utiliser ici ?
export const KEY = () => (dev.last === 'pad' ? '<span class="k X">X</span>' : dev.last === 'touch' ? '<span class="k kb">ACTION</span>' : '<span class="k kb">E</span>');
export function nearInteract() {
  for (const d of DOORS) {
    if (d.open || (d.secret && !d.shown)) continue;
    const c = d.mesh.center, half = d.mesh.width / 2 + 0.6;
    const along = d.mesh.alongX ? Math.abs(P.x - c.x) : Math.abs(P.z - c.z), across = d.mesh.alongX ? Math.abs(P.z - c.z) : Math.abs(P.x - c.x);
    if (along > half || across > 1.9) continue;
    if (d.locked) return { text: () => `<span class="no">${d.sealed ? 'Sortie condamnée' : 'Accès verrouillé'}</span> · ${d.label}`, use: () => SND.deny() };
    return {
      text: () => `${KEY()} Ouvrir · ${d.label}` + (d.cost ? ` <em>[${d.cost}]</em>` : '') + (P.points < d.cost ? ' <span class="no">· pas assez</span>' : ''),
      use: () => { if (pay(d.cost)) openDoor(d); },
    };
  }
  for (const s of STATIONS) {
    if (Math.hypot(P.x - s.use.x, P.z - s.use.z) > 1.5) continue;
    const w = WEAPONS[s.gun], own = P.guns.find((g) => g.id === s.gun), cost = own ? Math.round(s.cost / 2) : s.cost;
    return {
      text: () => (own ? `${KEY()} Munitions · ${w.name} <em>[${cost}]</em>` : `${KEY()} Acheter · ${w.name} <em>[${cost}]</em>`) + (P.points < cost ? ' <span class="no">· pas assez</span>' : ''),
      use: () => {
        if (own && own.res >= w.res && own.mag >= w.mag) return;
        if (!pay(cost)) return;
        if (own) { own.res = w.res; SND.buy(); } else { takeGun(s.gun); SND.buy(); }
        emit('buy', s.gun);
      },
    };
  }
  return null;
}

/** Les postes s'allument quand on s'approche. */
export function updateStations() {
  // (pas de vraie lumière : chaque lumière en plus coûte cher sur un PC portable)
  for (const s of STATIONS) { const d = Math.hypot(P.x - s.use.x, P.z - s.use.z); s.board.emissiveIntensity = 0.3 + (d < 6 ? 0.5 * (1 - d / 6) : 0); }
}
