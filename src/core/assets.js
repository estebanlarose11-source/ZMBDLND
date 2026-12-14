// Chargement des fichiers : modèles 3D (.glb) et textures (.webp), intégrés au fichier HTML par tools/build.py.
import * as T from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';

const ASSETS = window.__ZMB_ASSETS || {};
const url = (k) => ASSETS[k] || ('assets/' + k);
const gltfL = new GLTFLoader();
const texL = new T.TextureLoader();

/** Ce que la partie utilise (tools/build.py n'intègre que ces fichiers-là). */
export const MODELS = ['zombie', 'arms',
  'gun_p38', 'gun_mosin', 'gun_thompson', 'gun_trench', 'gun_stg44', 'gun_bar', 'gun_mg42', 'gun_dbl', 'gun_ppsh', 'gun_fulg', 'gun_knife',
  'p_barrel_01', 'p_barrel_03', 'p_metal_jerrycan_green', 'p_old_military_crate', 'p_wooden_crate_01', 'p_ammo_box', 'p_old_gas_mask'];
/** Textures [nom, cartes] : diff = couleur, nor = relief, arm = occlusion / rugosité / métal. */
export const TEXTURES = [
  ['concrete_floor_worn_001', ['diff', 'nor', 'arm']], ['hangar_concrete_floor', ['diff', 'nor']], ['concrete_wall_006', ['diff', 'nor']],
  ['metal_plate', ['diff', 'nor', 'arm']], ['concrete_slab_wall', ['diff', 'nor']], ['painted_metal_shutter', ['diff', 'nor', 'arm']],
  ['rusty_metal_grid', ['diff', 'nor', 'arm']],
  ['zombie_civil', ['col', 'arm']], ['zombie_soldier', ['col', 'arm']], ['zombie_worker', ['col', 'arm']],
];

export const L = {};      // modèles chargés : L.zombie, L.gun_p38…
export const TEX = {};    // textures : TEX['metal_plate_diff']…

export async function loadAll(onProgress) {
  let done = 0; const total = MODELS.length + TEXTURES.reduce((n, t) => n + t[1].length, 0);
  const step = () => onProgress(++done / total);
  const jobs = [];
  for (const m of MODELS) {
    jobs.push(fetch(url('models/' + m + '.glb')).then((r) => { if (!r.ok) throw new Error(m); return r.arrayBuffer(); })
      .then((b) => gltfL.parseAsync(b, '')).then((g) => { L[m] = g; step(); }));
  }
  for (const [name, maps] of TEXTURES) {
    for (const map of maps) {
      jobs.push(texL.loadAsync(url('tex/' + name + '_' + map + '.webp')).then((t) => {
        t.wrapS = t.wrapT = T.RepeatWrapping; t.anisotropy = 4;
        if (map === 'diff' || map === 'col') t.colorSpace = T.SRGBColorSpace;
        TEX[name + '_' + map] = t; step();
      }));
    }
  }
  await Promise.all(jobs);
}

/** Copie d'une texture avec sa propre répétition. */
export function texRep(t, rx, ry) { const c = t.clone(); c.wrapS = c.wrapT = T.RepeatWrapping; c.repeat.set(rx, ry); c.needsUpdate = true; return c; }

/** Texture dessinée dans un canvas (panneaux, éclats…). */
export function ctex(w, h, draw, o = {}) {
  const c = document.createElement('canvas'); c.width = w; c.height = h;
  draw(c.getContext('2d'), w, h);
  const t = new T.CanvasTexture(c);
  if (o.srgb !== false) t.colorSpace = T.SRGBColorSpace;
  t.anisotropy = 4;
  return t;
}
export function blot(g, x, y, r, c0, c1) { const gr = g.createRadialGradient(x, y, 0, x, y, r); gr.addColorStop(0, c0); gr.addColorStop(1, c1); g.fillStyle = gr; g.fillRect(x - r, y - r, 2 * r, 2 * r); }
