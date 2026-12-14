// La grille du complexe (1 case = 1 m) : ce qui est sol, mur, obstacle ou porte.
// Sert aux collisions, au trajet des balles et au chemin des zombies (champ de distances au joueur).
import { BOUNDS, ROOMS, DOORS, OBSTACLES } from './layout.js';
import { clamp } from '../core/util.js';

export const OX = BOUNDS.x0, OZ = BOUNDS.z0, NX = BOUNDS.x1 - BOUNDS.x0, NZ = BOUNDS.z1 - BOUNDS.z0;
export const WALL = 99;
export const solidH = new Float32Array(NX * NZ).fill(WALL); // hauteur de ce qui bloque (0 = sol libre)
export const ceil = new Float32Array(NX * NZ);               // hauteur du plafond (0 = pas une pièce)
export const zoneOf = new Array(NX * NZ).fill(null);         // nom de la zone de chaque case
export const doorOf = new Array(NX * NZ).fill(null);         // porte qui occupe la case

export const idx = (i, j) => (i < 0 || j < 0 || i >= NX || j >= NZ ? -1 : j * NX + i);
export const cellAt = (x, z) => idx(Math.floor(x - OX), Math.floor(z - OZ));
const each = (r, fn) => { for (let z = r[1]; z < r[3]; z++) for (let x = r[0]; x < r[2]; x++) { const c = cellAt(x + 0.5, z + 0.5); if (c >= 0) fn(c, x, z); } };

export function buildGrid() {
  for (const room of ROOMS) each(room.r, (c) => { solidH[c] = 0; ceil[c] = room.ceil; zoneOf[c] = room.zone; });
  for (const d of DOORS) {
    // la porte prend la hauteur de plafond la plus basse de ses voisines
    let h = 9; each(d.r, (c, x, z) => { for (const n of [cellAt(x - 0.5, z + 0.5), cellAt(x + 1.5, z + 0.5), cellAt(x + 0.5, z - 0.5), cellAt(x + 0.5, z + 1.5)]) if (n >= 0 && ceil[n] > 0) h = Math.min(h, ceil[n]); });
    d.h = Math.min(3, h);
    each(d.r, (c) => { doorOf[c] = d; ceil[c] = h === 9 ? 3.4 : h; solidH[c] = WALL; });
  }
  for (const o of OBSTACLES) each(o.r, (c) => { if (solidH[c] === 0) solidH[c] = o.h; });
}

/** Porte ouverte : ses cases deviennent du sol. */
export function openDoorCells(d) { each(d.r, (c) => { solidH[c] = 0; }); }
export function closeDoorCells(d) { each(d.r, (c) => { solidH[c] = WALL; }); }

export const walkable = (c) => c >= 0 && solidH[c] < 0.3;
export const isWall = (c) => c < 0 || solidH[c] >= WALL;

/** Repousse un cercle (joueur ou zombie, rayon r) hors des cases pleines. */
export function collide(o, r) {
  const i0 = Math.floor(o.x - r - OX), i1 = Math.floor(o.x + r - OX), j0 = Math.floor(o.z - r - OZ), j1 = Math.floor(o.z + r - OZ);
  for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
    const c = idx(i, j);
    if (c >= 0 && solidH[c] < 0.3) continue;
    const x0 = OX + i, x1 = x0 + 1, z0 = OZ + j, z1 = z0 + 1;
    const nx = clamp(o.x, x0, x1), nz = clamp(o.z, z0, z1);
    const dx = o.x - nx, dz = o.z - nz, d2 = dx * dx + dz * dz;
    if (d2 > 1e-10) { if (d2 < r * r) { const d = Math.sqrt(d2); o.x = nx + dx / d * r; o.z = nz + dz / d * r; } }
    else { const l = o.x - x0, rr = x1 - o.x, t = o.z - z0, b = z1 - o.z, m = Math.min(l, rr, t, b); if (m === l) o.x = x0 - r; else if (m === rr) o.x = x1 + r; else if (m === t) o.z = z0 - r; else o.z = z1 + r; }
  }
}

/**
 * Distance parcourue par un rayon (balle) avant de toucher un mur, un obstacle, le sol ou le plafond.
 * Parcours de la grille case par case (DDA) : rapide, même pour un fusil à pompe.
 */
