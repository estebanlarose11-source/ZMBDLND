// Armes : arme en main (modèles Blender + bras), tir, rechargement, changement d'arme, couteau.
// Cadence de tir « programmée » : les tirs restent justes même quand les images/s baissent (PC portable).
import * as T from 'three';
import { camera, vmScene, vmMuzzle } from '../core/engine.js';
import { L, ctex, blot } from '../core/assets.js';
import { rand, clamp, lerp, damp } from '../core/util.js';
import { emit } from '../core/events.js';
import { rumble } from '../core/input.js';
import * as SND from '../core/audio.js';
import { WEAPONS, MAX_GUNS } from './config.js';
import { P, G, gun } from './state.js';
import { zHit } from './zombies.js';
import { rayT, collide, lineOfSight } from '../world/grid.js';
import { SPARK, SMOKE, GORE, LINES } from '../fx/particles.js';
import { scene } from '../core/engine.js';

const W = WEAPONS;
let ARMS = {}, TXF, FLASHM;
export const VM = { root: new T.Group(), models: {}, cur: null, kick: 0, kickR: 0, flashT: 0, swayV: new T.Vector2(), knife: null };
export const muzzleLight = new T.PointLight(0xffa850, 0, 14, 2);

export function initWeapons() {
  L.arms.scene.traverse((o) => { if (o.isMesh) ARMS[o.name] = o; });
  for (const k in ARMS) ARMS[k].material.envMapIntensity = 0.4;
  TXF = ctex(128, 128, (g) => {
    g.translate(64, 64);
    for (let i = 0; i < 7; i++) { g.rotate(Math.PI * 2 / 7); g.beginPath(); g.moveTo(-6, 0); g.lineTo(0, -rand(40, 62)); g.lineTo(6, 0); g.closePath(); g.fillStyle = 'rgba(255,220,150,.9)'; g.fill(); }
    blot(g, 0, 0, 30, 'rgba(255,255,230,1)', 'rgba(255,170,60,0)');
  }, { srgb: false });
  FLASHM = new T.MeshBasicMaterial({ map: TXF, transparent: true, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide, color: 0xffd0a0, toneMapped: false });
  vmScene.add(VM.root);
  VM.knife = gunInstance('knife', true); VM.knife.g.visible = false; vmScene.add(VM.knife.g);
  scene.add(muzzleLight);
}

function anchorsOf(root) { const a = {}; root.traverse((o) => { const n = o.name.replace(/[._]\d+$/, ''); if (['muzzle', 'sight', 'front', 'rh', 'lh'].includes(n)) a[n] = o.position.clone(); }); return a; }
/** Copie d'un modèle d'arme ; hands = avec les bras du joueur (arme en main). */
export function gunInstance(id, hands) {
  const sc = L['gun_' + id].scene.clone(true);
  const a = anchorsOf(sc);
  sc.traverse((o) => {
    if (!o.isMesh) return;
    o.castShadow = !hands; o.receiveShadow = !hands;
    if (o.name.startsWith('glow')) { o.material = o.material.clone(); o.material.emissiveIntensity = 4; o.material.toneMapped = false; }
    else o.material.envMapIntensity = hands ? 0.9 : 0.6;
  });
  const g = new T.Group(); g.add(sc);
  if (hands) {
    if (a.rh) { const h = ARMS.arm_grip.clone(); h.position.copy(a.rh); sc.add(h); }
    if (a.lh && id !== 'p38' && id !== 'knife') { const h = (W[id] && W[id].fg ? ARMS.arm_gripL : ARMS.arm_support).clone(); h.position.copy(a.lh); sc.add(h); }
  }
  return { g, a, muzzle: a.muzzle || new T.Vector3(0, 0.03, -0.5), sy: a.sight ? a.sight.y : 0.06, sz: a.sight ? a.sight.z : 0 };
}
function vmModel(id) {
  if (!VM.models[id]) {
    const m = gunInstance(id, true); m.g.visible = false; VM.root.add(m.g);
    m.fl = new T.Mesh(new T.PlaneGeometry(0.22, 0.22), FLASHM); m.fl.position.copy(m.muzzle); m.fl.position.z -= 0.02; m.fl.visible = false; m.g.add(m.fl);
    m.fl2 = new T.Mesh(new T.PlaneGeometry(0.11, 0.34), FLASHM); m.fl2.position.copy(m.muzzle); m.fl2.position.z -= 0.16; m.fl2.rotation.x = Math.PI / 2; m.fl2.visible = false; m.g.add(m.fl2);
    VM.models[id] = m;
  }
  return VM.models[id];
}
/** Prépare les modèles en main tout de suite (évite un petit arrêt au premier achat). */
export function warmViewmodels() { for (const id in W) vmModel(id); }

