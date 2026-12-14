// Salle forte (derrière la porte secrète) : la caisse mystère. On paie, le couvercle se lève, les armes défilent,
// puis une arme sort au hasard (BOX_POOL) ; on a quelques secondes pour la prendre. Le Souffleur y est rare.
// Le Souffleur lui-même (modèle fait ici, sans fichier) : gros souffleur à turbine et pavillon.
import * as T from 'three';
import { scene } from '../core/engine.js';
import { L, ctex, blot } from '../core/assets.js';
import { rand, clamp } from '../core/util.js';
import { emit } from '../core/events.js';
import * as SND from '../core/audio.js';
import { rumble } from '../core/input.js';
import { WEAPONS, BOX_COST, BOX_POOL } from './config.js';
import { P } from './state.js';
import { pay, KEY } from './shop.js';
import { takeGun, gunInstance } from './weapons.js';
import { BOX } from '../world/layout.js';
import { MAT } from '../world/map.js';
import { SPARK } from '../fx/particles.js';

// ------------------------------------------------------------------ Le Souffleur (modèle de l'arme)
export function makeSouffleur() {
  const iron = new T.MeshStandardMaterial({ color: 0x3a3d40, metalness: 1, roughness: 0.42 });
  const brass = new T.MeshStandardMaterial({ color: 0xb58b3c, metalness: 1, roughness: 0.3 });
  const copper = new T.MeshStandardMaterial({ color: 0xc0653a, metalness: 1, roughness: 0.32 });
  const wood = new T.MeshStandardMaterial({ color: 0x5b3a22, roughness: 0.6 });
  const dark = new T.MeshStandardMaterial({ color: 0x111214, roughness: 0.8, side: T.DoubleSide });
  const glowM = new T.MeshStandardMaterial({ color: 0x0a2a33, emissive: 0x6fe3ff, emissiveIntensity: 1, roughness: 0.3 });
  const root = new T.Group(), g = new T.Group(); g.name = 'gun_souffleur_root'; root.add(g);
  const add = (m, x, y, z, name) => { m.position.set(x, y, z); if (name) m.name = name; g.add(m); return m; };
  const zc = (r0, r1, h, mat, seg = 20, open = false) => { const m = new T.Mesh(new T.CylinderGeometry(r0, r1, h, seg, 1, open), mat); m.rotation.x = Math.PI / 2; return m; };
  // réservoir principal, cerclé de laiton
  add(zc(0.052, 0.052, 0.3, iron), 0, 0.03, 0.02);
  for (const z of [-0.1, 0.0, 0.1]) add(zc(0.056, 0.056, 0.018, brass), 0, 0.03, z);
  add(zc(0.03, 0.03, 0.04, brass), 0, 0.03, 0.18);
  // bouteille sous le réservoir, tuyaux de cuivre
  add(zc(0.03, 0.03, 0.22, copper), 0, -0.045, -0.02);
  const tube = new T.Mesh(new T.TorusGeometry(0.06, 0.008, 8, 24, Math.PI), copper); tube.rotation.y = Math.PI / 2; add(tube, 0.03, 0.0, -0.13);
  // carter de la turbine et ailettes
  add(zc(0.074, 0.074, 0.09, brass, 28), 0, 0.03, -0.18);
  for (let i = 0; i < 10; i++) { const a = i / 10 * Math.PI * 2, f = new T.Mesh(new T.BoxGeometry(0.008, 0.035, 0.08), iron); f.position.set(Math.cos(a) * 0.083, 0.03 + Math.sin(a) * 0.083, -0.18); f.rotation.z = a; g.add(f); }
  // pavillon (le gros cône qui souffle), bord de laiton, intérieur sombre
  add(zc(0.1, 0.062, 0.32, iron, 28, true), 0, 0.03, -0.38);
  add(zc(0.096, 0.058, 0.31, dark, 28, true), 0, 0.03, -0.38);
  const rim = new T.Mesh(new T.TorusGeometry(0.1, 0.011, 10, 32), brass); add(rim, 0, 0.03, -0.54);
  const fan = new T.Mesh(new T.CircleGeometry(0.062, 20), glowM); fan.name = 'glow_fan'; add(fan, 0, 0.03, -0.23); fan.rotation.y = Math.PI;
  // manomètre (cadran qui luit) et voyants
  add(zc(0.026, 0.026, 0.02, brass), -0.05, 0.085, 0.06).rotation.set(0, 0, Math.PI / 2);
  const face = new T.Mesh(new T.CircleGeometry(0.021, 16), glowM); face.name = 'glow_gauge'; face.rotation.y = -Math.PI / 2; add(face, -0.061, 0.085, 0.06);
  for (const s of [-1, 1]) { const v = new T.Mesh(new T.BoxGeometry(0.004, 0.012, 0.16), glowM); v.name = 'glow_vent'; add(v, s * 0.053, 0.03, 0.02); }
  // poignée arrière (bois) et poignée avant
  const grip = new T.Mesh(new T.BoxGeometry(0.034, 0.12, 0.05), wood); grip.rotation.x = 0.35; add(grip, 0, -0.075, 0.13);
  const stock = new T.Mesh(new T.BoxGeometry(0.04, 0.07, 0.14), wood); add(stock, 0, 0.0, 0.26);
  add(new T.Mesh(new T.CylinderGeometry(0.016, 0.016, 0.1, 10), wood), 0, -0.075, -0.1);
  // mire haute (le pavillon cache le bas de l'image)
  add(new T.Mesh(new T.BoxGeometry(0.012, 0.13, 0.012), iron), 0, 0.14, 0.06);
  add(new T.Mesh(new T.BoxGeometry(0.012, 0.03, 0.012), iron), 0, 0.18, -0.52);
  // repères pour les mains et la visée (comme dans les modèles Blender)
  for (const [n, x, y, z] of [['muzzle', 0, 0.03, -0.56], ['sight', 0, 0.205, 0.06], ['front', 0, 0.2, -0.52], ['rh', 0, -0.055, 0.12], ['lh', 0, -0.06, -0.1]]) { const o = new T.Object3D(); o.name = n; o.position.set(x, y, z); g.add(o); }
  // tout à 72 % (repères compris) : plus petit à l'écran, le viseur reste libre
  for (const o of g.children) { o.position.multiplyScalar(0.72); o.scale.multiplyScalar(0.72); }
  L.gun_souffleur = { scene: root };
}

