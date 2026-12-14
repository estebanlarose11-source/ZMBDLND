// ZMBLAND — survie zombies à la 1re personne (Three.js r160, rendu « console » : modèles cuits dans Blender, effets d'image)
import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { RGBELoader } from 'three/examples/jsm/loaders/RGBELoader.js';
import * as SkeletonUtils from 'three/examples/jsm/utils/SkeletonUtils.js';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { ShaderPass } from 'three/examples/jsm/postprocessing/ShaderPass.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';

(async () => {
'use strict';
const T = THREE;
const Q = new URLSearchParams(location.search);
const DEBUG = Q.has('debug');
const NOPOST = Q.has('nopost');
const $ = (id) => document.getElementById(id);
const ASSETS = window.__ZMB_ASSETS || {};
const asset = (k) => ASSETS[k] || ('assets/' + k);
// ---------------------------------------------------------------- outils
const rand = (a, b) => a + Math.random() * (b - a);
const pick = (a) => a[(Math.random() * a.length) | 0];
const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
const lerp = (a, b, t) => a + (b - a) * t;
const damp = (a, b, k, dt) => a + (b - a) * (1 - Math.exp(-k * dt));
const ease = (t) => (t <= 0 ? 0 : t >= 1 ? 1 : t * t * (3 - 2 * t));
const angDiff = (a, b) => { let d = b - a; while (d > Math.PI) d -= 2 * Math.PI; while (d < -Math.PI) d += 2 * Math.PI; return d; };
function mulberry(s) { return () => { s = (s + 0x6D2B79F5) | 0; let t = Math.imul(s ^ (s >>> 15), 1 | s); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
const R = mulberry(20081111);           // la carte est toujours la même
const sr = (a, b) => a + R() * (b - a);

// ---------------------------------------------------------------- réglages
const settings = Object.assign({ sensPad: 1, sensMouse: 1, vol: 0.8, invert: false, q: 0, auto: true },
  (() => { try { return JSON.parse(localStorage.getItem('zmbland_settings') || '{}'); } catch (e) { return {}; } })());
const saveSettings = () => { try { localStorage.setItem('zmbland_settings', JSON.stringify(settings)); } catch (e) {} };
// ---------------------------------------------------------------- textures dessinées
function ctex(w, h, draw, o = {}) {
  const c = document.createElement('canvas'); c.width = w; c.height = h;
  const g = c.getContext('2d'); draw(g, w, h);
  const t = new T.CanvasTexture(c);
  if (o.srgb !== false) t.colorSpace = T.SRGBColorSpace;
  t.wrapS = t.wrapT = T.RepeatWrapping;
  if (o.rep) t.repeat.set(o.rep[0], o.rep[1]);
  t.anisotropy = 8;
  return t;
}
function texRep(t, rx, ry) { const c = t.clone(); c.wrapS = c.wrapT = T.RepeatWrapping; c.repeat.set(rx, ry); c.needsUpdate = true; return c; }
function grain(g, w, h, n, cols, s0 = 1, s1 = 2.5) { for (let i = 0; i < n; i++) { g.fillStyle = cols[(Math.random() * cols.length) | 0]; const s = rand(s0, s1); g.fillRect(Math.random() * w, Math.random() * h, s, s); } }
function crack(g, x, y, n, len) { g.beginPath(); g.moveTo(x, y); let a = Math.random() * 6.28; for (let i = 0; i < n; i++) { a += rand(-0.6, 0.6); x += Math.cos(a) * len; y += Math.sin(a) * len; g.lineTo(x, y); } g.stroke(); }
function blot(g, x, y, r, c0, c1) { const gr = g.createRadialGradient(x, y, 0, x, y, r); gr.addColorStop(0, c0); gr.addColorStop(1, c1); g.fillStyle = gr; g.fillRect(x - r, y - r, 2 * r, 2 * r); }

const TX = {};
TX.soft = ctex(64, 64, (g) => { blot(g, 32, 32, 32, 'rgba(255,255,255,1)', 'rgba(255,255,255,0)'); }, { srgb: false });
TX.smoke = ctex(128, 128, (g) => {
  for (let i = 0; i < 18; i++) { const a = Math.random() * 6.28, r = Math.random() * 28; blot(g, 64 + Math.cos(a) * r, 64 + Math.sin(a) * r, rand(18, 34), 'rgba(255,255,255,.35)', 'rgba(255,255,255,0)'); }
}, { srgb: false });
TX.blood = ctex(128, 128, (g) => {
  for (let i = 0; i < 14; i++) { const a = Math.random() * 6.28, r = Math.random() * 30; const x = 64 + Math.cos(a) * r, y = 64 + Math.sin(a) * r; g.fillStyle = `rgba(${70 + Math.random() * 40 | 0},0,0,.9)`; g.beginPath(); g.arc(x, y, rand(4, 20), 0, 7); g.fill(); }
  for (let i = 0; i < 20; i++) { g.fillStyle = 'rgba(80,0,0,.85)'; g.beginPath(); g.arc(rand(10, 118), rand(10, 118), rand(1, 4), 0, 7); g.fill(); }
});
TX.planks = ctex(256, 128, (g, w, h) => {
  g.fillStyle = '#3a2414'; g.fillRect(0, 0, w, h);
  for (let y = 0; y < 4; y++) { g.fillStyle = `hsl(25,${35 + Math.random() * 10}%,${14 + Math.random() * 6}%)`; g.fillRect(0, y * 32 + 2, w, 29); }
  g.strokeStyle = 'rgba(0,0,0,.35)'; for (let i = 0; i < 60; i++) { g.beginPath(); const y = Math.random() * h; g.moveTo(0, y); g.bezierCurveTo(w / 3, y + rand(-4, 4), 2 * w / 3, y + rand(-4, 4), w, y); g.stroke(); }
  g.fillStyle = '#16100c'; g.fillRect(0, 0, 14, h); g.fillRect(w - 14, 0, 14, h);
  g.fillStyle = '#8a8a84'; for (const x of [7, w - 7]) for (let y = 16; y < h; y += 32) { g.beginPath(); g.arc(x, y, 3, 0, 7); g.fill(); }
});


// ---------------------------------------------------------------- rendu
const canvas = $('c');
const renderer = new T.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance', stencil: false });
// qualité : 0 bas (PC portable), 1 moyen, 2 haut ; la définition baisse toute seule si les images/s tombent
const QUAL = [
  { name: 'BASSE',   scale: 0.7,  max: 0.85, msaa: 0, bloom: false, grass: 5000,  fern: 90,  shadow: 1024, soft: false, fireShadow: false },
  { name: 'MOYENNE', scale: 0.85, max: 1,    msaa: 0, bloom: true,  grass: 13000, fern: 180, shadow: 1536, soft: false, fireShadow: false },
  { name: 'HAUTE',   scale: 1,    max: 1,    msaa: 4, bloom: true,  grass: 30000, fern: 260, shadow: 2048, soft: true,  fireShadow: true },
];
if (Q.has('hd')) settings.q = 2;
settings.q = clamp(+settings.q || 0, 0, 2);
const QL = () => QUAL[settings.q];
const BASE_PR = Math.min(window.devicePixelRatio || 1, Q.has('hd') ? 2 : 1.25);
let rScale = QL().scale;
const GRASS = { im: null, n: 0, ferns: [] }, FIRE_SH = { l: null };
let PR = BASE_PR * rScale;
renderer.setPixelRatio(PR);
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = QL().soft ? T.PCFSoftShadowMap : T.PCFShadowMap;
renderer.toneMapping = T.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.3;
renderer.outputColorSpace = T.SRGBColorSpace;

const FOG = new T.Color(0x141b26);
const scene = new T.Scene();
scene.fog = new T.FogExp2(FOG.getHex(), 0.026);
const camera = new T.PerspectiveCamera(75, 1, 0.05, 600);
camera.rotation.order = 'YXZ';

// arme en main : sa propre scène, dessinée par-dessus (ne rentre jamais dans les murs)
const vmScene = new T.Scene();
const vmCam = new T.PerspectiveCamera(54, 1, 0.01, 10);
vmScene.add(new T.HemisphereLight(0x8090b8, 0x2a2018, 0.35));
const vmKey = new T.DirectionalLight(0xb8c8ff, 1.6); vmKey.position.set(-0.6, 1, 0.5); vmScene.add(vmKey);
const vmRim = new T.DirectionalLight(0xffc890, 0.0); vmRim.position.set(0.8, 0.2, -1); vmScene.add(vmRim);
const vmFire = new T.PointLight(0xff7a2a, 0, 3, 1.5); vmFire.position.set(-0.4, 0.1, -0.2); vmScene.add(vmFire);
const vmMuzzle = new T.PointLight(0xffa850, 0, 2.5, 1.2); vmMuzzle.position.set(0.05, -0.02, -0.9); vmScene.add(vmMuzzle);

// effets d'image : lumières qui bavent, vignette, grain, étalonnage « nuit froide, feux chauds »
const rt = new T.WebGLRenderTarget(4, 4, { type: Q.has('rt8') ? T.UnsignedByteType : T.HalfFloatType, samples: Q.has('nomsaa') ? 0 : QL().msaa });
const composer = new EffectComposer(renderer, rt);
const passScene = new RenderPass(scene, camera);
const passVM = new RenderPass(vmScene, vmCam); passVM.clear = false; passVM.clearDepth = true;
const bloom = new UnrealBloomPass(new T.Vector2(256, 256), 0.42, 0.5, 0.92);
const GRADE = {
  uniforms: { tDiffuse: { value: null }, time: { value: 0 }, hurt: { value: 0 }, vig: { value: 1 }, sat: { value: 0.86 }, flash: { value: 0 } },
  vertexShader: 'varying vec2 vUv; void main(){ vUv=uv; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.0); }',
  fragmentShader: `uniform sampler2D tDiffuse; uniform float time, hurt, vig, sat, flash; varying vec2 vUv;
  float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233))) * 43758.5453); }
  void main(){
    vec2 d = vUv - 0.5; float r2 = dot(d, d);
    float ca = 0.0018 + hurt * 0.004;
    vec3 c = vec3(texture2D(tDiffuse, vUv - d * ca).r, texture2D(tDiffuse, vUv).g, texture2D(tDiffuse, vUv + d * ca).b);
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c = mix(vec3(l), c, sat);
    c *= mix(vec3(0.92, 1.0, 1.12), vec3(1.08, 1.0, 0.9), smoothstep(0.05, 0.6, l));   // ombres bleutées, lumières chaudes
    c = mix(c, c * vec3(1.5, 0.35, 0.3), hurt * smoothstep(0.08, 0.35, r2));
    c *= 1.0 - vig * smoothstep(0.12, 0.62, r2) * 0.75;
    c += (h(vUv * 913.0 + fract(time) * 37.0) - 0.5) * 0.045;
    c += flash;
    gl_FragColor = vec4(c, 1.0);
  }`,
};
const passGrade = new ShaderPass(GRADE);
if (Q.has('nobloom')) bloom.enabled = false; if (Q.has('nograde')) passGrade.enabled = false;
composer.addPass(passScene); composer.addPass(passVM); composer.addPass(bloom); composer.addPass(passGrade); composer.addPass(new OutputPass());

// ---------------------------------------------------------------- chargement
const H0 = { load: $('load'), bar: $('loadbar') };
let loaded = 0, toLoad = 1;
const step = () => { loaded++; if (H0.bar) H0.bar.style.width = Math.round(100 * loaded / toLoad) + '%'; };
async function buf(k) { const r = await fetch(asset(k)); if (!r.ok) throw new Error(k); return r.arrayBuffer(); }
const gltfL = new GLTFLoader();
async function glb(k) { const b = await buf('models/' + k + '.glb'); const g = await gltfL.parseAsync(b, ''); step(); return g; }
const texL = new T.TextureLoader();
const TEXC = {};
async function tex(name, map, o = {}) {
  const k = 'tex/' + name + (map ? '_' + map : '') + '.webp';
  if (!TEXC[k]) TEXC[k] = texL.loadAsync(asset(k)).then((t) => { t.wrapS = t.wrapT = T.RepeatWrapping; t.anisotropy = 8; if (map === 'diff' || o.srgb) t.colorSpace = T.SRGBColorSpace; step(); return t; });
  return TEXC[k];
}
const TEXS = ['leafy_grass', 'forest_ground_04', 'muddy_tracks', 'rock_face', 'rustic_stone_wall', 'plastered_stone_wall', 'weathered_brown_planks', 'roof_slates_02', 'rough_wood', 'pine_bark', 'brown_mud_leaves_01'];
const MODELS = ['zombie', 'arms', 'trees', 'buildings', 'sandbags', 'gun_p38', 'gun_mosin', 'gun_thompson', 'gun_trench', 'gun_stg44', 'gun_bar', 'gun_mg42', 'gun_dbl', 'gun_ppsh', 'gun_fulg', 'gun_knife'];
const PROPS = ['barrel_01', 'barrel_03', 'ammo_box', 'boulder_01', 'covered_car', 'dead_tree_trunk', 'dry_branches_medium_01', 'fern_02', 'metal_jerrycan_green', 'old_military_crate', 'old_tyre', 'rock_moss_set_01', 'rock_moss_set_02', 'rusted_spade_01', 'stick_grenade', 'stone_fire_pit', 'tree_stump_01', 'wine_barrel_01', 'wooden_barrels_01', 'wooden_crate_01', 'wooden_lantern_01', 'wooden_military_crate', 'treasure_chest', 'hatchet', 'old_gas_mask', 'wooden_ladder'];
toLoad = TEXS.length * 2 + MODELS.length + PROPS.length + 8;
const L = {};
{
  const jobs = [];
  for (const n of TEXS) jobs.push(tex(n, 'diff'), tex(n, 'nor'));
  jobs.push(tex('needles', null, { srgb: true }), tex('zombie_civil', 'col', { srgb: true }), tex('zombie_soldier', 'col', { srgb: true }), tex('zombie_worker', 'col', { srgb: true }), tex('zombie_civil', 'arm'), tex('zombie_soldier', 'arm'), tex('zombie_worker', 'arm'));
  for (const m of MODELS) jobs.push(glb(m).then((g) => (L[m] = g)));
  for (const p of PROPS) jobs.push(glb('p_' + p).then((g) => (L['p_' + p] = g)));
  jobs.push(buf('sky/sky.hdr').then((b) => { L.hdr = new RGBELoader().parse(b); step(); }));
  jobs.push(texL.loadAsync(asset('sky/sky.webp')).then((t) => { L.skyTex = t; t.colorSpace = T.SRGBColorSpace; step(); }));
  try { await Promise.all(jobs); } catch (e) { H0.load.innerHTML = 'Erreur de chargement : ' + e.message; throw e; }
}

// ciel : la photo HDR de nuit pour l'éclairage, et le ciel au fond (fondu dans le brouillard à l'horizon)
let MOON_DIR = new T.Vector3(-0.45, 0.62, 0.35).normalize();
{
  const d = L.hdr; const W0 = d.width, H1 = d.height, a = d.data; let best = -1, bi = 0;
  const get = (i) => (a instanceof Uint16Array ? T.DataUtils.fromHalfFloat(a[i]) : a[i]);
  const stride = a.length / (W0 * H1);
  for (let y = 0; y < (H1 >> 1); y++) for (let x = 0; x < W0; x++) { const i = (y * W0 + x) * stride; const v = get(i) + get(i + 1) + get(i + 2); if (v > best) { best = v; bi = y * W0 + x; } }
  const u = (bi % W0) / W0, v = Math.floor(bi / W0) / H1;
  const phi = (u - 0.5) * Math.PI * 2, th = (0.5 - v) * Math.PI;
  MOON_DIR = new T.Vector3(Math.cos(phi) * Math.cos(th), Math.sin(th), Math.sin(phi) * Math.cos(th));
  if (MOON_DIR.y < 0.3) MOON_DIR.y = 0.3; MOON_DIR.normalize();
  const et = new T.DataTexture(d.data, d.width, d.height, T.RGBAFormat, d.type);
  et.flipY = true; et.minFilter = et.magFilter = T.LinearFilter; et.generateMipmaps = false; et.colorSpace = T.LinearSRGBColorSpace; et.needsUpdate = true;
  et.mapping = T.EquirectangularReflectionMapping;
  const pm = new T.PMREMGenerator(renderer);
  const env = pm.fromEquirectangular(et).texture; pm.dispose();
  if (!Q.has('noenv')) { scene.environment = env; vmScene.environment = env; }
}
const SKY = new T.Mesh(new T.SphereGeometry(500, 48, 24), new T.ShaderMaterial({
  uniforms: { map: { value: L.skyTex }, fogC: { value: FOG }, k: { value: 0.55 } },
  vertexShader: 'varying vec3 vD; void main(){ vD = position; vec4 p = projectionMatrix * modelViewMatrix * vec4(position, 1.0); gl_Position = p.xyww; }',
  fragmentShader: `uniform sampler2D map; uniform vec3 fogC; uniform float k; varying vec3 vD;
  void main(){ vec3 d = normalize(vD); vec2 uv = vec2(atan(d.z, d.x) / 6.28318 + 0.5, 0.5 + asin(clamp(d.y, -1.0, 1.0)) / 3.14159);
    vec3 c = texture2D(map, uv).rgb * k; float f = smoothstep(0.02, 0.22, d.y);
    gl_FragColor = vec4(mix(fogC, c, f), 1.0); }`,
  side: T.BackSide, depthWrite: false, fog: false,
}));
SKY.renderOrder = -10; SKY.frustumCulled = false; scene.add(SKY);

// lumières
const hemi = new T.HemisphereLight(0x5a6c96, 0x1c1610, 0.5); scene.add(hemi);
const ENV_K = 0.6;
function envK(o, k = ENV_K) { o.traverse((m) => { if (m.material) for (const x of [].concat(m.material)) if ('envMapIntensity' in x) x.envMapIntensity = k; }); }
const moon = new T.DirectionalLight(0xa8bcff, 1.9);
moon.castShadow = true;
moon.shadow.mapSize.set(QL().shadow, QL().shadow);
Object.assign(moon.shadow.camera, { left: -42, right: 42, top: 42, bottom: -42, near: 1, far: 220 });
moon.shadow.bias = -0.0003; moon.shadow.normalBias = 0.035; moon.shadow.radius = 2.5;
scene.add(moon, moon.target);
const muzzleLight = new T.PointLight(0xffa850, 0, 16, 2); scene.add(muzzleLight);
// ---------------------------------------------------------------- particules (points texturés)
const PV = `attribute vec4 pcol; attribute float psize; uniform float scale; uniform float fogD; varying vec4 vC; varying float vF;
void main(){ vC=pcol; vec4 mv=modelViewMatrix*vec4(position,1.0); float z=max(-mv.z,0.05); gl_PointSize=max(1.0,psize*scale/z); vF=exp(-fogD*fogD*z*z); gl_Position=projectionMatrix*mv; }`;
const PF = `uniform sampler2D map; varying vec4 vC; varying float vF;
void main(){ vec4 t=texture2D(map,gl_PointCoord); gl_FragColor=vec4(vC.rgb*t.rgb, t.a*vC.a*vF); }`;
class PSys {
  constructor(n, blend, tex) {
    this.n = n; this.c = 0;
    const F = (k) => new Float32Array(n * k);
    Object.assign(this, { gy: F(1), p: F(3), v: F(3), col: F(4), sz: F(1), life: F(1), max: F(1), s0: F(1), s1: F(1), c0: F(3), c1: F(3), a0: F(1), g: F(1), dr: F(1) });
    const geo = new T.BufferGeometry();
    this.ap = new T.BufferAttribute(this.p, 3).setUsage(T.DynamicDrawUsage);
    this.ac = new T.BufferAttribute(this.col, 4).setUsage(T.DynamicDrawUsage);
    this.as = new T.BufferAttribute(this.sz, 1).setUsage(T.DynamicDrawUsage);
    geo.setAttribute('position', this.ap); geo.setAttribute('pcol', this.ac); geo.setAttribute('psize', this.as);
    geo.setDrawRange(0, 0);
    this.mat = new T.ShaderMaterial({ uniforms: { map: { value: tex }, scale: { value: 500 }, fogD: { value: 0.021 } }, vertexShader: PV, fragmentShader: PF, transparent: true, depthWrite: false, blending: blend });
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
    this.a0[i] = a; this.g[i] = g; this.dr[i] = dr; this.gy[i] = 0;
  }
  kill(i) {
    const j = --this.c; if (i === j) return;
    const i3 = i * 3, j3 = j * 3;
    for (const k of ['p', 'v', 'c0', 'c1']) { const a = this[k]; a[i3] = a[j3]; a[i3 + 1] = a[j3 + 1]; a[i3 + 2] = a[j3 + 2]; }
    for (const k of ['life', 'max', 's0', 's1', 'a0', 'g', 'dr', 'gy']) this[k][i] = this[k][j];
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
      if (this.g[i] > 0 && this.p[i3 + 1] < (this.gy[i] || (this.gy[i] = heightAt(this.p[i3], this.p[i3 + 2]) + 0.02))) { this.p[i3 + 1] = this.gy[i]; this.v[i3] *= 0.3; this.v[i3 + 1] = 0; this.v[i3 + 2] *= 0.3; }
      this.sz[i] = lerp(this.s0[i], this.s1[i], k);
      const f = k < 0.12 ? k / 0.12 : 1 - (k - 0.12) / 0.88, i4 = i * 4;
      this.col[i4] = lerp(this.c0[i3], this.c1[i3], k); this.col[i4 + 1] = lerp(this.c0[i3 + 1], this.c1[i3 + 1], k); this.col[i4 + 2] = lerp(this.c0[i3 + 2], this.c1[i3 + 2], k);
      this.col[i4 + 3] = this.a0[i] * f;
      i++;
    }
    this.geo.setDrawRange(0, this.c);
    this.ap.needsUpdate = this.ac.needsUpdate = this.as.needsUpdate = true;
  }
}
const FIRE = new PSys(2600, T.AdditiveBlending, TX.soft);
const SMOKE = new PSys(1400, T.NormalBlending, TX.smoke);
const GORE = new PSys(1600, T.NormalBlending, TX.soft);
SMOKE.pts.renderOrder = 1; FIRE.pts.renderOrder = 2;

// traçantes et éclairs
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
}
const LINES = new Lines(400);

// taches de sang au sol
const DECALS = [];
const decalGeo = new T.PlaneGeometry(1, 1); decalGeo.rotateX(-Math.PI / 2);
const decalMat = new T.MeshStandardMaterial({ map: TX.blood, transparent: true, depthWrite: false, roughness: 0.2, color: 0x8a6a6a, polygonOffset: true, polygonOffsetFactor: -4 });
function decal(x, z, s, life = 40) {
  const m = new T.Mesh(decalGeo, life === Infinity ? decalMat : decalMat.clone());
  m.position.set(x, heightAt(x, z) + 0.04, z); m.rotation.y = Math.random() * 6.28; m.scale.set(s, 1, s); m.receiveShadow = true;
  scene.add(m);
  if (life !== Infinity) { DECALS.push({ m, t: 0, life }); if (DECALS.length > 40) { const d = DECALS.shift(); scene.remove(d.m); d.m.material.dispose(); } }
}


// ---------------------------------------------------------------- le paysage : une ferme dans une clairière, la forêt de pins tout autour
const cols = [];   // boîtes de collision { x0, x1, z0, z1, y0, y1 }
const RB = 40;     // rayon jouable (au-delà : la forêt)

// bruit
const HASH = new Uint8Array(512); { const p = [...Array(256).keys()]; for (let i = 255; i > 0; i--) { const j = (R() * (i + 1)) | 0; [p[i], p[j]] = [p[j], p[i]]; } for (let i = 0; i < 512; i++) HASH[i] = p[i & 255]; }
function vnoise(x, z) {
  const xi = Math.floor(x), zi = Math.floor(z), xf = x - xi, zf = z - zi;
  const u = xf * xf * (3 - 2 * xf), v = zf * zf * (3 - 2 * zf);
  const h = (i, j) => HASH[(HASH[(xi + i) & 255] + zi + j) & 255] / 255;
  return lerp(lerp(h(0, 0), h(1, 0), u), lerp(h(0, 1), h(1, 1), u), v) * 2 - 1;
}
const fbm = (x, z) => vnoise(x, z) * 0.55 + vnoise(x * 2.03 + 11, z * 2.03 + 3) * 0.28 + vnoise(x * 4.1 + 5, z * 4.1 + 17) * 0.17;
const sstep = (a, b, x) => ease((x - a) / (b - a));

// ce qui est posé à plat (bâtiments, cour) et les chemins de terre
const PADS = [
  { x: -13, z: -10, w: 13.5, d: 9.5 },    // maison
  { x: 14, z: -6, w: 11.5, d: 15.5 },     // grange
  { x: -12, z: 14, w: 6.5, d: 5.5 },      // remise
  { x: -14, z: 28, w: 14, d: 12 },        // cimetière
];
const ROAD = [[60, 6], [40, 5], [26, 3], [12, 3], [0, 2], [-8, 1], [-13, -5]];
const ROAD2 = [[0, 2], [-4, 10], [-10, 18], [-14, 22]];
function segDist(px, pz, pts) {
  let best = 1e9;
  for (let i = 0; i < pts.length - 1; i++) {
    const [ax, az] = pts[i], [bx, bz] = pts[i + 1], dx = bx - ax, dz = bz - az;
    const t = clamp(((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz), 0, 1);
    best = Math.min(best, Math.hypot(px - ax - dx * t, pz - az - dz * t));
  }
  return best;
}
function padMask(x, z) {
  let m = 0;
  for (const p of PADS) { const dx = Math.abs(x - p.x) - p.w / 2, dz = Math.abs(z - p.z) - p.d / 2; m = Math.max(m, 1 - sstep(0, 4, Math.max(dx, dz))); }
  return Math.max(m, 1 - sstep(8, 16, Math.hypot(x - 2, z - 1)));
}
function mudMask(x, z) {
  const r = Math.min(segDist(x, z, ROAD) - 1.6, segDist(x, z, ROAD2) - 1.1) + fbm(x * 0.4, z * 0.4) * 0.8;
  const yard = Math.hypot((x - 1) * 0.8, z - 0.5) - 7 + fbm(x * 0.25 + 4, z * 0.25) * 2.5;
  return 1 - sstep(-0.6, 1.2, Math.min(r, yard));
}
function rawH(x, z) {
  const r = Math.hypot(x, z);
  let h = fbm(x * 0.03, z * 0.03) * 1.5 + fbm(x * 0.12 + 7, z * 0.12) * 0.3;
  h *= 1 - padMask(x, z) * 0.9;
  h -= mudMask(x, z) * 0.12;
  h += sstep(RB + 2, 95, r) * (7 + fbm(x * 0.018 + 3, z * 0.018) * 7) + sstep(80, 125, r) * 10;
  return h;
}
const TS = 260, TN = 260, TH = TS / TN;
const HF = new Float32Array((TN + 1) * (TN + 1));
for (let j = 0; j <= TN; j++) for (let i = 0; i <= TN; i++) HF[j * (TN + 1) + i] = rawH(-TS / 2 + i * TH, -TS / 2 + j * TH);
function heightAt(x, z) {
  const fx = clamp((x + TS / 2) / TH, 0, TN - 1e-4), fz = clamp((z + TS / 2) / TH, 0, TN - 1e-4);
  const i = fx | 0, j = fz | 0, u = fx - i, v = fz - j, k = j * (TN + 1) + i;
  return lerp(lerp(HF[k], HF[k + 1], u), lerp(HF[k + TN + 1], HF[k + TN + 2], u), v);
}

// textures du sol : herbe, terre de forêt, boue, roche, mélangées dans le shader
const MT = {};
for (const n of TEXS) MT[n] = { d: await tex(n, 'diff'), n: await tex(n, 'nor') };
{
  const g = new T.PlaneGeometry(TS, TS, TN, TN); g.rotateX(-Math.PI / 2);
  const pos = g.attributes.position, sp = new Float32Array(pos.count * 4);
  for (let i = 0; i < pos.count; i++) {
    const x = pos.getX(i), z = pos.getZ(i);
    pos.setY(i, heightAt(x, z));
  }
  g.computeVertexNormals();
  const nor = g.attributes.normal;
  for (let i = 0; i < pos.count; i++) {
    const x = pos.getX(i), z = pos.getZ(i), r = Math.hypot(x, z);
    const mud = mudMask(x, z), rock = sstep(0.72, 0.5, nor.getY(i));
    const forest = clamp(sstep(RB - 12, RB, r) + (fbm(x * 0.09 + 30, z * 0.09) * 0.5 + 0.15) * 0.8 + padMask(x, z) * 0.25, 0, 1);
    let w0 = (1 - forest), w1 = forest, w2 = mud, w3 = rock;
    w0 *= 1 - mud; w1 *= 1 - mud; w0 *= 1 - rock; w1 *= 1 - rock; w2 *= 1 - rock;
    const s = w0 + w1 + w2 + w3 || 1;
    sp.set([w0 / s, w1 / s, w2 / s, w3 / s], i * 4);
  }
  g.setAttribute('splat', new T.BufferAttribute(sp, 4));
  const m = new T.MeshStandardMaterial({ map: MT.leafy_grass.d, normalMap: MT.leafy_grass.n, roughness: 0.95, metalness: 0, normalScale: new T.Vector2(1.2, 1.2) });
  m.onBeforeCompile = (sh) => {
    Object.assign(sh.uniforms, { t0: { value: MT.leafy_grass.d }, t1: { value: MT.forest_ground_04.d }, t2: { value: MT.brown_mud_leaves_01.d }, t3: { value: MT.rock_face.d },
      n0: { value: MT.leafy_grass.n }, n1: { value: MT.forest_ground_04.n }, n2: { value: MT.brown_mud_leaves_01.n }, n3: { value: MT.rock_face.n } });
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute vec4 splat; varying vec4 vSp; varying vec3 vWP;')
      .replace('#include <worldpos_vertex>', '#include <worldpos_vertex>\nvSp = splat; vWP = (modelMatrix * vec4(transformed, 1.0)).xyz;');
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', `#include <common>
uniform sampler2D t0, t1, t2, t3, n0, n1, n2, n3; varying vec4 vSp; varying vec3 vWP; vec4 gW;
float hn(vec2 p){ return fract(sin(dot(floor(p), vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hn(i), hn(i + vec2(1, 0)), f.x), mix(hn(i + vec2(0, 1)), hn(i + vec2(1, 1)), f.x), f.y); }`)
      .replace('#include <map_fragment>', `
  vec2 wp = vWP.xz;
  float mac = vn(wp * 0.08) * 0.6 + vn(wp * 0.31) * 0.4;
  vec3 c0 = texture2D(t0, wp / 2.6).rgb, c1 = texture2D(t1, wp / 3.2).rgb, c2 = texture2D(t2, wp / 3.5).rgb, c3 = texture2D(t3, wp / 5.0).rgb;
  c0 = mix(c0, texture2D(t0, wp / 9.0).rgb, 0.35);
  vec4 w = vSp; w.x *= 0.6 + mac; w.y *= 1.4 - mac;
  vec4 hh = vec4(dot(c0, vec3(.33)), dot(c1, vec3(.33)), dot(c2, vec3(.33)), dot(c3, vec3(.33)));
  w = pow(max(w * (hh + 0.35), 1e-4), vec4(3.0)); w /= dot(w, vec4(1.0)); gW = w;
  vec3 col = c0 * w.x * vec3(0.78, 0.86, 0.62) + c1 * w.y + c2 * w.z * vec3(0.86, 0.82, 0.78) + c3 * w.w;
  col *= 0.75 + mac * 0.45;
  diffuseColor.rgb *= col;`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = mix(0.97, 0.62, gW.z);')
      .replace('#include <normal_fragment_maps>', `
  vec3 nm = (texture2D(n0, wp / 2.6).xyz * gW.x + texture2D(n1, wp / 3.2).xyz * gW.y + texture2D(n2, wp / 3.5).xyz * gW.z + texture2D(n3, wp / 5.0).xyz * gW.w) * 2.0 - 1.0;
  nm.xy *= normalScale;
  mat3 tbnT = getTangentFrame(-vViewPosition, normal, wp * vec2(1.0, -1.0));
  normal = normalize(tbnT * nm);`);
  };
  const terrain = new T.Mesh(g, m); terrain.receiveShadow = true; scene.add(terrain);
}

// collisions
function addCol(x0, x1, z0, z1, h, y0) {
  const gy = Math.min(heightAt(x0, z0), heightAt(x1, z1), heightAt(x0, z1), heightAt(x1, z0), heightAt((x0 + x1) / 2, (z0 + z1) / 2));
  const c = { x0, x1, z0, z1, y0: y0 ?? gy - 1, y1: (y0 ?? gy) + h }; cols.push(c); return c;
}
function colBox(o, pad = 0, h) {
  const b = new T.Box3().setFromObject(o);
  return addCol(b.min.x - pad, b.max.x + pad, b.min.z - pad, b.max.z + pad, h ?? (b.max.y - b.min.y), h ? undefined : b.min.y);
}
function shadows(o, cast = true) { o.traverse((m) => { if (m.isMesh) { m.castShadow = cast; m.receiveShadow = true; } }); return o; }

// matériaux des bâtiments (fichiers sans images : textures choisies ici par nom)
const bark = MT.pine_bark, needles = await tex('needles', null, { srgb: true });
const BM = {
  stone: new T.MeshStandardMaterial({ map: MT.rustic_stone_wall.d, normalMap: MT.rustic_stone_wall.n, roughness: 0.9, color: 0xb8b0a4 }),
  plaster: new T.MeshStandardMaterial({ map: MT.plastered_stone_wall.d, normalMap: MT.plastered_stone_wall.n, roughness: 0.92, color: 0xa8a090 }),
  planks: new T.MeshStandardMaterial({ map: MT.weathered_brown_planks.d, normalMap: MT.weathered_brown_planks.n, roughness: 0.85, color: 0x9a8a78 }),
  slate: new T.MeshStandardMaterial({ map: MT.roof_slates_02.d, normalMap: MT.roof_slates_02.n, roughness: 0.6, color: 0x8a8c94 }),
  beam: new T.MeshStandardMaterial({ map: MT.rough_wood.d, normalMap: MT.rough_wood.n, roughness: 0.85, color: 0x8a7462 }),
  grave: new T.MeshStandardMaterial({ map: MT.rock_face.d, normalMap: MT.rock_face.n, roughness: 0.9, color: 0x9a9a96 }),
  dark: new T.MeshStandardMaterial({ color: 0x0a0807, roughness: 1 }),
  bark: new T.MeshStandardMaterial({ map: bark.d, normalMap: bark.n, roughness: 0.95, color: 0x9a8a80 }),
  needles: new T.MeshStandardMaterial({ map: needles, alphaTest: 0.45, side: T.DoubleSide, roughness: 0.9, color: 0x6f7f66 }),
  burlap: null,
};
function skinB(root) {
  root.traverse((m) => {
    if (!m.isMesh) return;
    const mats = [].concat(m.material).map((x) => { const k = Object.keys(BM).find((n) => x.name && x.name.toLowerCase().startsWith(n)); return k && BM[k] ? BM[k] : x; });
    m.material = mats.length === 1 ? mats[0] : mats;
  });
  return root;
}
const BLD = {}; L.buildings.scene.traverse((o) => { if (o.parent === L.buildings.scene) BLD[o.name] = o; });
function place(src, x, z, ry = 0, s = 1, dy = 0) {
  const o = src.clone(true); o.position.set(x, heightAt(x, z) + dy, z); o.rotation.y = ry; o.scale.setScalar(s); shadows(o); scene.add(o); o.updateMatrixWorld(true); return o;
}

// la maison (porte au sud, vers la cour) : bloc plein
{
  const o = skinB(place(BLD.farmhouse, -13, -10, 0, 1, -0.25));
  addCol(-19.1, -6.9, -14.1, -5.9, 7);
}
// la grange : on entre par le grand portail (côté ouest), la boîte mystère y est souvent
{
  skinB(place(BLD.barn, 14, -6, 0, 1, -0.3));
  const x0 = 9, x1 = 19, z0 = -13, z1 = 1, t = 0.35;
  addCol(x0, x1, z0, z0 + t, 9); addCol(x0, x1, z1 - t, z1, 9); addCol(x1 - t, x1, z0, z1, 9);
  addCol(x0, x0 + t, z0, -9, 9); addCol(x0, x0 + t, -3, z1, 9);
  for (const px of [-2.8, 2.8]) for (const pz of [-4.5, -1.5, 1.5, 4.5]) addCol(14 + px - 0.18, 14 + px + 0.18, -6 - pz - 0.18, -6 - pz + 0.18, 6);
}
skinB(place(BLD.shed, -12, 14, Math.PI, 1, -0.1)); addCol(-14.6, -9.4, 11.9, 16.1, 3);
skinB(place(BLD.well, 0, -3.5)); addCol(-1, 1, -4.5, -2.5, 1);

// le cimetière derrière la remise (les zombies sortent de terre ici)
const GRAVES = [];
{
  const gx = -14, gz = 28;
  for (let i = 0; i < 6; i++) { skinB(place(BLD.wall2m, gx - 6 + 1 + i * 2, gz + 6.2, 0)); }
  for (let i = 0; i < 5; i++) { skinB(place(BLD.wall2m, gx - 7, gz - 4 + i * 2, Math.PI / 2)); }
  addCol(gx - 6, gx + 6, gz + 5.9, gz + 6.5, 1.1); addCol(gx - 7.3, gx - 6.7, gz - 5, gz + 6.5, 1.1);
  for (let r = 0; r < 3; r++) for (let c = 0; c < 5; c++) {
    if (R() < 0.12) continue;
    const x = gx - 4.5 + c * 2.3 + sr(-0.3, 0.3), z = gz - 3 + r * 3 + sr(-0.2, 0.2);
    const kind = pick3(['gravestone', 'gravestone', 'cross', 'woodcross']);
    const o = skinB(place(BLD[kind], x, z, sr(-0.25, 0.25) + (R() < 0.5 ? 0 : 0)));
    o.rotation.z = sr(-0.12, 0.12); o.rotation.x = sr(-0.1, 0.1);
    GRAVES.push([x, z + 1.1]);
    if (kind !== 'woodcross') addCol(x - 0.35, x + 0.35, z - 0.15, z + 0.15, 1);
  }
}
function pick3(a) { return a[(R() * a.length) | 0]; }

// clôtures autour de la cour (cassées par endroits)
{
  const fence = (x0, z0, x1, z1) => {
    const n = Math.round(Math.hypot(x1 - x0, z1 - z0) / 2.5), a = Math.atan2(z1 - z0, x1 - x0);
    for (let i = 0; i < n; i++) {
      if (R() < 0.18) continue;
      const t = (i + 0.5) / n, x = lerp(x0, x1, t), z = lerp(z0, z1, t);
      const o = skinB(place(BLD.fence, x, z, -a)); o.rotation.z = sr(-0.08, 0.08);
      if (R() < 0.15) { o.rotation.x = sr(0.3, 1.2); o.position.y -= 0.2; }
    }
  };
  fence(-26, 4, -16, 8); fence(-6, 22, 4, 26); fence(22, 6, 30, 14); fence(26, -18, 32, -6);
}

// sacs de sable : nid de mitrailleuse au bord de la route, barricades
const SB = L.sandbags.scene;
function sandbagWall(x, z, ry) { const o = place(SB, x, z, ry); const c = Math.abs(Math.cos(ry)), s = Math.abs(Math.sin(ry)); addCol(x - c * 1.05 - s * 0.35, x + c * 1.05 + s * 0.35, z - s * 1.05 - c * 0.35, z + s * 1.05 + c * 0.35, 0.95); return o; }
sandbagWall(22, 9, 0); sandbagWall(24, 10.4, -1.0); sandbagWall(20, 10.4, 1.0);
sandbagWall(-24, -2, Math.PI / 2); sandbagWall(-6, 21.5, 0.3);

// objets du décor (modèles de Poly Haven, CC0)
const PR_ = (k) => L['p_' + k].scene;
function prop(k, x, z, ry = 0, s = 1, col = true, dy = 0) { const o = place(PR_(k), x, z, ry, s, dy); envK(o); if (col) colBox(o, 0.05); return o; }
prop('covered_car', -21.5, -2, 0.25);
prop('wooden_barrels_01', 20.5, -14.8, 0, 1);
prop('old_military_crate', 8.2, 2.6, 0.4); prop('wooden_military_crate', 6.8, 4.4, -0.2); prop('wooden_crate_01', 8.4, 4.6, 1.1);
prop('ammo_box', 7.6, 3.2, 0.7, 1, false, 0.46); prop('ammo_box', 21.6, 8.4, 0.2, 1, false);
prop('barrel_01', -6.2, -5.2); prop('barrel_03', -5.4, -6.2, 0.5); prop('metal_jerrycan_green', -5.6, -4.4, 0.8, 1, false);
prop('wine_barrel_01', 18.2, -11.8); prop('wine_barrel_01', 17.3, -12.2, 1);
prop('old_tyre', -20.2, 1.2, 0.3, 1, false, -0.1); prop('old_tyre', 23.8, -1.5, 1.2, 1, false);
prop('wooden_ladder', 8.8, -8.5, -Math.PI / 2, 1.6, false);
prop('stone_fire_pit', 3.5, 6.5, 0, 1.2, true, 0.05);
prop('tree_stump_01', -4.5, 9.5, 0.2); prop('hatchet', -4.4, 9.5, 0.5, 1.4, false, 0.32);
prop('dead_tree_trunk', 28, 22, 0.9, 1.6); prop('dead_tree_trunk', -30, -18, -0.4, 1.4);
prop('rock_moss_set_01', 31, -24, 0.4, 0.7); prop('rock_moss_set_02', -32, 14, 1.8, 0.8); prop('boulder_01', 30, 2, 0.5, 1.3); prop('boulder_01', -26, -26, 2.4, 1.1);
prop('rusted_spade_01', -10.8, 24.6, 0, 1, false, 0.35).rotation.set(0.3, 0, 0.15);
prop('old_gas_mask', 5.4, 12.4, 1, 1, false, 0.02); prop('stick_grenade', 21.2, 8.9, 0.3, 1, false, 0.95);
prop('treasure_chest', 18.2, -0.6, -1.4, 0.9); prop('dry_branches_medium_01', 12, 12, 0.6, 1.4, false); prop('dry_branches_medium_01', -18, 8, 2, 1.2, false);
const LANTERNS = [];
for (const [x, z, y] of [[-13, -5.4, 2.6], [12.5, -6, 3.6], [-12.2, 11.6, 2.2]]) {
  const o = place(PR_('wooden_lantern_01'), x, z, 0, 1.1, y);
  const l = new T.PointLight(0xffa04a, 6, 12, 1.8); l.position.set(x, heightAt(x, z) + y + 0.32, z); l.castShadow = false; scene.add(l);
  LANTERNS.push({ l, base: 6, ph: R() * 9 });
}

// les pins : instances par type, de la lisière jusqu'aux collines
{
  const types = [];
  L.trees.scene.traverse((o) => { if (o.parent === L.trees.scene) types.push(o); });
  const spots = [];
  for (let i = 0; i < 2600 && spots.length < 820; i++) {
    const a = R() * Math.PI * 2, r = Math.sqrt(sr(0.06, 1)) * 125;
    const x = Math.cos(a) * r, z = Math.sin(a) * r;
    if (r < 33 && !(r > 24 && R() < 0.25)) continue;
    if (padMask(x, z) > 0.2 || mudMask(x, z) > 0.2) continue;
    if (spots.some(([sx, sz]) => (sx - x) ** 2 + (sz - z) ** 2 < 9)) continue;
    spots.push([x, z]);
  }
  const by = types.map(() => []);
  for (const [x, z] of spots) { const t = R() < 0.07 ? 3 : (R() * 3) | 0; by[t].push([x, z]); }
  const m4 = new T.Matrix4(), q = new T.Quaternion(), e = new T.Euler(), v = new T.Vector3(), s = new T.Vector3();
  types.forEach((tp, ti) => {
    const parts = []; tp.traverse((o) => { if (o.isMesh) parts.push(o); });
    for (const p of parts) {
      const mat = [].concat(p.material).map((x) => (/needle/i.test(x.name) ? BM.needles : BM.bark));
      const im = new T.InstancedMesh(p.geometry, mat.length > 1 ? mat : mat[0], by[ti].length);
      by[ti].forEach(([x, z], i) => {
        const k = sr(0.75, 1.3);
        e.set(sr(-0.04, 0.04), R() * 6.28, sr(-0.04, 0.04)); q.setFromEuler(e);
        m4.compose(v.set(x, heightAt(x, z) - 0.3, z), q, s.set(k, k * sr(0.9, 1.15), k));
        p.updateMatrixWorld(true); m4.multiply(p.matrixWorld);
        im.setMatrixAt(i, m4);
      });
      im.castShadow = true; im.receiveShadow = true; scene.add(im);
    }
    for (const [x, z] of by[ti]) if (Math.hypot(x, z) < RB + 3) addCol(x - 0.35, x + 0.35, z - 0.35, z + 0.35, 8);
  });
}

// herbe haute en touffes (le vent la fait bouger) et fougères
const WIND = { value: 0 };
{
  const cv = document.createElement('canvas'); cv.width = 512; cv.height = 512; const g = cv.getContext('2d');
  for (let i = 0; i < 150; i++) {
    const x = 256 + rand(-230, 230) * Math.sqrt(Math.random()), h = rand(200, 500), w = rand(2.5, 5.5), bend = rand(-70, 70);
    const gr = g.createLinearGradient(0, 512, 0, 512 - h); gr.addColorStop(0, '#2a3418'); gr.addColorStop(0.45, i % 7 ? '#6f7d45' : '#7d7442'); gr.addColorStop(1, i % 4 ? '#b4b878' : '#cbbf86');
    g.fillStyle = gr; g.beginPath(); g.moveTo(x - w, 512); g.quadraticCurveTo(x + bend * 0.35, 512 - h * 0.55, x + bend, 512 - h); g.quadraticCurveTo(x + bend * 0.35 + w * 0.4, 512 - h * 0.55, x + w, 512); g.fill();
  }
  const gt = new T.CanvasTexture(cv); gt.colorSpace = T.SRGBColorSpace;
  const q = new T.PlaneGeometry(0.75, 0.55, 1, 3); q.translate(0, 0.27, 0);
  const geos = [0, 1, 2].map((k) => q.clone().rotateY(k * Math.PI / 3));
  const pos = [], uv = [], idx = []; let o = 0;
  for (const gg of geos) { const p = gg.attributes.position.array, u = gg.attributes.uv.array; pos.push(...p); uv.push(...u); for (const i of gg.index.array) idx.push(i + o); o += gg.attributes.position.count; }
  const tuft = new T.BufferGeometry(); tuft.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); tuft.setAttribute('uv', new T.Float32BufferAttribute(uv, 2)); tuft.setIndex(idx);
  tuft.setAttribute('normal', new T.Float32BufferAttribute(new Array(pos.length / 3).fill(0).flatMap(() => [0, 1, 0]), 3));
  const gm = new T.MeshStandardMaterial({ map: gt, alphaTest: 0.42, side: T.DoubleSide, roughness: 1, color: 0xc8ccb0 });
  gm.onBeforeCompile = (sh) => {
    sh.uniforms.wind = WIND;
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nuniform float wind;').replace('#include <begin_vertex>', `#include <begin_vertex>
      vec4 ip = instanceMatrix * vec4(0.0, 0.0, 0.0, 1.0);
      float k = uv.y * uv.y;
      transformed.x += (sin(wind * 1.7 + ip.x * 0.35 + ip.z * 0.2) * 0.09 + sin(wind * 4.3 + ip.z) * 0.025) * k;
      transformed.z += sin(wind * 1.3 + ip.z * 0.31) * 0.06 * k;`);
  };
  gm.alphaToCoverage = true;
  const N = 30000, im = new T.InstancedMesh(tuft, gm, N);
  const m4 = new T.Matrix4(), qq = new T.Quaternion(), v = new T.Vector3(), s = new T.Vector3(), c = new T.Color();
  let n = 0;
  for (let i = 0; i < N * 6 && n < N; i++) {
    const a = R() * 6.283, r = Math.sqrt(R()) * 50, x = Math.cos(a) * r, z = Math.sin(a) * r;
    const dens = (1 - mudMask(x, z)) * (1 - padMask(x, z) * 0.85) * (0.45 + fbm(x * 0.07, z * 0.07) * 0.9);
    if (R() > dens) continue;
    const k = sr(0.6, 1.35) * (r > 30 ? 1.2 : 1);
    qq.setFromAxisAngle(v.set(0, 1, 0), R() * 6.28);
    m4.compose(v.set(x, heightAt(x, z) - 0.04, z), qq, s.set(k, k * sr(0.7, 1.4), k)); im.setMatrixAt(n, m4);
    im.setColorAt(n, c.setHSL(sr(0.14, 0.24), sr(0.2, 0.4), sr(0.5, 0.72)));
    n++;
  }
  im.count = n; im.receiveShadow = true; scene.add(im); GRASS.im = im; GRASS.n = n;
  // fougères
  const fern = []; PR_('fern_02').traverse((o2) => { if (o2.isMesh) fern.push(o2); });
  for (const p of fern) {
    const fm = new T.InstancedMesh(p.geometry, p.material, 260); let k2 = 0;
    for (let i = 0; i < 3000 && k2 < 260; i++) {
      const a = R() * 6.283, r = sr(20, 48), x = Math.cos(a) * r, z = Math.sin(a) * r;
      if (padMask(x, z) > 0.1 || mudMask(x, z) > 0.1 || R() > 0.4) continue;
      const kk = sr(0.6, 1.1); qq.setFromAxisAngle(v.set(0, 1, 0), R() * 6.28);
      p.updateMatrixWorld(true); m4.compose(v.set(x, heightAt(x, z), z), qq, s.set(kk, kk, kk)).multiply(p.matrixWorld); fm.setMatrixAt(k2++, m4);
    }
    fm.count = k2; fm.receiveShadow = true; envK(fm); scene.add(fm); GRASS.ferns.push([fm, k2]);
  }
}

// feux : feu de camp dans la cour, bidons en feu, un tas de foin qui brûle
const FIRES = [];
function addFire(x, y, z, r, s, rate, light) {
  const f = { x, y, z, r, s, rate, acc: 0, ph: R() * 10, base: light || 0, light: null };
  if (light) { f.light = new T.PointLight(0xff7428, light, 18 * s + 6, 1.6); f.light.position.set(x, y + 0.8 * s, z); scene.add(f.light); if (FIRES.length === 0) { f.light.castShadow = QL().fireShadow; FIRE_SH.l = f.light; f.light.shadow.mapSize.set(512, 512); f.light.shadow.bias = -0.002; } }
  FIRES.push(f); return f;
}
addFire(3.5, heightAt(3.5, 6.5) + 0.2, 6.5, 0.35, 1, 55, 22);
{ const o = prop('barrel_03', 24.5, 12.5, 0.3); const y = o.position.y + 0.95; addFire(24.5, y, 12.5, 0.22, 0.75, 34, 9); }
{ const o = prop('barrel_03', -22.5, -4.5, 1.3); const y = o.position.y + 0.95; addFire(-22.5, y, -4.5, 0.22, 0.75, 34, 9); }
addFire(-26, heightAt(-26, 20) + 0.1, 20, 0.9, 1.5, 70, 18);
// ---------------------------------------------------------------- navigation des zombies (grille 1 m, distances au joueur)
const NG = 100, NO = -50;
const walk = new Uint8Array(NG * NG), ndist = new Int32Array(NG * NG).fill(-1), queue = new Int32Array(NG * NG);
function blocked(x, z, r) { if (Math.hypot(x, z) > RB - r) return true; for (const c of cols) if (x > c.x0 - r && x < c.x1 + r && z > c.z0 - r && z < c.z1 + r) return true; return false; }
function cellOf(x, z) { const i = Math.floor(x - NO), j = Math.floor(z - NO); return i < 0 || j < 0 || i >= NG || j >= NG ? -1 : j * NG + i; }
function buildNav() { for (let j = 0; j < NG; j++) for (let i = 0; i < NG; i++) walk[j * NG + i] = blocked(NO + i + 0.5, NO + j + 0.5, 0.42) ? 0 : 1; }
let navCell = -2;
function flow(px, pz) {
  let s = cellOf(px, pz); if (s < 0) return;
  ndist.fill(-1);
  if (!walk[s]) { let best = -1, bd = 1e9; const si = s % NG, sj = (s / NG) | 0; for (let dj = -3; dj <= 3; dj++) for (let di = -3; di <= 3; di++) { const n = (sj + dj) * NG + si + di; if (n >= 0 && n < NG * NG && walk[n] && di * di + dj * dj < bd) { bd = di * di + dj * dj; best = n; } } if (best < 0) return; s = best; }
  let h = 0, t = 0; ndist[s] = 0; queue[t++] = s;
  while (h < t) {
    const c = queue[h++], i = c % NG, d = ndist[c] + 1;
    if (i > 0 && walk[c - 1] && ndist[c - 1] < 0) { ndist[c - 1] = d; queue[t++] = c - 1; }
    if (i < NG - 1 && walk[c + 1] && ndist[c + 1] < 0) { ndist[c + 1] = d; queue[t++] = c + 1; }
    if (c >= NG && walk[c - NG] && ndist[c - NG] < 0) { ndist[c - NG] = d; queue[t++] = c - NG; }
    if (c < NG * NG - NG && walk[c + NG] && ndist[c + NG] < 0) { ndist[c + NG] = d; queue[t++] = c + NG; }
  }
}
const NB = [[-1, 0], [1, 0], [0, -1], [0, 1], [-1, -1], [1, -1], [-1, 1], [1, 1]];
function nextStep(x, z, out) {
  const c = cellOf(x, z); if (c < 0 || ndist[c] < 0) return false;
  const i = c % NG, j = (c / NG) | 0; let best = c, bd = ndist[c];
  for (const [di, dj] of NB) {
    const ni = i + di, nj = j + dj; if (ni < 0 || nj < 0 || ni >= NG || nj >= NG) continue;
    const n = nj * NG + ni; if (!walk[n] || ndist[n] < 0) continue;
    if (di && dj && (!walk[j * NG + ni] || !walk[nj * NG + i])) continue;
    if (ndist[n] < bd) { bd = ndist[n]; best = n; }
  }
  if (best === c) return false;
  out.x = NO + (best % NG) + 0.5; out.z = NO + ((best / NG) | 0) + 0.5; return true;
}
function collide(o, r) {
  const rr = Math.hypot(o.x, o.z); if (rr > RB) { o.x *= RB / rr; o.z *= RB / rr; }
  for (const c of cols) {
    if (o.x > c.x0 - r && o.x < c.x1 + r && o.z > c.z0 - r && o.z < c.z1 + r) {
      const nx = clamp(o.x, c.x0, c.x1), nz = clamp(o.z, c.z0, c.z1);
      const dx = o.x - nx, dz = o.z - nz, d2 = dx * dx + dz * dz;
      if (d2 > 1e-8) { const d = Math.sqrt(d2); if (d < r) { o.x = nx + dx / d * r; o.z = nz + dz / d * r; } }
      else { const l = o.x - c.x0, rr = c.x1 - o.x, t = o.z - c.z0, b = c.z1 - o.z, m = Math.min(l, rr, t, b); if (m === l) o.x = c.x0 - r; else if (m === rr) o.x = c.x1 + r; else if (m === t) o.z = c.z0 - r; else o.z = c.z1 + r; }
    }
  }
}
function rayAABB(ox, oy, oz, dx, dy, dz, c, max) {
  let t0 = 0, t1 = max;
  const ax = [[ox, dx, c.x0, c.x1], [oy, dy, c.y0, c.y1], [oz, dz, c.z0, c.z1]];
  for (const [o, d, lo, hi] of ax) {
    if (Math.abs(d) < 1e-9) { if (o < lo || o > hi) return Infinity; continue; }
    let a = (lo - o) / d, b = (hi - o) / d; if (a > b) { const s = a; a = b; b = s; }
    if (a > t0) t0 = a; if (b < t1) t1 = b; if (t0 > t1) return Infinity;
  }
  return t0;
}
function wallT(o, d, max) {
  let best = max;
  { let pt = 0; for (let t = 0.4; t < Math.min(best, 140); t += 0.5) { if (o.y + d.y * t < heightAt(o.x + d.x * t, o.z + d.z * t)) { let a = pt, b = t; for (let k = 0; k < 6; k++) { const m = (a + b) / 2; if (o.y + d.y * m < heightAt(o.x + d.x * m, o.z + d.z * m)) b = m; else a = m; } best = b; break; } pt = t; } }
  for (const c of cols) { const t = rayAABB(o.x, o.y, o.z, d.x, d.y, d.z, c, best); if (t < best) best = t; }
  return best;
}

// ---------------------------------------------------------------- son (tout est fabriqué, aucun fichier)
const SND = (() => {
  let ctx = null, out = null, noise = null, fireG = null;
  const ok = () => ctx && ctx.state === 'running';
  function init() {
    if (ctx) { if (ctx.state !== 'running') ctx.resume(); return; }
    const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return;
    ctx = new AC();
    const comp = ctx.createDynamicsCompressor(); comp.threshold.value = -12; comp.ratio.value = 4;
    out = ctx.createGain(); out.gain.value = settings.vol; out.connect(comp); comp.connect(ctx.destination);
    const len = ctx.sampleRate * 2; noise = ctx.createBuffer(1, len, ctx.sampleRate);
    const d = noise.getChannelData(0); for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;
    ambience();
  }
  function dest(pan, g) {
    const gn = ctx.createGain(); gn.gain.value = g;
    if (pan && ctx.createStereoPanner) { const p = ctx.createStereoPanner(); p.pan.value = clamp(pan, -1, 1); gn.connect(p); p.connect(out); } else gn.connect(out);
    return gn;
  }
  function nz(t, dur, o = {}) {
    const { f = 1000, type = 'lowpass', q = 0.7, g = 0.5, a = 0.002, f2 = null, to = out } = o;
    const s = ctx.createBufferSource(); s.buffer = noise; s.loop = true;
    const bf = ctx.createBiquadFilter(); bf.type = type; bf.frequency.setValueAtTime(f, t); if (f2) bf.frequency.exponentialRampToValueAtTime(f2, t + dur); bf.Q.value = q;
    const e = ctx.createGain(); e.gain.setValueAtTime(0.0001, t); e.gain.exponentialRampToValueAtTime(g, t + a); e.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    s.connect(bf); bf.connect(e); e.connect(to); s.start(t, Math.random() * 1.5); s.stop(t + dur + 0.05);
  }
  function osc(t, dur, o = {}) {
    const { f = 440, f2 = null, type = 'sine', g = 0.3, a = 0.005, to = out } = o;
    const os = ctx.createOscillator(); os.type = type; os.frequency.setValueAtTime(f, t); if (f2) os.frequency.exponentialRampToValueAtTime(f2, t + dur);
    const e = ctx.createGain(); e.gain.setValueAtTime(0.0001, t); e.gain.exponentialRampToValueAtTime(g, t + a); e.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    os.connect(e); e.connect(to); os.start(t); os.stop(t + dur + 0.05);
  }
  const GUN = { pistol: [2600, 0.18, 150, 0.6], smg: [2300, 0.13, 120, 0.45], shotgun: [1400, 0.5, 75, 0.85], rifle: [1700, 0.55, 85, 0.85], mg: [2000, 0.14, 105, 0.45], ar: [2100, 0.2, 110, 0.55] };
  function shot(kind) {
    if (!ok()) return; const t = ctx.currentTime;
    if (kind === 'zap') { osc(t, 0.4, { f: 1900, f2: 110, type: 'sawtooth', g: 0.22 }); osc(t, 0.25, { f: 700, f2: 2600, type: 'square', g: 0.07 }); nz(t, 0.3, { f: 3800, type: 'bandpass', q: 2, g: 0.3 }); osc(t, 0.5, { f: 70, f2: 35, g: 0.4 }); return; }
    const [f, d, b, g] = GUN[kind] || GUN.pistol;
    nz(t, d, { f, f2: 280, g, a: 0.001 });
    nz(t, 0.035, { f: 7000, type: 'highpass', g: g * 0.5, a: 0.0005 });
    osc(t, d * 0.8, { f: b, f2: 38, g: g * 0.9, a: 0.002 });
    nz(t + 0.07, d * 3, { f: 520, f2: 120, g: g * 0.12, a: 0.03 });
  }
  const click = () => { if (ok()) nz(ctx.currentTime, 0.03, { f: 3000, type: 'bandpass', q: 3, g: 0.3 }); };
  function reload(dur) { if (!ok()) return; const t = ctx.currentTime; nz(t + 0.15, 0.05, { f: 1800, type: 'bandpass', q: 4, g: 0.35 }); nz(t + dur * 0.55, 0.06, { f: 1100, type: 'bandpass', q: 4, g: 0.4 }); nz(t + dur * 0.9, 0.05, { f: 2600, type: 'bandpass', q: 5, g: 0.45 }); }
  function groan(dist, pan, run) {
    if (!ok()) return; const g = Math.pow(clamp(1 - dist / 30, 0, 1), 1.4) * 0.55; if (g < 0.01) return;
    const t = ctx.currentTime, to = dest(pan, g), f = run ? rand(150, 240) : rand(68, 112), d = rand(0.6, 1.4);
    const o = ctx.createOscillator(); o.type = 'sawtooth'; o.frequency.setValueAtTime(f, t); o.frequency.linearRampToValueAtTime(f * rand(0.6, 0.85), t + d);
    const lfo = ctx.createOscillator(); lfo.frequency.value = rand(5, 9); const lg = ctx.createGain(); lg.gain.value = f * 0.07; lfo.connect(lg); lg.connect(o.frequency);
    const bp = ctx.createBiquadFilter(); bp.type = 'bandpass'; bp.frequency.value = run ? 950 : rand(420, 650); bp.Q.value = 3;
    const e = ctx.createGain(); e.gain.setValueAtTime(0.0001, t); e.gain.exponentialRampToValueAtTime(0.7, t + 0.12); e.gain.exponentialRampToValueAtTime(0.0001, t + d);
    o.connect(bp); bp.connect(e); e.connect(to); o.start(t); lfo.start(t); o.stop(t + d + 0.05); lfo.stop(t + d + 0.05);
    nz(t, d * 0.8, { f: run ? 2400 : 1100, type: 'bandpass', q: 1.5, g: 0.16, a: 0.08, to });
  }
  function flesh(head) { if (!ok()) return; const t = ctx.currentTime; nz(t, 0.09, { f: 420, g: 0.45 }); if (head) nz(t, 0.06, { f: 3200, type: 'bandpass', q: 2, g: 0.35 }); }
  function tick(kill) { if (ok()) osc(ctx.currentTime, 0.05, { f: kill ? 900 : 1900, type: 'square', g: 0.04 }); }
  function hurt() { if (!ok()) return; const t = ctx.currentTime; nz(t, 0.22, { f: 320, g: 0.7 }); osc(t, 0.3, { f: 120, f2: 55, type: 'sawtooth', g: 0.18 }); }
  function heart() { if (!ok()) return; const t = ctx.currentTime; osc(t, 0.15, { f: 58, f2: 40, g: 0.5 }); osc(t + 0.22, 0.15, { f: 52, f2: 38, g: 0.4 }); }
  function buy() { if (!ok()) return; const t = ctx.currentTime; for (let i = 0; i < 5; i++) osc(t + i * 0.05, 0.3, { f: rand(1800, 3400), type: 'triangle', g: 0.1 }); nz(t, 0.08, { f: 4000, type: 'highpass', g: 0.2 }); }
  function deny() { if (!ok()) return; const t = ctx.currentTime; osc(t, 0.14, { f: 150, type: 'square', g: 0.1 }); osc(t + 0.17, 0.2, { f: 120, type: 'square', g: 0.1 }); }
  function bell(t, g) { [220, 607, 1188, 1958].forEach((f, i) => osc(t, 3.2 - i * 0.6, { f, g: g * 0.26 / (i + 1), a: 0.002 })); }
  function boom(t, g = 0.8) { osc(t, 1.3, { f: 90, f2: 28, g, a: 0.01 }); nz(t, 1.1, { f: 220, f2: 40, g: g * 0.6, a: 0.01 }); }
  function roundStart() {
    if (!ok()) return; const t = ctx.currentTime;
    [73.4, 110, 146.8, 174.6].forEach((f) => {
      const to = dest(0, 0.22), o = ctx.createOscillator(); o.type = 'sawtooth'; o.frequency.value = f; o.detune.value = rand(-9, 9);
      const lp = ctx.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.setValueAtTime(180, t); lp.frequency.linearRampToValueAtTime(1500, t + 1.6); lp.frequency.linearRampToValueAtTime(260, t + 4.2);
      const e = ctx.createGain(); e.gain.setValueAtTime(0.0001, t); e.gain.exponentialRampToValueAtTime(0.5, t + 0.9); e.gain.exponentialRampToValueAtTime(0.0001, t + 4.6);
      o.connect(lp); lp.connect(e); e.connect(to); o.start(t); o.stop(t + 4.7);
    });
    bell(t + 0.05, 1); boom(t);
  }
  function roundEnd() { if (!ok()) return; const t = ctx.currentTime; [146.8, 138.6, 110, 73.4].forEach((f, i) => osc(t + i * 0.38, 1.5, { f, type: 'triangle', g: 0.17, a: 0.05 })); bell(t + 1.5, 0.8); }
  function boxTune(dur) {
    if (!ok()) return; const t0 = ctx.currentTime; const sc = [0, 3, 7, 10, 12, 10, 7, 3, 5, 8, 12, 15, 12, 8, 7, 3];
    let tt = 0, st = 0.1, i = 0;
    while (tt < dur) { const f = 523.25 * Math.pow(2, sc[i % sc.length] / 12); osc(t0 + tt, 0.6, { f, type: 'triangle', g: 0.09 }); osc(t0 + tt, 0.4, { f: f * 2, g: 0.03 }); tt += st; st *= 1.055; i++; }
    osc(t0 + dur, 1.4, { f: 261.6, type: 'triangle', g: 0.14 }); osc(t0 + dur, 1.4, { f: 392, type: 'triangle', g: 0.1 });
  }
  function laugh() { if (!ok()) return; const t = ctx.currentTime; for (let i = 0; i < 4; i++) { osc(t + i * 0.22, 0.18, { f: 140 - i * 12, f2: 100 - i * 10, type: 'sawtooth', g: 0.18 }); nz(t + i * 0.22, 0.16, { f: 900, type: 'bandpass', q: 2, g: 0.2 }); } boom(t + 1, 0.4); }
  function powerup() { if (!ok()) return; const t = ctx.currentTime; [523, 659, 784, 1046, 1318].forEach((f, i) => osc(t + i * 0.07, 0.5, { f, type: 'triangle', g: 0.12 })); }
  function knife() { if (!ok()) return; const t = ctx.currentTime; nz(t, 0.16, { f: 800, f2: 4000, type: 'bandpass', q: 1.5, g: 0.35 }); }
  function explode() { if (!ok()) return; const t = ctx.currentTime; boom(t, 1); nz(t, 2, { f: 1200, f2: 60, g: 0.7, a: 0.005 }); }
  function ambience() {
    const s = ctx.createBufferSource(); s.buffer = noise; s.loop = true;
    const lp = ctx.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = 320;
    const wg = ctx.createGain(); wg.gain.value = 0.05; s.connect(lp); lp.connect(wg); wg.connect(out); s.start();
    const s2 = ctx.createBufferSource(); s2.buffer = noise; s2.loop = true;
    const bp = ctx.createBiquadFilter(); bp.type = 'bandpass'; bp.frequency.value = 1600; bp.Q.value = 0.5;
    fireG = ctx.createGain(); fireG.gain.value = 0; s2.connect(bp); bp.connect(fireG); fireG.connect(out); s2.start(0.7);
    [55, 82.4, 110.3].forEach((f, i) => { const o = ctx.createOscillator(); o.frequency.value = f; const g2 = ctx.createGain(); g2.gain.value = 0.03 / (i + 1); o.connect(g2); g2.connect(out); o.start(); });
  }
  function fire(level) {
    if (!ok() || !fireG) return;
    fireG.gain.value = level * 0.1;
    if (Math.random() < level * 0.35) nz(ctx.currentTime, 0.02, { f: rand(2000, 6000), type: 'highpass', g: level * rand(0.05, 0.25), a: 0.001 });
  }
  const vol = (v) => { if (out) out.gain.value = v; };
  return { init, shot, click, reload, groan, flesh, tick, hurt, heart, buy, deny, roundStart, roundEnd, boxTune, laugh, powerup, knife, explode, fire, vol, ok };
})();


// ---------------------------------------------------------------- armes (modèles 3D cuits dans Blender, vraies armes des années 40)
const W = {
  p38:      { name: 'Walther P38',        snd: 'pistol',  auto: 0, rpm: 400,  dmg: 40,   head: 3,   mag: 8,   res: 80,  rel: 1.6, spr: 0.012, ads: 0.003, rec: 0.022, pen: 1, pistol: 1 },
  thompson: { name: 'Thompson M1928',     snd: 'smg',     auto: 1, rpm: 720,  dmg: 40,   head: 2.5, mag: 20,  res: 160, rel: 2.3, spr: 0.03,  ads: 0.012, rec: 0.011, pen: 1, fg: 1 },
  trench:   { name: 'Fusil à pompe M97',  snd: 'shotgun', auto: 0, rpm: 85,   dmg: 45,   head: 1.6, mag: 6,   res: 60,  rel: 2.8, spr: 0.075, ads: 0.055, rec: 0.07,  pen: 1, pel: 8 },
  mosin:    { name: 'Mosin-Nagant',       snd: 'rifle',   auto: 0, rpm: 55,   dmg: 330,  head: 3,   mag: 5,   res: 50,  rel: 2.5, spr: 0.04,  ads: 0,     rec: 0.06,  pen: 3, zoom: 1 },
  stg44:    { name: 'StG 44',             snd: 'ar',      auto: 1, rpm: 560,  dmg: 60,   head: 2.5, mag: 30,  res: 180, rel: 2.4, spr: 0.028, ads: 0.006, rec: 0.013, pen: 1 },
  bar:      { name: 'BAR',                snd: 'ar',      auto: 1, rpm: 480,  dmg: 80,   head: 2.4, mag: 20,  res: 180, rel: 2.6, spr: 0.03,  ads: 0.007, rec: 0.017, pen: 2 },
  mg42:     { name: 'MG42',               snd: 'mg',      auto: 1, rpm: 1150, dmg: 60,   head: 2,   mag: 125, res: 375, rel: 5,   spr: 0.045, ads: 0.02,  rec: 0.009, pen: 2 },
  dbl:      { name: 'Fusil double canon', snd: 'shotgun', auto: 0, rpm: 320,  dmg: 60,   head: 1.5, mag: 2,   res: 60,  rel: 2.2, spr: 0.09,  ads: 0.07,  rec: 0.09,  pen: 1, pel: 10 },
  ppsh:     { name: 'PPSh-41',            snd: 'smg',     auto: 1, rpm: 1000, dmg: 38,   head: 2.5, mag: 71,  res: 284, rel: 2.9, spr: 0.036, ads: 0.014, rec: 0.008, pen: 1 },
  fulg:     { name: 'Le Fulgurant',       snd: 'zap',     auto: 0, rpm: 190,  dmg: 1600, head: 1,   mag: 20,  res: 160, rel: 2.4, spr: 0.004, ads: 0.002, rec: 0.035, pen: 1, splash: 2.8, sdmg: 700, rare: 1 },
};
const BOX_POOL = ['thompson', 'trench', 'mosin', 'stg44', 'bar', 'mg42', 'dbl', 'ppsh', 'fulg'];

const ARMS = {}; L.arms.scene.traverse((o) => { if (o.isMesh) ARMS[o.name] = o; });
for (const k in ARMS) { ARMS[k].material.envMapIntensity = 0.4; }
function anchorsOf(root) { const a = {}; root.traverse((o) => { const n = o.name.replace(/[._]\d+$/, ''); if (['muzzle', 'sight', 'front', 'rh', 'lh'].includes(n)) a[n] = o.position.clone(); }); return a; }
function gunInstance(id, hands) {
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
  const muzzle = a.muzzle || new T.Vector3(0, 0.03, -0.5);
  const sightY = a.sight ? a.sight.y : 0.06, sightZ = a.sight ? a.sight.z : 0;
  return { g, a, muzzle, sy: sightY, sz: sightZ };
}

const TXF = ctex(128, 128, (g) => {
  g.translate(64, 64);
  for (let i = 0; i < 7; i++) { g.rotate(Math.PI * 2 / 7); g.beginPath(); g.moveTo(-6, 0); g.lineTo(0, -rand(40, 62)); g.lineTo(6, 0); g.closePath(); g.fillStyle = 'rgba(255,220,150,.9)'; g.fill(); }
  blot(g, 0, 0, 30, 'rgba(255,255,230,1)', 'rgba(255,170,60,0)');
}, { srgb: false });
const FLASHM = new T.MeshBasicMaterial({ map: TXF, transparent: true, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide, color: 0xffd0a0, toneMapped: false });

// arme en main
const VM = { root: new T.Group(), models: {}, cur: null, kick: 0, kickR: 0, flashT: 0, sway: new T.Vector2(), swayV: new T.Vector2() };
vmScene.add(VM.root);
function vmModel(id) {
  if (!VM.models[id]) {
    const m = gunInstance(id, true); m.g.visible = false; VM.root.add(m.g);
    m.fl = new T.Mesh(new T.PlaneGeometry(0.22, 0.22), FLASHM); m.fl.position.copy(m.muzzle); m.fl.position.z -= 0.02; m.fl.visible = false; m.g.add(m.fl);
    m.fl2 = new T.Mesh(new T.PlaneGeometry(0.11, 0.34), FLASHM); m.fl2.position.copy(m.muzzle); m.fl2.position.z -= 0.16; m.fl2.rotation.x = Math.PI / 2; m.fl2.visible = false; m.g.add(m.fl2);
    VM.models[id] = m;
  }
  return VM.models[id];
}
const knifeM = gunInstance('knife', true); const knifeG = knifeM.g; knifeG.visible = false; vmScene.add(knifeG);
// ---------------------------------------------------------------- état
const TGT = { x: 0, z: 0 };
const P = {};
const G = { zombies: [], drops: [], time: 0, round: 0, x2: 0, insta: 0 };
let mode = 'title', lastDev = 'kb', timeScale = 1;

function resetPlayer() {
  Object.assign(P, { x: 0, z: 6, y: heightAt(0, 6), vy: 0, vx: 0, vz: 0, yaw: 0, pitch: 0, hp: 100, hurtT: -99, points: 500, guns: [{ id: 'p38', mag: 8, res: 80 }], cur: 0,
    ads: 0, sprint: false, fireCd: 0, reload: 0, relDur: 0, swap: 0, swapTo: -1, knife: 0, knifeHit: false, bob: 0, shake: 0, recoilP: 0, heartT: 0, onGround: true, deadT: 0 });
}
resetPlayer();


// ---------------------------------------------------------------- zombies (personnage sculpté et animé dans Blender, 3 tenues)
const zHP = (r) => (r < 10 ? 150 + 100 * (r - 1) : Math.round(950 * Math.pow(1.1, r - 9)));
const zCount = (r) => (r <= 4 ? [0, 6, 8, 13, 18][r] : Math.min(150, Math.round(24 * (1 + (r - 5) * 0.25))));
function zKind(r) { const pRun = clamp((r - 3) * 0.15, 0, 0.8), pJog = clamp((r - 1) * 0.22, 0, 0.7) * (1 - pRun), u = Math.random(); return u < pRun ? 'run' : u < pRun + pJog ? 'jog' : 'walk'; }
const _h = new T.Vector3(), _n = { x: 0, z: 0 };
const ZVAR = {};
{
  let base = null; L.zombie.scene.traverse((o) => { if (o.isSkinnedMesh && !base) base = o.material; });
  for (const v of ['civil', 'soldier', 'worker']) {
    const m = base.clone(); m.map = await tex('zombie_' + v, 'col', { srgb: true }); m.map.flipY = false; m.map.needsUpdate = true; m.map.wrapS = m.map.wrapT = T.ClampToEdgeWrapping;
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
// ---------------------------------------------------------------- HUD
const H = {}; ['hud', 'round', 'pts', 'pops', 'wname', 'mag', 'res', 'prompt', 'msg', 'pups', 'cross', 'hit', 'dmg', 'flash', 'fps', 'hpbar', 'tip', 'title', 'pause', 'over', 'fade', 'load'].forEach((k) => (H[k] = $(k)));
const hc = {};
function setText(el, k, v) { if (hc[k] !== v) { hc[k] = v; el.textContent = v; } }
function setHTML(el, k, v) { if (hc[k] !== v) { hc[k] = v; el.innerHTML = v; } }
function popup(txt, col) { const s = document.createElement('div'); s.className = 'pop big'; s.textContent = txt; s.style.color = col; s.style.right = rand(0, 50) + 'px'; H.pops.appendChild(s); setTimeout(() => s.remove(), 950); }
function addPts(n, show = true) { const v = n > 0 ? n * (G.x2 > 0 ? 2 : 1) : n; P.points += v; if (show) popup((v > 0 ? '+' : '') + v, v > 0 ? '#ffd84a' : '#ff5040'); }
function message(t, col = '#e8e0c0') { H.msg.textContent = t; H.msg.style.color = col; H.msg.classList.remove('show'); void H.msg.offsetWidth; H.msg.classList.add('show'); }
let hitT = 0;
function hitmarker(kill) { hitT = 0.14; H.hit.classList.toggle('kill', kill); SND.tick(kill); }
const KEYS = { pad: { use: '<span class="k X">X</span>', fire: 'RT' }, kb: { use: '<span class="k kb">E</span>', fire: 'Clic' } };
function setRoundText(r) { H.round.innerHTML = r > 0 ? r + '<small>MANCHE</small>' : ''; }

// ---------------------------------------------------------------- entrées : clavier, souris, manette
const keys = {}; let mdx = 0, mdy = 0, mouseL = false, mouseR = false, wheel = 0, locked = false;
const kbEdge = {};
addEventListener('keydown', (e) => {
  if (!keys[e.code]) kbEdge[e.code] = true;
  keys[e.code] = true; lastDev = 'kb';
  if (['Space', 'ArrowUp', 'ArrowDown', 'Tab'].includes(e.code)) e.preventDefault();
});
addEventListener('keyup', (e) => { keys[e.code] = false; });
addEventListener('blur', () => { for (const k in keys) keys[k] = false; mouseL = mouseR = false; });
addEventListener('mousemove', (e) => { if (locked) { mdx += e.movementX; mdy += e.movementY; lastDev = 'kb'; } });
canvas.addEventListener('mousedown', (e) => {
  lastDev = 'kb';
  if (mode === 'play' && !locked) { lockPointer(); return; }
  if (e.button === 0) { mouseL = true; kbEdge.Mouse0 = true; } if (e.button === 2) mouseR = true;
});
addEventListener('mouseup', (e) => { if (e.button === 0) mouseL = false; if (e.button === 2) mouseR = false; });
addEventListener('contextmenu', (e) => e.preventDefault());
addEventListener('wheel', (e) => { if (mode === 'play') wheel += Math.sign(e.deltaY); }, { passive: true });
function lockPointer() { try { const p = canvas.requestPointerLock(); if (p && p.catch) p.catch(() => {}); } catch (e) {} }
document.addEventListener('pointerlockchange', () => {
  locked = document.pointerLockElement === canvas;
  if (!locked && mode === 'play' && lastDev === 'kb') pauseGame();
});
let pad = null; const padPrev = [];
addEventListener('gamepadconnected', (e) => { message('MANETTE CONNECTÉE', '#8cff5c'); lastDev = 'pad'; if (DEBUG) console.log('pad', e.gamepad.id); });
const dz = (v, d = 0.14) => (Math.abs(v) < d ? 0 : Math.sign(v) * (Math.abs(v) - d) / (1 - d));
const I = {};
function pollInput() {
  pad = null;
  const pads = navigator.getGamepads ? navigator.getGamepads() : [];
  for (const g of pads) if (g && g.connected !== false && g.buttons && g.buttons.length >= 12) { pad = g; break; }
  const b = (i) => !!(pad && pad.buttons[i] && (pad.buttons[i].pressed || pad.buttons[i].value > 0.5));
  const bv = (i) => (pad && pad.buttons[i] ? pad.buttons[i].value : 0);
  const be = (i) => { const now = b(i), was = padPrev[i]; return now && !was; };
  const k = (c) => !!keys[c], ke = (c) => { const v = !!kbEdge[c]; return v; };
  let mx = (k('KeyD') || k('ArrowRight') ? 1 : 0) - (k('KeyA') || k('ArrowLeft') ? 1 : 0);
  let mz = (k('KeyW') || k('ArrowUp') ? 1 : 0) - (k('KeyS') || k('ArrowDown') ? 1 : 0);
  let lx = 0, ly = 0;
  if (pad) {
    const ax = pad.axes;
    const sx = dz(ax[0] || 0), sy = dz(ax[1] || 0);
    if (sx || sy) { mx = sx; mz = -sy; }
    const rx = dz(ax[2] || 0, 0.12), ry = dz(ax[3] || 0, 0.12);
    lx = Math.sign(rx) * rx * rx; ly = Math.sign(ry) * ry * ry;
    if (sx || sy || rx || ry || pad.buttons.some((x) => x.pressed)) lastDev = 'pad';
  }
  const ml = Math.hypot(mx, mz); if (ml > 1) { mx /= ml; mz /= ml; }
  Object.assign(I, {
    mx, mz, padLx: lx, padLy: ly, mouseX: mdx, mouseY: mdy,
    fire: mouseL || bv(7) > 0.3, fireP: ke('Mouse0') || (bv(7) > 0.3 && !padPrev.rt),
    ads: mouseR || bv(6) > 0.3 || !!I.adsForce,
    jumpP: ke('Space') || be(0), aP: be(0) || ke('Enter') || ke('Space'),
    xP: be(2), useP: ke('KeyE') || ke('KeyF'), reloadP: ke('KeyR'),
    swapP: be(3) || ke('Digit1') || ke('Digit2') || wheel !== 0, swapTo: ke('Digit1') ? 0 : ke('Digit2') ? 1 : -1,
    knifeP: be(1) || be(5) || be(11) || ke('KeyV'),
    sprintP: be(10), sprintK: k('ShiftLeft') || k('ShiftRight'),
    pauseP: be(9) || be(8) || ke('KeyP') || ke('Escape'),
    yP: be(3), bP: be(1), left: be(14), right: be(15), up: be(12), down: be(13),
  });
  mdx = mdy = 0; wheel = 0;
  if (pad) { for (let i = 0; i < pad.buttons.length; i++) padPrev[i] = b(i); padPrev.rt = bv(7) > 0.3; }
  for (const c in kbEdge) delete kbEdge[c];
}
function rumble(strong, weak, ms) {
  const a = pad && pad.vibrationActuator;
  if (a && a.playEffect) { try { a.playEffect('dual-rumble', { duration: ms, strongMagnitude: strong, weakMagnitude: weak }).catch(() => {}); } catch (e) {} }
}

// ---------------------------------------------------------------- joueur
const gun = () => P.guns[P.cur];
const fwd = new T.Vector3(), right = new T.Vector3(), up = new T.Vector3();
function hurtPlayer(z) {
  if (!P.alive || mode !== 'play') return;
  P.hp -= 40; P.hurtT = G.time; P.shake = 0.35;
  SND.hurt(); rumble(1, 0.6, 260);
  const p = camera.position; for (let i = 0; i < 10; i++) GORE.emit(p.x + fwd.x * 0.6, p.y - 0.2, p.z + fwd.z * 0.6, rand(-1.5, 1.5), rand(-1, 1.5), rand(-1.5, 1.5), 0.6, 0.06, 0.03, [0.45, 0.02, 0.02], [0.3, 0.01, 0.01], 1, 9, 0.4);
  if (P.hp <= 0) { P.hp = 0; die(); }
  P.hitDir = Math.atan2(z.x - P.x, z.z - P.z);
}
function updatePlayer(dt) {
  // regard
  const adsK = 1 - P.ads * 0.5;
  let assist = 1;
  if (lastDev === 'pad' && aimTarget(0.075)) assist = 0.55;
  const inv = settings.invert ? -1 : 1;
  P.yaw -= I.padLx * 3.2 * settings.sensPad * adsK * assist * dt;
  P.pitch -= I.padLy * 2.4 * settings.sensPad * adsK * assist * dt * inv;
  P.yaw -= I.mouseX * 0.0022 * settings.sensMouse * adsK;
  P.pitch -= I.mouseY * 0.0022 * settings.sensMouse * adsK * inv;
  P.pitch = clamp(P.pitch, -1.45, 1.45);
  fwd.set(-Math.sin(P.yaw), 0, -Math.cos(P.yaw)); right.set(Math.cos(P.yaw), 0, -Math.sin(P.yaw));
  // sprint
  if (I.sprintP && I.mz > 0.3) P.sprint = !P.sprint;
  const sprintOn = (P.sprint || I.sprintK) && I.mz > 0.3 && P.ads < 0.2 && !I.fire;
  if (I.mz <= 0.3) P.sprint = false;
  P.sprinting = sprintOn;
  // déplacement
  const spd = sprintOn ? 6.5 : 4.3 * (1 - P.ads * 0.42);
  const tx = (right.x * I.mx + fwd.x * I.mz) * spd, tz = (right.z * I.mx + fwd.z * I.mz) * spd;
  const acc = P.onGround ? 14 : 3;
  P.vx = damp(P.vx, tx, acc, dt); P.vz = damp(P.vz, tz, acc, dt);
  P.x += P.vx * dt; P.z += P.vz * dt;
  for (const z of G.zombies) { if (z.dead || z.state === 'rise') continue; const dx = P.x - z.x, dz2 = P.z - z.z, d = Math.hypot(dx, dz2); if (d < 0.62 && d > 1e-4) { P.x = z.x + dx / d * 0.62; P.z = z.z + dz2 / d * 0.62; } }
  collide(P, 0.36);
  // saut
  if (I.jumpP && P.onGround) { P.vy = 5.6; P.onGround = false; }
  const gy = heightAt(P.x, P.z);
  P.vy -= 17 * dt; P.y += P.vy * dt;
  if (P.onGround && P.vy <= 0 && P.y - gy < 0.45) { P.y = gy; P.vy = 0; }
  if (P.y <= gy) { if (!P.onGround && P.vy < -4) P.shake = Math.max(P.shake, 0.08); P.y = gy; P.vy = 0; P.onGround = true; } else if (P.y - gy > 0.45) P.onGround = false;
  const hv = Math.hypot(P.vx, P.vz);
  P.bob += dt * hv * (sprintOn ? 1.55 : 1.9);
  // santé
  if (G.time - P.hurtT > 2.6) P.hp = Math.min(100, P.hp + 32 * dt);
  if (P.hp < 50) { P.heartT -= dt; if (P.heartT <= 0) { P.heartT = 0.9; SND.heart(); } }
  // viser
  P.ads = damp(P.ads, I.ads && !sprintOn && P.reload <= 0 && P.swap <= 0 && P.knife <= 0 ? 1 : 0, 14, dt);
  if (I.ads && !P.adsWas && lastDev === 'pad') { const t = aimTarget(0.12); if (t) { P.yaw += angDiff(P.yaw, t.yaw) * 0.55; P.pitch += (t.pitch - P.pitch) * 0.55; } }
  P.adsWas = I.ads;
  // armes
  const g = gun(), w = W[g.id];
  P.fireCd -= dt;
  if (P.swap > 0) {
    P.swap -= dt;
    if (P.swapTo >= 0 && P.swap < 0.25) { P.cur = P.swapTo; P.swapTo = -1; }
  }
  if (P.reload > 0) {
    P.reload -= dt;
    if (P.reload <= 0) { const n = Math.min(w.mag - g.mag, g.res); g.mag += n; g.res -= n; }
  }
  if (P.knife > 0) {
    P.knife -= dt;
    if (!P.knifeHit && P.knife < 0.3) { P.knifeHit = true; knifeStrike(); }
  }
  // interaction / rechargement
  const it = nearInteract();
  if (I.useP || I.xP) {
    if (it && (I.useP || I.xP)) it.use();
    else if (I.xP) startReload();
  }
  if (I.reloadP) startReload();
  if (I.swapP && P.guns.length > 1 && P.swap <= 0 && P.knife <= 0) {
    const to = I.swapTo >= 0 ? I.swapTo : (P.cur + 1) % P.guns.length;
    if (to !== P.cur && to < P.guns.length) { P.swap = 0.5; P.swapTo = to; P.reload = 0; }
  }
  if (I.knifeP && P.knife <= 0 && P.swap <= 0) { P.knife = 0.5; P.knifeHit = false; P.reload = 0; SND.knife(); }
  const busy = P.swap > 0 || P.reload > 0 || P.knife > 0;
  if (!busy && P.fireCd <= 0 && (w.auto ? I.fire : I.fireP)) fire();
  else if (!busy && I.fireP && g.mag <= 0) fire();
  // prompt
  if (it) setHTML(H.prompt, 'prompt', it.text()); else setHTML(H.prompt, 'prompt', '');
}
function startReload() {
  const g = gun(), w = W[g.id];
  if (P.reload > 0 || P.swap > 0 || g.mag >= w.mag || g.res <= 0) return;
  P.reload = P.relDur = w.rel; P.sprint = false; SND.reload(w.rel);
}
function aimTarget(maxAng) {
  const o = camera.position; let best = null, ba = maxAng;
  const cp = Math.cos(P.pitch);
  const dx0 = -Math.sin(P.yaw) * cp, dy0 = Math.sin(P.pitch), dz0 = -Math.cos(P.yaw) * cp;
  for (const z of G.zombies) {
    if (z.dead || z.state === 'rise') continue;
    const tx = z.x, ty = z.gy + 1.15, tz = z.z, vx = tx - o.x, vy = ty - o.y, vz = tz - o.z, d = Math.hypot(vx, vy, vz);
    if (d > 40) continue;
    const a = Math.acos(clamp((vx * dx0 + vy * dy0 + vz * dz0) / d, -1, 1));
    if (a < ba) {
      const dir = { x: vx / d, y: vy / d, z: vz / d };
      if (wallT(o, dir, d) < d - 0.4) continue;
      ba = a; best = { z, yaw: Math.atan2(-vx, -vz), pitch: Math.asin(vy / d) };
    }
  }
  return best;
}
const _o = new T.Vector3(), _d = new T.Vector3(), _e = new T.Vector3(), _m = new T.Vector3();
function fire() {
  const g = gun(), w = W[g.id];
  if (g.mag <= 0) { if (g.res > 0) startReload(); else { SND.click(); P.fireCd = 0.25; } return; }
  g.mag--; P.fireCd = 60 / w.rpm; P.sprint = false;
  const moving = Math.hypot(P.vx, P.vz) > 1;
  const spread = lerp(w.spr, w.ads, P.ads) * (moving ? 1.35 : 1) * (P.onGround ? 1 : 2) + P.recoilP * 0.4;
  _o.copy(camera.position);
  const cp = Math.cos(P.pitch);
  const base = new T.Vector3(-Math.sin(P.yaw) * cp, Math.sin(P.pitch), -Math.cos(P.yaw) * cp);
  const rgt = new T.Vector3(Math.cos(P.yaw), 0, -Math.sin(P.yaw));
  const upv = new T.Vector3().crossVectors(rgt, base);
  const acc = new Map();
  // bout du canon dans le monde (pour les traçantes)
  _m.copy(_o).addScaledVector(base, 0.7).addScaledVector(rgt, 0.16 * (1 - P.ads)).addScaledVector(upv, -0.12 + 0.07 * P.ads);
  const pel = w.pel || 1;
  for (let i = 0; i < pel; i++) {
    const a = Math.random() * 6.283, r = Math.sqrt(Math.random()) * spread;
    _d.copy(base).addScaledVector(rgt, Math.cos(a) * r).addScaledVector(upv, Math.sin(a) * r).normalize();
    const res = shootRay(_o, _d, w, acc);
    _e.copy(_o).addScaledVector(_d, res.end);
    if (w.splash) {
      fulgurantFX(_m, _e);
      splash(_e, w);
    } else {
      if (Math.random() < (pel > 1 ? 0.25 : 0.6)) LINES.add(_m, _e, [1, 0.8, 0.45], 0.06);
      if (!res.zombie && res.end < 150) impact(_e, _d);
    }
  }
  for (const [z, e] of acc) damageZombie(z, e.dmg, e.head, 'gun', e.pt);
  // recul, flash, son, vibration
  const rk = w.rec * (1 - P.ads * 0.45);
  P.pitch += rk; P.yaw += rand(-1, 1) * rk * 0.35; P.recoilP = Math.min(0.05, P.recoilP + rk * 0.5);
  VM.kick = Math.min(1, VM.kick + (w.pel ? 1 : w.auto ? 0.4 : 0.75)); VM.kickR = rand(-1, 1);
  VM.flashT = 0.05; muzzleLight.position.copy(_m); muzzleLight.intensity = w.splash ? 25 : 40; if (w.splash) muzzleLight.color.setHex(0x5cf2ff); else muzzleLight.color.setHex(0xffb060);
  vmMuzzle.intensity = 6;
  SND.shot(w.snd);
  rumble(w.pel || w.zoom ? 0.6 : 0.25, w.auto ? 0.4 : 0.5, w.auto ? 60 : 110);
  if (g.mag === 0 && g.res > 0) setTimeout(() => { if (mode === 'play') startReload(); }, 250);
}
function shootRay(o, d, w, acc) {
  const maxT = wallT(o, d, 150);
  const hits = [];
  for (const z of G.zombies) { if (z.dead) continue; const h = zHit(z, o, d); if (h && h.t < maxT) hits.push({ z, t: h.t, head: h.head }); }
  hits.sort((a, b) => a.t - b.t);
  let end = maxT, pen = w.pen, hitAny = false;
  for (const h of hits) {
    if (pen <= 0) break;
    let e = acc.get(h.z); if (!e) { e = { dmg: 0, head: false, pt: new T.Vector3() }; acc.set(h.z, e); }
    let dm = w.dmg * (h.head ? w.head : 1) * (pen < w.pen ? 0.7 : 1);
    if (w.pel) dm *= clamp(1 - (h.t - 7) / 22, 0.15, 1);
    e.dmg += dm; e.head = e.head || h.head; e.pt.copy(o).addScaledVector(d, h.t);
    pen--; hitAny = true; if (pen <= 0) end = h.t;
  }
  return { end, zombie: hitAny && end < maxT };
}
function damageZombie(z, dmg, head, how, pt) {
  if (z.dead) return;
  if (G.insta > 0) dmg = 1e9;
  z.hp -= dmg;
  const n = head ? 16 : 8;
  for (let i = 0; i < n; i++) GORE.emit(pt.x, pt.y, pt.z, rand(-1.6, 1.6), rand(-0.5, 2.5), rand(-1.6, 1.6), rand(0.35, 0.8), rand(0.05, 0.12), 0.03, [0.5, 0.02, 0.02], [0.28, 0.01, 0.01], 1, 9.8, 0.6);
  SND.flesh(head);
  if (z.hp <= 0) {
    z.die(head);
    G.kills++; if (head) G.heads++;
    addPts(how === 'knife' ? 130 : head ? 100 : 60);
    hitmarker(true); rumble(0.3, 0.3, 80);
    maybeDrop(z.x, z.z);
  } else {
    addPts(10); z.hit(); hitmarker(false);
  }
}
function impact(p, d) {
  for (let i = 0; i < 6; i++) FIRE.emit(p.x, p.y, p.z, -d.x * rand(1, 4) + rand(-1.5, 1.5), rand(0.5, 3), -d.z * rand(1, 4) + rand(-1.5, 1.5), rand(0.12, 0.3), 0.05, 0.02, [1, 0.8, 0.4], [1, 0.4, 0.1], 1, 9, 0);
  SMOKE.emit(p.x, p.y, p.z, -d.x * 0.6, 0.4, -d.z * 0.6, 0.9, 0.15, 0.7, [0.35, 0.33, 0.3], [0.25, 0.24, 0.22], 0.55, 0, 1);
}
function fulgurantFX(a, b) {
  const n = 9; let prev = a.clone();
  for (let i = 1; i <= n; i++) {
    const p = a.clone().lerp(b, i / n); if (i < n) p.add(new T.Vector3(rand(-0.25, 0.25), rand(-0.25, 0.25), rand(-0.25, 0.25)));
    LINES.add(prev, p, [0.4, 0.95, 1], 0.14); LINES.add(prev, p, [0.8, 0.5, 1], 0.09); prev = p;
  }
  for (let i = 0; i < 30; i++) FIRE.emit(b.x, b.y, b.z, rand(-4, 4), rand(-1, 4), rand(-4, 4), rand(0.25, 0.6), rand(0.1, 0.3), 0.02, [0.5, 1, 1], [0.6, 0.2, 1], 1, 4, 1);
  FIRE.emit(b.x, b.y, b.z, 0, 0, 0, 0.25, 3.5, 1, [0.4, 0.9, 1], [0.6, 0.3, 1], 1, 0, 0);
}
function splash(p, w) {
  for (const z of G.zombies) {
    if (z.dead) continue;
    const d = Math.hypot(z.x - p.x, z.z - p.z, (z.gy + 0.9 - p.y) * 0.5);
    if (d < w.splash) damageZombie(z, w.sdmg * (1 - d / w.splash * 0.5), false, 'gun', new T.Vector3(z.x, z.gy + 1.1, z.z));
  }
}
function knifeStrike() {
  let best = null, bd = 2.6;
  for (const z of G.zombies) {
    if (z.dead || z.state === 'rise') continue;
    const dx = z.x - P.x, dz2 = z.z - P.z, d = Math.hypot(dx, dz2);
    if (d < bd && (dx * fwd.x + dz2 * fwd.z) / d > 0.55) { bd = d; best = z; }
  }
  if (!best) return;
  if (bd > 1.4) { const k = (bd - 1.1) / bd; P.x += (best.x - P.x) * k; P.z += (best.z - P.z) * k; collide(P, 0.36); }
  rumble(0.7, 0.3, 120);
  damageZombie(best, 150, false, 'knife', new T.Vector3(best.x, best.gy + 1.2, best.z));
}

// ---------------------------------------------------------------- boîte mystère
const BOX_LOCS = [{ x: 14, z: -11.7, ry: 0 }, { x: -9.5, z: 20.6, ry: 0 }, { x: 27, z: 3.5, ry: Math.PI / 2 }];
for (const l of BOX_LOCS) {
  const c = Math.abs(Math.cos(l.ry)), s = Math.abs(Math.sin(l.ry));
  l.c = addCol(l.x - (c * 0.78 + s * 0.4), l.x + (c * 0.78 + s * 0.4), l.z - (s * 0.78 + c * 0.4), l.z + (s * 0.78 + c * 0.4), 0.8);
}
const BOX = { loc: 0, state: 'idle', t: 0, uses: 0, result: null, shown: null, next: 0, group: new T.Group(), lid: new T.Group(), disp: new T.Group(), models: {} };
{
  const glyph = (w) => ctex(w, 128, (g) => {
    g.fillStyle = '#000'; g.fillRect(0, 0, w, 128);
    g.font = 'bold 92px Georgia,serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.shadowColor = '#5ef0ff'; g.shadowBlur = 16; g.fillStyle = '#9ff6ff';
    if (w > 128) { g.fillText('?', w / 2 - 70, 68); g.fillText('?', w / 2 + 70, 68); g.font = 'bold 60px Georgia,serif'; g.fillText('✠', w / 2, 66); } else g.fillText('?', 64, 68);
  });
  const crate = MT.rough_wood;
  const longM = new T.MeshStandardMaterial({ map: crate.d, normalMap: crate.n, color: 0x9a8070, emissiveMap: glyph(256), emissive: 0xffffff, emissiveIntensity: 1.2, roughness: 0.7 });
  const endM = new T.MeshStandardMaterial({ map: crate.d, normalMap: crate.n, color: 0x9a8070, emissiveMap: glyph(128), emissive: 0xffffff, emissiveIntensity: 1.2, roughness: 0.7 });
  const plain = new T.MeshStandardMaterial({ map: crate.d, normalMap: crate.n, color: 0x9a8070, roughness: 0.8 });
  const body = new T.Mesh(new T.BoxGeometry(1.5, 0.7, 0.75), [endM, endM, plain, plain, longM, longM]); body.position.y = 0.35; body.castShadow = body.receiveShadow = true;
  BOX.group.add(body);
  { const iron = new T.MeshStandardMaterial({ color: 0x2a2826, metalness: 0.8, roughness: 0.45 }); for (const x of [-0.74, 0.74]) for (const z of [-0.36, 0.36]) { const p = new T.Mesh(new T.BoxGeometry(0.06, 0.72, 0.06), iron); p.position.set(x, 0.36, z); p.castShadow = true; BOX.group.add(p); } }
  const lidM = new T.Mesh(new T.BoxGeometry(1.54, 0.1, 0.79), plain); lidM.position.set(0, 0.05, 0.395); lidM.castShadow = true;
  BOX.lid.add(lidM); BOX.lid.position.set(0, 0.7, -0.395); BOX.group.add(BOX.lid);
  const inner = new T.Mesh(new T.PlaneGeometry(1.4, 0.65), new T.MeshBasicMaterial({ color: 0x2f7f8c })); inner.rotation.x = -Math.PI / 2; inner.position.y = 0.66; inner.visible = false; BOX.inner = inner; BOX.group.add(inner);
  const beamTex = ctex(32, 256, (g) => { const gr = g.createLinearGradient(0, 0, 0, 256); gr.addColorStop(0, 'rgba(255,255,255,0)'); gr.addColorStop(1, 'rgba(255,255,255,1)'); g.fillStyle = gr; g.fillRect(0, 0, 32, 256); }, { srgb: false });
  BOX.beam = new T.Mesh(new T.CylinderGeometry(0.5, 0.65, 60, 16, 1, true), new T.MeshBasicMaterial({ map: beamTex, color: 0x6fe8ff, transparent: true, opacity: 0.32, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide, fog: false }));
  BOX.beam.position.y = 32.5; BOX.group.add(BOX.beam);
  BOX.light = new T.PointLight(0x7ff0ff, 8, 7, 2); BOX.light.position.y = 1.1; BOX.group.add(BOX.light);
  BOX.group.add(BOX.disp); BOX.disp.position.y = 0.4;
  for (const id of BOX_POOL) { const m = gunInstance(id, false); m.g.scale.setScalar(1.15); m.g.rotation.y = Math.PI / 2; m.g.visible = false; BOX.disp.add(m.g); BOX.models[id] = m.g; }
  // tête de mort (la boîte s'en va)
  const sk = new T.Group(), bone = new T.MeshStandardMaterial({ color: 0xe8e0c8, roughness: 0.6, emissive: 0x401010, emissiveIntensity: 0.5 });
  const cr = new T.Mesh(new T.SphereGeometry(0.17, 16, 12), bone); cr.scale.set(1, 0.95, 1.05); sk.add(cr);
  { const j = new T.Mesh(new T.BoxGeometry(0.2, 0.09, 0.16), bone); j.position.set(0, -0.14, 0.03); sk.add(j); }
  const eyeM = new T.MeshBasicMaterial({ color: 0xff2a10 });
  for (const s of [-1, 1]) { const e = new T.Mesh(new T.SphereGeometry(0.045, 8, 6), eyeM); e.position.set(s * 0.065, -0.02, 0.15); sk.add(e); }
  sk.visible = false; BOX.disp.add(sk); BOX.models.skull = sk;
  scene.add(BOX.group);
}
function placeBox(i) { const l = BOX_LOCS[i]; BOX.loc = i; BOX.group.position.set(l.x, heightAt(l.x, l.z), l.z); BOX.group.rotation.y = l.ry; BOX.group.visible = true; BOX.uses = 0; }
function showDisp(id) { for (const k in BOX.models) BOX.models[k].visible = k === id; BOX.shown = id; }
function boxUse() {
  if (BOX.state === 'idle') {
    if (P.points < 950) { SND.deny(); message('PAS ASSEZ DE POINTS', '#ff6450'); return; }
    addPts(-950); SND.buy(); BOX.uses++;
    const pool = BOX_POOL.filter((id) => !P.guns.some((g) => g.id === id));
    const bag = []; for (const id of pool) { const n = W[id].rare ? 1 : 3; for (let i = 0; i < n; i++) bag.push(id); }
    BOX.result = BOX.uses >= 4 && Math.random() < 0.28 ? 'skull' : pick(bag);
    BOX.state = 'open'; BOX.t = 0; BOX.next = 0; SND.boxTune(4.2);
  } else if (BOX.state === 'offer') {
    takeGun(BOX.result); BOX.state = 'close'; BOX.t = 0; showDisp(null);
  }
}
function takeGun(id) {
  const g = { id, mag: W[id].mag, res: W[id].res };
  if (P.guns.length < 2) { P.guns.push(g); P.cur = P.guns.length - 1; }
  else P.guns[P.cur] = g;
  P.reload = 0; P.swap = 0.45; P.swapTo = -1; SND.buy();
  if (W[id].rare) message(W[id].name.toUpperCase() + ' !', '#9ff6ff');
}
function updateBox(dt) {
  BOX.t += dt;
  const fl = 0.85 + Math.sin(G.time * 13) * 0.1 + Math.random() * 0.05;
  const near = clamp((Math.hypot(camera.position.x - BOX.group.position.x, camera.position.z - BOX.group.position.z) - 2) / 10, 0.06, 1);
  BOX.beam.material.opacity = (BOX.state === 'idle' ? 0.3 : 0.4) * fl * near;
  BOX.light.intensity = (BOX.state === 'idle' ? 6 : 16) * fl;
  let lid = 0;
  if (BOX.state === 'open') {
    lid = ease(BOX.t / 0.5); BOX.inner.visible = true;
    BOX.disp.position.y = lerp(0.4, 1.15, ease(BOX.t / 4.2));
    BOX.disp.rotation.y = Math.sin(G.time * 2) * 0.25;
    if (BOX.t >= BOX.next && BOX.t < 4.2) { let id; do { id = pick(BOX_POOL); } while (id === BOX.shown); showDisp(id); BOX.next = BOX.t + 0.07 + Math.pow(BOX.t / 4.2, 2) * 0.38; }
    if (BOX.t >= 4.2) {
      showDisp(BOX.result);
      if (BOX.result === 'skull') { BOX.state = 'skull'; BOX.t = 0; SND.laugh(); addPts(950); message('LA BOÎTE S\'EN VA…', '#ff6450'); }
      else { BOX.state = 'offer'; BOX.t = 0; }
    }
  } else if (BOX.state === 'offer') {
    lid = 1; BOX.disp.position.y = 1.15 + Math.sin(G.time * 3) * 0.03 - Math.max(0, BOX.t - 7) * 0.25;
    if (BOX.t > 10) { BOX.state = 'close'; BOX.t = 0; showDisp(null); }
  } else if (BOX.state === 'close') {
    lid = 1 - ease(BOX.t / 0.5); if (BOX.t > 0.5) { BOX.state = 'idle'; BOX.inner.visible = false; }
  } else if (BOX.state === 'skull') {
    lid = 1; BOX.disp.position.y = 1.15 + Math.sin(BOX.t * 20) * 0.02;
    if (BOX.t > 1.6) { const k = BOX.t - 1.6; BOX.group.position.y = heightAt(BOX_LOCS[BOX.loc].x, BOX_LOCS[BOX.loc].z) + k * k * 3; BOX.group.rotation.y += dt * k * 3; }
    if (BOX.t > 3.2) { BOX.state = 'away'; BOX.t = 0; BOX.group.visible = false; showDisp(null); BOX.inner.visible = false; }
  } else if (BOX.state === 'away') {
    if (BOX.t > 2) {
      let n; do { n = (Math.random() * BOX_LOCS.length) | 0; } while (n === BOX.loc);
      placeBox(n); BOX.state = 'idle'; BOX.t = 0;
      const l = BOX_LOCS[n]; for (let i = 0; i < 40; i++) FIRE.emit(l.x + rand(-0.8, 0.8), heightAt(l.x, l.z) + rand(0, 1.5), l.z + rand(-0.8, 0.8), rand(-1, 1), rand(0.5, 3), rand(-1, 1), rand(0.4, 1), 0.2, 0.05, [0.5, 1, 1], [0.2, 0.5, 1], 1, 0, 1);
    }
  }
  BOX.lid.rotation.x = -1.95 * lid;
}

// ---------------------------------------------------------------- armes au mur
const WALL = [];
function wallGun(id, cost, x, z, ry) {
  const g = new T.Group(); g.position.set(x, heightAt(x, z) + 1.55, z); g.rotation.y = ry; scene.add(g);
  const board = ctex(512, 256, (c) => {
    c.fillStyle = '#2a1a10'; c.fillRect(0, 0, 512, 256);
    c.strokeStyle = '#120a06'; c.lineWidth = 10; c.strokeRect(5, 5, 502, 246);
    c.font = 'bold 40px Impact,Arial Narrow,sans-serif'; c.textAlign = 'center'; c.fillStyle = '#e8d8a8'; c.fillText(W[id].name.toUpperCase(), 256, 214);
    c.fillStyle = '#ffd84a'; c.font = 'bold 34px Impact,sans-serif'; c.fillText(cost + ' POINTS', 256, 46);
  });
  const p = new T.Mesh(new T.PlaneGeometry(1.7, 0.85), new T.MeshStandardMaterial({ map: board, roughness: 0.8, emissive: 0xffffff, emissiveMap: board, emissiveIntensity: 0.25 })); p.position.z = 0.02; g.add(p);
  const m = gunInstance(id, false); m.g.scale.setScalar(1.25); m.g.rotation.y = Math.PI / 2; m.g.position.set(0, 0.0, 0.09); g.add(m.g);
  const glow = new T.PointLight(0xffd8a0, 2.5, 4, 2); glow.position.set(0, 0.2, 0.8); g.add(glow);
  const ix = x + Math.sin(ry) * 0.9, iz = z + Math.cos(ry) * 0.9;
  WALL.push({ id, cost, x: ix, z: iz });
}
wallGun('thompson', 1200, -9.5, -5.82, 0);
wallGun('trench', 1500, 18.6, -4, -Math.PI / 2);
wallGun('mosin', 200, -10.6, 11.85, Math.PI);

// ---------------------------------------------------------------- bonus qui tombent
const DROP_T = {
  max:   { label: 'MUNITIONS MAX',     txt: 'MUN', col: '#8cff5c' },
  nuke:  { label: 'BOMBE !',           txt: '💥', col: '#ffb04a' },
  x2:    { label: 'POINTS ×2',         txt: '×2', col: '#ffd84a' },
  insta: { label: 'MORT INSTANTANÉE',  txt: '☠', col: '#ff6450' },
};
const dropTex = {};
for (const k in DROP_T) dropTex[k] = ctex(128, 128, (g) => {
  blot(g, 64, 64, 64, 'rgba(120,255,90,.9)', 'rgba(60,200,40,0)');
  g.fillStyle = '#123008'; g.beginPath(); g.arc(64, 64, 40, 0, 7); g.fill();
  g.strokeStyle = '#d8b84a'; g.lineWidth = 5; g.stroke();
  g.fillStyle = '#f4f0d0'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.font = 'bold 34px Impact,Arial,sans-serif'; g.fillText(DROP_T[k].txt, 64, 66);
});
function maybeDrop(x, z) {
  if (G.dropsRound >= 4 || Math.random() > 0.03) return;
  G.dropsRound++;
  const type = pick(['max', 'max', 'nuke', 'x2', 'x2', 'insta']);
  const s = new T.Sprite(new T.SpriteMaterial({ map: dropTex[type], transparent: true, depthWrite: false, fog: false }));
  s.scale.setScalar(0.85); s.position.set(x, heightAt(x, z) + 1, z); scene.add(s);
  G.drops.push({ type, s, t: 0, x, z });
}
function updateDrops(dt) {
  for (let i = G.drops.length - 1; i >= 0; i--) {
    const d = G.drops[i]; d.t += dt;
    d.s.position.y = heightAt(d.x, d.z) + 1 + Math.sin(d.t * 3) * 0.12;
    d.s.material.opacity = d.t > 22 ? (Math.sin(d.t * 18) > 0 ? 1 : 0.15) : 1;
    if (Math.random() < 0.3) FIRE.emit(d.x + rand(-0.3, 0.3), d.s.position.y - 0.4, d.z + rand(-0.3, 0.3), 0, rand(0.3, 1), 0, 0.7, 0.18, 0.05, [0.5, 1, 0.4], [0.2, 0.6, 0.1], 0.8, 0, 0);
    const take = mode === 'play' && Math.hypot(P.x - d.x, P.z - d.z) < 1.4;
    if (take || d.t > 27) {
      scene.remove(d.s); d.s.material.dispose(); G.drops.splice(i, 1);
      if (take) applyDrop(d.type);
    }
  }
  if (G.x2 > 0) G.x2 -= dt; if (G.insta > 0) G.insta -= dt;
}
function applyDrop(type) {
  SND.powerup(); rumble(0.4, 0.4, 200);
  message(DROP_T[type].label, DROP_T[type].col);
  if (type === 'max') for (const g of P.guns) g.res = W[g.id].res;
  if (type === 'x2') G.x2 = 30;
  if (type === 'insta') G.insta = 30;
  if (type === 'nuke') {
    SND.explode(); H.flash.style.transition = 'none'; H.flash.style.opacity = 1; requestAnimationFrame(() => { H.flash.style.transition = 'opacity 1.4s'; H.flash.style.opacity = 0; });
    for (const z of G.zombies) if (!z.dead) { z.die(false); G.kills++; }
    addPts(400);
  }
}

// ---------------------------------------------------------------- interactions
function nearInteract() {
  const k = KEYS[lastDev === 'pad' ? 'pad' : 'kb'].use;
  if (BOX.group.visible && (BOX.state === 'idle' || BOX.state === 'offer')) {
    const bx = BOX.group.position.x, bz = BOX.group.position.z;
    if (Math.hypot(P.x - bx, P.z - bz) < 2.1) {
      if (BOX.state === 'idle') return { text: () => `${k} Boîte mystère <em>[950]</em>` + (P.points < 950 ? ' <span class="no">· pas assez</span>' : ''), use: boxUse };
      return { text: () => `${k} Prendre : <em>${W[BOX.result].name}</em>`, use: boxUse };
    }
  }
  for (const w of WALL) {
    if (Math.hypot(P.x - w.x, P.z - w.z) < 1.7) {
      const own = P.guns.find((g) => g.id === w.id), cost = own ? Math.round(w.cost / 2) : w.cost;
      return {
        text: () => own ? `${k} Munitions ${W[w.id].name} <em>[${cost}]</em>` : `${k} Acheter ${W[w.id].name} <em>[${cost}]</em>`,
        use: () => {
          if (P.points < cost) { SND.deny(); message('PAS ASSEZ DE POINTS', '#ff6450'); return; }
          if (own) { if (own.res >= W[w.id].res && own.mag >= W[w.id].mag) return; addPts(-cost); own.res = W[w.id].res; SND.buy(); }
          else { addPts(-cost); takeGun(w.id); }
        },
      };
    }
  }
  return null;
}

// ---------------------------------------------------------------- manches
function startRound() {
  G.round++; G.toSpawn = zCount(G.round); G.dropsRound = 0; G.between = false; G.spawnT = 1;
  setRoundText(G.round); H.round.classList.add('flash'); setTimeout(() => H.round.classList.remove('flash'), 1400);
  SND.roundStart();
}
function updateRounds(dt) {
  if (mode !== 'play') return;
  if (G.between) { G.interT -= dt; if (G.interT <= 0) startRound(); return; }
  const alive = G.zombies.reduce((n, z) => n + (z.dead ? 0 : 1), 0);
  if (G.toSpawn > 0) {
    G.spawnT -= dt;
    if (G.spawnT <= 0 && alive < 24) { spawnZombie(G.round); G.toSpawn--; G.spawnT = Math.max(0.45, 2.1 - G.round * 0.13) * rand(0.6, 1.3); }
  } else if (alive === 0) {
    G.between = true; G.interT = 9; SND.roundEnd();
    H.round.classList.add('flash'); setTimeout(() => H.round.classList.remove('flash'), 900);
  }
}

// ---------------------------------------------------------------- feux et ambiance
let fireLevel = 0, fogAcc = 0;
function updateFires(dt) {
  fireLevel = 0;
  for (const f of FIRES) {
    f.acc += dt * f.rate;
    while (f.acc >= 1) {
      f.acc -= 1;
      const a = Math.random() * 6.28, r = Math.random() * f.r;
      FIRE.emit(f.x + Math.cos(a) * r, f.y + rand(0, 0.2), f.z + Math.sin(a) * r, rand(-0.25, 0.25), rand(1.2, 2.6) * f.s, rand(-0.25, 0.25), rand(0.45, 0.95), rand(0.38, 0.7) * f.s, rand(0.1, 0.22) * f.s, [0.95, rand(0.42, 0.6), 0.12], [0.7, 0.1, 0.02], rand(0.3, 0.5), -1.2, 1);
      if (Math.random() < 0.09) SMOKE.emit(f.x, f.y + 1.6 * f.s, f.z, rand(-0.2, 0.2) + 0.35, rand(1, 1.8), rand(-0.2, 0.2) + 0.15, rand(3.5, 6), 1 * f.s, 4.5 * f.s, [0.07, 0.06, 0.06], [0.13, 0.12, 0.12], 0.55, -0.1, 0.2);
      if (Math.random() < 0.04) FIRE.emit(f.x, f.y + 0.5, f.z, rand(-1, 1), rand(2, 5), rand(-1, 1), rand(1, 2.2), 0.05, 0.03, [1, 0.6, 0.2], [1, 0.2, 0.05], 1, -0.5, 0.3);
    }
    if (f.light) { f.ph += dt; f.light.intensity = f.base * (0.72 + 0.16 * Math.sin(f.ph * 9.1) + 0.12 * Math.sin(f.ph * 23.7) + Math.random() * 0.12); }
    const d = Math.hypot(camera.position.x - f.x, camera.position.z - f.z);
    fireLevel = Math.max(fireLevel, clamp(1 - d / 13, 0, 1));
  }
  for (const s of LANTERNS) { s.ph += dt; s.l.intensity = s.base * (0.85 + 0.1 * Math.sin(s.ph * 7.3) + Math.random() * 0.08); }
  // brume au ras du sol autour du joueur
  fogAcc += dt * 7;
  while (fogAcc >= 1) { fogAcc -= 1; const a = Math.random() * 6.283, r = rand(6, 38), x = camera.position.x + Math.cos(a) * r, z = camera.position.z + Math.sin(a) * r; SMOKE.emit(x, heightAt(x, z) + rand(0.2, 0.9), z, rand(-0.25, 0.25) + 0.2, rand(-0.02, 0.05), rand(-0.25, 0.25), rand(8, 13), rand(5, 7), rand(9, 13), [0.3, 0.36, 0.46], [0.24, 0.28, 0.36], rand(0.07, 0.13), 0, 0); }
  WIND.value += dt;
  SND.fire(fireLevel);
}

// ---------------------------------------------------------------- caméra et arme en main
function updateCamera(dt) {
  const bobY = Math.abs(Math.sin(P.bob)) * 0.045 * (P.onGround ? 1 : 0), bobX = Math.cos(P.bob) * 0.025;
  P.shake = Math.max(0, P.shake - dt);
  const sh = P.shake * 0.12;
  P.recoilP = Math.max(0, P.recoilP - dt * 0.1);
  camera.position.set(P.x + right.x * bobX * 0.3 + rand(-sh, sh), 1.62 + P.y + bobY * 0.4 + rand(-sh, sh), P.z + right.z * bobX * 0.3);
  const roll = -VM.swayV.x * 0.02 + (P.vx * right.x + P.vz * right.z) * -0.004;
  if (mode === 'dead') { const k = ease(P.deadT / 1.5); camera.position.y = lerp(P.y + 1.62, P.y + 0.35, k); camera.rotation.set(P.pitch + k * 0.6, P.yaw, k * 0.9); }
  else camera.rotation.set(P.pitch, P.yaw, roll);
  const w = W[gun().id];
  const fov = 75 - P.ads * (w.zoom ? 38 : 16);
  if (Math.abs(camera.fov - fov) > 0.01) { camera.fov = fov; camera.updateProjectionMatrix(); }
  // ombre de la lune qui suit le joueur
  moon.position.set(P.x + MOON_DIR.x * 120, P.y + MOON_DIR.y * 120, P.z + MOON_DIR.z * 120); moon.target.position.set(P.x, P.y, P.z); moon.target.updateMatrixWorld();
  SKY.position.copy(camera.position);
  // arme : balancement quand on tourne la tête (inertie), respiration, recul
  const id = gun().id, m = vmModel(id);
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
  if (P.knife > 0) { y -= 0.25; }
  VM.root.position.set(damp(VM.root.position.x, x, 25, dt), damp(VM.root.position.y, y, 25, dt), damp(VM.root.position.z, z, 25, dt));
  VM.root.rotation.set(rx, ry, rz);
  vmCam.fov = 58 - P.ads * (w.zoom ? 8 : 6); vmCam.updateProjectionMatrix();
  // couteau
  knifeG.visible = P.knife > 0;
  if (P.knife > 0) { const k = 1 - P.knife / 0.5, s = Math.sin(k * Math.PI); knifeG.position.set(0.14 - s * 0.12, -0.14 + s * 0.05, -0.28 - s * 0.22); knifeG.rotation.set(-0.3 + s * 0.3, 0.4 - s * 0.6, -0.5 + s * 0.8); }
  // flash
  VM.flashT -= dt;
  const on = VM.flashT > 0;
  m.fl.visible = on; m.fl2.visible = on && !w.splash;
  if (on) { m.fl.rotation.z = Math.random() * 6.28; m.fl.scale.setScalar(rand(0.8, 1.4) * (w.pel ? 1.5 : 1)); m.fl.material.color.setHex(w.splash ? 0x7ff6ff : 0xffd0a0); }
  muzzleLight.intensity = Math.max(0, muzzleLight.intensity - dt * 900);
  vmMuzzle.intensity = Math.max(0, vmMuzzle.intensity - dt * 120);
  vmFire.intensity = fireLevel * 1.5;
  vmRim.intensity = fireLevel * 1.2;
}

// ---------------------------------------------------------------- HUD
function updateHUD(dt) {
  const g = gun(), w = W[g.id];
  setText(H.pts, 'pts', String(P.points));
  setText(H.wname, 'wn', w.name);
  setText(H.mag, 'mag', String(g.mag)); H.mag.classList.toggle('low', g.mag <= Math.ceil(w.mag * 0.25));
  setText(H.res, 'res', '/ ' + g.res);
  const moving = Math.hypot(P.vx, P.vz) > 1;
  const spread = lerp(w.spr, w.ads, P.ads) * (moving ? 1.35 : 1) + P.recoilP * 0.4;
  H.cross.style.setProperty('--s', (4 + spread * 650) + 'px');
  H.cross.style.opacity = P.ads > 0.5 || P.sprinting || P.reload > 0 ? 0 : 1;
  hitT -= dt; H.hit.style.opacity = hitT > 0 ? 1 : 0;
  H.dmg.style.opacity = clamp((100 - P.hp) / 75, 0, 1) * (mode === 'dead' ? 1.4 : 1);
  H.hpbar.style.opacity = P.hp < 99 ? 1 : 0; H.hpbar.firstChild.style.width = P.hp + '%';
  const pu = []; if (G.x2 > 0) pu.push(`<div>POINTS ×2 · ${Math.ceil(G.x2)}</div>`); if (G.insta > 0) pu.push(`<div>MORT INSTANTANÉE · ${Math.ceil(G.insta)}</div>`);
  setHTML(H.pups, 'pu', pu.join(''));
  let tip = '';
  if (G.round <= 1 && G.time < 25) tip = 'Tue les zombies pour gagner des points · la boîte mystère brille en bleu';
  if (G.between && G.round > 0) tip = 'Manche suivante dans ' + Math.ceil(G.interT) + ' s';
  setText(H.tip, 'tip', tip);
}

// ---------------------------------------------------------------- modes de jeu
function clearWorld() {
  for (const z of G.zombies) scene.remove(z.root);
  for (const d of G.drops) scene.remove(d.s);
  G.zombies.length = 0; G.drops.length = 0;
}
function newGame() {
  clearWorld(); resetPlayer();
  Object.assign(G, { round: 0, toSpawn: 0, between: true, interT: 2.2, spawnT: 1, kills: 0, heads: 0, dropsRound: 0, x2: 0, insta: 0, time: 0 });
  P.alive = true; placeBox(0); BOX.state = 'idle'; BOX.t = 0; showDisp(null); BOX.lid.rotation.x = 0; BOX.inner.visible = false; BOX.group.position.y = 0;
  TGT.x = P.x; TGT.z = P.z; navCell = -2; setRoundText(0);
}
function startGame() {
  SND.init();
  newGame(); mode = 'play'; timeScale = 1;
  H.title.classList.add('hide'); H.over.classList.add('hide'); H.pause.classList.add('hide'); H.hud.classList.remove('hide');
  if (lastDev === 'kb') lockPointer();
}
function pauseGame() { if (mode !== 'play') return; mode = 'pause'; H.pause.classList.remove('hide'); paintSettings(); if (document.pointerLockElement) document.exitPointerLock(); }
function resumeGame() { mode = 'play'; H.pause.classList.add('hide'); if (lastDev === 'kb') lockPointer(); }
function die() {
  P.alive = false; mode = 'dead'; P.deadT = 0; timeScale = 0.4; SND.hurt(); rumble(1, 1, 700);
  setHTML(H.prompt, 'prompt', '');
}
function showOver() {
  mode = 'over'; timeScale = 1;
  $('oRound').textContent = `Tu as tenu ${Math.max(0, G.round - (G.between ? 0 : 1))} manche${G.round > 2 ? 's' : ''} complète${G.round > 2 ? 's' : ''} · arrivé à la manche ${G.round}`;
  $('oStats').textContent = `${G.kills} zombies tués · ${G.heads} tirs à la tête · ${P.points} points`;
  H.over.classList.remove('hide');
  if (document.pointerLockElement) document.exitPointerLock();
}
H.title.addEventListener('click', () => { lastDev = 'kb'; startGame(); });
$('bAgain').addEventListener('click', () => { lastDev = 'kb'; startGame(); });
$('bResume').addEventListener('click', () => { lastDev = 'kb'; resumeGame(); });
$('bRestart').addEventListener('click', () => { lastDev = 'kb'; startGame(); });
function paintSettings() {
  $('sPad').value = settings.sensPad; $('vPad').textContent = (+settings.sensPad).toFixed(2);
  $('sMouse').value = settings.sensMouse; $('vMouse').textContent = (+settings.sensMouse).toFixed(2);
  $('sVol').value = settings.vol; $('vVol').textContent = Math.round(settings.vol * 100) + '%';
  $('sInv').checked = !!settings.invert;
  $('vQ').textContent = QL().name; $('sAuto').checked = !!settings.auto;
}
$('bQ').addEventListener('click', () => { settings.q = (settings.q + 1) % 3; saveSettings(); applyQuality(); paintSettings(); });
$('sAuto').addEventListener('change', (e) => { settings.auto = e.target.checked; if (!settings.auto) { rScale = QL().scale; resize(); } saveSettings(); });
for (const [id, key] of [['sPad', 'sensPad'], ['sMouse', 'sensMouse'], ['sVol', 'vol']]) $(id).addEventListener('input', (e) => { settings[key] = +e.target.value; if (key === 'vol') SND.vol(settings.vol); saveSettings(); paintSettings(); });
$('sInv').addEventListener('change', (e) => { settings.invert = e.target.checked; saveSettings(); });

// écran titre : la caméra tourne au-dessus du carrefour, des zombies errent
let attractA = 0;
function attract(dt) {
  attractA += dt * 0.05;
  TGT.x = Math.cos(attractA * 3) * 6; TGT.z = 4 + Math.sin(attractA * 3) * 6;
  const cx = Math.cos(attractA) * 16 + 2, cz = Math.sin(attractA) * 12 + 14;
  camera.position.set(cx, heightAt(cx, cz) + 3.2 + Math.sin(attractA * 1.4) * 0.6, cz);
  camera.lookAt(2, 2.5, -6);
  if (Math.abs(camera.fov - 62) > 0.01) { camera.fov = 62; camera.updateProjectionMatrix(); }
  moon.position.copy(MOON_DIR).multiplyScalar(120); moon.target.position.set(0, 0, 0); moon.target.updateMatrixWorld();
  SKY.position.copy(camera.position);
  if (G.zombies.filter((z) => !z.dead).length < 10 && Math.random() < dt * 2) spawnZombie(3);
}

// ---------------------------------------------------------------- boucle
buildNav();
const clock = { last: performance.now(), fps: 0, n: 0, acc: 0 };
function resize() {
  const w = innerWidth, h = innerHeight;
  PR = BASE_PR * rScale;
  renderer.setPixelRatio(PR); renderer.setSize(w, h, false); composer.setPixelRatio(PR); composer.setSize(w, h);
  bloom.resolution.set(w * PR / 2, h * PR / 2);
  camera.aspect = vmCam.aspect = w / h; camera.updateProjectionMatrix(); vmCam.updateProjectionMatrix();
}
addEventListener('resize', resize);
function applyQuality(first) {
  const q = QL();
  if (Q.has('lowgrass')) q.grass = Math.min(q.grass, 5000);
  if (GRASS.im) GRASS.im.count = Math.min(GRASS.n, q.grass);
  for (const [fm, k] of GRASS.ferns) fm.count = Math.min(k, q.fern);
  bloom.enabled = q.bloom && !Q.has('nobloom');
  if (!first) {
    rScale = q.scale;
    if (moon.shadow.mapSize.x !== q.shadow) { moon.shadow.mapSize.set(q.shadow, q.shadow); if (moon.shadow.map) { moon.shadow.map.dispose(); moon.shadow.map = null; } }
    const st = q.soft ? T.PCFSoftShadowMap : T.PCFShadowMap;
    const fs = q.fireShadow && FIRE_SH.l;
    if (renderer.shadowMap.type !== st || (FIRE_SH.l && FIRE_SH.l.castShadow !== !!fs)) {
      renderer.shadowMap.type = st; if (FIRE_SH.l) FIRE_SH.l.castShadow = !!fs;
      scene.traverse((o) => { if (o.material) for (const m of [].concat(o.material)) m.needsUpdate = true; });
    }
    const ms = Q.has('nomsaa') ? 0 : q.msaa;
    for (const t of [composer.renderTarget1, composer.renderTarget2]) if (t.samples !== ms) { t.samples = ms; t.dispose(); }
  }
  resize();
}
applyQuality(true);
// définition automatique : moins de 40 images/s → l'image est calculée un peu plus petite
const AUTO = { t: 0, n: 0, cool: 4 };
const SHF = { n: 0 }; renderer.shadowMap.autoUpdate = false;
function autoScale(raw) {
  if (!settings.auto || mode !== 'play') { AUTO.t = AUTO.n = 0; return; }
  AUTO.t += raw; AUTO.n++; AUTO.cool -= raw;
  if (AUTO.t < 1.5) return;
  const fps = AUTO.n / AUTO.t; AUTO.t = AUTO.n = 0;
  if (AUTO.cool > 0) return;
  const q = QL();
  if (fps < 40 && rScale > 0.45) { rScale = Math.max(0.45, rScale - (fps < 25 ? 0.15 : 0.08)); resize(); AUTO.cool = 1.5; }
  else if (fps > 58 && rScale < q.max) { rScale = Math.min(q.max, rScale + 0.05); resize(); AUTO.cool = 3; }
}
function frame(now) {
  requestAnimationFrame(frame);
  const realDt = (now - clock.last) / 1000, raw = Math.min(0.05, realDt); clock.last = now;
  autoScale(Math.min(realDt, 0.5));
  clock.acc += realDt; clock.n++; if (clock.acc > 0.5) { clock.fps = Math.round(clock.n / clock.acc); clock.n = 0; clock.acc = 0; }
  pollInput();
  // menus à la manette
  if (mode === 'title' && I.aP) startGame();
  else if (mode === 'over' && I.aP) startGame();
  else if (mode === 'pause') {
    if (I.aP || I.bP || I.pauseP) resumeGame();
    else if (I.yP) startGame();
    else if (I.up || I.down) { settings.q = clamp(settings.q + (I.up ? 1 : -1), 0, 2); saveSettings(); applyQuality(); paintSettings(); }
    else if (I.left || I.right) { settings.sensPad = clamp(+settings.sensPad + (I.right ? 0.1 : -0.1), 0.3, 2.5); saveSettings(); paintSettings(); }
  } else if (mode === 'play' && I.pauseP) pauseGame();
  const dt = raw * timeScale;
  if (mode === 'play' || mode === 'dead') {
    G.time += dt;
    if (mode === 'play') updatePlayer(dt);
    else { P.deadT += raw; if (P.deadT > 2.6) showOver(); }
    TGT.x = P.x; TGT.z = P.z;
  } else if (mode === 'title') {
    G.time += raw;
    attract(raw);
  } else if (mode === 'view') G.time += raw;
  if (mode !== 'pause' && mode !== 'over') {
    const c = cellOf(TGT.x, TGT.z);
    if (c !== navCell) { navCell = c; flow(TGT.x, TGT.z); }
    updateRounds(dt);
    for (let i = 0; i < G.zombies.length; i++) {
      const a = G.zombies[i]; if (a.dead || a.state === 'rise') continue;
      for (let j = i + 1; j < G.zombies.length; j++) {
        const b = G.zombies[j]; if (b.dead || b.state === 'rise') continue;
        const dx = a.x - b.x, dz2 = a.z - b.z, d2 = dx * dx + dz2 * dz2;
        if (d2 < 0.5 && d2 > 1e-6) { const d = Math.sqrt(d2), k = (0.71 - d) * 0.5 / d; a.x += dx * k; a.z += dz2 * k; b.x -= dx * k; b.z -= dz2 * k; }
      }
    }
    for (const z of G.zombies) z.update(dt);
    for (let i = G.zombies.length - 1; i >= 0; i--) if (G.zombies[i].gone) G.zombies.splice(i, 1);
    updateBox(dt); updateDrops(dt); updateFires(dt);
    FIRE.update(dt); SMOKE.update(dt); GORE.update(dt); LINES.update(dt);
    for (let i = DECALS.length - 1; i >= 0; i--) { const d = DECALS[i]; d.t += dt; if (d.t > d.life - 3) d.m.material.opacity = clamp((d.life - d.t) / 3, 0, 1); if (d.t > d.life) { scene.remove(d.m); d.m.material.dispose(); DECALS.splice(i, 1); } }
  }
  if (mode === 'play' || mode === 'dead' || mode === 'pause' || mode === 'over') { updateCamera(mode === 'pause' || mode === 'over' ? 0 : dt); updateHUD(raw); }
  const sc = innerHeight * PR / (2 * Math.tan(camera.fov * Math.PI / 360));
  FIRE.mat.uniforms.scale.value = SMOKE.mat.uniforms.scale.value = GORE.mat.uniforms.scale.value = sc;
  passVM.enabled = mode === 'play' || mode === 'dead' || mode === 'pause';
  GRADE.uniforms.time.value = now / 1000;
  GRADE.uniforms.hurt.value = mode === 'title' ? 0 : clamp((100 - P.hp) / 80, 0, 1);
  GRADE.uniforms.vig.value = mode === 'title' ? 1.2 : 1 + P.ads * 0.25;
  passGrade.uniforms.time.value = GRADE.uniforms.time.value; passGrade.uniforms.hurt.value = GRADE.uniforms.hurt.value; passGrade.uniforms.vig.value = GRADE.uniforms.vig.value;
  SHF.n++; renderer.shadowMap.needsUpdate = SHF.n % (settings.q === 0 ? 3 : settings.q === 1 ? 2 : 1) === 0;
  if (NOPOST) { renderer.autoClear = true; renderer.render(scene, camera); if (passVM.enabled) { renderer.autoClear = false; renderer.clearDepth(); renderer.render(vmScene, vmCam); } }
  else composer.render(raw);
  renderer.shadowMap.needsUpdate = false;
  if (DEBUG) setText(H.fps, 'fps', clock.fps + ' i/s · ' + QL().name + ' ' + Math.round(rScale * 100) + '% · ' + G.zombies.length + ' z · ' + renderer.info.render.calls + ' dessins');
}
placeBox(0);
H.load.classList.add('hide');
requestAnimationFrame(frame);

if (DEBUG) window.__z = { view: (x, y, z, lx, ly, lz) => { mode = 'view'; H.title.classList.add('hide'); camera.position.set(x, y, z); camera.lookAt(lx, ly, lz); SKY.position.copy(camera.position); moon.position.set(x + MOON_DIR.x * 120, MOON_DIR.y * 120, z + MOON_DIR.z * 120); moon.target.position.set(x, 0, z); moon.target.updateMatrixWorld(); }, T, L, scene, camera, renderer, heightAt, P, G, W, BOX, VM, I, get mode() { return mode; }, startGame, pauseGame, takeGun, addPts, spawnZombie, setRound: (r) => { G.round = r - 1; G.between = true; G.interT = 0.1; }, boxUse };
})();
