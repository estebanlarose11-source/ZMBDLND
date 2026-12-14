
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
  h += sstep(RB - 2, 80, r) * (9 + fbm(x * 0.018 + 3, z * 0.018) * 10) + sstep(70, 120, r) * 14;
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
    const mud = mudMask(x, z), rock = sstep(0.82, 0.62, nor.getY(i));
    const forest = clamp(sstep(RB - 12, RB, r) + (fbm(x * 0.09 + 30, z * 0.09) * 0.5 + 0.15) * 0.8 + padMask(x, z) * 0.25, 0, 1);
    let w0 = (1 - forest), w1 = forest, w2 = mud, w3 = rock;
    w0 *= 1 - mud; w1 *= 1 - mud; w0 *= 1 - rock; w1 *= 1 - rock; w2 *= 1 - rock;
    const s = w0 + w1 + w2 + w3 || 1;
    sp.set([w0 / s, w1 / s, w2 / s, w3 / s], i * 4);
  }
  g.setAttribute('splat', new T.BufferAttribute(sp, 4));
  const m = new T.MeshStandardMaterial({ map: MT.leafy_grass.d, normalMap: MT.leafy_grass.n, roughness: 0.95, metalness: 0, normalScale: new T.Vector2(1.2, 1.2) });
  m.onBeforeCompile = (sh) => {
    Object.assign(sh.uniforms, { t0: { value: MT.leafy_grass.d }, t1: { value: MT.forest_ground_04.d }, t2: { value: MT.muddy_tracks.d }, t3: { value: MT.rock_face.d },
      n0: { value: MT.leafy_grass.n }, n1: { value: MT.forest_ground_04.n }, n2: { value: MT.muddy_tracks.n }, n3: { value: MT.rock_face.n } });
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
  const cv = document.createElement('canvas'); cv.width = 256; cv.height = 256; const g = cv.getContext('2d');
  for (let i = 0; i < 70; i++) {
    const x = 128 + rand(-110, 110), h = rand(120, 250), w = rand(3, 7), bend = rand(-40, 40);
    const gr = g.createLinearGradient(0, 256, 0, 256 - h); gr.addColorStop(0, '#1d2612'); gr.addColorStop(0.5, '#56693a'); gr.addColorStop(1, i % 5 ? '#93a061' : '#b7a873');
    g.fillStyle = gr; g.beginPath(); g.moveTo(x - w, 256); g.quadraticCurveTo(x + bend * 0.4, 256 - h * 0.6, x + bend, 256 - h); g.quadraticCurveTo(x + bend * 0.4 + w * 0.3, 256 - h * 0.6, x + w, 256); g.fill();
  }
  const gt = new T.CanvasTexture(cv); gt.colorSpace = T.SRGBColorSpace;
  const q = new T.PlaneGeometry(0.9, 0.62, 1, 3); q.translate(0, 0.31, 0);
  const geos = [0, 1, 2].map((k) => q.clone().rotateY(k * Math.PI / 3));
  const pos = [], uv = [], idx = []; let o = 0;
  for (const gg of geos) { const p = gg.attributes.position.array, u = gg.attributes.uv.array; pos.push(...p); uv.push(...u); for (const i of gg.index.array) idx.push(i + o); o += gg.attributes.position.count; }
  const tuft = new T.BufferGeometry(); tuft.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); tuft.setAttribute('uv', new T.Float32BufferAttribute(uv, 2)); tuft.setIndex(idx);
  tuft.setAttribute('normal', new T.Float32BufferAttribute(new Array(pos.length / 3).fill(0).flatMap(() => [0, 1, 0]), 3));
  const gm = new T.MeshStandardMaterial({ map: gt, alphaTest: 0.5, side: T.DoubleSide, roughness: 1, color: 0xb0b8a0 });
  gm.onBeforeCompile = (sh) => {
    sh.uniforms.wind = WIND;
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nuniform float wind;').replace('#include <begin_vertex>', `#include <begin_vertex>
      vec4 ip = instanceMatrix * vec4(0.0, 0.0, 0.0, 1.0);
      float k = uv.y * uv.y;
      transformed.x += (sin(wind * 1.7 + ip.x * 0.35 + ip.z * 0.2) * 0.09 + sin(wind * 4.3 + ip.z) * 0.025) * k;
      transformed.z += sin(wind * 1.3 + ip.z * 0.31) * 0.06 * k;`);
  };
  gm.alphaToCoverage = true;
  const N = Q.has('lowgrass') ? 9000 : 26000, im = new T.InstancedMesh(tuft, gm, N);
  const m4 = new T.Matrix4(), qq = new T.Quaternion(), v = new T.Vector3(), s = new T.Vector3(), c = new T.Color();
  let n = 0;
  for (let i = 0; i < N * 6 && n < N; i++) {
    const a = R() * 6.283, r = Math.sqrt(R()) * 50, x = Math.cos(a) * r, z = Math.sin(a) * r;
    const dens = (1 - mudMask(x, z)) * (1 - padMask(x, z) * 0.85) * (0.45 + fbm(x * 0.07, z * 0.07) * 0.9);
    if (R() > dens) continue;
    const k = sr(0.6, 1.35) * (r > 30 ? 1.2 : 1);
    qq.setFromAxisAngle(v.set(0, 1, 0), R() * 6.28);
    m4.compose(v.set(x, heightAt(x, z) - 0.04, z), qq, s.set(k, k * sr(0.7, 1.4), k)); im.setMatrixAt(n, m4);
    im.setColorAt(n, c.setHSL(sr(0.16, 0.24), sr(0.25, 0.45), sr(0.32, 0.55)));
    n++;
  }
  im.count = n; im.receiveShadow = true; scene.add(im);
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
    fm.count = k2; fm.receiveShadow = true; envK(fm); scene.add(fm);
  }
}

// feux : feu de camp dans la cour, bidons en feu, un tas de foin qui brûle
const FIRES = [];
function addFire(x, y, z, r, s, rate, light) {
  const f = { x, y, z, r, s, rate, acc: 0, ph: R() * 10, base: light || 0, light: null };
  if (light) { f.light = new T.PointLight(0xff7428, light, 18 * s + 6, 1.6); f.light.position.set(x, y + 0.8 * s, z); scene.add(f.light); if (FIRES.length === 0) { f.light.castShadow = true; f.light.shadow.mapSize.set(512, 512); f.light.shadow.bias = -0.002; } }
  FIRES.push(f); return f;
}
addFire(3.5, heightAt(3.5, 6.5) + 0.2, 6.5, 0.35, 1, 55, 22);
{ const o = prop('barrel_03', 24.5, 12.5, 0.3); const y = o.position.y + 0.95; addFire(24.5, y, 12.5, 0.22, 0.75, 34, 9); }
{ const o = prop('barrel_03', -22.5, -4.5, 1.3); const y = o.position.y + 0.95; addFire(-22.5, y, -4.5, 0.22, 0.75, 34, 9); }
addFire(-26, heightAt(-26, 20) + 0.1, 20, 0.9, 1.5, 70, 18);
const STREET_LIGHTS = [];
