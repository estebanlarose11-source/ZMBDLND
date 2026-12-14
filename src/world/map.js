// Construction du décor à partir du plan (layout.js) : sols, murs, plafonds, néons, portes, obstacles, brèches.
// Éclairage : la lumière des néons est calculée une fois au chargement et rangée dans chaque sommet
// (« précalculée », gratuite ensuite) ; seules les 4 lampes les plus proches sont de vraies lumières.
import * as T from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { scene } from '../core/engine.js';
import { L, TEX, ctex, texRep } from '../core/assets.js';
import { mulberry, clamp } from '../core/util.js';
import { ROOMS, DOORS, OBSTACLES, SPAWNS } from './layout.js';
import { OX, OZ, NX, NZ, idx, cellAt, solidH, ceil, doorOf, WALL, buildGrid, rayT } from './grid.js';

const R = mulberry(4242);     // le décor est toujours le même

// ------------------------------------------------------------------ matériaux
/** Courant du secteur C : 0 = coupé (veilleuses rouges), 1 = rétabli. Partagé par tous les matériaux précalculés. */
export const POWER = { value: 0 };
/**
 * Ajoute la lumière précalculée à un matériau standard : « bake » = sans courant dans le secteur C, « bake2 » = avec
 * (les deux sont calculées au chargement ; le passage de l'une à l'autre ne coûte rien).
 */
function baked(m) {
  m.onBeforeCompile = (sh) => {
    sh.uniforms.uPower = POWER;
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute vec3 bake; attribute vec3 bake2; uniform float uPower; varying vec3 vBake;')
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nvBake = mix(bake, bake2, uPower);');
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vBake;')
      .replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\ntotalEmissiveRadiance += diffuseColor.rgb * vBake;');
  };
  m.customProgramCacheKey = () => 'baked';
  return m;
}
function std(name, o = {}) {
  const m = new T.MeshStandardMaterial({ map: TEX[name + '_diff'], normalMap: TEX[name + '_nor'], roughness: o.rough ?? 0.9, metalness: o.metal ?? 0, envMapIntensity: o.env ?? 0.25 });
  if (TEX[name + '_arm']) { m.roughnessMap = TEX[name + '_arm']; if (o.metal) m.metalnessMap = TEX[name + '_arm']; m.roughness = 1; }
  if (o.color) m.color.setHex(o.color);
  m.normalScale.set(o.ns ?? 1, o.ns ?? 1);
  return m;
}
export const MAT = {};
function makeMaterials() {
  MAT.beton = baked(std('concrete_floor_worn_001'));
  MAT.hangar = baked(std('hangar_concrete_floor', { color: 0xb8bcc0 }));
  MAT.wall = baked(std('concrete_wall_006', { color: 0xc8c8c0 }));
  MAT.wallLow = baked(std('metal_plate', { metal: 1, color: 0x7f8a86, env: 0.5 }));
  MAT.ceil = baked(std('concrete_slab_wall', { color: 0x8a8a88 }));
  MAT.door = std('painted_metal_shutter', { metal: 1, color: 0xb0aa98, env: 0.4 });
  MAT.metal = std('metal_plate', { metal: 1, color: 0x9aa0a0, env: 0.6 });
  MAT.darkMetal = std('metal_plate', { metal: 1, color: 0x5a6064, env: 0.5 });
  MAT.painted = std('painted_metal_shutter', { metal: 1, color: 0x6c7a72, env: 0.4 });
  MAT.grate = std('rusty_metal_grid', { metal: 1, env: 0.4 });
  MAT.rubble = std('concrete_wall_006', { color: 0x8c8a84 });
}

