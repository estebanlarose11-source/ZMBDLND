
// ---------------------------------------------------------------- rendu
const canvas = $('c');
const renderer = new T.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance', stencil: false });
const PR = Math.min(window.devicePixelRatio || 1, Q.has('hd') ? 2 : 1.25);
renderer.setPixelRatio(PR);
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = T.PCFSoftShadowMap;
renderer.toneMapping = T.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.05;
renderer.outputColorSpace = T.SRGBColorSpace;

const FOG = new T.Color(0x0c1119);
const scene = new T.Scene();
scene.fog = new T.FogExp2(FOG.getHex(), 0.021);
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
const rt = new T.WebGLRenderTarget(4, 4, { type: T.HalfFloatType, samples: Q.has('nomsaa') ? 0 : 4 });
const composer = new EffectComposer(renderer, rt);
const passScene = new RenderPass(scene, camera);
const passVM = new RenderPass(vmScene, vmCam); passVM.clear = false; passVM.clearDepth = true;
const bloom = new UnrealBloomPass(new T.Vector2(256, 256), 0.55, 0.55, 0.82);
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
  jobs.push(tex('needles', null, { srgb: true }), tex('zombie_civil', 'col'), tex('zombie_soldier', 'col'), tex('zombie_worker', 'col'), tex('zombie_civil', 'arm'), tex('zombie_soldier', 'arm'), tex('zombie_worker', 'arm'));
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
  scene.environment = env; vmScene.environment = env;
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
const hemi = new T.HemisphereLight(0x5a6c96, 0x1c1610, 0.32); scene.add(hemi);
const ENV_K = 0.6;
function envK(o, k = ENV_K) { o.traverse((m) => { if (m.material) for (const x of [].concat(m.material)) if ('envMapIntensity' in x) x.envMapIntensity = k; }); }
const moon = new T.DirectionalLight(0xa8bcff, 1.35);
moon.castShadow = true;
moon.shadow.mapSize.set(2048, 2048);
Object.assign(moon.shadow.camera, { left: -42, right: 42, top: 42, bottom: -42, near: 1, far: 220 });
moon.shadow.bias = -0.0003; moon.shadow.normalBias = 0.035; moon.shadow.radius = 2.5;
scene.add(moon, moon.target);
const muzzleLight = new T.PointLight(0xffa850, 0, 16, 2); scene.add(muzzleLight);