// ------------------------------------------------------------------ actions
export function startReload() {
  const g = gun(), w = W[g.id];
  if (P.reload > 0 || P.swap > 0 || g.mag >= w.mag || g.res <= 0) return;
  P.reload = P.relDur = w.rel * (P.relK || 1); P.sprint = false; SND.reload(P.relDur);
}
export function swapTo(to) {
  if (P.guns.length < 2 || P.swap > 0 || P.knife > 0) return;
  if (to < 0) to = (P.cur + 1) % P.guns.length;
  if (to === P.cur || to >= P.guns.length) return;
  P.swap = 0.5; P.swapTo = to; P.reload = 0;
}
/** Nouvelle arme : prend la place libre, sinon remplace celle en main. */
export function takeGun(id) {
  const w = W[id], own = P.guns.find((g) => g.id === id);
  if (own) { own.mag = w.mag; own.res = w.res; return; }
  const g = { id, mag: w.mag, res: w.res };
  if (P.guns.length < MAX_GUNS) { P.guns.push(g); P.swap = 0.5; P.swapTo = P.guns.length - 1; }
  else { P.guns[P.cur] = g; P.swap = 0.5; P.swapTo = P.cur; }
  P.reload = 0;
  if (!G.gunsGot.includes(id)) G.gunsGot.push(id);
  emit('gunTaken', id);
}
export function knifeStart() {
  if (P.knife > 0 || P.swap > 0) return;
  P.knife = 0.5; P.knifeHit = false; P.reload = 0; SND.knife();
}

/** Une image de l'arme : délais, rechargement, tirs (cadence programmée), couteau. */
export function updateWeapon(dt, I, fwd) {
  const g = gun(), w = W[g.id];
  if (P.swap > 0) { P.swap -= dt; if (P.swapTo >= 0 && P.swap < 0.25) { P.cur = P.swapTo; P.swapTo = -1; } }
  if (P.reload > 0) { P.reload -= dt; if (P.reload <= 0) { const n = Math.min(w.mag - g.mag, g.res); g.mag += n; g.res -= n; } }
  if (P.knife > 0) { P.knife -= dt; if (!P.knifeHit && P.knife < 0.3) { P.knifeHit = true; knifeStrike(fwd); } }
  const busy = P.swap > 0 || P.reload > 0 || P.knife > 0;
  const interval = 60 / (w.rpm * (P.rofK || 1)), now = G.time;
  const want = w.auto ? I.fire : I.fireP;
  if (busy || !want) { if (P.nextShot < now) P.nextShot = now; return; }
  if (g.mag <= 0) { if (I.fireP) { if (g.res > 0) startReload(); else SND.click(); } return; }
  if (P.nextShot < now - interval) P.nextShot = now;            // pas de tirs « en réserve » après une pause
  let n = 0;
  while (P.nextShot <= now && g.mag > 0 && n < 4) { fire(w, g); P.nextShot += interval; n++; if (!w.auto) break; }
  if (g.mag === 0 && g.res > 0) setTimeout(() => { if (G.mode === 'play' && gun() === g) startReload(); }, 250);
}