// ------------------------------------------------------------------ éclairage précalculé
export const LAMPS = [];   // { x, y, z, col:[r,g,b], I, red, broken, flick, along, pw, offCol, offI }
function placeLamps() {
  let nPw = 0;
  for (const room of ROOMS) {
    if (!room.lamps) continue;
    const [x0, z0, x1, z1] = room.r, sp = room.lamps.sp, w = x1 - x0, d = z1 - z0;
    const nx = Math.max(1, Math.round(w / sp)), nz = Math.max(1, Math.round(d / sp));
    for (let a = 0; a < nx; a++) for (let b = 0; b < nz; b++) {
      const x = x0 + (a + 0.5) * w / nx, z = z0 + (b + 0.5) * d / nz;
      if (solidH[cellAt(x, z)] >= WALL) continue;
      const u = R();
      const broken = u < room.lamps.broken, red = !broken && R() < room.lamps.red;
      const l = { x, y: room.ceil - 0.06, z, along: w >= d ? 'x' : 'z', broken, red, flick: !broken && R() < 0.18,
        col: red ? [1, 0.12, 0.06] : [0.86, 0.92, 1], I: broken ? 0 : red ? 1.3 : 1.25 };
      // secteur C sans courant : un néon sur trois en veilleuse rouge, les autres éteints
      if (room.power) { l.pw = true; l.flick = false; l.offCol = [1, 0.1, 0.05]; l.offI = !broken && nPw++ % 3 === 0 ? 0.6 : 0; }
      else { l.offCol = l.col; l.offI = l.I; }
      LAMPS.push(l);
    }
  }
}
const _o = { x: 0, y: 0, z: 0 }, _d = { x: 0, y: 0, z: 0 };
/** Lumière reçue en un point : out = sans courant dans le secteur C, out2 = avec. */
function bakeAt(x, y, z, nx, ny, nz, out, out2) {
  let r = 0.075, g = 0.08, b = 0.09;                       // lumière ambiante : sombre mais on voit où on va
  let r2 = r, g2 = g, b2 = b;
  for (const l of LAMPS) {
    if (!l.I && !l.offI) continue;
    const dx = l.x - x, dy = l.y - y, dz = l.z - z, d2 = dx * dx + dy * dy + dz * dz;
    if (d2 > 400) continue;
    const d = Math.sqrt(d2), cosN = (dx * nx + dy * ny + dz * nz) / d;
    if (cosN <= 0) continue;
    _o.x = x + nx * 0.06; _o.y = y + ny * 0.06; _o.z = z + nz * 0.06;
    const dd = Math.hypot(l.x - _o.x, l.y - 0.12 - _o.y, l.z - _o.z);
    _d.x = (l.x - _o.x) / dd; _d.y = (l.y - 0.12 - _o.y) / dd; _d.z = (l.z - _o.z) / dd;
    if (rayT(_o, _d, dd) < dd - 0.05) continue;            // un mur ou un obstacle cache le néon
    const emit = 0.3 + 0.7 * clamp(dy / d, 0, 1);         // un néon éclaire surtout vers le bas
    const k = cosN * emit / (1 + d2 * 0.14) * clamp((20 - d) / 5, 0, 1);
    r += l.offCol[0] * k * l.offI; g += l.offCol[1] * k * l.offI; b += l.offCol[2] * k * l.offI;
    r2 += l.col[0] * k * l.I; g2 += l.col[1] * k * l.I; b2 += l.col[2] * k * l.I;
  }
  out[0] = r; out[1] = g; out[2] = b;
  if (out2) { out2[0] = r2; out2[1] = g2; out2[2] = b2; }
}

