// Zombies : les 5 zombies dessinés (en 3D, animés : voir puppet.js), déplacement vers le joueur sur le champ de distances,
// séparation douce entre eux (ils forment un groupe lisible au lieu de se fondre en un seul point).
import * as T from 'three';
import { scene, camera } from '../core/engine.js';
import { ctex, blot } from '../core/assets.js';
import { rand, clamp, damp, ease } from '../core/util.js';
import { Puppet, ZTYPES, initPuppets, pickType } from './puppet.js';
import { emit } from '../core/events.js';
import * as SND from '../core/audio.js';
import { collide, nextStep, lineOfSight } from '../world/grid.js';
import { GORE, SMOKE, decal } from '../fx/particles.js';
import { P, G } from './state.js';

let SHADOW_M, SHADOW_G;
export function initZombies() {
  initPuppets();
  // ombre ronde sous chaque zombie (bien moins chère qu'une vraie ombre portée)
  SHADOW_M = new T.MeshBasicMaterial({ map: ctex(64, 64, (g) => blot(g, 32, 32, 32, 'rgba(0,0,0,.75)', 'rgba(0,0,0,0)'), { srgb: false }), transparent: true, depthWrite: false });
  SHADOW_G = new T.PlaneGeometry(1.1, 1.1); SHADOW_G.rotateX(-Math.PI / 2);
}

const _n = { x: 0, z: 0 }, _h = new T.Vector3();
const ATK = 0.95;   // durée d'un coup (s) ; le coup porte à 0,42 s

export class Zombie {
  /** stats : { hp, speed, kind ('walk' | 'jog' | 'run'), level } venant du directeur de la menace. */
  constructor(x, z, stats) {
    const type = stats.type || pickType(stats.level || 0, G.zombies.filter((o) => !o.dead && o.type === 'brute').length), Z = ZTYPES[type];
    const kind = Z.brute && stats.kind === 'run' ? 'jog' : stats.kind;
    Object.assign(this, { x, z, vx: 0, vz: 0, yaw: Math.atan2(P.x - x, P.z - z), kind, type, dmgK: Z.dmg, state: 'rise', t: 0, atk: 0, atkHit: false,
      flinch: 0, hitCd: 0, groanT: rand(0.5, 4), dead: false, gone: false, hp: Math.round(stats.hp * Z.hp), maxHp: Math.round(stats.hp * Z.hp),
      speed: stats.speed * Z.speed, stuckT: 0, lastD: 1e9, sepX: 0, sepZ: 0 });
    const pup = this.pup = new Puppet(type, rand(0.95, 1.05));
    this.root = pup.root;
    this.headB = pup.b.head;
    this.bodyR = pup.bodyR; this.bodyH = pup.neckY;
    this.root.position.set(x, -this.pup.H, z); scene.add(this.root);
    this.shadow = new T.Mesh(SHADOW_G, SHADOW_M); this.shadow.position.set(x, 0.015, z); this.shadow.scale.setScalar(Z.brute ? 1.35 : 1); scene.add(this.shadow);
    for (let i = 0; i < 14; i++) GORE.emit(x + rand(-0.4, 0.4), 0.1, z + rand(-0.4, 0.4), rand(-1, 1), rand(1.5, 4), rand(-1, 1), rand(0.6, 1.1), 0.1, 0.06, [0.14, 0.13, 0.12], [0.1, 0.1, 0.09], 1, 9, 0.5);
    for (let i = 0; i < 4; i++) SMOKE.emit(x + rand(-0.3, 0.3), 0.3, z + rand(-0.3, 0.3), rand(-0.3, 0.3), rand(0.3, 0.8), rand(-0.3, 0.3), rand(1.2, 2), 0.6, 1.6, [0.22, 0.22, 0.22], [0.12, 0.12, 0.12], 0.5, 0, 0.5);
    const d = Math.hypot(x - P.x, z - P.z);
    SND.vent(d, clamp(((x - P.x) * Math.cos(P.yaw) - (z - P.z) * Math.sin(P.yaw)) / Math.max(d, 1), -1, 1) * 0.8);
  }
  headPos(out) { return this.pup.headPos(out); }
  get active() { return !this.dead && this.state !== 'rise'; }
  face() { return Math.atan2(camera.position.x - this.x, camera.position.z - this.z); }