const _o = new T.Vector3(), _d = new T.Vector3(), _e = new T.Vector3(), _m = new T.Vector3(), _base = new T.Vector3(), _rgt = new T.Vector3(), _up = new T.Vector3();
/** Essais (?debug) : un tir de l'arme en main. */
export function fireNow() { const g = gun(); if (g && g.mag > 0) fire(W[g.id], g); }
function fire(w, g) {
  g.mag--; P.sprint = false;
  if (w.blast) { blast(w); return; }
  const moving = Math.hypot(P.vx, P.vz) > 1;
  const spread = lerp(w.spr, w.ads, P.ads) * (moving ? 1.35 : 1) * (P.onGround ? 1 : 2) + P.spreadBoost;
  _o.copy(camera.position);
  const pitch = P.pitch + P.recoil, cp = Math.cos(pitch);
  _base.set(-Math.sin(P.yaw) * cp, Math.sin(pitch), -Math.cos(P.yaw) * cp);
  _rgt.set(Math.cos(P.yaw), 0, -Math.sin(P.yaw));
  _up.crossVectors(_rgt, _base);
  const acc = new Map();
  _m.copy(_o).addScaledVector(_base, 0.7).addScaledVector(_rgt, 0.16 * (1 - P.ads)).addScaledVector(_up, -0.12 + 0.07 * P.ads);   // bout du canon
  const pel = w.pel || 1;
  for (let i = 0; i < pel; i++) {
    const a = Math.random() * 6.283, r = Math.sqrt(Math.random()) * spread;          // dispersion dans un disque
    _d.copy(_base).addScaledVector(_rgt, Math.cos(a) * r).addScaledVector(_up, Math.sin(a) * r).normalize();
    const res = shootRay(_o, _d, w, acc);
    _e.copy(_o).addScaledVector(_d, res.end);
    if (w.splash) { zapFX(_m, _e); splash(_e, w); }
    else {
      if (Math.random() < (pel > 1 ? 0.25 : 0.6)) LINES.add(_m, _e, [1, 0.8, 0.45], 0.06);
      if (!res.zombie && res.end < 150) impact(_e, _d);
    }
  }
  for (const [z, e] of acc) damageZombie(z, e.dmg, e.head, 'gun', e.pt);
  // recul : décalage de la visée qui revient tout seul + un peu de dérive sur le côté
  const rk = w.rec * (1 - P.ads * 0.45);
  P.recoil += rk; P.yaw += rand(-1, 1) * rk * 0.3; P.spreadBoost = Math.min(0.04, P.spreadBoost + rk * 0.35);
  VM.kick = Math.min(1, VM.kick + (w.pel ? 1 : w.auto ? 0.4 : 0.75)); VM.kickR = rand(-1, 1);
  VM.flashT = 0.05; muzzleLight.position.copy(_m); muzzleLight.intensity = w.splash ? 25 : 40; muzzleLight.color.setHex(w.splash ? 0x5cf2ff : 0xffb060);
  vmMuzzle.intensity = 6;
  SND.shot(w.snd);
  rumble(w.pel || w.zoom ? 0.6 : 0.25, w.auto ? 0.4 : 0.5, w.auto ? 60 : 110);
  emit('shot', w);
}
// ------------------------------------------------------------------ Le Souffleur : bourrasque en cône
const RINGS = [];
function ring() {
  let r = RINGS.find((x) => x.t >= x.dur);
  if (!r) {
    const m = new T.Mesh(new T.RingGeometry(0.55, 1, 40), new T.MeshBasicMaterial({ color: 0xcfeeff, transparent: true, opacity: 0, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide, toneMapped: false }));
    scene.add(m); r = { m, t: 0, dur: 0.45, v: new T.Vector3() }; RINGS.push(r);
  }
  return r;
}
function blast(w) {
  const o = camera.position, cp = Math.cos(P.pitch);
  const fx = -Math.sin(P.yaw), fz = -Math.cos(P.yaw), dir = new T.Vector3(fx * cp, Math.sin(P.pitch), fz * cp);
  // tous les zombies dans le cône (et en vue) : tués d'un coup et projetés en arrière, plus fort de près
  for (const z of G.zombies) {
    if (z.dead) continue;
    const dx = z.x - o.x, dz = z.z - o.z, d = Math.hypot(dx, dz);
    if (d > w.blast || d < 1e-3) continue;
    if ((dx * fx + dz * fz) / d < (d < 2.2 ? 0.25 : w.cone)) continue;
    if (!lineOfSight(o.x, 1.2, o.z, z.x, 1.2, z.z)) continue;
    const k = 1 - d / w.blast;
    damageZombie(z, 1e7, false, 'wind', new T.Vector3(z.x, 1.2, z.z));
    z.fling(dx / d * (7 + 13 * k), 3 + 5 * k, dz / d * (7 + 13 * k));
  }
  // effets : anneaux qui partent, poussière, souffle ; la caméra encaisse
  const m = _m.copy(o).addScaledVector(dir, 0.9);
  for (let i = 0; i < 3; i++) {
    const r = ring(); r.t = -i * 0.07; r.m.position.copy(m); r.m.lookAt(o); r.v.copy(dir).multiplyScalar(17 + i * 4); r.m.scale.setScalar(0.3); r.m.material.opacity = 0;
  }
  for (let i = 0; i < 70; i++) {
    const a = Math.random() * 6.283, s = Math.random() * 0.45, sp = rand(9, 20);
    _d.copy(dir).addScaledVector(_rgt.set(Math.cos(P.yaw), 0, -Math.sin(P.yaw)), Math.cos(a) * s).addScaledVector(_up.set(0, 1, 0), Math.sin(a) * s * 0.6).normalize();
    SMOKE.emit(m.x, m.y - 0.1, m.z, _d.x * sp, _d.y * sp, _d.z * sp, rand(0.35, 0.7), rand(0.2, 0.4), rand(1.2, 2.4), [0.75, 0.82, 0.88], [0.5, 0.55, 0.6], 0.32, 0, 3.2);
  }
  for (let i = 0; i < 24; i++) SPARK.emit(m.x, m.y, m.z, dir.x * rand(6, 14) + rand(-2, 2), dir.y * 8 + rand(-1, 2), dir.z * rand(6, 14) + rand(-2, 2), rand(0.2, 0.45), 0.05, 0.01, [0.7, 0.95, 1], [0.3, 0.6, 1], 1, 3, 1);
  P.recoil += w.rec; P.vx -= fx * 3; P.vz -= fz * 3; P.shake = Math.max(P.shake, 0.22);
  VM.kick = 1; VM.kickR = rand(-1, 1);
  SND.shot('wind'); rumble(1, 0.8, 320);
  emit('shot', w);
}
function updateRings(dt) {
  for (const r of RINGS) {
    if (r.t >= r.dur) continue;
    r.t += dt; if (r.t < 0) continue;
    const k = r.t / r.dur;
    r.m.position.addScaledVector(r.v, dt); r.m.scale.setScalar(0.4 + k * 4.5); r.m.material.opacity = (1 - k) * 0.35;
    if (r.t >= r.dur) r.m.material.opacity = 0;
  }
}