// ------------------------------------------------------------------ géométrie
class Bucket {
  constructor() { this.p = []; this.n = []; this.uv = []; this.bk = []; this.bk2 = []; this.ix = []; }
  /** Quadrilatère a-b-c-d (sens inverse des aiguilles vu de devant), normale n, coordonnées de texture en mètres / s. */
  quad(a, b, c, d, n, s = 2, ao = [1, 1, 1, 1]) {
    const base = this.p.length / 3, pts = [a, b, c, d], tmp = [0, 0, 0], tmp2 = [0, 0, 0];
    for (let k = 0; k < 4; k++) {
      const p = pts[k]; this.p.push(p[0], p[1], p[2]); this.n.push(n[0], n[1], n[2]);
      // texture : projetée selon la face (en mètres)
      if (Math.abs(n[1]) > 0.5) this.uv.push(p[0] / s, p[2] / s); else if (Math.abs(n[0]) > 0.5) this.uv.push(p[2] / s, p[1] / s); else this.uv.push(p[0] / s, p[1] / s);
      bakeAt(p[0], p[1], p[2], n[0], n[1], n[2], tmp, tmp2);
      this.bk.push(tmp[0] * ao[k], tmp[1] * ao[k], tmp[2] * ao[k]);
      this.bk2.push(tmp2[0] * ao[k], tmp2[1] * ao[k], tmp2[2] * ao[k]);
    }
    this.ix.push(base, base + 1, base + 2, base, base + 2, base + 3);
  }
  mesh(mat) {
    const g = new T.BufferGeometry();
    g.setAttribute('position', new T.Float32BufferAttribute(this.p, 3)); g.setAttribute('normal', new T.Float32BufferAttribute(this.n, 3));
    g.setAttribute('uv', new T.Float32BufferAttribute(this.uv, 2)); g.setAttribute('bake', new T.Float32BufferAttribute(this.bk, 3)); g.setAttribute('bake2', new T.Float32BufferAttribute(this.bk2, 3));
    g.setIndex(this.ix);
    const m = new T.Mesh(g, mat); m.receiveShadow = true; m.matrixAutoUpdate = false; scene.add(m);
    return m;
  }
}
const isFloorLike = (c) => c >= 0 && ceil[c] > 0;                // sol, obstacle ou porte
const isRoomWall = (c) => c < 0 || (ceil[c] === 0);
/** Assombrit les coins (occlusion) : nombre de murs autour d'un point de la grille. */
function cornerAO(x, z) { let n = 0; for (const [a, b] of [[-0.5, -0.5], [0.5, -0.5], [-0.5, 0.5], [0.5, 0.5]]) if (isRoomWall(cellAt(x + a, z + b))) n++; return 1 - n * 0.16; }

function buildShell() {
  const B = { beton: new Bucket(), hangar: new Bucket(), wall: new Bucket(), wallLow: new Bucket(), ceil: new Bucket() };
  const roomOf = (x, z) => ROOMS.find((r) => x >= r.r[0] && x < r.r[2] && z >= r.r[1] && z < r.r[3]);
  for (let j = 0; j < NZ; j++) for (let i = 0; i < NX; i++) {
    const c = idx(i, j); if (!isFloorLike(c)) continue;
    const x = OX + i, z = OZ + j, h = ceil[c];
    const room = roomOf(x + 0.5, z + 0.5);
    const fb = B[room ? room.floor : 'beton'];
    fb.quad([x, 0, z + 1], [x + 1, 0, z + 1], [x + 1, 0, z], [x, 0, z], [0, 1, 0], 2, [cornerAO(x, z + 1), cornerAO(x + 1, z + 1), cornerAO(x + 1, z), cornerAO(x, z)]);
    B.ceil.quad([x, h, z], [x + 1, h, z], [x + 1, h, z + 1], [x, h, z + 1], [0, -1, 0], 3);
    // murs : une face là où la case voisine n'est pas une pièce ; marche de plafond entre deux hauteurs
    const sides = [[-1, 0, [1, 0, 0], [[x, z + 1], [x, z]]], [1, 0, [-1, 0, 0], [[x + 1, z], [x + 1, z + 1]]], [0, -1, [0, 0, 1], [[x, z], [x + 1, z]]], [0, 1, [0, 0, -1], [[x + 1, z + 1], [x, z + 1]]]];
    for (const [di, dj, n, [[ax, az], [bx, bz]]] of sides) {
      const nc = idx(i + di, j + dj);
      if (isRoomWall(nc)) {
        const ys = [0, 1.1, 1.1 + (h - 1.1) * 0.5, h];
        for (let k = 0; k < 3; k++) {
          const y0 = ys[k], y1 = ys[k + 1], ao0 = k === 0 ? 0.7 : 1, ao1 = k === 2 ? 0.8 : 1;
          (k === 0 ? B.wallLow : B.wall).quad([ax, y0, az], [bx, y0, bz], [bx, y1, bz], [ax, y1, az], n, 2, [ao0, ao0, ao1, ao1]);
        }
      } else if (ceil[nc] < h - 0.01) {
        const y0 = ceil[nc];
        B.wall.quad([ax, y0, az], [bx, y0, bz], [bx, h, bz], [ax, h, az], n, 2);
      }
    }
  }
  B.beton.mesh(MAT.beton); B.hangar.mesh(MAT.hangar); B.wall.mesh(MAT.wall); B.wallLow.mesh(MAT.wallLow); B.ceil.mesh(MAT.ceil);
}

