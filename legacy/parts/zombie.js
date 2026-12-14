
// ---------------------------------------------------------------- zombies (personnage sculpté et animé dans Blender, 3 tenues)
const zHP = (r) => (r < 10 ? 150 + 100 * (r - 1) : Math.round(950 * Math.pow(1.1, r - 9)));
const zCount = (r) => (r <= 4 ? [0, 6, 8, 13, 18][r] : Math.min(150, Math.round(24 * (1 + (r - 5) * 0.25))));
function zKind(r) { const pRun = clamp((r - 3) * 0.15, 0, 0.8), pJog = clamp((r - 1) * 0.22, 0, 0.7) * (1 - pRun), u = Math.random(); return u < pRun ? 'run' : u < pRun + pJog ? 'jog' : 'walk'; }
const _h = new T.Vector3(), _n = { x: 0, z: 0 };
const ZVAR = {};
{
  let base = null; L.zombie.scene.traverse((o) => { if (o.isSkinnedMesh && !base) base = o.material; });
  for (const v of ['civil', 'soldier', 'worker']) {
    const m = base.clone(); m.map = await tex('zombie_' + v, 'col'); m.map.flipY = false; m.map.needsUpdate = true; m.map.wrapS = m.map.wrapT = T.ClampToEdgeWrapping;
    const arm = await tex('zombie_' + v, 'arm'); arm.flipY = false; arm.needsUpdate = true;
    m.roughnessMap = arm; m.aoMap = arm; m.metalnessMap = null; m.metalness = 0; m.roughness = 1; m.aoMapIntensity = 1; m.envMapIntensity = 0.5;
    m.needsUpdate = true; ZVAR[v] = m;
  }
}
const ZCLIP = {}; for (const c of L.zombie.animations) ZCLIP[c.name] = c;
const EYE = new T.MeshStandardMaterial({ color: 0x220800, emissive: 0xffa030, emissiveIntensity: 7, toneMapped: false });