function shootRay(o, d, w, acc) {
  const maxT = rayT(o, d, 150);
  const hits = [];
  for (const z of G.zombies) { if (z.dead) continue; const h = zHit(z, o, d); if (h && h.t < maxT) hits.push({ z, t: h.t, head: h.head }); }
  hits.sort((a, b) => a.t - b.t);
  let end = maxT, pen = w.pen, hitAny = false;
  for (const h of hits) {
    if (pen <= 0) break;
    let e = acc.get(h.z); if (!e) { e = { dmg: 0, head: false, pt: new T.Vector3() }; acc.set(h.z, e); }
    let dm = w.dmg * (h.head ? w.head : 1) * (pen < w.pen ? 0.7 : 1);
    dm *= clamp(1 - (h.t - w.range) / (w.range * 2.5), w.pel ? 0.15 : 0.6, 1);       // les dégâts baissent au-delà de la portée
    e.dmg += dm; e.head = e.head || h.head; e.pt.copy(o).addScaledVector(d, h.t);
    pen--; hitAny = true; if (pen <= 0) end = h.t;
  }
  return { end, zombie: hitAny && end < maxT };
}
/** Dégâts sur un zombie (balle, couteau, explosion). Les points et la menace écoutent les événements. */
export function damageZombie(z, dmg, head, how, pt) {
  if (z.dead) return;
  z.hp -= dmg;
  const n = head ? 16 : 8;
  for (let i = 0; i < n; i++) GORE.emit(pt.x, pt.y, pt.z, rand(-1.6, 1.6), rand(-0.5, 2.5), rand(-1.6, 1.6), rand(0.35, 0.8), rand(0.05, 0.12), 0.03, [0.5, 0.02, 0.02], [0.28, 0.01, 0.01], 1, 9.8, 0.6);
  SND.flesh(head);
  if (z.hp <= 0) {
    z.die(head); G.kills++; if (head) G.heads++;
    rumble(0.3, 0.3, 80);
    emit('kill', { z, head, how });
  } else { z.hit(pt); emit('hit', { z, head, how }); }
}
function impact(p, d) {
  for (let i = 0; i < 6; i++) SPARK.emit(p.x, p.y, p.z, -d.x * rand(1, 4) + rand(-1.5, 1.5), rand(0.5, 3), -d.z * rand(1, 4) + rand(-1.5, 1.5), rand(0.12, 0.3), 0.05, 0.02, [1, 0.8, 0.4], [1, 0.4, 0.1], 1, 9, 0);
  SMOKE.emit(p.x, p.y, p.z, -d.x * 0.6, 0.4, -d.z * 0.6, 0.9, 0.15, 0.7, [0.35, 0.34, 0.33], [0.25, 0.25, 0.24], 0.55, 0, 1);
}
function zapFX(a, b) {
  let prev = a.clone();
  for (let i = 1; i <= 9; i++) {
    const p = a.clone().lerp(b, i / 9); if (i < 9) p.add(new T.Vector3(rand(-0.25, 0.25), rand(-0.25, 0.25), rand(-0.25, 0.25)));
    LINES.add(prev, p, [0.4, 0.95, 1], 0.14); LINES.add(prev, p, [0.8, 0.5, 1], 0.09); prev = p;
  }
  for (let i = 0; i < 30; i++) SPARK.emit(b.x, b.y, b.z, rand(-4, 4), rand(-1, 4), rand(-4, 4), rand(0.25, 0.6), rand(0.1, 0.3), 0.02, [0.5, 1, 1], [0.6, 0.2, 1], 1, 4, 1);
}
function splash(p, w) {
  for (const z of G.zombies) {
    if (z.dead) continue;
    const d = Math.hypot(z.x - p.x, z.z - p.z, (0.9 - p.y) * 0.5);
    if (d < w.splash) damageZombie(z, w.sdmg * (1 - d / w.splash * 0.5), false, 'gun', new T.Vector3(z.x, 1.1, z.z));
  }
}
function knifeStrike(fwd) {
  let best = null, bd = 2.6;
  for (const z of G.zombies) {
    if (!z.active) continue;
    const dx = z.x - P.x, dz = z.z - P.z, d = Math.hypot(dx, dz);
    if (d < bd && (dx * fwd.x + dz * fwd.z) / d > 0.55) { bd = d; best = z; }
  }
  if (!best) return;
  if (bd > 1.4) { const k = (bd - 1.1) / bd; P.x += (best.x - P.x) * k; P.z += (best.z - P.z) * k; collide(P, 0.36); }   // petit bond vers la cible
  rumble(0.7, 0.3, 120);
  damageZombie(best, 150, false, 'knife', new T.Vector3(best.x, 1.2, best.z));
}