// néons : un seul appel de dessin pour tous
let lampMesh = null;
function buildFixtures() {
  const geo = new T.BoxGeometry(1.3, 0.07, 0.22);
  const mat = new T.MeshBasicMaterial({ color: 0xffffff, toneMapped: false });
  lampMesh = new T.InstancedMesh(geo, mat, LAMPS.length);
  const m = new T.Matrix4(), q = new T.Quaternion(), s = new T.Vector3(1, 1, 1), up = new T.Vector3(0, 1, 0);
  LAMPS.forEach((l, i) => {
    q.setFromAxisAngle(up, l.along === 'x' ? 0 : Math.PI / 2);
    m.compose(new T.Vector3(l.x, l.y, l.z), q, s); lampMesh.setMatrixAt(i, m);
    lampMesh.setColorAt(i, lampColor(l, 1));
  });
  lampMesh.instanceColor.needsUpdate = true;
  scene.add(lampMesh);
  // boîtier métallique au-dessus
  const housing = new T.InstancedMesh(new T.BoxGeometry(1.42, 0.05, 0.32), MAT.darkMetal, LAMPS.length);
  LAMPS.forEach((l, i) => { q.setFromAxisAngle(up, l.along === 'x' ? 0 : Math.PI / 2); m.compose(new T.Vector3(l.x, l.y + 0.045, l.z), q, s); housing.setMatrixAt(i, m); });
  scene.add(housing);
}
const _c = new T.Color();
/** Couleur × intensité d'un néon, selon le courant (POWER) pour ceux du secteur C. */
function lampRGB(l, out) {
  const p = l.pw ? POWER.value : 1, a = l.offI * (1 - p), b = l.I * p;
  out[0] = l.offCol[0] * a + l.col[0] * b; out[1] = l.offCol[1] * a + l.col[1] * b; out[2] = l.offCol[2] * a + l.col[2] * b;
  return out;
}
const _rgb = [0, 0, 0];
function lampColor(l, k) {
  if (l.broken) return _c.setRGB(0.04, 0.04, 0.045);
  lampRGB(l, _rgb); const s = 2.4 * k / Math.max(l.I, 0.5);
  return _c.setRGB(0.04 + _rgb[0] * s, 0.04 + _rgb[1] * s, 0.045 + _rgb[2] * s);
}
let lampPower = -1;

// 4 vraies lumières, placées sur les néons les plus proches (le nombre ne change jamais : pas de recompilation)
const POOL = [];
function buildPool() { for (let i = 0; i < 4; i++) { const p = new T.PointLight(0xffffff, 0, 9, 2); scene.add(p); POOL.push(p); } }
let poolT = 0;
export function updateLights(dt, px, pz, time) {
  // courant du secteur C qui change : on recolore ses néons
  if (POWER.value !== lampPower) {
    lampPower = POWER.value;
    LAMPS.forEach((l, i) => { if (l.pw) lampMesh.setColorAt(i, lampColor(l, 1)); });
    lampMesh.instanceColor.needsUpdate = true;
  }
  // néons qui clignotent
  for (let i = 0; i < LAMPS.length; i++) {
    const l = LAMPS[i]; if (!l.flick) continue;
    const on = Math.sin(time * 13 + i * 7) + Math.sin(time * 3.1 + i) > -0.6 ? 1 : 0.08;
    if (on !== l.on) { l.on = on; lampMesh.setColorAt(i, lampColor(l, on)); lampMesh.instanceColor.needsUpdate = true; }
  }
  poolT -= dt;
  if (poolT <= 0) {
    poolT = 0.25;
    const near = LAMPS.filter((l) => (l.pw ? lampRGB(l, _rgb)[0] + _rgb[2] : l.I) > 0.05).map((l) => [l, (l.x - px) ** 2 + (l.z - pz) ** 2]).sort((a, b) => a[1] - b[1]).slice(0, POOL.length);
    POOL.forEach((p, i) => { p.userData.l = near[i] ? near[i][0] : null; if (p.userData.l) p.position.set(p.userData.l.x, p.userData.l.y - 0.25, p.userData.l.z); });
  }
  for (const p of POOL) {
    const l = p.userData.l; if (!l) { p.intensity = 0; continue; }
    if (l.pw) { lampRGB(l, _rgb); const I = Math.max(_rgb[0], _rgb[1], _rgb[2]) || 1e-3; p.color.setRGB(_rgb[0] / I, _rgb[1] / I, _rgb[2] / I); p.intensity = I * 2.2; continue; }
    p.color.setRGB(l.col[0], l.col[1], l.col[2]); p.intensity = l.I * 2.2 * (l.flick ? l.on ?? 1 : 1);
  }
}