class Zombie {
  constructor(x, z, kind, round) {
    Object.assign(this, { x, z, vx: 0, vz: 0, yaw: Math.atan2(TGT.x - x, TGT.z - z), kind, state: 'rise', t: 0, atk: 0, atkHit: false, flinch: 0, hitCd: 0, groanT: rand(0.5, 4), dead: false, gone: false });
    this.speed = kind === 'run' ? rand(3.4, 4.1) : kind === 'jog' ? rand(2.2, 2.7) : rand(1.05, 1.5);
    this.hp = zHP(round);
    const root = this.root = SkeletonUtils.clone(L.zombie.scene);
    const mat = ZVAR[pick(['civil', 'civil', 'soldier', 'worker'])];
    root.traverse((o) => {
      if (o.isSkinnedMesh) { o.material = mat; o.castShadow = true; o.receiveShadow = true; o.frustumCulled = false; }
      else if (o.isMesh) { o.material = EYE; }
      if (o.isBone && o.name === 'head') this.headB = o;
    });
    const k = rand(0.94, 1.06); root.scale.setScalar(k);
    this.mixer = new T.AnimationMixer(root);
    this.A = {};
    for (const n in ZCLIP) this.A[n] = this.mixer.clipAction(ZCLIP[n]);
    for (const n of ['rise', 'attack', 'hit', 'die', 'die2']) { this.A[n].setLoop(T.LoopOnce, 1); this.A[n].clampWhenFinished = true; }
    this.move = kind === 'walk' ? this.A.walk : this.A.run;
    this.move.time = Math.random() * ZCLIP[kind === 'walk' ? 'walk' : 'run'].duration;
    this.cur = null; this.play('rise', 0);
    this.A.rise.timeScale = ZCLIP.rise.duration / 1.35;
    this.gy = heightAt(x, z);
    root.position.set(x, this.gy - 1.7, z); root.rotation.y = this.yaw; scene.add(root);
    for (let i = 0; i < 18; i++) GORE.emit(x + rand(-0.4, 0.4), this.gy + 0.1, z + rand(-0.4, 0.4), rand(-1, 1), rand(1.5, 4), rand(-1, 1), rand(0.6, 1.1), 0.12, 0.08, [0.16, 0.13, 0.09], [0.12, 0.1, 0.07], 1, 9, 0.5);
    for (let i = 0; i < 4; i++) SMOKE.emit(x + rand(-0.3, 0.3), this.gy + 0.3, z + rand(-0.3, 0.3), rand(-0.3, 0.3), rand(0.3, 0.8), rand(-0.3, 0.3), rand(1.2, 2), 0.6, 1.6, [0.2, 0.18, 0.15], [0.12, 0.1, 0.09], 0.5, 0, 0.5);
  }
  play(n, fade = 0.25) {
    const a = this.A[n]; if (this.cur === a) return;
    a.reset(); a.enabled = true; a.setEffectiveWeight(1); a.play();
    if (this.cur && fade > 0) this.cur.crossFadeTo(a, fade, false); else if (this.cur) this.cur.stop();
    this.cur = a;
  }
  headPos(out) { this.headB.getWorldPosition(out); out.y += 0.1; return out; }
  update(dt) {
    this.t += dt; this.hitCd -= dt;
    this.mixer.update(dt);
    if (this.state === 'dead') {
      if (this.t > 4) this.root.position.y -= dt * 0.4;
      if (this.t > 5.5) { scene.remove(this.root); this.mixer.stopAllAction(); this.gone = true; }
      return;
    }
    const dx = TGT.x - this.x, dz = TGT.z - this.z, d = Math.hypot(dx, dz);
    if (this.state === 'rise') {
      this.root.position.y = this.gy - 1.7 * (1 - ease(this.t / 1.2));
      this.yaw = Math.atan2(dx, dz); this.root.rotation.y = this.yaw;
      if (Math.random() < 0.3) GORE.emit(this.x + rand(-0.4, 0.4), this.gy + 0.1, this.z + rand(-0.4, 0.4), rand(-0.6, 0.6), rand(1, 2.5), rand(-0.6, 0.6), 0.6, 0.1, 0.06, [0.16, 0.13, 0.09], [0.12, 0.1, 0.07], 1, 9, 0.5);
      if (this.t >= 1.35) { this.state = 'chase'; this.root.position.y = this.gy; this.play(this.move === this.A.walk ? 'walk' : 'run', 0.3); }
      return;
    }
    // déplacement
    let tx = TGT.x, tz = TGT.z;
    if (d > 3 && nextStep(this.x, this.z, _n)) { tx = _n.x; tz = _n.z; }
    let ux = tx - this.x, uz = tz - this.z; const ul = Math.hypot(ux, uz) || 1; ux /= ul; uz /= ul;
    let sp = this.speed * (this.flinch > 0 ? 0.35 : 1);
    if (this.state === 'attack') sp *= 0.2;
    if (mode !== 'play' && mode !== 'dead' && d < 2.5) sp = 0;
    this.vx = damp(this.vx, ux * sp, 6, dt); this.vz = damp(this.vz, uz * sp, 6, dt);
    this.x += this.vx * dt; this.z += this.vz * dt;
    collide(this, 0.32);
    if (mode === 'play' && d < 0.72) { this.x = TGT.x - dx / d * 0.72; this.z = TGT.z - dz / d * 0.72; }
    const wantYaw = d < 3 ? Math.atan2(dx, dz) : Math.atan2(this.vx, this.vz);
    this.yaw += angDiff(this.yaw, wantYaw) * Math.min(1, dt * 8);
    this.flinch -= dt;
    // attaque
    if (mode === 'play') {
      if (this.state === 'chase' && d < 1.25) { this.state = 'attack'; this.atk = 0; this.atkHit = false; this.play('attack', 0.12); this.A.attack.timeScale = ZCLIP.attack.duration / 0.95; }
      if (this.state === 'attack') {
        this.atk += dt;
        if (!this.atkHit && this.atk > 0.42) { this.atkHit = true; if (d < 1.55) hurtPlayer(this); }
        if (this.atk > 0.95) { this.state = 'chase'; this.cur = null; this.play(this.move === this.A.walk ? 'walk' : 'run', 0.2); this.A.attack.fadeOut(0.2); }
      }
    } else if (this.state === 'attack') { this.state = 'chase'; this.play(this.move === this.A.walk ? 'walk' : 'run', 0.2); }
    // vitesse des pas = vitesse au sol
    const v = Math.hypot(this.vx, this.vz);
    this.A.walk.timeScale = clamp(v / 0.95, 0.15, 2.2); this.A.run.timeScale = clamp(v / 3.4, 0.2, 1.4);
    // grognements
    this.groanT -= dt;
    if (this.groanT <= 0) { this.groanT = rand(2.5, 6.5); const a = Math.atan2(this.x - P.x, this.z - P.z) - Math.atan2(-Math.sin(P.yaw), -Math.cos(P.yaw)); SND.groan(d, Math.sin(-a) * 0.8, this.kind === 'run'); }
    this.gy = damp(this.gy, heightAt(this.x, this.z), 12, dt);
    this.root.position.set(this.x, this.gy, this.z); this.root.rotation.y = this.yaw;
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
}
function zHit(z, o, d) {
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
const SPAWNS = [...GRAVES];
for (let i = 0; i < 14; i++) { const a = i / 14 * Math.PI * 2 + 0.2, r = RB - 2.5; const x = Math.cos(a) * r, z = Math.sin(a) * r; if (padMask(x, z) < 0.3) SPAWNS.push([x, z]); }
function spawnZombie(round) {
  const ok = SPAWNS.filter(([x, z]) => { const d = Math.hypot(x - TGT.x, z - TGT.z); return d > 12 && d < 50; });
  let [x, z] = pick(ok.length ? ok : SPAWNS);
  const xx = x + rand(-1.2, 1.2), zz = z + rand(-1.2, 1.2);
  if (!blocked(xx, zz, 0.4)) { x = xx; z = zz; }
  G.zombies.push(new Zombie(x, z, zKind(round), round));
}
