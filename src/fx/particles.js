// Effets : particules (étincelles, sang, poussière, fumée), traçantes, taches de sang au sol.
import * as T from 'three';
import { scene } from '../core/engine.js';
import { ctex, blot } from '../core/assets.js';
import { lerp, rand, clamp } from '../core/util.js';

export const TX = {
  soft: ctex(64, 64, (g) => blot(g, 32, 32, 32, 'rgba(255,255,255,1)', 'rgba(255,255,255,0)'), { srgb: false }),
  smoke: ctex(128, 128, (g) => { for (let i = 0; i < 18; i++) { const a = Math.random() * 6.28, r = Math.random() * 28; blot(g, 64 + Math.cos(a) * r, 64 + Math.sin(a) * r, rand(18, 34), 'rgba(255,255,255,.35)', 'rgba(255,255,255,0)'); } }, { srgb: false }),
  blood: ctex(128, 128, (g) => {
    for (let i = 0; i < 14; i++) { const a = Math.random() * 6.28, r = Math.random() * 30; g.fillStyle = `rgba(${70 + Math.random() * 40 | 0},0,0,.9)`; g.beginPath(); g.arc(64 + Math.cos(a) * r, 64 + Math.sin(a) * r, rand(4, 20), 0, 7); g.fill(); }
    for (let i = 0; i < 20; i++) { g.fillStyle = 'rgba(80,0,0,.85)'; g.beginPath(); g.arc(rand(10, 118), rand(10, 118), rand(1, 4), 0, 7); g.fill(); }
  }),
};

const PV = `attribute vec4 pcol; attribute float psize; uniform float scale; uniform float fogD; varying vec4 vC; varying float vF;
void main(){ vC=pcol; vec4 mv=modelViewMatrix*vec4(position,1.0); float z=max(-mv.z,0.05); gl_PointSize=max(1.0,psize*scale/z); vF=exp(-fogD*fogD*z*z); gl_Position=projectionMatrix*mv; }`;
const PF = `uniform sampler2D map; varying vec4 vC; varying float vF;
void main(){ vec4 t=texture2D(map,gl_PointCoord); gl_FragColor=vec4(vC.rgb*t.rgb, t.a*vC.a*vF); }`;

/** Système de particules en un seul appel de dessin. g = gravité, dr = freinage ; elles rebondissent sur le sol (y = 0). */
export class PSys {
  constructor(n, blend, tex) {
    this.n = n; this.c = 0;
    const F = (k) => new Float32Array(n * k);
    Object.assign(this, { p: F(3), v: F(3), col: F(4), sz: F(1), life: F(1), max: F(1), s0: F(1), s1: F(1), c0: F(3), c1: F(3), a0: F(1), g: F(1), dr: F(1) });
    const geo = new T.BufferGeometry();
    this.ap = new T.BufferAttribute(this.p, 3).setUsage(T.DynamicDrawUsage);
    this.ac = new T.BufferAttribute(this.col, 4).setUsage(T.DynamicDrawUsage);
    this.as = new T.BufferAttribute(this.sz, 1).setUsage(T.DynamicDrawUsage);
    geo.setAttribute('position', this.ap); geo.setAttribute('pcol', this.ac); geo.setAttribute('psize', this.as);
    geo.setDrawRange(0, 0);
    this.mat = new T.ShaderMaterial({ uniforms: { map: { value: tex }, scale: { value: 500 }, fogD: { value: 0.04 } }, vertexShader: PV, fragmentShader: PF, transparent: true, depthWrite: false, blending: blend });
    this.pts = new T.Points(geo, this.mat); this.pts.frustumCulled = false; this.geo = geo;
    scene.add(this.pts);
  }
  emit(x, y, z, vx, vy, vz, life, s0, s1, c0, c1, a, g = 0, dr = 0) {
    if (this.c >= this.n) return;
    const i = this.c++, i3 = i * 3;
    this.p[i3] = x; this.p[i3 + 1] = y; this.p[i3 + 2] = z;
    this.v[i3] = vx; this.v[i3 + 1] = vy; this.v[i3 + 2] = vz;
    this.life[i] = 0; this.max[i] = life; this.s0[i] = s0; this.s1[i] = s1;
    this.c0[i3] = c0[0]; this.c0[i3 + 1] = c0[1]; this.c0[i3 + 2] = c0[2];
    this.c1[i3] = c1[0]; this.c1[i3 + 1] = c1[1]; this.c1[i3 + 2] = c1[2];
    this.a0[i] = a; this.g[i] = g; this.dr[i] = dr;
  }
  kill(i) {
    const j = --this.c; if (i === j) return;
    const i3 = i * 3, j3 = j * 3;
    for (const k of ['p', 'v', 'c0', 'c1']) { const a = this[k]; a[i3] = a[j3]; a[i3 + 1] = a[j3 + 1]; a[i3 + 2] = a[j3 + 2]; }
    for (const k of ['life', 'max', 's0', 's1', 'a0', 'g', 'dr']) this[k][i] = this[k][j];
  }
  update(dt) {
    let i = 0;
    while (i < this.c) {
      this.life[i] += dt;
      if (this.life[i] >= this.max[i]) { this.kill(i); continue; }
      const i3 = i * 3, k = this.life[i] / this.max[i], d = Math.max(0, 1 - this.dr[i] * dt);
      this.v[i3 + 1] -= this.g[i] * dt;
      this.v[i3] *= d; this.v[i3 + 1] *= d; this.v[i3 + 2] *= d;
      this.p[i3] += this.v[i3] * dt; this.p[i3 + 1] += this.v[i3 + 1] * dt; this.p[i3 + 2] += this.v[i3 + 2] * dt;
      if (this.g[i] > 0 && this.p[i3 + 1] < 0.02) { this.p[i3 + 1] = 0.02; this.v[i3] *= 0.3; this.v[i3 + 1] = 0; this.v[i3 + 2] *= 0.3; }
      this.sz[i] = lerp(this.s0[i], this.s1[i], k);
      const f = k < 0.12 ? k / 0.12 : 1 - (k - 0.12) / 0.88, i4 = i * 4;
      this.col[i4] = lerp(this.c0[i3], this.c1[i3], k); this.col[i4 + 1] = lerp(this.c0[i3 + 1], this.c1[i3 + 1], k); this.col[i4 + 2] = lerp(this.c0[i3 + 2], this.c1[i3 + 2], k);
      this.col[i4 + 3] = this.a0[i] * f;
      i++;
    }
    this.geo.setDrawRange(0, this.c);
    this.ap.needsUpdate = this.ac.needsUpdate = this.as.needsUpdate = true;
  }
  clear() { this.c = 0; this.geo.setDrawRange(0, 0); }
}

