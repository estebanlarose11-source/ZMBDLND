// Joueur : regard, déplacement (marche, sprint, saut), santé, caméra et lampe torche.
import * as T from 'three';
import { camera, vmCam, vmRim, shadowCasters } from '../core/engine.js';
import { clamp, lerp, damp, ease, rand, angDiff } from '../core/util.js';
import { on, emit } from '../core/events.js';
import { dev, rumble } from '../core/input.js';
import { settings, tOn } from '../core/settings.js';
import * as SND from '../core/audio.js';
import { WEAPONS } from './config.js';
import { P, G, D, gun } from './state.js';
import { collide, lineOfSight } from '../world/grid.js';
import { updateWeapon, updateViewmodel, startReload, swapTo, knifeStart } from './weapons.js';
import { GORE } from '../fx/particles.js';

export const fwd = new T.Vector3(), right = new T.Vector3();
const HIP_FOV = 75;

// lampe torche (ombre seulement en qualité haute)
export const torch = new T.SpotLight(0xfff1dc, 9, 26, 0.5, 0.55, 1.6);
torch.position.set(0.18, -0.12, 0); torch.target.position.set(0, -0.15, -5);
torch.shadow.mapSize.set(512, 512); torch.shadow.camera.near = 0.3; torch.shadow.bias = -0.0005;
camera.add(torch, torch.target);
shadowCasters.push(torch);

on('zombieAttack', (z) => {
  if (!P.alive || G.mode !== 'play') return;
  if (!tOn('god')) P.hp -= D().damage * (z.dmgK || 1);   // mode test : invincible (le coup se voit et s'entend quand même)
  P.hurtT = G.time; P.shake = 0.35;
  P.hitDir = Math.atan2(z.x - P.x, z.z - P.z); P.hitDirT = 1;
  SND.hurt(); rumble(1, 0.6, 260);
  const p = camera.position;
  for (let i = 0; i < 10; i++) GORE.emit(p.x + fwd.x * 0.6, p.y - 0.2, p.z + fwd.z * 0.6, rand(-1.5, 1.5), rand(-1, 1.5), rand(-1.5, 1.5), 0.6, 0.06, 0.03, [0.45, 0.02, 0.02], [0.3, 0.01, 0.01], 1, 9, 0.4);
  emit('playerHurt', z);
  if (P.hp <= 0) { P.hp = 0; P.alive = false; emit('playerDead'); }
});

/** Cible la plus proche du centre de l'écran (petite aide à la visée à la manette seulement). */
function aimTarget(maxAng) {
  const o = camera.position; let best = null, ba = maxAng;
  const cp = Math.cos(P.pitch), dx0 = -Math.sin(P.yaw) * cp, dy0 = Math.sin(P.pitch), dz0 = -Math.cos(P.yaw) * cp;
  for (const z of G.zombies) {
    if (!z.active) continue;
    const vx = z.x - o.x, vy = 1.15 - o.y, vz = z.z - o.z, d = Math.hypot(vx, vy, vz);
    if (d > 35) continue;
    const a = Math.acos(clamp((vx * dx0 + vy * dy0 + vz * dz0) / d, -1, 1));
    if (a < ba && lineOfSight(o.x, o.y, o.z, z.x, 1.15, z.z)) { ba = a; best = { z, yaw: Math.atan2(-vx, -vz), pitch: Math.asin(vy / d) }; }
  }
  return best;
}

