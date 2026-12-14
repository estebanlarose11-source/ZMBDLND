// Rendu : moteur Three.js, scène du monde + scène de l'arme en main, effets d'image et qualité graphique.
import * as T from 'three';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { ShaderPass } from 'three/examples/jsm/postprocessing/ShaderPass.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { $, Q } from './util.js';
import { settings } from './settings.js';

export const canvas = $('c');
export const renderer = new T.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance', stencil: false });

// 0 = basse (PC portable sans carte graphique), 1 = moyenne, 2 = haute.
// La définition (scale) baisse toute seule si les images/s tombent (autoScale).
export const QUAL = [
  { name: 'BASSE',   scale: 0.7,  max: 0.85, msaa: 0, bloom: false, flashShadow: false, shadow: 512 },
  { name: 'MOYENNE', scale: 0.85, max: 1,    msaa: 0, bloom: true,  flashShadow: false, shadow: 1024 },
  { name: 'HAUTE',   scale: 1,    max: 1,    msaa: 4, bloom: true,  flashShadow: true,  shadow: 1024 },
];
export const QL = () => QUAL[settings.q];
const BASE_PR = Math.min(window.devicePixelRatio || 1, Q.has('hd') ? 2 : 1.25);
export const view = { rScale: QL().scale, PR: BASE_PR * QL().scale };

renderer.setPixelRatio(view.PR);
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = T.PCFShadowMap;
renderer.toneMapping = T.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.1;
export const BASE_EXPOSURE = 1.45;   // × la luminosité réglée par le joueur
renderer.info.autoReset = false;   // compté sur toute l'image (plusieurs passes)
renderer.outputColorSpace = T.SRGBColorSpace;

export const FOG = new T.Color(0x161b22);
export const scene = new T.Scene();
scene.background = FOG.clone();
scene.fog = new T.FogExp2(FOG.getHex(), 0.02);
export const camera = new T.PerspectiveCamera(75, 1, 0.05, 220);
camera.rotation.order = 'YXZ';
scene.add(camera);

// reflets discrets sur le métal (pièce neutre calculée une fois)
{
  const pm = new T.PMREMGenerator(renderer);
  const env = pm.fromScene(new RoomEnvironment(), 0.04).texture; pm.dispose();
  scene.environment = env;
}

// arme en main : sa propre scène, dessinée par-dessus (elle ne rentre jamais dans les murs)
export const vmScene = new T.Scene();
export const vmCam = new T.PerspectiveCamera(54, 1, 0.01, 10);
vmScene.environment = scene.environment;
vmScene.add(new T.HemisphereLight(0x9aa8c0, 0x201a16, 0.45));
export const vmKey = new T.DirectionalLight(0xdfe8ff, 1.4); vmKey.position.set(-0.6, 1, 0.5); vmScene.add(vmKey);
export const vmRim = new T.DirectionalLight(0xff4030, 0); vmRim.position.set(0.8, 0.2, -1); vmScene.add(vmRim);
export const vmMuzzle = new T.PointLight(0xffa850, 0, 2.5, 1.2); vmMuzzle.position.set(0.05, -0.02, -0.9); vmScene.add(vmMuzzle);

