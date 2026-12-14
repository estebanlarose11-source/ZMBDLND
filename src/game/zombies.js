// Zombies : modèle sculpté et animé dans Blender (3 tenues), déplacement vers le joueur sur le champ de distances,
// séparation douce entre eux (ils forment un groupe lisible au lieu de se fondre en un seul point).
import * as T from 'three';
import * as SkeletonUtils from 'three/examples/jsm/utils/SkeletonUtils.js';
import { scene } from '../core/engine.js';
import { L, TEX, ctex, blot } from '../core/assets.js';
import { rand, pick, clamp, damp, ease, angDiff } from '../core/util.js';
import { emit } from '../core/events.js';
import * as SND from '../core/audio.js';
import { collide, nextStep, lineOfSight } from '../world/grid.js';
import { GORE, SMOKE, decal } from '../fx/particles.js';
import { P, G } from './state.js';

const ZVAR = {}, ZCLIP = {};
let EYE, SHADOW_M, SHADOW_G;
export function initZombies() {
  let base = null; L.zombie.scene.traverse((o) => { if (o.isSkinnedMesh && !base) base = o.material; });
  for (const v of ['civil', 'soldier', 'worker']) {
    const m = base.clone(); m.map = TEX['zombie_' + v + '_col'].clone(); m.map.flipY = false; m.map.colorSpace = T.SRGBColorSpace; m.map.wrapS = m.map.wrapT = T.ClampToEdgeWrapping; m.map.needsUpdate = true;
    const arm = TEX['zombie_' + v + '_arm'].clone(); arm.flipY = false; arm.needsUpdate = true;
    m.roughnessMap = arm; m.aoMap = arm; m.metalnessMap = null; m.metalness = 0; m.roughness = 1; m.envMapIntensity = 0.5;
    m.needsUpdate = true; ZVAR[v] = m;
  }
  for (const c of L.zombie.animations) ZCLIP[c.name] = c;
  EYE = new T.MeshStandardMaterial({ color: 0x220800, emissive: 0xffa030, emissiveIntensity: 7, toneMapped: false });
  // ombre ronde sous chaque zombie (bien moins chère qu'une vraie ombre portée)
  SHADOW_M = new T.MeshBasicMaterial({ map: ctex(64, 64, (g) => blot(g, 32, 32, 32, 'rgba(0,0,0,.75)', 'rgba(0,0,0,0)'), { srgb: false }), transparent: true, depthWrite: false });
  SHADOW_G = new T.PlaneGeometry(1.1, 1.1); SHADOW_G.rotateX(-Math.PI / 2);
}

const _n = { x: 0, z: 0 }, _h = new T.Vector3();

