// Zombies en 3D : chaque image (art/zombies) est devenue un volume fermé (devant + dos, art/zombies/relief.py), le corps
// et chaque bras à part, avec son relief (normal map), déformé par un petit squelette (bassin, buste, tête, bras, jambes)
// animé par le code : marche, course, bras tendus ou levés, attaque, chute. Le zombie se tourne vers là où il va.
import * as T from 'three';
import { ZGEN, ZBONES } from './zgen.js';
import { TEX } from '../core/assets.js';
import { rand, clamp, lerp, ease } from '../core/util.js';

/** Les 5 zombies : taille (m), et ce qui les distingue en jeu. */
export const ZTYPES = {
  civil:    { h: 1.80, hp: 1.0,  speed: 1.0,  dmg: 1.0, weight: 3 },
  femme:    { h: 1.70, hp: 0.9,  speed: 1.08, dmg: 0.9, weight: 2.4 },
  soldat:   { h: 1.82, hp: 1.1,  speed: 1.0,  dmg: 1.0, weight: 2.6 },
  tactique: { h: 1.86, hp: 1.35, speed: 0.95, dmg: 1.1, weight: 1.8 },
  brute:    { h: 2.18, hp: 2.6,  speed: 0.8,  dmg: 1.7, weight: 0, brute: true },   // la brute : choisie à part (menace ≥ 2)
};

const SHARED = {};   // géométrie + matériau par type, partagés par tous les zombies de ce type

function material(id) {
  const g = ZGEN[id];
  const m = new T.MeshLambertMaterial({ map: TEX['z_' + id], normalMap: TEX['zn_' + id], normalScale: new T.Vector2(0.85, 0.85), alphaTest: 0.42 });
  const eyeV = (1 - (g.j.head[1] + 0.02 * g.h) / g.h).toFixed(4), neckV = (1 - g.j.head[1] / g.h).toFixed(4);
  const scalp = g.scalp.map((v) => Math.pow(v, 2.2).toFixed(4)).join(', ');   // couleur du crâne (en linéaire)
  m.onBeforeCompile = (s) => {
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nattribute vec2 zs;\nvarying vec2 vZs;')
      .replace('#include <uv_vertex>', '#include <uv_vertex>\n  vZs = zs;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec2 vZs;')
      .replace('#include <map_fragment>', `#include <map_fragment>
      if (vZs.x < 0.0) discard;   // hors de sa région (bras / corps) : l'avant et le dos s'y rejoignent
      if (vZs.y > 0.5) {          // le dos : la même image, plus sombre ; derrière la tête, le crâne
        float hd = smoothstep(${neckV}, ${neckV} + 0.02, vMapUv.y);
        float lum = dot(diffuseColor.rgb, vec3(0.3, 0.59, 0.11));
        diffuseColor.rgb = mix(diffuseColor.rgb * 0.6, vec3(${scalp}) * (0.5 + lum * 1.4), hd * 0.88);
      }`)
      .replace('#include <emissivemap_fragment>', `#include <emissivemap_fragment>
      // les yeux rouges brillent dans le noir (pixels rouge vif dans le haut de la tête, devant seulement)
      float eyeG = (1.0 - vZs.y) * smoothstep(0.30, 0.55, diffuseColor.r - max(diffuseColor.g, diffuseColor.b)) * smoothstep(0.45, 0.85, diffuseColor.r) * step(${eyeV}, vMapUv.y);
      totalEmissiveRadiance += vec3(1.0, 0.12, 0.06) * eyeG * 2.5 + diffuseColor.rgb * 0.13;   // un peu de lumière propre : on les voit dans le noir`);
  };
  return m;
}