  update(dt, playing) {
    this.t += dt; this.hitCd -= dt;
    if (this.state === 'dead') {
      if (this.fly) this.flying(dt);
      this.pup.update(dt, 0, false, 0);
      if (this.t > 4 && !this.fly) this.root.position.y -= dt * 0.4;
      if (this.t > 5.5) this.remove();
      return;
    }
    const dx = P.x - this.x, dz = P.z - this.z, d = Math.hypot(dx, dz) || 1e-4;
    if (this.state === 'rise') {
      // il sort de la grille en grimpant, bras levés
      this.root.position.y = -this.pup.H * (1 - ease(this.t / 1.2));
      this.yaw = this.face(); this.pup.arms = 1; this.pup.rising = true; this.pup.update(dt, 0.6, false, this.yaw);
      if (Math.random() < 0.3) GORE.emit(this.x + rand(-0.4, 0.4), 0.1, this.z + rand(-0.4, 0.4), rand(-0.6, 0.6), rand(1, 2.5), rand(-0.6, 0.6), 0.6, 0.08, 0.05, [0.14, 0.13, 0.12], [0.1, 0.1, 0.09], 1, 9, 0.5);
      if (this.t >= 1.35) { this.state = 'chase'; this.root.position.y = 0; this.pup.rising = false; this.pup.arms = 0; }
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
    const reach = this.type === 'brute' ? 0.85 : 0.72;
    if (playing && d < reach) { this.x = P.x - dx / d * reach; this.z = P.z - dz / d * reach; }
    // bloqué ? (progrès < 0,5 m en 2,5 s) → petit pas de côté
    this.stuckT += dt;
    if (this.stuckT > 2.5) { if (this.lastD - d < 0.5 && d > 2) { this.x += rand(-0.4, 0.4); this.z += rand(-0.4, 0.4); collide(this, 0.3); } this.stuckT = 0; this.lastD = d; }
    this.flinch -= dt;
    // attaque (bras levés puis abattus, coup donné au milieu du geste : le joueur a le temps de reculer)
    if (playing) {
      if (this.state === 'chase' && d < 1.25 + (this.type === 'brute' ? 0.15 : 0)) { this.state = 'attack'; this.atk = 0; this.atkHit = false; this.pup.attack(ATK); }
      if (this.state === 'attack') {
        this.atk += dt;
        if (!this.atkHit && this.atk > 0.42) { this.atkHit = true; if (d < 1.55 + (this.type === 'brute' ? 0.2 : 0)) emit('zombieAttack', this); }
        if (this.atk > ATK) this.state = 'chase';
      }
    } else if (this.state === 'attack') this.state = 'chase';
    this.pup.stepAttack(dt);
    // grognements, placés à gauche ou à droite
    this.groanT -= dt;
    if (this.groanT <= 0) { this.groanT = rand(2.5, 6.5); SND.groan(d, clamp((-dx * Math.cos(P.yaw) + dz * Math.sin(P.yaw)) / d, -1, 1) * -0.8, this.kind === 'run'); }
    this.root.position.set(this.x, 0, this.z);
    // il se tourne vers là où il marche ; de près (ou en frappant), vers le joueur
    const spd = Math.hypot(this.vx, this.vz);
    const want = this.state === 'attack' || d < 2.2 || spd < 0.15 ? Math.atan2(dx, dz) : Math.atan2(this.vx, this.vz);
    let da = want - this.yaw; da = Math.atan2(Math.sin(da), Math.cos(da));
    this.yaw += da * Math.min(1, dt * (this.kind === 'run' ? 9 : 6));
    this.pup.update(dt, spd, this.kind === 'run', this.yaw);
    this.shadow.position.set(this.x, 0.015, this.z);
  }
  hit(pt) {
    this.flinch = 0.16;
    if (this.hitCd > 0 || this.state !== 'chase') return;
    this.hitCd = 0.5;
    let side = 0;
    if (pt) { const f = this.yaw; side = clamp(((pt.x - this.x) * Math.cos(f) - (pt.z - this.z) * Math.sin(f)) * 3, -1, 1); }
    this.pup.hit(side);
  }
  die(head) {
    this.state = 'dead'; this.dead = true; this.t = 0;
    this.pup.die();
    if (head) {
      const p = this.headPos(_h); this.pup.pop();
      for (let i = 0; i < 40; i++) GORE.emit(p.x, p.y, p.z, rand(-2.5, 2.5), rand(0, 4), rand(-2.5, 2.5), rand(0.5, 1), rand(0.05, 0.13), 0.04, [0.35, 0.015, 0.01], [0.18, 0.01, 0.01], 1, 9.8, 0.4);
    }
    decal(this.x + rand(-0.4, 0.4), this.z + rand(-0.4, 0.4), rand(1.2, 2.2));
  }
  /** Projeté par Le Souffleur (déjà mort) : il vole en arrière, tape les murs, retombe et glisse. */
  fling(vx, vy, vz) { this.fly = { vx, vy, vz, y: 0, wall: false }; this.pup.fling(); }
  flying(dt) {
    const f = this.fly, tx = this.x + f.vx * dt, tz = this.z + f.vz * dt;
    this.x = tx; this.z = tz; collide(this, 0.3);
    if (Math.abs(this.x - tx) + Math.abs(this.z - tz) > 1e-4) {            // un mur : il s'écrase et rebondit un peu
      const sp = Math.hypot(f.vx, f.vz);
      if (!f.wall && sp > 4) { f.wall = true; for (let i = 0; i < 24; i++) GORE.emit(this.x, f.y + 1, this.z, rand(-2, 2), rand(-1, 2), rand(-2, 2), rand(0.4, 0.8), rand(0.05, 0.12), 0.04, [0.4, 0.02, 0.02], [0.2, 0.01, 0.01], 1, 9.8, 0.5); }
      f.vx *= -0.2; f.vz *= -0.2;
    }
    f.y += f.vy * dt; f.vy -= 22 * dt;
    if (f.y <= 0) {
      f.y = 0;
      if (f.vy < -4) { f.vy *= -0.25; f.vx *= 0.6; f.vz *= 0.6; for (let i = 0; i < 6; i++) SMOKE.emit(this.x, 0.15, this.z, rand(-1, 1), rand(0.2, 0.8), rand(-1, 1), rand(0.8, 1.4), 0.3, 1, [0.3, 0.3, 0.3], [0.18, 0.18, 0.18], 0.5, 0, 1); }
      else { f.vy = 0; f.vx *= Math.exp(-6 * dt); f.vz *= Math.exp(-6 * dt); if (Math.hypot(f.vx, f.vz) < 0.2) { this.fly = null; decal(this.x, this.z, rand(1.2, 2)); } }
    } else { f.vx *= Math.exp(-0.4 * dt); f.vz *= Math.exp(-0.4 * dt); }
    this.root.position.set(this.x, f.y, this.z); this.shadow.position.set(this.x, 0.015, this.z);
  }
  remove() { scene.remove(this.root); scene.remove(this.shadow); this.gone = true; }
}

/** Le rayon (o, d) touche-t-il ce zombie ? Tête = sphère sur l'os de la tête, corps = cylindre. */
export function zHit(z, o, d) {
  let tb = Infinity;
  const px = o.x - z.x, pz = o.z - z.z, a = d.x * d.x + d.z * d.z, r = z.bodyR;
  if (a > 1e-9) {
    const b = 2 * (px * d.x + pz * d.z), c = px * px + pz * pz - r * r, disc = b * b - 4 * a * c;
    if (disc >= 0) { const s = Math.sqrt(disc); for (const t of [(-b - s) / (2 * a), (-b + s) / (2 * a)]) { if (t > 0) { const y = o.y + d.y * t - z.root.position.y; if (y > 0 && y < z.bodyH) { tb = t; break; } } } }
  }
  let th = Infinity;
  if (!z.pup.headless) {
    const h = z.headPos(_h), hx = o.x - h.x, hy = o.y - h.y, hz = o.z - h.z;
    const b = hx * d.x + hy * d.y + hz * d.z, c = hx * hx + hy * hy + hz * hz - (z.type === 'brute' ? 0.24 : 0.19) ** 2, disc = b * b - c;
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