export class Zombie {
  /** stats : { hp, speed, kind ('walk' | 'jog' | 'run') } venant du directeur de la menace. */
  constructor(x, z, stats) {
    Object.assign(this, { x, z, vx: 0, vz: 0, yaw: Math.atan2(P.x - x, P.z - z), kind: stats.kind, state: 'rise', t: 0, atk: 0, atkHit: false,
      flinch: 0, hitCd: 0, groanT: rand(0.5, 4), dead: false, gone: false, hp: stats.hp, maxHp: stats.hp, speed: stats.speed, stuckT: 0, lastD: 1e9, sepX: 0, sepZ: 0 });
    const root = this.root = SkeletonUtils.clone(L.zombie.scene);
    const mat = ZVAR[pick(['civil', 'worker', 'worker', 'soldier'])];
    root.traverse((o) => {
      if (o.isSkinnedMesh) { o.material = mat; o.castShadow = true; o.receiveShadow = true; o.frustumCulled = false; }
      else if (o.isMesh) o.material = EYE;
      if (o.isBone && o.name === 'head') this.headB = o;
    });
    root.scale.setScalar(rand(0.94, 1.06));
    this.mixer = new T.AnimationMixer(root);
    this.A = {};
    for (const n in ZCLIP) this.A[n] = this.mixer.clipAction(ZCLIP[n]);
    for (const n of ['rise', 'attack', 'hit', 'die', 'die2']) { this.A[n].setLoop(T.LoopOnce, 1); this.A[n].clampWhenFinished = true; }
    this.moveName = this.kind === 'walk' ? 'walk' : 'run';
    this.A[this.moveName].time = Math.random() * ZCLIP[this.moveName].duration;
    this.cur = null; this.play('rise', 0);
    this.A.rise.timeScale = ZCLIP.rise.duration / 1.35;
    root.position.set(x, -1.7, z); root.rotation.y = this.yaw; scene.add(root);
    this.shadow = new T.Mesh(SHADOW_G, SHADOW_M); this.shadow.position.set(x, 0.015, z); scene.add(this.shadow);
    for (let i = 0; i < 14; i++) GORE.emit(x + rand(-0.4, 0.4), 0.1, z + rand(-0.4, 0.4), rand(-1, 1), rand(1.5, 4), rand(-1, 1), rand(0.6, 1.1), 0.1, 0.06, [0.14, 0.13, 0.12], [0.1, 0.1, 0.09], 1, 9, 0.5);
    for (let i = 0; i < 4; i++) SMOKE.emit(x + rand(-0.3, 0.3), 0.3, z + rand(-0.3, 0.3), rand(-0.3, 0.3), rand(0.3, 0.8), rand(-0.3, 0.3), rand(1.2, 2), 0.6, 1.6, [0.22, 0.22, 0.22], [0.12, 0.12, 0.12], 0.5, 0, 0.5);
    const d = Math.hypot(x - P.x, z - P.z);
    SND.vent(d, clamp(((x - P.x) * Math.cos(P.yaw) - (z - P.z) * Math.sin(P.yaw)) / Math.max(d, 1), -1, 1) * 0.8);
  }
  play(n, fade = 0.25) {
    const a = this.A[n]; if (this.cur === a) return;
    a.reset(); a.enabled = true; a.setEffectiveWeight(1); a.play();
    if (this.cur && fade > 0) this.cur.crossFadeTo(a, fade, false); else if (this.cur) this.cur.stop();
    this.cur = a;
  }
  headPos(out) { this.headB.getWorldPosition(out); out.y += 0.1; return out; }
  get active() { return !this.dead && this.state !== 'rise'; }