// ------------------------------------------------------------------ portes blindées
function doorSign(d) {
  return ctex(512, 256, (g) => {
    g.fillStyle = '#16181a'; g.fillRect(0, 0, 512, 256);
    // bandes jaunes et noires
    g.save(); g.beginPath(); g.rect(0, 0, 512, 46); g.rect(0, 210, 512, 46); g.clip();
    for (let x = -60; x < 560; x += 46) { g.fillStyle = '#e0b020'; g.beginPath(); g.moveTo(x, 0); g.lineTo(x + 23, 0); g.lineTo(x + 23 - 46, 256); g.lineTo(x - 46, 256); g.fill(); }
    g.restore();
    g.textAlign = 'center'; g.font = 'bold 44px Impact,Arial Narrow,sans-serif';
    g.fillStyle = d.locked ? '#ff5a4a' : '#e8e4d8'; g.fillText(d.label, 256, 112);
    g.font = 'bold 36px Impact,sans-serif';
    g.fillStyle = d.locked ? '#ff8a7a' : '#ffd84a'; g.fillText(d.locked ? (d.sealed ? 'CONDAMNÉE' : 'ACCÈS VERROUILLÉ') : d.cost ? 'OUVRIR · ' + d.cost + ' POINTS' : 'ACCÈS LIBRE', 256, 170);
  });
}
function buildDoors() {
  for (const d of DOORS) {
    const [x0, z0, x1, z1] = d.r, w = x1 - x0, dep = z1 - z0, alongX = w >= dep;
    const cx = (x0 + x1) / 2, cz = (z0 + z1) / 2, width = alongX ? w : dep, h = d.h;
    const g = new T.Group(); g.position.set(cx, 0, cz); if (!alongX) g.rotation.y = Math.PI / 2; scene.add(g);
    const slab = new T.Mesh(new T.BoxGeometry(width, h, 0.28), MAT.door);
    slab.material = MAT.door.clone(); slab.material.map = texRep(TEX.painted_metal_shutter_diff, width / 2, h / 2); slab.material.normalMap = texRep(TEX.painted_metal_shutter_nor, width / 2, h / 2);
    slab.position.y = h / 2; slab.castShadow = true; g.add(slab);
    const sign = doorSign(d);
    for (const s of [1, -1]) {
      const p = new T.Mesh(new T.PlaneGeometry(Math.min(1.9, width * 0.9), Math.min(0.95, width * 0.45)), new T.MeshStandardMaterial({ map: sign, emissive: 0xffffff, emissiveMap: sign, emissiveIntensity: 0.55, roughness: 0.6 }));
      p.position.set(0, 1.55, s * 0.15); if (s < 0) p.rotation.y = Math.PI; slab.add(p); p.position.y -= h / 2;
      const led = new T.Mesh(new T.BoxGeometry(0.3, 0.1, 0.06), new T.MeshBasicMaterial({ color: d.locked ? 0xff2010 : 0xffb020, toneMapped: false }));
      led.position.set(0, h - 0.18, s * 0.17); g.add(led); d['led' + s] = led;
    }
    // cadre
    for (const sx of [-1, 1]) { const f = new T.Mesh(new T.BoxGeometry(0.16, h, 0.5), MAT.darkMetal); f.position.set(sx * (width / 2 - 0.08), h / 2, 0); g.add(f); }
    const top = new T.Mesh(new T.BoxGeometry(width, 0.18, 0.5), MAT.darkMetal); top.position.y = h - 0.09; g.add(top);
    d.mesh = { g, slab, center: { x: cx, z: cz }, alongX, width };
    d.open = false; d.anim = 0;
    if (d.secret) secretPatch(d);
  }
}
/**
 * Porte secrète : un pan de mur (même matériau, même lumière précalculée que le mur autour) la cache côté pièce
 * tant que le courant n'est pas revenu ; revealSecret() le fait descendre dans le sol.
 */