const VB = 11;   // octets par point : colonne, rangée, z devant, z dos, distance au bord (0,1 mm), 2 os, poids
function geometry(id, H) {
  const g = ZGEN[id], s = H / g.h, cx = g.j.root[0], NX = g.nx, NY = g.ny;
  const vb = Uint8Array.from(atob(g.v), (c) => c.charCodeAt(0)), dv = new DataView(vb.buffer), qb = Uint8Array.from(atob(g.q), (c) => c.charCodeAt(0));
  const n = vb.length / VB;
  const pos = new Float32Array(n * 6), uv = new Float32Array(n * 4), zs = new Float32Array(n * 4), si = new Uint16Array(n * 8), sw = new Float32Array(n * 8);
  for (let k = 0; k < n; k++) {
    const o = k * VB, c = vb[o], r = vb[o + 1], zf = dv.getInt16(o + 2, true) * 1e-4, zb = dv.getInt16(o + 4, true) * 1e-4, sd = dv.getInt16(o + 6, true) * 1e-4;
    const x = (c / (NX - 1) * g.w - cx) * s, y = (g.h - r / (NY - 1) * g.h) * s, u = c / (NX - 1), v = 1 - r / (NY - 1);
    const b0 = vb[o + 8], b1 = vb[o + 9], w0 = vb[o + 10] / 255;
    for (const [m, z, side] of [[k, zf, 0], [n + k, zb, 1]]) {
      pos.set([x, y, z], m * 3); uv.set([u, v], m * 2); zs.set([sd, side], m * 2);
      si.set([b0, b1, 0, 0], m * 4); sw.set([w0, 1 - w0, 0, 0], m * 4);
    }
  }
  // carreaux de chaque région : devant (vers +z) et dos (sens inverse)
  const idx = [], at = new Int32Array(NX * NY);
  let vo = 0, qo = 0;
  for (const [nv, nq] of g.cnt) {
    at.fill(-1);
    for (let k = vo; k < vo + nv; k++) at[vb[k * VB + 1] * NX + vb[k * VB]] = k;
    for (let q = qo; q < qo + nq; q++) {
      const c = qb[q * 2], r = qb[q * 2 + 1], a = at[r * NX + c], b = at[r * NX + c + 1], d = at[(r + 1) * NX + c], e = at[(r + 1) * NX + c + 1];
      idx.push(a, d, b, b, d, e, n + a, n + b, n + d, n + b, n + e, n + d);
    }
    vo += nv; qo += nq;
  }
  const geo = new T.BufferGeometry();
  geo.setAttribute('position', new T.BufferAttribute(pos, 3));
  geo.setAttribute('uv', new T.BufferAttribute(uv, 2)); geo.setAttribute('zs', new T.BufferAttribute(zs, 2));
  geo.setAttribute('skinIndex', new T.BufferAttribute(si, 4)); geo.setAttribute('skinWeight', new T.BufferAttribute(sw, 4));
  geo.setIndex(idx);
  geo.computeVertexNormals();
  return geo;
}

const PARENT = { root: null, pelvis: 'root', chest: 'pelvis', head: 'chest', shL: 'chest', elL: 'shL', shR: 'chest', elR: 'shR', hipL: 'pelvis', knL: 'hipL', hipR: 'pelvis', knR: 'hipR' };

export function initPuppets() {
  for (const id in ZTYPES) {
    const t = TEX['z_' + id]; t.colorSpace = T.SRGBColorSpace; t.wrapS = t.wrapT = T.ClampToEdgeWrapping; t.anisotropy = 4; t.needsUpdate = true;
    const tn = TEX['zn_' + id]; tn.wrapS = tn.wrapT = T.ClampToEdgeWrapping; tn.anisotropy = 4; tn.needsUpdate = true;
    SHARED[id] = { geo: geometry(id, ZTYPES[id].h), mat: material(id) };
  }
}

/** Tire un type au hasard (la brute n'arrive qu'avec une menace assez haute, et rarement). */
export function pickType(level, brutes) {
  if (level >= 2 && brutes < 1 + Math.floor(level / 5) && Math.random() < Math.min(0.14, 0.04 + level * 0.012)) return 'brute';
  let tot = 0; for (const k in ZTYPES) tot += ZTYPES[k].weight;
  let u = Math.random() * tot;
  for (const k in ZTYPES) { u -= ZTYPES[k].weight; if (u < 0) return k; }
  return 'civil';
}