// effets d'image : lumières qui bavent, vignette, grain, aberration quand on est blessé
const rt = new T.WebGLRenderTarget(4, 4, { type: Q.has('rt8') ? T.UnsignedByteType : T.HalfFloatType, samples: Q.has('nomsaa') ? 0 : QL().msaa });
export const composer = new EffectComposer(renderer, rt);
const passScene = new RenderPass(scene, camera);
export const passVM = new RenderPass(vmScene, vmCam); passVM.clear = false; passVM.clearDepth = true;
export const bloom = new UnrealBloomPass(new T.Vector2(256, 256), 0.5, 0.45, 0.85);
export const GRADE = new ShaderPass({
  uniforms: { tDiffuse: { value: null }, time: { value: 0 }, hurt: { value: 0 }, vig: { value: 1 }, sat: { value: 0.95 }, alarm: { value: 0 } },
  vertexShader: 'varying vec2 vUv; void main(){ vUv=uv; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.0); }',
  fragmentShader: `uniform sampler2D tDiffuse; uniform float time, hurt, vig, sat, alarm; varying vec2 vUv;
  float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233))) * 43758.5453); }
  void main(){
    vec2 d = vUv - 0.5; float r2 = dot(d, d);
    float ca = 0.0015 + hurt * 0.004;
    vec3 c = vec3(texture2D(tDiffuse, vUv - d * ca).r, texture2D(tDiffuse, vUv).g, texture2D(tDiffuse, vUv + d * ca).b);
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c = mix(vec3(l), c, sat);
    c *= mix(vec3(0.9, 1.0, 1.08), vec3(1.04, 1.0, 0.94), smoothstep(0.05, 0.6, l));   // ombres froides, lumières un peu chaudes
    c = mix(c, c * vec3(1.5, 0.35, 0.3), hurt * smoothstep(0.08, 0.35, r2));
    c += vec3(0.08, 0.0, 0.0) * alarm * smoothstep(0.1, 0.5, r2);
    c *= 1.0 - vig * smoothstep(0.2, 0.7, r2) * 0.4;
    gl_FragColor = vec4(c, 1.0);
  }`,
});
composer.addPass(passScene); composer.addPass(passVM); composer.addPass(bloom); composer.addPass(GRADE); composer.addPass(new OutputPass());

export function resize() {
  const w = innerWidth, h = innerHeight;
  view.PR = BASE_PR * view.rScale;
  renderer.setPixelRatio(view.PR); renderer.setSize(w, h, false); composer.setPixelRatio(view.PR); composer.setSize(w, h);
  bloom.resolution.set(w * view.PR / 2, h * view.PR / 2);
  camera.aspect = vmCam.aspect = w / h; camera.updateProjectionMatrix(); vmCam.updateProjectionMatrix();
}
addEventListener('resize', resize);

/** Lampe torche : ombre seulement en qualité haute (c'est ce qui coûte le plus). */
export const shadowCasters = [];
export function applyQuality(first) {
  const q = QL();
  bloom.enabled = q.bloom && !Q.has('nobloom');
  if (!first) view.rScale = q.scale;
  for (const l of shadowCasters) {
    if (l.castShadow !== q.flashShadow) { l.castShadow = q.flashShadow; scene.traverse((o) => { if (o.material) for (const m of [].concat(o.material)) m.needsUpdate = true; }); }
    if (l.shadow.mapSize.x !== q.shadow) { l.shadow.mapSize.set(q.shadow, q.shadow); if (l.shadow.map) { l.shadow.map.dispose(); l.shadow.map = null; } }
  }
  const ms = Q.has('nomsaa') ? 0 : q.msaa;
  for (const t of [composer.renderTarget1, composer.renderTarget2]) if (t.samples !== ms) { t.samples = ms; t.dispose(); }
  resize();
}

// définition automatique : moins de 40 images/s → l'image est calculée un peu plus petite
const AUTO = { t: 0, n: 0, cool: 4 };
export function autoScale(raw, playing) {
  if (!settings.auto || !playing) { AUTO.t = AUTO.n = 0; return; }
  AUTO.t += raw; AUTO.n++; AUTO.cool -= raw;
  if (AUTO.t < 1.5) return;
  const fps = AUTO.n / AUTO.t; AUTO.t = AUTO.n = 0;
  if (AUTO.cool > 0) return;
  const q = QL();
  if (fps < 40 && view.rScale > 0.45) { view.rScale = Math.max(0.45, view.rScale - (fps < 25 ? 0.15 : 0.08)); resize(); AUTO.cool = 1.5; }
  else if (fps > 58 && view.rScale < q.max) { view.rScale = Math.min(q.max, view.rScale + 0.05); resize(); AUTO.cool = 3; }
}

export function render(dt, withVM) {
  renderer.info.reset();
  passVM.enabled = withVM;
  if (Q.has('nopost')) {
    renderer.autoClear = true; renderer.render(scene, camera);
    if (withVM) { renderer.autoClear = false; renderer.clearDepth(); renderer.render(vmScene, vmCam); }
  } else composer.render(dt);
}