function secretPatch(d) {
  const [x0, z0, x1, z1] = d.r, alongX = x1 - x0 >= z1 - z0;
  // côté pièce : la case voisine qui appartient à la première zone de la porte
  const inZone = (x, z) => ROOMS.some((r) => r.zone === d.zones[0] && x >= r.r[0] && x < r.r[2] && z >= r.r[1] && z < r.r[3]);
  let n, a, b;
  if (alongX) { if (inZone(x0 + 0.5, z1 + 0.5)) { n = [0, 0, 1]; a = [x1, z1]; b = [x0, z1]; } else { n = [0, 0, -1]; a = [x0, z0]; b = [x1, z0]; } }
  else if (inZone(x1 + 0.5, z0 + 0.5)) { n = [1, 0, 0]; a = [x1, z0]; b = [x1, z1]; } else { n = [-1, 0, 0]; a = [x0, z1]; b = [x0, z0]; }
  [a, b] = [b, a];                                             // même sens que les murs de buildShell (face vers la pièce)
  const room = ROOMS.find((r) => r.zone === d.zones[0]), h = room.ceil, top = ceil[cellAt((x0 + x1) / 2, (z0 + z1) / 2)];
  const ys = [0, 1.1, 1.1 + (h - 1.1) * 0.5, top];
  const lo = new Bucket(), hi = new Bucket(), len = alongX ? x1 - x0 : z1 - z0;
  for (let s = 0; s < len; s++) {
    const p0 = [a[0] + (b[0] - a[0]) * s / len, a[1] + (b[1] - a[1]) * s / len], p1 = [a[0] + (b[0] - a[0]) * (s + 1) / len, a[1] + (b[1] - a[1]) * (s + 1) / len];
    for (let k = 0; k < 3; k++) {
      const y0 = ys[k], y1 = Math.min(ys[k + 1], top); if (y1 <= y0) continue;
      (k === 0 ? lo : hi).quad([p0[0], y0, p0[1]], [p1[0], y0, p1[1]], [p1[0], y1, p1[1]], [p0[0], y1, p0[1]], n, 2, [k === 0 ? 0.7 : 1, k === 0 ? 0.7 : 1, 1, 1]);
    }
  }
  d.patch = [lo.mesh(MAT.wallLow), hi.mesh(MAT.wall)];
  // un peu plus loin que le mur, côté pièce : jamais de scintillement avec la porte derrière
  for (const m of d.patch) { m.position.set(n[0] * 0.004, 0, n[2] * 0.004); m.updateMatrix(); }
  d.mesh.g.visible = false; d.shown = false; d.reveal = -1;
}
/** Le pan de mur de la porte secrète descend dans le sol (2,4 s) ; la porte derrière apparaît. */
export function revealSecret(d) { if (!d.secret || d.shown) return; d.shown = true; d.reveal = 0; d.mesh.g.visible = true; }
export function hideSecret(d) {
  if (!d.secret) return;
  d.shown = false; d.reveal = -1; d.mesh.g.visible = false;
  for (const m of d.patch) { m.visible = true; m.position.y = 0; m.updateMatrix(); }
}
export function updateDoors(dt) {
  for (const d of DOORS) {
    if (d.secret && d.reveal >= 0 && d.reveal < 1) {
      d.reveal = Math.min(1, d.reveal + dt / 2.4);
      const k = d.reveal * d.reveal;
      for (const m of d.patch) { m.position.y = -k * 4.2; m.visible = d.reveal < 1; m.updateMatrix(); }
    }
    if (!d.open || d.anim >= 1) continue;
    d.anim = Math.min(1, d.anim + dt / 1.6);
    const k = d.anim * d.anim * (3 - 2 * d.anim);
    d.mesh.slab.position.y = d.h / 2 + k * (d.h - 0.2);
    if (d.anim >= 1) d.mesh.slab.visible = false;
  }
}