export class Puppet {
  constructor(id, scale = 1) {
    const g = ZGEN[id], H = ZTYPES[id].h, s = H / g.h, cx = g.j.root[0];
    this.id = id; this.H = H * scale;
    const at = (n) => new T.Vector3((g.j[n][0] - cx) * s, (g.h - g.j[n][1]) * s, 0);
    this.b = {}; const bones = [];
    for (const n of ZBONES) {
      const bone = new T.Bone(); bone.name = n;
      const p = at(n); if (PARENT[n]) p.sub(at(PARENT[n])); bone.position.copy(p);
      this.b[n] = bone; bones.push(bone);
      if (PARENT[n]) this.b[PARENT[n]].add(bone);
    }
    this.rest = Object.fromEntries(ZBONES.map((n) => [n, this.b[n].position.clone()]));
    const mesh = this.mesh = new T.SkinnedMesh(SHARED[id].geo, SHARED[id].mat);
    mesh.add(this.b.root); mesh.updateMatrixWorld(true); mesh.bind(new T.Skeleton(bones));
    mesh.boundingSphere = new T.Sphere(new T.Vector3(0, H * 0.5, 0), H * 0.95);
    mesh.castShadow = true; mesh.receiveShadow = false;   // ombre portée par la lampe torche (qualité HAUTE)
    // root (tourné vers où il va) → tilt (chute) → mesh
    this.root = new T.Group(); this.tilt = new T.Group(); this.root.add(this.tilt); this.tilt.add(mesh);
    this.root.scale.setScalar(scale);
    this.headOff = (g.j.head[1] - g.wr.nose[1]) * s * 1.15;
    this.bodyR = Math.max(0.24, (g.j.shL[0] - g.j.shR[0]) * s * 0.42) * scale;
    this.neckY = (g.h - g.j.head[1]) * s * scale;
    // allure propre à chacun
    this.ph = rand(0, 6.28); this.arms = 0; this.armsT = rand(1, 5); this.armsWant = Math.random() < 0.35 ? 1 : 0;
    this.limp = rand(-0.25, 0.25); this.tiltHead = rand(-0.25, 0.25); this.lean = rand(0.05, 0.22);
    this.reach = Math.random() < 0.5 ? rand(0.4, 1) : 0;
    this.fallDir = Math.random() < 0.6 ? -1 : 1; this.deadT = -1; this.atkT = -1; this.flinch = 0; this.hitSide = 0;
  }

  headPos(out) { return this.b.head.localToWorld(out.set(0, this.headOff, 0.05)); }