export function rayT(o, d, max) {
  let best = max;
  if (d.y < -1e-6) best = Math.min(best, -o.y / d.y);                      // sol
  let i = Math.floor(o.x - OX), j = Math.floor(o.z - OZ);
  const si = d.x > 0 ? 1 : -1, sj = d.z > 0 ? 1 : -1;
  const tdx = Math.abs(1 / (d.x || 1e-9)), tdz = Math.abs(1 / (d.z || 1e-9));
  let tx = (d.x > 0 ? (OX + i + 1 - o.x) : (o.x - (OX + i))) * tdx;
  let tz = (d.z > 0 ? (OZ + j + 1 - o.z) : (o.z - (OZ + j))) * tdz;
  let t0 = 0;
  for (let n = 0; n < 400 && t0 < best; n++) {
    const c = idx(i, j);
    const t1 = Math.min(tx, tz, best);
    if (c < 0) return Math.min(best, t0);
    const h = solidH[c];
    if (h >= WALL) return Math.min(best, t0);
    const y0 = o.y + d.y * t0, y1 = o.y + d.y * t1;
    if (h > 0) {                                                             // obstacle bas : touché si le rayon passe sous son dessus
      if (y0 < h) return Math.min(best, t0);
      if (y1 < h) return Math.min(best, t0 + (y0 - h) / (y0 - y1) * (t1 - t0));
    }
    const cy = ceil[c];
    if (cy > 0 && y1 > cy && d.y > 0) return Math.min(best, t0 + (cy - y0) / (y1 - y0 || 1e-9) * (t1 - t0));
    t0 = t1;
    if (tx < tz) { i += si; tx += tdx; } else { j += sj; tz += tdz; }
  }
  return best;
}

/** Vrai si rien ne bloque la vue entre deux points (à hauteur donnée). */
export function lineOfSight(ax, ay, az, bx, by, bz) {
  const dx = bx - ax, dy = by - ay, dz = bz - az, L = Math.hypot(dx, dy, dz) || 1e-6;
  return rayT({ x: ax, y: ay, z: az }, { x: dx / L, y: dy / L, z: dz / L }, L) >= L - 0.05;
}

// ------------------------------------------------------------------ chemin des zombies
// Champ de distances : une seule recherche depuis la case du joueur sert à tous les zombies
// (bien plus léger qu'un A* par zombie). Recalculé quand le joueur change de case.
export const dist = new Int32Array(NX * NZ).fill(-1);
const queue = new Int32Array(NX * NZ * 8);
const N8 = [[-1, 0, 10], [1, 0, 10], [0, -1, 10], [0, 1, 10], [-1, -1, 14], [1, -1, 14], [-1, 1, 14], [1, 1, 14]];
let navCell = -2;
export function invalidateNav() { navCell = -2; }

export function updateFlow(px, pz) {
  const start = cellAt(px, pz);
  if (start === navCell || start < 0) return;
  navCell = start;
  dist.fill(-1);
  // recherche en largeur avec coûts 10 (droit) / 14 (diagonale) ; une case améliorée est remise dans la file
  dist[start] = 0; let qh = 0, qt = 0; queue[qt++] = start;
  while (qh < qt) {
    const c = queue[qh++], i = c % NX, j = (c / NX) | 0, dc = dist[c];
    for (const [di, dj, w] of N8) {
      const n = idx(i + di, j + dj); if (n < 0 || !walkable(n)) continue;
      if (di && dj && (!walkable(idx(i + di, j)) || !walkable(idx(i, j + dj)))) continue; // pas de coin coupé
      const nd = dc + w;
      if ((dist[n] < 0 || nd < dist[n]) && qt < queue.length) { dist[n] = nd; queue[qt++] = n; }
    }
  }
}

/** Case voisine qui rapproche le plus du joueur (null si on est déjà sur la case du joueur ou hors du champ). */
export function nextStep(x, z, out) {
  const c = cellAt(x, z); if (c < 0) return false;
  const i = c % NX, j = (c / NX) | 0;
  let best = dist[c] < 0 ? 1e9 : dist[c], bi = -1;
  for (const [di, dj] of N8) {
    const n = idx(i + di, j + dj); if (n < 0 || dist[n] < 0) continue;
    if (di && dj && (!walkable(idx(i + di, j)) || !walkable(idx(i, j + dj)))) continue;
    if (dist[n] < best) { best = dist[n]; bi = n; }
  }
  if (bi < 0) return false;
  out.x = OX + (bi % NX) + 0.5; out.z = OZ + ((bi / NX) | 0) + 0.5;
  return true;
}

/** Distance à pied jusqu'au joueur, en mètres (-1 si inaccessible). */
export const walkDist = (x, z) => { const c = cellAt(x, z); return c < 0 || dist[c] < 0 ? -1 : dist[c] / 10; };