// ------------------------------------------------------------------ arme en main (position, balancement, recul, flash)
export function updateViewmodel(dt, bobX, bobY) {
  updateRings(dt);
  const w = W[gun().id], m = vmModel(gun().id);
  if (VM.cur !== m) { if (VM.cur) VM.cur.g.visible = false; VM.cur = m; m.g.visible = true; }
  VM.kick = Math.max(0, VM.kick - dt * 9);
  const lookX = (P.yaw - (VM.lastYaw ?? P.yaw)) / Math.max(dt, 1e-3), lookY = (P.pitch - (VM.lastPitch ?? P.pitch)) / Math.max(dt, 1e-3);
  VM.lastYaw = P.yaw; VM.lastPitch = P.pitch;
  VM.swayV.x = damp(VM.swayV.x, clamp(lookX, -6, 6), 10, dt); VM.swayV.y = damp(VM.swayV.y, clamp(lookY, -6, 6), 10, dt);
  const pistol = !!w.pistol;
  const hip = pistol ? [0.14, -0.15, -0.38] : [0.15, -0.165, -0.43];
  const adsP = [-(m.a.sight ? m.a.sight.x : 0), -m.sy - (w.zoom ? 0.022 : 0.008), (pistol ? -0.3 : w.zoom ? -0.3 : -0.17) - m.sz];
  let x = lerp(hip[0], adsP[0], P.ads), y = lerp(hip[1], adsP[1], P.ads), z = lerp(hip[2], adsP[2], P.ads);
  const am = 1 - P.ads * 0.85, br = Math.sin(G.time * 1.6) * 0.003 * am;
  x += bobX * 0.6 * am + VM.swayV.x * 0.006 * am; y += -bobY * 0.35 * am + br - VM.swayV.y * 0.005 * am;
  z += VM.kick * (w.pel || w.zoom ? 0.08 : 0.045) * (1 - P.ads * 0.5); y += VM.kick * 0.008;
  let rx = VM.kick * (w.pel || w.zoom ? 0.16 : 0.06) * (1 - P.ads * 0.6) - VM.swayV.y * 0.012 * am, ry = 0.035 * (1 - P.ads) + VM.swayV.x * 0.02 * am, rz = VM.kickR * VM.kick * 0.03 - 0.03 * (1 - P.ads) + VM.swayV.x * 0.03 * am;
  if (P.sprinting) { x += 0.02; y -= 0.05; ry += 0.75; rx -= 0.2; rz += 0.25; }
  if (P.reload > 0) { const k = 1 - P.reload / P.relDur, s = Math.sin(Math.min(1, k * 1.15) * Math.PI); y -= s * 0.1; x -= s * 0.04; rx += s * 0.35; rz += s * 0.75; }
  if (P.swap > 0) { const s = Math.sin((P.swap / 0.5) * Math.PI); y -= s * 0.3; rx -= s * 0.6; }
  if (P.knife > 0) y -= 0.25;
  VM.root.position.set(damp(VM.root.position.x, x, 25, dt), damp(VM.root.position.y, y, 25, dt), damp(VM.root.position.z, z, 25, dt));
  VM.root.rotation.set(rx, ry, rz);
  const kg = VM.knife.g; kg.visible = P.knife > 0;
  if (P.knife > 0) { const k = 1 - P.knife / 0.5, s = Math.sin(k * Math.PI); kg.position.set(0.14 - s * 0.12, -0.14 + s * 0.05, -0.28 - s * 0.22); kg.rotation.set(-0.3 + s * 0.3, 0.4 - s * 0.6, -0.5 + s * 0.8); }
  VM.flashT -= dt;
  const on = VM.flashT > 0;
  m.fl.visible = on && !w.blast; m.fl2.visible = on && !w.splash && !w.blast;
  if (on) { m.fl.rotation.z = Math.random() * 6.28; m.fl.scale.setScalar(rand(0.8, 1.4) * (w.pel ? 1.5 : 1)); m.fl.material.color.setHex(w.splash ? 0x7ff6ff : 0xffd0a0); }
  muzzleLight.intensity = Math.max(0, muzzleLight.intensity - dt * 900);
  vmMuzzle.intensity = Math.max(0, vmMuzzle.intensity - dt * 120);
  return w;
}