  /** v = vitesse au sol (m/s), run = course ; faceYaw = direction du zombie. */
  update(dt, v, run, faceYaw) {
    if (this.dbgV !== undefined) v = this.dbgV;
    const b = this.b, R = this.rest;
    if (this.deadT < 0) this.root.rotation.y = faceYaw;
    // pas : la cadence suit la vitesse au sol
    const stride = run ? 1.25 : 0.62;
    this.ph += dt * (v / stride) * Math.PI * 0.95 + dt * 0.4;
    const ph = this.ph, sn = Math.sin(ph), cs = Math.cos(ph);
    const amp = clamp(v / (run ? 3.2 : 1.1), 0, run ? 1.5 : 1.15);
    // bras levés de temps en temps
    this.armsT -= dt; if (this.armsT <= 0) { this.armsWant = this.armsWant ? 0 : (Math.random() < 0.55 ? 1 : 0); this.armsT = this.armsWant ? rand(1.2, 3) : rand(2, 6); }
    this.arms += ((run ? 0 : this.armsWant) - this.arms) * Math.min(1, dt * 3.5);
    this.flinch = Math.max(0, this.flinch - dt * 5);

    for (const n of ZBONES) { b[n].position.copy(R[n]); b[n].rotation.set(0, 0, 0); }
    // bassin et buste
    b.pelvis.position.y += Math.abs(sn) * 0.035 * amp - 0.02 * amp;
    b.pelvis.rotation.z = sn * 0.06 * amp + this.limp * 0.12;
    b.chest.rotation.z = -sn * 0.07 * amp - this.limp * 0.1;
    b.chest.rotation.x = this.lean + (run ? 0.18 : 0);
    b.chest.rotation.y = sn * 0.12 * amp;
    b.head.rotation.z = this.tiltHead + Math.sin(ph * 0.5 + 1) * 0.1;
    b.head.rotation.x = 0.1 + Math.sin(ph * 0.7) * 0.06;
    // jambes : la jambe qui avance se lève (genou plié)
    const hs = 0.42 * amp;
    b.hipL.rotation.x = -sn * hs; b.hipR.rotation.x = sn * hs;
    b.knL.rotation.x = Math.max(0, Math.sin(ph + 0.7)) * 0.85 * amp; b.knR.rotation.x = Math.max(0, -Math.sin(ph + 0.7)) * 0.85 * amp;
    b.hipL.rotation.z = 0.03 + sn * 0.04 * amp; b.hipR.rotation.z = -0.03 + sn * 0.04 * amp;
    // bras : pendants (qui balancent), tendus devant lui vers sa proie, ou levés (quand il sort de la grille)
    const up = this.arms, hi = this.rising ? up : 0, fw = this.rising ? 0 : Math.max(this.reach * 0.8, up);
    if (run) {
      b.shL.rotation.set(sn * 0.9 - 0.25, 0, 0.32); b.shR.rotation.set(-sn * 0.9 - 0.25, 0, -0.32);
      b.elL.rotation.set(-1.1, 0, 0.2); b.elR.rotation.set(-1.1, 0, -0.2);
    } else {
      const sw = 0.12 * amp * (1 - fw * 0.7), wob = Math.sin(ph * 0.5) * 0.06;
      // tendus : presque à l'horizontale, chacun à son rythme, les mains qui cherchent
      b.shL.rotation.set(sn * sw - fw * (1.32 + Math.sin(ph * 0.9) * 0.1), 0, lerp(0.07 + fw * 0.06, 2.15, hi) + wob);
      b.shR.rotation.set(-sn * sw - fw * (1.26 + Math.sin(ph * 0.9 + 1.3) * 0.1), 0, -lerp(0.07 + fw * 0.06, 2.05, hi) - wob);
      b.elL.rotation.set(-0.18 - fw * (0.22 + Math.sin(ph * 1.3) * 0.12), 0, lerp(0.05, 0.75 + Math.sin(ph * 1.3) * 0.2, hi));
      b.elR.rotation.set(-0.18 - fw * (0.22 + Math.sin(ph * 1.3 + 1) * 0.12), 0, -lerp(0.05, 0.7 + Math.sin(ph * 1.3 + 1) * 0.2, hi));
    }
    // respiration et balancement, même à l'arrêt
    b.chest.rotation.x += Math.sin(this.ph * 0.35 + 1) * 0.025; b.chest.rotation.z += Math.sin(this.ph * 0.23) * 0.03;
    // attaque : les bras montent devant lui, puis s'abattent sur le joueur (coup au milieu du geste)
    if (this.atkT >= 0) {
      const t = this.atkT / this.atkDur;
      const raise = t < 0.42 ? ease(t / 0.42) : 1 - ease(clamp((t - 0.42) / 0.2, 0, 1)) * 1.12;
      const k = Math.min(1, Math.min(t, 1 - t) * 8);
      b.shL.rotation.x = lerp(b.shL.rotation.x, -0.75 - raise * 1.85, k); b.shR.rotation.x = lerp(b.shR.rotation.x, -0.7 - raise * 1.85, k);
      b.shL.rotation.z = lerp(b.shL.rotation.z, 0.25 + raise * 0.3, k); b.shR.rotation.z = lerp(b.shR.rotation.z, -0.25 - raise * 0.3, k);
      b.elL.rotation.x = lerp(b.elL.rotation.x, -0.55 + raise * 0.3, k); b.elR.rotation.x = lerp(b.elR.rotation.x, -0.55 + raise * 0.3, k);
      b.chest.rotation.x += (t > 0.42 ? 0.4 : -0.15) * k; b.head.rotation.x += (t > 0.42 ? 0.3 : -0.25) * k;
      b.pelvis.position.z += (t > 0.42 ? 0.08 : -0.03) * k;    // il se jette en avant
    }
    // touché : le buste et la tête partent en arrière
    if (this.flinch > 0) { b.chest.rotation.x -= this.flinch * 0.5; b.head.rotation.x -= this.flinch * 0.6; b.chest.rotation.z += this.hitSide * this.flinch * 0.35; }
    // mort : il tombe (en arrière le plus souvent), les membres lâchent
    if (this.deadT >= 0) {
      this.deadT += dt;
      const f = clamp(this.deadT * (this.fallK || 1) / 0.75, 0, 1), fall = f * f;
      this.tilt.rotation.x = this.fallDir * fall * 1.52;
      this.tilt.position.y = Math.sin(fall * Math.PI) * 0.05;
      b.knL.rotation.x = 0.9 * f; b.knR.rotation.x = 0.6 * f; b.hipL.rotation.x = -0.5 * f;
      b.shL.rotation.set(0, 0, lerp(b.shL.rotation.z, 1.9, f)); b.shR.rotation.set(0, 0, lerp(b.shR.rotation.z, -1.5, f));
      b.chest.rotation.set(0, 0, this.limp * f); b.head.rotation.set(-0.3 * f, 0, this.tiltHead + 0.4 * f);
      if (this.deadT > 0.75 && this.deadT < 0.95) this.tilt.position.y = Math.sin((this.deadT - 0.75) / 0.2 * Math.PI) * 0.04;
    }
  }
  attack(dur) { this.atkT = 0; this.atkDur = dur; }
  stepAttack(dt) { if (this.atkT >= 0) { this.atkT += dt; if (this.atkT >= this.atkDur) this.atkT = -1; } }
  hit(side) { this.flinch = 1; this.hitSide = side; }
  die() { this.deadT = 0; this.atkT = -1; }
  /** Soufflé : il part en arrière, bras en l'air, et tombe plus vite. */
  fling() { this.fallDir = -1; this.fallK = 2; this.flung = 1; }
  pop() { this.b.head.scale.setScalar(0.001); }
  get headless() { return this.b.head.scale.x < 0.5; }
}