// ------------------------------------------------------------------ la caisse
const B = { st: 'idle', t: 0, gun: null, cur: null, swapT: 0 };
let lid, glow, beam, holder, shows = {}, mat;
export function buildBox() {
  const g = new T.Group(); g.position.set(BOX.x, 0, BOX.z); scene.add(g);
  mat = MAT.painted.clone(); mat.color.setHex(0x4f5a38);
  const W = 1.7, H = 0.72, D = 0.8, th = 0.05;
  const part = (w, h, d, x, y, z) => { const m = new T.Mesh(new T.BoxGeometry(w, h, d), mat); m.position.set(x, y, z); m.castShadow = true; m.receiveShadow = true; g.add(m); return m; };
  part(W, th, D, 0, th / 2, 0); part(W, H, th, 0, H / 2, D / 2 - th / 2); part(W, H, th, 0, H / 2, -D / 2 + th / 2); part(th, H, D, -W / 2 + th / 2, H / 2, 0); part(th, H, D, W / 2 - th / 2, H / 2, 0);
  for (const x of [-0.6, 0, 0.6]) part(0.06, H + 0.02, D + 0.02, x, H / 2, 0).material = MAT.darkMetal;
  // pochoir sur la face avant
  const tx = ctex(512, 200, (c) => {
    c.clearRect(0, 0, 512, 200); c.fillStyle = 'rgba(230,224,200,.85)'; c.textAlign = 'center';
    c.font = 'bold 56px Impact,Arial Narrow,sans-serif'; c.fillText('? ? ?', 256, 78);
    c.font = 'bold 40px Impact,sans-serif'; c.fillText('CAISSE MYSTÈRE', 256, 132); c.font = 'bold 30px Impact,sans-serif'; c.fillStyle = 'rgba(255,216,74,.9)'; c.fillText(BOX_COST + ' POINTS', 256, 176);
  });
  const st = new T.Mesh(new T.PlaneGeometry(1.0, 0.39), new T.MeshStandardMaterial({ map: tx, transparent: true, roughness: 0.8, emissive: 0xffffff, emissiveMap: tx, emissiveIntensity: 0.25 }));
  st.position.set(-0.3 + 0.3, 0.38, D / 2 + 0.002); g.add(st);
  // lueur à l'intérieur, couvercle à charnière (côté mur)
  glow = new T.Mesh(new T.PlaneGeometry(W - 0.12, D - 0.12), new T.MeshBasicMaterial({ color: 0x7fd8ff, transparent: true, opacity: 0.25, blending: T.AdditiveBlending, depthWrite: false, toneMapped: false }));
  glow.rotation.x = -Math.PI / 2; glow.position.y = H - 0.1; g.add(glow);
  const hinge = new T.Group(); hinge.position.set(0, H, -D / 2); g.add(hinge);
  const lm = new T.Mesh(new T.BoxGeometry(W + 0.04, 0.05, D + 0.04), mat); lm.position.set(0, 0.025, D / 2); lm.castShadow = true; hinge.add(lm);
  const lst = new T.Mesh(new T.PlaneGeometry(0.9, 0.35), st.material); lst.rotation.x = -Math.PI / 2; lst.position.set(0, 0.052, D / 2); hinge.add(lst);
  lid = hinge;
  beam = new T.Mesh(new T.CylinderGeometry(0.5, 0.7, 3, 20, 1, true), new T.MeshBasicMaterial({ color: 0x7fd8ff, transparent: true, opacity: 0, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide, toneMapped: false }));
  beam.position.y = H + 1.5; g.add(beam);
  holder = new T.Group(); holder.position.y = H; g.add(holder);
  for (const [id] of BOX_POOL) { const m = gunInstance(id, false); m.g.rotation.y = Math.PI / 2; m.g.scale.setScalar(1.25); m.g.visible = false; holder.add(m.g); shows[id] = m.g; }
}
export function resetBox() { B.st = 'idle'; B.t = 0; B.gun = null; show(null); lid.rotation.x = 0; holder.position.y = 0.72; }
function show(id) { if (B.cur) shows[B.cur].visible = false; B.cur = id; if (id) shows[id].visible = true; }
function roll() {
  let tot = 0; for (const [, w] of BOX_POOL) tot += w;
  for (let k = 0; k < 12; k++) {
    let u = Math.random() * tot, id = BOX_POOL[0][0];
    for (const [g, w] of BOX_POOL) { u -= w; if (u < 0) { id = g; break; } }
    if (!P.guns.some((g) => g.id === id)) return id;
  }
  return 'mg42';
}
const ROLL = 3.8, OFFER = 9;
export function boxInteract() {
  if (Math.hypot(P.x - BOX.x, P.z - (BOX.z + 1.1)) > 1.9) return null;
  if (B.st === 'idle') return {
    text: () => `${KEY()} Caisse mystère · arme au hasard <em>[${BOX_COST}]</em>` + (P.points < BOX_COST ? ' <span class="no">· pas assez</span>' : ''),
    use: () => { if (pay(BOX_COST)) { B.st = 'roll'; B.t = 0; B.gun = roll(); B.swapT = 0; SND.boxRoll(ROLL); emit('boxRoll'); } },
  };
  if (B.st === 'offer') return { text: () => `${KEY()} Prendre · ${WEAPONS[B.gun].name}`, use: () => { takeGun(B.gun); SND.buy(); if (B.gun === 'souffleur') emit('message', { text: 'LE SOUFFLEUR !', color: '#6fe3ff' }); B.st = 'close'; B.t = 0; show(null); } };
  return null;
}
export function updateBox(dt, time) {
  B.t += dt;
  const op = B.st === 'roll' || B.st === 'offer';
  lid.rotation.x = clamp(lid.rotation.x + (op ? -dt * 4 : dt * 3), -1.85, 0);
  glow.material.opacity = op ? 0.55 + Math.sin(time * 12) * 0.15 : 0.18 + Math.sin(time * 2) * 0.06;
  beam.material.opacity = clamp(beam.material.opacity + (op ? dt * 0.6 : -dt * 0.8), 0, B.st === 'roll' ? 0.22 : 0.1);
  if (B.st === 'roll') {
    // les armes défilent de plus en plus lentement
    B.swapT -= dt;
    if (B.swapT <= 0) { B.swapT = 0.06 + (B.t / ROLL) ** 2 * 0.35; let id; do id = BOX_POOL[(Math.random() * BOX_POOL.length) | 0][0]; while (id === B.cur && BOX_POOL.length > 1); show(id); }
    holder.position.y = 0.72 + Math.min(1, B.t / 1) * 0.55;
    holder.rotation.y = 0;
    if (B.t >= ROLL) { B.st = 'offer'; B.t = 0; show(B.gun); rumble(0.4, 0.4, 150); for (let i = 0; i < 30; i++) SPARK.emit(BOX.x, 1.3, BOX.z, rand(-2, 2), rand(0, 3), rand(-2, 2), rand(0.4, 0.8), 0.08, 0.02, [0.6, 0.95, 1], [0.3, 0.6, 1], 1, 4, 0.5); }
  } else if (B.st === 'offer') {
    // elle flotte, puis redescend dans la caisse si on ne la prend pas
    const sink = clamp((B.t - OFFER * 0.6) / (OFFER * 0.4), 0, 1);
    holder.position.y = 1.27 + Math.sin(time * 2.4) * 0.03 - sink * 0.6;
    holder.rotation.y = Math.sin(time * 0.9) * 0.35;
    if (B.t >= OFFER) { B.st = 'close'; B.t = 0; show(null); }
  } else if (B.st === 'close' && B.t > 0.8) { B.st = 'idle'; holder.position.y = 0.72; }
}
export const boxState = () => ({ st: B.st, gun: B.gun });