  update(dt, playing) {
    this.t += dt; this.hitCd -= dt;
    this.mixer.update(dt);
    if (this.state === 'dead') {
      if (this.t > 4) this.root.position.y -= dt * 0.4;
      this.shadow.material.opacity = 1;
      if (this.t > 5.5) this.remove();
      return;
    }
    const dx = P.x - this.x, dz = P.z - this.z, d = Math.hypot(dx, dz) || 1e-4;
    if (this.state === 'rise') {
      this.root.position.y = -1.7 * (1 - ease(this.t / 1.2));
      this.yaw = Math.atan2(dx, dz); this.root.rotation.y = this.yaw;
      if (Math.random() < 0.3) GORE.emit(this.x + rand(-0.4, 0.4), 0.1, this.z + rand(-0.4, 0.4), rand(-0.6, 0.6), rand(1, 2.5), rand(-0.6, 0.6), 0.6, 0.08, 0.05, [0.14, 0.13, 0.12], [0.1, 0.1, 0.09], 1, 9, 0.5);
      if (this.t >= 1.35) { this.state = 'chase'; this.root.position.y = 0; this.play(this.moveName, 0.3); }
      return;
    }
    // où aller : tout droit si le joueur est proche et visible, sinon la case voisine la plus proche de lui
    let tx = P.x, tz = P.z;
    const direct = d < 3.5 || (d < 9 && lineOfSight(this.x, 1.2, this.z, P.x, 1.2, P.z));
    if (!direct && nextStep(this.x, this.z, _n)) { tx = _n.x; tz = _n.z; }
    let ux = tx - this.x, uz = tz - this.z; const ul = Math.hypot(ux, uz) || 1; ux /= ul; uz /= ul;
    // séparation : poussée calculée par separate(), plus forte quand on n'est pas au contact du joueur
    ux += this.sepX * 1.4; uz += this.sepZ * 1.4;
    const ul2 = Math.hypot(ux, uz) || 1; ux /= ul2; uz /= ul2;
    let sp = this.speed * (this.flinch > 0 ? 0.35 : 1);
    if (this.state === 'attack') sp *= 0.2;
    if (!playing && d < 2.5) sp = 0;
    this.vx = damp(this.vx, ux * sp, 6, dt); this.vz = damp(this.vz, uz * sp, 6, dt);
    this.x += this.vx * dt; this.z += this.vz * dt;
    collide(this, 0.3);
    if (playing && d < 0.72) { this.x = P.x - dx / d * 0.72; this.z = P.z - dz / d * 0.72; }
    // bloqué ? (progrès < 0,5 m en 2,5 s) → petit pas de côté
    this.stuckT += dt;
    if (this.stuckT > 2.5) { if (this.lastD - d < 0.5 && d > 2) { this.x += rand(-0.4, 0.4); this.z += rand(-0.4, 0.4); collide(this, 0.3); } this.stuckT = 0; this.lastD = d; }
    const wantYaw = d < 3 ? Math.atan2(dx, dz) : Math.atan2(this.vx, this.vz);
    this.yaw += angDiff(this.yaw, wantYaw) * Math.min(1, dt * 8);
    this.flinch -= dt;
    // attaque (bras levés, coup donné au milieu du geste : le joueur a le temps de reculer)
    if (playing) {
      if (this.state === 'chase' && d < 1.25) { this.state = 'attack'; this.atk = 0; this.atkHit = false; this.play('attack', 0.12); this.A.attack.timeScale = ZCLIP.attack.duration / 0.95; }
      if (this.state === 'attack') {
        this.atk += dt;
        if (!this.atkHit && this.atk > 0.42) { this.atkHit = true; if (d < 1.55) emit('zombieAttack', this); }
        if (this.atk > 0.95) { this.state = 'chase'; this.cur = null; this.play(this.moveName, 0.2); this.A.attack.fadeOut(0.2); }
      }
    } else if (this.state === 'attack') { this.state = 'chase'; this.play(this.moveName, 0.2); }
    // vitesse des pas = vitesse au sol
    const v = Math.hypot(this.vx, this.vz);
    this.A.walk.timeScale = clamp(v / 0.95, 0.15, 2.2); this.A.run.timeScale = clamp(v / 3.4, 0.2, 1.4);
    // grognements, placés à gauche ou à droite
    this.groanT -= dt;
    if (this.groanT <= 0) { this.groanT = rand(2.5, 6.5); SND.groan(d, clamp((-dx * Math.cos(P.yaw) + dz * Math.sin(P.yaw)) / d, -1, 1) * -0.8, this.kind === 'run'); }
    this.root.position.set(this.x, 0, this.z); this.root.rotation.y = this.yaw;
    this.shadow.position.set(this.x, 0.015, this.z);
  }
  hit() {
    this.flinch = 0.16;
    if (this.hitCd > 0 || this.state !== 'chase') return;
    this.hitCd = 0.6;
    const h = this.A.hit; h.reset(); h.setEffectiveWeight(0.7); h.fadeIn(0.05); h.play(); setTimeout(() => { if (!this.dead) h.fadeOut(0.2); }, 260);
  }
  die(head) {
    this.state = 'dead'; this.dead = true; this.t = 0;
    for (const n in this.A) if (n !== 'die' && n !== 'die2') this.A[n].fadeOut(0.15);
    const a = this.A[Math.random() < 0.5 ? 'die' : 'die2']; a.reset(); a.timeScale = rand(0.95, 1.25); a.fadeIn(0.12); a.play(); this.cur = a;
    if (head) {
      const p = this.headPos(_h); this.headB.scale.setScalar(0.001);
      for (let i = 0; i < 40; i++) GORE.emit(p.x, p.y, p.z, rand(-2.5, 2.5), rand(0, 4), rand(-2.5, 2.5), rand(0.5, 1), rand(0.05, 0.13), 0.04, [0.35, 0.015, 0.01], [0.18, 0.01, 0.01], 1, 9.8, 0.4);
    }
    decal(this.x + rand(-0.4, 0.4), this.z + rand(-0.4, 0.4), rand(1.2, 2.2));
  }
  remove() { scene.remove(this.root); scene.remove(this.shadow); this.mixer.stopAllAction(); this.gone = true; }
}