// ------------------------------------------------------------------ obstacles et accessoires
function fit(src, sx, sy, sz) {   // copie d'un modèle, mise à l'échelle pour tenir dans sx × sy × sz, posée au sol
  const o = src.clone(true);
  const b = new T.Box3().setFromObject(o), s = new T.Vector3(); b.getSize(s);
  const k = Math.min(sx / s.x, sy / s.y, sz / s.z);
  o.scale.multiplyScalar(k);
  const b2 = new T.Box3().setFromObject(o), c = new T.Vector3(); b2.getCenter(c);
  const g = new T.Group(); o.position.set(-c.x, -b2.min.y, -c.z); g.add(o);
  g.traverse((m) => { if (m.isMesh) { m.castShadow = true; m.receiveShadow = true; if (m.material) m.material.envMapIntensity = 0.3; } });
  return g;
}
const PR = (k) => L['p_' + k].scene;
function buildObstacles() {
  for (const o of OBSTACLES) {
    const [x0, z0, x1, z1] = o.r, cx = (x0 + x1) / 2, cz = (z0 + z1) / 2, w = x1 - x0, d = z1 - z0;
    const g = new T.Group(); g.position.set(cx, 0, cz); scene.add(g);
    const ry = R() * 0.3 - 0.15;
    if (o.kind === 'crate') { const m = fit(PR('old_military_crate'), 0.95, o.h, 0.95); m.rotation.y = ry; g.add(m); }
    else if (o.kind === 'crate2') { const m = fit(PR('wooden_crate_01'), 0.95, o.h, 0.95); m.rotation.y = ry; g.add(m); }
    else if (o.kind === 'barrel') { const m = fit(PR(R() < 0.5 ? 'barrel_01' : 'barrel_03'), 0.8, o.h, 0.8); m.rotation.y = R() * 6; g.add(m); }
    else if (o.kind === 'crates') {
      for (let k = 0; k < w * d; k++) { const m = fit(PR('old_military_crate'), 0.95, 0.6, 0.95); m.position.set(-w / 2 + 0.5 + (k % w), 0, -d / 2 + 0.5 + Math.floor(k / w)); m.rotation.y = R() * 0.4; g.add(m); }
      const top = fit(PR('wooden_crate_01'), 0.8, 0.6, 0.8); top.position.y = 0.6; top.rotation.y = 0.5; g.add(top);
    } else if (o.kind === 'desk' || o.kind === 'bench') {
      const top = new T.Mesh(new T.BoxGeometry(w - 0.08, 0.08, d - 0.08), o.kind === 'bench' ? MAT.metal : MAT.metal); top.position.y = o.h - 0.04; g.add(top);
      const body = new T.Mesh(new T.BoxGeometry(w - 0.2, o.h - 0.1, d - 0.25), MAT.painted); body.position.y = (o.h - 0.1) / 2; g.add(body);
      for (const m of [top, body]) { m.castShadow = true; m.receiveShadow = true; }
      // objets posés dessus
      const n = Math.floor(w / 2.5);
      for (let k = 0; k < n; k++) {
        const kind = ['ammo_box', 'old_gas_mask', 'metal_jerrycan_green'][Math.floor(R() * 3)];
        const m = fit(PR(kind), 0.45, 0.35, 0.35); m.position.set(-w / 2 + 1 + k * 2.5 + R() * 0.6, o.h, (R() - 0.5) * 0.2); m.rotation.y = R() * 6; g.add(m);
      }
    } else if (o.kind === 'rubble') {
      // éboulement : blocs de béton tombés du plafond, ferraille (le couloir s'arrête là)
      for (let k = 0; k < 16; k++) {
        const s = 0.25 + R() * 0.55, m = new T.Mesh(new T.BoxGeometry(s * (1 + R()), s * (0.6 + R() * 0.6), s * (1 + R())), k % 4 ? MAT.rubble : MAT.darkMetal);
        m.position.set((R() - 0.5) * (w - 0.3), R() * o.h * (1 - k / 20), (R() - 0.5) * (d - 0.2));
        m.rotation.set(R() * 0.8, R() * 3, R() * 0.8); m.castShadow = true; m.receiveShadow = true; g.add(m);
      }
      for (let k = 0; k < 4; k++) { const b = new T.Mesh(new T.CylinderGeometry(0.012, 0.012, 1.2 + R()), MAT.darkMetal); b.position.set((R() - 0.5) * w, 0.6 + R() * 0.6, (R() - 0.5) * d); b.rotation.set(R() * 1.5, R() * 3, R() * 1.5); g.add(b); }
    } else if (o.kind === 'box' || o.kind === 'serum') {
      // caisse mystère (mystery.js) et distributeurs de sérums (quest.js)
    } else if (o.kind === 'shelf') {
      for (const y of [0.05, 0.8, 1.55, 2.15]) { const s = new T.Mesh(new T.BoxGeometry(w - 0.1, 0.05, d - 0.15), MAT.metal); s.position.y = y; g.add(s); s.receiveShadow = true; }
      for (const sx of [-1, 1]) for (const sz of [-1, 1]) { const p = new T.Mesh(new T.BoxGeometry(0.06, 2.2, 0.06), MAT.darkMetal); p.position.set(sx * (w / 2 - 0.1), 1.1, sz * (d / 2 - 0.1)); g.add(p); }
      for (const y of [0.08, 0.83, 1.58]) for (let k = 0; k < w; k++) {
        if (R() < 0.35) continue;
        const kind = ['wooden_crate_01', 'ammo_box', 'metal_jerrycan_green', 'old_military_crate'][Math.floor(R() * 4)];
        const m = fit(PR(kind), 0.7, 0.62, 0.7); m.position.set(-w / 2 + 0.5 + k, y, 0); m.rotation.y = (R() - 0.5) * 0.6; g.add(m);
      }
    }
  }
}