/** Une image de jeu pour le joueur. interact() renvoie le poste / la porte devant le joueur. */
export function updatePlayer(dt, I, interact) {
  const w = WEAPONS[gun().id];
  // regard : sensibilité réduite en visant, au prorata du zoom (la visée garde la même vitesse à l'écran)
  const fov = HIP_FOV - P.ads * (w.zoom ? 38 : 16);
  const adsK = Math.tan(fov * Math.PI / 360) / Math.tan(HIP_FOV * Math.PI / 360);
  const assist = dev.last !== 'kb' && aimTarget(0.075) ? 0.55 : 1;
  const inv = settings.invert ? -1 : 1;
  P.yaw -= I.padLx * 3.2 * settings.sensPad * adsK * assist * dt;
  P.pitch -= I.padLy * 2.4 * settings.sensPad * adsK * assist * dt * inv;
  P.yaw -= I.mouseX * 0.0022 * settings.sensMouse * adsK;             // la souris donne une distance : pas de × dt
  P.pitch -= I.mouseY * 0.0022 * settings.sensMouse * adsK * inv;
  P.pitch = clamp(P.pitch, -1.5, 1.5);
  fwd.set(-Math.sin(P.yaw), 0, -Math.cos(P.yaw)); right.set(Math.cos(P.yaw), 0, -Math.sin(P.yaw));
  // sprint (clic du stick = bascule, Maj = maintenu)
  if (I.sprintP && I.mz > 0.3) P.sprint = !P.sprint;
  const sprintOn = (P.sprint || I.sprintK) && I.mz > 0.3 && P.ads < 0.2 && !I.fire;
  if (I.mz <= 0.3) P.sprint = false;
  P.sprinting = sprintOn;
  // déplacement
  const spd = (sprintOn ? 6.4 : 4.2 * (1 - P.ads * 0.42)) * (P.spdK || 1);   // Sérum Célérité : +25 %
  const tx = (right.x * I.mx + fwd.x * I.mz) * spd, tz = (right.z * I.mx + fwd.z * I.mz) * spd;
  const acc = P.onGround ? 14 : 3;
  P.vx = damp(P.vx, tx, acc, dt); P.vz = damp(P.vz, tz, acc, dt);
  P.x += P.vx * dt; P.z += P.vz * dt;
  for (const z of G.zombies) { if (!z.active) continue; const dx = P.x - z.x, dz = P.z - z.z, d = Math.hypot(dx, dz); if (d < 0.62 && d > 1e-4) { P.x = z.x + dx / d * 0.62; P.z = z.z + dz / d * 0.62; } }
  collide(P, 0.36);
  // saut
  if (I.jumpP && P.onGround) { P.vy = 5.4; P.onGround = false; }
  P.vy -= 17 * dt; P.y += P.vy * dt;
  if (P.y <= 0) { if (!P.onGround && P.vy < -4) P.shake = Math.max(P.shake, 0.08); P.y = 0; P.vy = 0; P.onGround = true; }
  P.bob += dt * Math.hypot(P.vx, P.vz) * (sprintOn ? 1.55 : 1.9);
  // santé : remonte après quelques secondes sans coup
  const m = D();
  if (G.time - P.hurtT > m.regenDelay) P.hp = Math.min(P.hpMax, P.hp + m.regen * dt);
  if (P.hp < 50) { P.heartT -= dt; if (P.heartT <= 0) { P.heartT = 0.9; SND.heart(); } }
  P.hitDirT = Math.max(0, P.hitDirT - dt);
  // viser (petit coup de pouce vers la cible à la manette)
  P.ads = damp(P.ads, I.ads && !sprintOn && P.reload <= 0 && P.swap <= 0 && P.knife <= 0 ? 1 : 0, 14, dt);
  if (I.ads && !P.adsWas && dev.last !== 'kb') { const t = aimTarget(0.12); if (t) { P.yaw += angDiff(P.yaw, t.yaw) * 0.55; P.pitch += (t.pitch - P.pitch) * 0.55; } }
  P.adsWas = I.ads;
  // interactions, rechargement, armes
  const it = interact();
  if (I.useP || I.xP) { if (it) it.use(); else if (I.xP) startReload(); }
  if (I.reloadP) startReload();
  if (I.swapP) swapTo(I.swapTo);
  if (I.knifeP) knifeStart();
  updateWeapon(dt, I, fwd);
  // le recul revient tout seul
  P.recoil = damp(P.recoil, 0, 7, dt);
  P.spreadBoost = Math.max(0, P.spreadBoost - dt * 0.12);
  return it;
}

/** Caméra (balancement des pas, secousses, champ de vision) et arme en main. */
export function updateCamera(dt) {
  const bobY = Math.abs(Math.sin(P.bob)) * 0.045 * (P.onGround ? 1 : 0), bobX = Math.cos(P.bob) * 0.025;
  P.shake = Math.max(0, P.shake - dt);
  const sh = P.shake * 0.12;
  camera.position.set(P.x + right.x * bobX * 0.3 + rand(-sh, sh), 1.62 + P.y + bobY * 0.4 + rand(-sh, sh), P.z + right.z * bobX * 0.3);
  const roll = (P.vx * right.x + P.vz * right.z) * -0.004;
  if (G.mode === 'dead') { const k = ease(P.deadT / 1.5); camera.position.y = lerp(P.y + 1.62, P.y + 0.35, k); camera.rotation.set(P.pitch + k * 0.6, P.yaw, k * 0.9); }
  else camera.rotation.set(P.pitch + P.recoil, P.yaw, roll);
  const w = updateViewmodel(dt, bobX, bobY);
  const fov = HIP_FOV - P.ads * (w.zoom ? 38 : 16);
  if (Math.abs(camera.fov - fov) > 0.01) { camera.fov = fov; camera.updateProjectionMatrix(); }
  vmCam.fov = 58 - P.ads * (w.zoom ? 8 : 6); vmCam.updateProjectionMatrix();
  // lueur rouge sur l'arme quand une alarme sonne (réglée par main.js)
  vmRim.intensity = damp(vmRim.intensity, 0, 2, dt);
}