/** Le rayon (o, d) touche-t-il ce zombie ? Tête = sphère sur l'os de la tête, corps = cylindre. */
export function zHit(z, o, d) {
  let tb = Infinity;
  const px = o.x - z.x, pz = o.z - z.z, a = d.x * d.x + d.z * d.z, r = 0.3;
  if (a > 1e-9) {
    const b = 2 * (px * d.x + pz * d.z), c = px * px + pz * pz - r * r, disc = b * b - 4 * a * c;
    if (disc >= 0) { const s = Math.sqrt(disc); for (const t of [(-b - s) / (2 * a), (-b + s) / (2 * a)]) { if (t > 0) { const y = o.y + d.y * t - z.root.position.y; if (y > 0 && y < 1.42) { tb = t; break; } } } }
  }
  let th = Infinity;
  if (z.headB.scale.x > 0.5) {
    const h = z.headPos(_h), hx = o.x - h.x, hy = o.y - h.y, hz = o.z - h.z;
    const b = hx * d.x + hy * d.y + hz * d.z, c = hx * hx + hy * hy + hz * hz - 0.19 * 0.19, disc = b * b - c;
    if (disc >= 0) { const t = -b - Math.sqrt(disc); if (t > 0) th = t; }
  }
  if (th === Infinity && tb === Infinity) return null;
  return th <= tb ? { t: th, head: true } : { t: tb, head: false };
}

// séparation douce : grille de 1,5 m (chaque zombie ne regarde que ses voisins, pas tous les autres)
const CELL = 1.5, SEP_R = 0.95, hash = new Map();
export function separate() {
  hash.clear();
  for (const z of G.zombies) {
    z.sepX = z.sepZ = 0;
    if (!z.active) continue;
    const k = (Math.floor(z.x / CELL) * 73856093) ^ (Math.floor(z.z / CELL) * 19349663);
    let l = hash.get(k); if (!l) hash.set(k, (l = [])); l.push(z);
  }
  for (const a of G.zombies) {
    if (!a.active) continue;
    const ci = Math.floor(a.x / CELL), cj = Math.floor(a.z / CELL);
    for (let di = -1; di <= 1; di++) for (let dj = -1; dj <= 1; dj++) {
      const l = hash.get(((ci + di) * 73856093) ^ ((cj + dj) * 19349663)); if (!l) continue;
      for (const b of l) {
        if (b === a) continue;
        const dx = a.x - b.x, dz = a.z - b.z, d2 = dx * dx + dz * dz;
        if (d2 >= SEP_R * SEP_R || d2 < 1e-8) continue;
        const d = Math.sqrt(d2), k = (SEP_R - d) / SEP_R;
        a.sepX += dx / d * k; a.sepZ += dz / d * k;
        if (d < 0.55) { const push = (0.55 - d) * 0.25; a.x += dx / d * push; a.z += dz / d * push; }   // jamais l'un dans l'autre
      }
    }
  }
}

export function updateZombies(dt, playing) {
  separate();
  for (const z of G.zombies) z.update(dt, playing);
  for (let i = G.zombies.length - 1; i >= 0; i--) if (G.zombies[i].gone) G.zombies.splice(i, 1);
}
export function clearZombies() { for (const z of G.zombies) z.remove(); G.zombies.length = 0; }
export const aliveCount = () => G.zombies.reduce((n, z) => n + (z.dead ? 0 : 1), 0);