// brèches : grille au sol (les zombies en sortent) et gaines techniques au plafond des couloirs
function buildSpawnsAndPipes() {
  const hole = new T.MeshBasicMaterial({ color: 0x020202 });
  for (const s of SPAWNS) {
    const x = s.x + 0.5, z = s.z + 0.5;
    const h = new T.Mesh(new T.PlaneGeometry(1.1, 1.1), hole); h.rotation.x = -Math.PI / 2; h.position.set(x, 0.006, z); scene.add(h);
    const gm = new T.Mesh(new T.BoxGeometry(1.2, 0.04, 1.2), MAT.grate); gm.position.set(x, 0.02, z); gm.rotation.y = R() * 0.2; gm.receiveShadow = true; scene.add(gm);
    s.mesh = gm;
  }
  const geos = [];
  for (const room of ROOMS) {
    const [x0, z0, x1, z1] = room.r, w = x1 - x0, d = z1 - z0;
    if (room.ceil > 3.7 || Math.max(w, d) < 6) continue;
    for (let k = 0; k < 2; k++) {
      const r = k ? 0.09 : 0.16, len = Math.max(w, d) - 0.2;
      const g = new T.CylinderGeometry(r, r, len, 10); g.rotateZ(Math.PI / 2);
      if (d > w) g.rotateY(Math.PI / 2);
      const off = 0.35 + k * 0.4;
      g.translate(w >= d ? (x0 + x1) / 2 : x0 + off, room.ceil - 0.28 - k * 0.12, w >= d ? z0 + off : (z0 + z1) / 2);
      geos.push(g);
    }
  }
  if (geos.length) { const m = new T.Mesh(mergeGeometries(geos), MAT.darkMetal); m.castShadow = false; scene.add(m); }
  // taches de sang déjà là (l'accident a eu lieu…)
}

export function buildMap() {
  buildGrid();
  makeMaterials();
  placeLamps();
  buildShell();
  buildFixtures();
  buildPool();
  buildDoors();
  buildObstacles();
  buildSpawnsAndPipes();
  scene.add(new T.HemisphereLight(0x8a96a8, 0x2a2620, 0.6));    // lumière d'appoint pour les personnages
}
export { doorOf };