export const SPARK = new PSys(1600, T.AdditiveBlending, TX.soft);
export const SMOKE = new PSys(900, T.NormalBlending, TX.smoke);
export const GORE = new PSys(1600, T.NormalBlending, TX.soft);
SMOKE.pts.renderOrder = 1; SPARK.pts.renderOrder = 2;

/** Traçantes et éclairs. */
class Lines {
  constructor(n) {
    this.n = n; this.c = 0;
    this.pos = new Float32Array(n * 6); this.col = new Float32Array(n * 6);
    this.life = new Float32Array(n); this.max = new Float32Array(n); this.rgb = new Float32Array(n * 3);
    const geo = new T.BufferGeometry();
    this.ap = new T.BufferAttribute(this.pos, 3).setUsage(T.DynamicDrawUsage);
    this.ac = new T.BufferAttribute(this.col, 3).setUsage(T.DynamicDrawUsage);
    geo.setAttribute('position', this.ap); geo.setAttribute('color', this.ac); geo.setDrawRange(0, 0);
    this.geo = geo;
    this.obj = new T.LineSegments(geo, new T.LineBasicMaterial({ vertexColors: true, transparent: true, blending: T.AdditiveBlending, depthWrite: false, fog: false }));
    this.obj.frustumCulled = false; scene.add(this.obj);
  }
  add(a, b, rgb, life) {
    if (this.c >= this.n) return;
    const i = this.c++;
    this.pos.set([a.x, a.y, a.z, b.x, b.y, b.z], i * 6);
    this.rgb.set(rgb, i * 3); this.life[i] = 0; this.max[i] = life;
  }
  update(dt) {
    let i = 0;
    while (i < this.c) {
      this.life[i] += dt;
      if (this.life[i] >= this.max[i]) {
        const j = --this.c;
        if (i !== j) { this.pos.copyWithin(i * 6, j * 6, j * 6 + 6); this.rgb.copyWithin(i * 3, j * 3, j * 3 + 3); this.life[i] = this.life[j]; this.max[i] = this.max[j]; }
        continue;
      }
      const f = 1 - this.life[i] / this.max[i];
      for (let e = 0; e < 2; e++) for (let k = 0; k < 3; k++) this.col[i * 6 + e * 3 + k] = this.rgb[i * 3 + k] * f * (e ? 1 : 0.35);
      i++;
    }
    this.geo.setDrawRange(0, this.c * 2);
    this.ap.needsUpdate = this.ac.needsUpdate = true;
  }
  clear() { this.c = 0; this.geo.setDrawRange(0, 0); }
}
export const LINES = new Lines(300);

// taches de sang au sol (40 au plus, elles s'effacent)
const DECALS = [];
const decalGeo = new T.PlaneGeometry(1, 1); decalGeo.rotateX(-Math.PI / 2);
export const decalMat = new T.MeshStandardMaterial({ map: TX.blood, transparent: true, depthWrite: false, roughness: 0.25, color: 0x8a6a6a, polygonOffset: true, polygonOffsetFactor: -4 });
export function decal(x, z, s, life = 40) {
  const m = new T.Mesh(decalGeo, life === Infinity ? decalMat : decalMat.clone());
  m.position.set(x, 0.012, z); m.rotation.y = Math.random() * 6.28; m.scale.set(s, 1, s);
  scene.add(m);
  if (life !== Infinity) { DECALS.push({ m, t: 0, life }); if (DECALS.length > 40) { const d = DECALS.shift(); scene.remove(d.m); d.m.material.dispose(); } }
}

export function updateFX(dt) {
  SPARK.update(dt); SMOKE.update(dt); GORE.update(dt); LINES.update(dt);
  for (let i = DECALS.length - 1; i >= 0; i--) {
    const d = DECALS[i]; d.t += dt;
    if (d.t > d.life - 3) d.m.material.opacity = clamp((d.life - d.t) / 3, 0, 1);
    if (d.t > d.life) { scene.remove(d.m); d.m.material.dispose(); DECALS.splice(i, 1); }
  }
}
export function clearFX() {
  SPARK.clear(); SMOKE.clear(); GORE.clear(); LINES.clear();
  for (const d of DECALS) { scene.remove(d.m); d.m.material.dispose(); } DECALS.length = 0;
}
/** Taille des particules à l'écran (dépend de la définition et du champ de vision). */
export function fxScale(px) { SPARK.mat.uniforms.scale.value = SMOKE.mat.uniforms.scale.value = GORE.mat.uniforms.scale.value = px; }
