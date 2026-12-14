// Secteur C (demande du propriétaire du 14 décembre 2026) :
//  - 3 pièces cachées dans le complexe dès le début (emplacement tiré au hasard à chaque partie), inventaire à l'écran ;
//  - le mur du plan (salle du plan, au bout du bon couloir) : 3 emplacements où poser les pièces ;
//  - les 3 posées : le courant revient dans tout le secteur C (néons, distributeurs de sérums achetables) et une porte
//    secrète apparaît dans le mur de la salle du plan (vers la salle forte et sa caisse mystère).
import * as T from 'three';
import { scene } from '../core/engine.js';
import { ctex, blot } from '../core/assets.js';
import { $, rand, clamp } from '../core/util.js';
import { emit } from '../core/events.js';
import * as SND from '../core/audio.js';
import { tOn } from '../core/settings.js';
import { rumble } from '../core/input.js';
import { P, G } from './state.js';
import { spike } from './director.js';
import { pay, KEY, openDoor } from './shop.js';
import { ITEMS, SERUMS, PLAN_WALL, ROOMS, DOORS, BOUNDS } from '../world/layout.js';
import { MAT, POWER, revealSecret, hideSecret } from '../world/map.js';
import { zoneOf, cellAt } from '../world/grid.js';
import { SPARK, SMOKE } from '../fx/particles.js';

/** État de la quête : pièces ('cachee' | 'portee' | 'posee'), courant (0 coupé, 1 en train de revenir, 2 rétabli). */
export const Q = { it: {}, power: 0, powerT: 0, flickT: 0 };
export const SECRET = DOORS.find((d) => d.secret);

// ------------------------------------------------------------------ les 3 pièces (modèles faits ici, petits et légers)
const M = {
  brass: new T.MeshStandardMaterial({ color: 0xb8913f, metalness: 1, roughness: 0.32 }),
  ceram: new T.MeshStandardMaterial({ color: 0xe9e3d3, roughness: 0.45 }),
  bakel: new T.MeshStandardMaterial({ color: 0x1c1612, roughness: 0.5 }),
  copper: new T.MeshStandardMaterial({ color: 0xc8693c, metalness: 1, roughness: 0.3 }),
  iron: new T.MeshStandardMaterial({ color: 0x4a4e52, metalness: 1, roughness: 0.45 }),
  glass: new T.MeshStandardMaterial({ color: 0xcfe2ff, roughness: 0.05, metalness: 0.2, transparent: true, opacity: 0.32, depthWrite: false }),
  glowO: new T.MeshBasicMaterial({ color: 0xff8a2a, toneMapped: false }),
  glowB: new T.MeshBasicMaterial({ color: 0x6fd0ff, toneMapped: false }),
};
const cyl = (r0, r1, h, m, seg = 16) => new T.Mesh(new T.CylinderGeometry(r0, r1, h, seg), m);
function itemModel(id) {
  const g = new T.Group();
  if (id === 'fusible') {               // gros fusible en céramique, capuchons de laiton, fenêtre orange
    const body = cyl(0.03, 0.03, 0.13, M.ceram); body.rotation.z = Math.PI / 2; g.add(body);
    for (const s of [-1, 1]) { const c = cyl(0.035, 0.035, 0.03, M.brass); c.rotation.z = Math.PI / 2; c.position.x = s * 0.075; g.add(c); const t = cyl(0.012, 0.012, 0.03, M.brass, 8); t.rotation.z = Math.PI / 2; t.position.x = s * 0.1; g.add(t); }
    const w = cyl(0.031, 0.031, 0.03, M.glowO); w.rotation.z = Math.PI / 2; g.add(w); g.userData.glow = M.glowO;
    g.position.y = 0.035;
  } else if (id === 'lampe') {          // lampe à vide (radio de 1940) : culot de bakélite, ampoule, filament
    const base = cyl(0.032, 0.034, 0.035, M.bakel); base.position.y = 0.0175; g.add(base);
    for (let i = 0; i < 6; i++) { const a = i / 6 * 6.283, p = cyl(0.003, 0.003, 0.02, M.brass, 5); p.position.set(Math.cos(a) * 0.018, -0.008, Math.sin(a) * 0.018); g.add(p); }
    const bulb = cyl(0.03, 0.028, 0.1, M.glass); bulb.position.y = 0.085; g.add(bulb);
    const top = new T.Mesh(new T.SphereGeometry(0.028, 16, 8, 0, 6.283, 0, Math.PI / 2), M.glass); top.position.y = 0.135; g.add(top);
    const pl = new T.Mesh(new T.BoxGeometry(0.03, 0.05, 0.008), M.iron); pl.position.y = 0.08; g.add(pl);
    const f = new T.Mesh(new T.BoxGeometry(0.012, 0.045, 0.012), M.glowO); f.position.y = 0.08; g.add(f); g.userData.glow = M.glowO;
    g.position.y = 0.012;
  } else {                              // bobine de cuivre sur noyau de fer, flasques de bakélite, étincelle bleue
    const core = cyl(0.016, 0.016, 0.12, M.iron, 10); core.position.y = 0.06; g.add(core);
    const coil = cyl(0.042, 0.042, 0.075, M.copper, 20); coil.position.y = 0.06; g.add(coil);
    for (let i = 0; i < 6; i++) { const r = new T.Mesh(new T.TorusGeometry(0.043, 0.004, 6, 20), M.copper); r.rotation.x = Math.PI / 2; r.position.y = 0.03 + i * 0.012; g.add(r); }
    for (const y of [0.018, 0.102]) { const f = cyl(0.055, 0.055, 0.008, M.bakel, 20); f.position.y = y; g.add(f); }
    const s = new T.Mesh(new T.SphereGeometry(0.012, 8, 6), M.glowB); s.position.set(0, 0.13, 0); g.add(s); g.userData.glow = M.glowB;
  }
  g.traverse((o) => { if (o.isMesh) { o.castShadow = true; } });
  const w = new T.Group(); w.add(g); return w;
}
/** Petite image de chaque pièce pour l'inventaire (dessinée ici). */
function icon(id, done) {
  const c = document.createElement('canvas'); c.width = c.height = 96; const g = c.getContext('2d');
  g.lineWidth = 4; g.lineCap = 'round';
  if (id === 'fusible') {
    g.fillStyle = '#ece4cf'; g.fillRect(24, 36, 48, 24); g.fillStyle = '#c79a3e'; g.fillRect(12, 32, 14, 32); g.fillRect(70, 32, 14, 32); g.fillRect(4, 44, 10, 8); g.fillRect(82, 44, 10, 8);
    g.fillStyle = '#ff8a2a'; g.fillRect(42, 36, 12, 24);
  } else if (id === 'lampe') {
    g.fillStyle = 'rgba(200,225,255,.35)'; g.strokeStyle = '#cfe2ff'; g.beginPath(); g.moveTo(30, 70); g.lineTo(30, 30); g.arc(48, 30, 18, Math.PI, 0); g.lineTo(66, 70); g.closePath(); g.fill(); g.stroke();
    g.fillStyle = '#ff8a2a'; g.fillRect(44, 32, 8, 26); g.fillStyle = '#2a211a'; g.fillRect(26, 70, 44, 14); g.fillStyle = '#c79a3e'; for (let i = 0; i < 4; i++) g.fillRect(32 + i * 10, 84, 4, 8);
  } else {
    g.fillStyle = '#231a14'; g.fillRect(22, 18, 52, 8); g.fillRect(22, 72, 52, 8);
    g.fillStyle = '#c8693c'; g.fillRect(28, 26, 40, 46); g.strokeStyle = '#8a3f1e'; g.lineWidth = 2; for (let y = 30; y < 72; y += 6) { g.beginPath(); g.moveTo(28, y); g.lineTo(68, y); g.stroke(); }
    g.fillStyle = '#6fd0ff'; g.beginPath(); g.arc(48, 12, 6, 0, 7); g.fill();
  }
  if (done) { g.strokeStyle = '#8cff5c'; g.lineWidth = 7; g.beginPath(); g.moveTo(58, 74); g.lineTo(70, 86); g.lineTo(92, 60); g.stroke(); }
  return c.toDataURL();
}

const HALO = new T.SpriteMaterial({ map: ctex(64, 64, (g) => blot(g, 32, 32, 32, 'rgba(255,220,150,.9)', 'rgba(255,200,120,0)'), { srgb: false }), blending: T.AdditiveBlending, depthWrite: false, transparent: true, toneMapped: false });
const BEAM = new T.MeshBasicMaterial({ color: 0x8cff5c, transparent: true, opacity: 0.35, blending: T.AdditiveBlending, depthWrite: false, toneMapped: false });

// ------------------------------------------------------------------ mur du plan
const SOCK = [-2.15, 0, 2.15];   // emplacements (m depuis le centre du mur), à 1,3 m du sol
const SOCK_Y = 1.3;
function planTexture() {
  const W = 1400, H = Math.round(W * PLAN_WALL.h / PLAN_WALL.w);
  return ctex(W, H, (g) => {
    // vieux papier : taches, bords brûlés
    g.fillStyle = '#c8b185'; g.fillRect(0, 0, W, H);
    for (let i = 0; i < 90; i++) blot(g, rand(0, W), rand(0, H), rand(20, 120), `rgba(${rand(90, 140) | 0},${rand(60, 90) | 0},30,.13)`, 'rgba(120,80,30,0)');
    const e = g.createRadialGradient(W / 2, H / 2, H * 0.35, W / 2, H / 2, W * 0.62); e.addColorStop(0, 'rgba(60,30,10,0)'); e.addColorStop(1, 'rgba(50,22,6,.85)'); g.fillStyle = e; g.fillRect(0, 0, W, H);
    g.strokeStyle = 'rgba(60,35,15,.8)'; g.lineWidth = 6; g.strokeRect(18, 18, W - 36, H - 36); g.lineWidth = 2; g.strokeRect(30, 30, W - 60, H - 60);
    g.fillStyle = '#3b2614'; g.textAlign = 'left'; g.font = 'bold 46px Georgia,serif'; g.fillText('PLAN DU COMPLEXE', 60, 92);
    g.font = 'italic 28px Georgia,serif'; g.fillText('Remettre les trois pièces à leur place', 60, 134); g.fillText('pour rendre le courant au secteur C.', 60, 168);
    // le plan (pièces du complexe, vues de dessus)
    const bx = BOUNDS, k = (H * 0.58) / (bx.z1 - bx.z0), mx = W / 2 - (bx.x1 - bx.x0) * k / 2, my = 34;
    const X = (x) => mx + (x - bx.x0) * k, Z = (z) => my + (z - bx.z0) * k;
    g.fillStyle = 'rgba(70,45,20,.18)'; g.strokeStyle = '#3b2614'; g.lineWidth = 3;
    for (const r of ROOMS) if (r.zone !== 'forte') { g.fillRect(X(r.r[0]), Z(r.r[1]), (r.r[2] - r.r[0]) * k, (r.r[3] - r.r[1]) * k); g.strokeRect(X(r.r[0]), Z(r.r[1]), (r.r[2] - r.r[0]) * k, (r.r[3] - r.r[1]) * k); }
    // le chemin en pointillés rouges jusqu'à la salle du plan, et une croix
    g.strokeStyle = '#9a1a0c'; g.lineWidth = 4; g.setLineDash([10, 10]); g.beginPath();
    for (const [x, z] of [[9, 11], [9, -1], [9, -23.5], [34.5, -23.5], [46, -30], [48, -39], [48, -47], [56, -47], [56, -56], [54, -62]]) g.lineTo(X(x), Z(z));
    g.stroke(); g.setLineDash([]);
    g.lineWidth = 7; const cx = X(54), cz = Z(-62); g.beginPath(); g.moveTo(cx - 14, cz - 14); g.lineTo(cx + 14, cz + 14); g.moveTo(cx + 14, cz - 14); g.lineTo(cx - 14, cz + 14); g.stroke();
    // rose des vents
    const rx = W - 150, ry = 130; g.fillStyle = '#3b2614'; g.beginPath(); g.moveTo(rx, ry - 70); g.lineTo(rx + 14, ry); g.lineTo(rx, ry + 70); g.lineTo(rx - 14, ry); g.fill();
    g.beginPath(); g.moveTo(rx - 70, ry); g.lineTo(rx, ry - 14); g.lineTo(rx + 70, ry); g.lineTo(rx, ry + 14); g.fill(); g.font = 'bold 30px Georgia,serif'; g.textAlign = 'center'; g.fillText('N', rx, ry - 80);
    // les 3 emplacements : cercle, croix rouge, nom
    for (let i = 0; i < 3; i++) {
      const sx = W / 2 + SOCK[i] / PLAN_WALL.w * W, sy = (PLAN_WALL.y + PLAN_WALL.h / 2 - SOCK_Y) / PLAN_WALL.h * H;
      g.strokeStyle = '#3b2614'; g.lineWidth = 4; g.beginPath(); g.arc(sx, sy, 70, 0, 7); g.stroke();
      g.strokeStyle = 'rgba(154,26,12,.85)'; g.lineWidth = 6; g.beginPath(); g.moveTo(sx - 92, sy - 92); g.lineTo(sx - 74, sy - 74); g.moveTo(sx - 74, sy - 92); g.lineTo(sx - 92, sy - 74); g.stroke();
      g.fillStyle = '#3b2614'; g.font = 'bold 30px Georgia,serif'; g.fillText(ITEMS[i].name.toUpperCase(), sx, sy + 112);
    }
  });
}

// ------------------------------------------------------------------ distributeurs de sérums
const WALLDIR = { N: [0, -1], S: [0, 1], E: [1, 0], O: [-1, 0] };
function serumTexture(s) {
  return ctex(256, 600, (g) => {
    g.fillStyle = '#1b1d1f'; g.fillRect(0, 0, 256, 600);
    g.fillStyle = '#0c0d0e'; g.fillRect(12, 12, 232, 76);
    g.fillStyle = s.color; g.textAlign = 'center'; g.font = 'bold 30px Impact,Arial Narrow,sans-serif'; g.fillText(s.name.toUpperCase(), 128, 62);
    // vitrine : fioles sur 3 étagères
    g.fillStyle = '#0a0b0c'; g.fillRect(20, 110, 216, 250);
    for (let r = 0; r < 3; r++) for (let c = 0; c < 5; c++) {
      const x = 38 + c * 45, y = 140 + r * 78;
      g.fillStyle = s.color; g.globalAlpha = 0.9; g.fillRect(x - 9, y + 12, 18, 40); g.globalAlpha = 1;
      g.fillStyle = '#d9d9d9'; g.fillRect(x - 6, y, 12, 12);
      g.fillStyle = 'rgba(255,255,255,.5)'; g.fillRect(x - 6, y + 16, 3, 30);
    }
    g.strokeStyle = '#555'; g.lineWidth = 4; g.strokeRect(20, 110, 216, 250);
    g.fillStyle = '#e8e2d0'; g.font = 'bold 22px Arial,sans-serif'; g.fillText(s.what, 128, 400);
    g.fillStyle = '#ffd84a'; g.font = 'bold 34px Impact,sans-serif'; g.fillText(s.cost + ' POINTS', 128, 448);
    g.fillStyle = '#0c0d0e'; g.fillRect(70, 490, 116, 60); g.fillStyle = '#333'; g.fillRect(80, 500, 96, 40);
  });
}
function buildSerum(s) {
  const [dx, dz] = WALLDIR[s.wall];
  const g = new T.Group(); g.position.set(s.x + 0.5 + dx * 0.2, 0, s.z + 0.5 + dz * 0.2); g.rotation.y = Math.atan2(-dx, -dz); scene.add(g);
  const body = new T.Mesh(new T.BoxGeometry(0.92, 2.1, 0.56), MAT.painted); body.position.y = 1.05; body.castShadow = true; body.receiveShadow = true; g.add(body);
  const tex = serumTexture(s);
  const front = new T.Mesh(new T.PlaneGeometry(0.8, 1.88), new T.MeshStandardMaterial({ map: tex, emissive: 0xffffff, emissiveMap: tex, emissiveIntensity: 0.04, roughness: 0.35, metalness: 0.2 }));
  front.position.set(0, 1.05, 0.285); g.add(front);
  const lamp = new T.Mesh(new T.SphereGeometry(0.06, 12, 8), new T.MeshBasicMaterial({ color: 0x1a1a1a, toneMapped: false })); lamp.position.set(0, 2.16, 0.1); g.add(lamp);
  s.mat = front.material; s.lamp = lamp.material; s.col = new T.Color(s.color);
  s.use = { x: s.x + 0.5 - dx, z: s.z + 0.5 - dz };
}

// ------------------------------------------------------------------ construction et remise à zéro
let planMesh, sockets = [];
export function buildQuest() {
  for (const it of ITEMS) {
    const st = Q.it[it.id] = { st: 'cachee', at: it.at[0], m: itemModel(it.id), halo: new T.Sprite(HALO), beam: new T.Mesh(new T.CylinderGeometry(0.05, 0.05, 7, 8, 1, true), BEAM), sp: rand(0, 1) };
    st.m.scale.setScalar(1.45); st.halo.scale.setScalar(0.55); st.beam.position.y = 3.5;
    st.m.add(st.beam); scene.add(st.m); scene.add(st.halo);
  }
  // mur du plan
  const tex = planTexture();
  planMesh = new T.Mesh(new T.PlaneGeometry(PLAN_WALL.w, PLAN_WALL.h), new T.MeshStandardMaterial({ map: tex, roughness: 0.85, emissive: 0xffffff, emissiveMap: tex, emissiveIntensity: 0.3 }));
  planMesh.position.set(PLAN_WALL.x, PLAN_WALL.y, PLAN_WALL.z + 0.045); scene.add(planMesh);
  const frame = new T.Mesh(new T.BoxGeometry(PLAN_WALL.w + 0.2, PLAN_WALL.h + 0.2, 0.05), MAT.darkMetal); frame.position.set(PLAN_WALL.x, PLAN_WALL.y, PLAN_WALL.z + 0.01); scene.add(frame);
  sockets = ITEMS.map((it, i) => {
    const g = new T.Group(); g.position.set(PLAN_WALL.x + SOCK[i], SOCK_Y, PLAN_WALL.z + 0.075); scene.add(g);
    const ring = new T.Mesh(new T.TorusGeometry(0.22, 0.03, 10, 32), M.brass); g.add(ring);
    const hole = new T.Mesh(new T.CircleGeometry(0.2, 32), new T.MeshBasicMaterial({ color: 0x050505 })); hole.position.z = -0.01; g.add(hole);
    const glow = new T.Mesh(new T.CircleGeometry(0.2, 32), new T.MeshBasicMaterial({ color: 0x8cff5c, transparent: true, opacity: 0, blending: T.AdditiveBlending, depthWrite: false, toneMapped: false })); glow.position.z = 0.002; g.add(glow);
    const m = itemModel(it.id); m.scale.setScalar(1.9); m.position.set(0, it.id === 'fusible' ? -0.07 : it.id === 'lampe' ? -0.14 : -0.12, 0.12); m.visible = false; g.add(m);
    return { g, m, glow };
  });
  for (const s of SERUMS) buildSerum(s);
  buildInventory();
}

export function resetQuest() {
  for (const it of ITEMS) {
    const st = Q.it[it.id];
    st.st = 'cachee'; st.at = it.at[(Math.random() * it.at.length) | 0];
    st.m.position.set(st.at[0], st.at[1], st.at[2]); st.m.rotation.set(0, rand(0, 6.28), 0); st.m.visible = true; st.halo.visible = true;
    st.halo.position.set(st.at[0], st.at[1] + 0.12, st.at[2]);
  }
  sockets.forEach((s) => { s.m.visible = false; s.glow.material.opacity = 0; });
  Q.power = 0; Q.powerT = 0; POWER.value = 0;
  hideSecret(SECRET);
  for (const s of SERUMS) { s.mat.emissiveIntensity = 0.04; s.lamp.color.setHex(0x1a1a1a); }
  paintInventory();
}

// ------------------------------------------------------------------ inventaire à l'écran
let invEl;
function buildInventory() {
  invEl = document.createElement('div'); invEl.id = 'inv';
  invEl.innerHTML = '<div class="ih">PIÈCES <b>0/3</b></div><div class="is">' +
    ITEMS.map((it) => `<div class="it" data-id="${it.id}"><img alt=""><span>${it.name.replace(/^(Le|La) /, '')}</span></div>`).join('') + '</div><div id="perks"></div>';
  $('hud').appendChild(invEl);
}
let invKey = '';
export function paintInventory() {
  if (!invEl) return;
  const k = ITEMS.map((it) => Q.it[it.id].st).join() + '|' + P.perks?.join();
  if (k === invKey) return; invKey = k;
  let n = 0;
  for (const it of ITEMS) {
    const st = Q.it[it.id].st, el = invEl.querySelector(`[data-id="${it.id}"]`);
    if (st !== 'cachee') n++;
    el.className = 'it ' + (st === 'cachee' ? '' : st === 'portee' ? 'i-got' : 'i-set');
    el.querySelector('img').src = icon(it.id, st === 'posee');
  }
  invEl.querySelector('.ih b').textContent = n + '/3';
  invEl.querySelector('#perks').innerHTML = (P.perks || []).map((id) => { const s = SERUMS.find((x) => x.id === id); return `<i style="--c:${s.color}" title="${s.what}">${s.name.replace('Sérum ', '')}</i>`; }).join('');
}

// ------------------------------------------------------------------ interactions
const inPlan = () => zoneOf[cellAt(P.x, P.z)] === 'plan';
const carried = () => ITEMS.filter((it) => Q.it[it.id].st === 'portee');
const placed = () => ITEMS.filter((it) => Q.it[it.id].st === 'posee').length;

export function questInteract() {
  // pièce à ramasser
  for (const it of ITEMS) {
    const st = Q.it[it.id]; if (st.st !== 'cachee') continue;
    if (Math.hypot(P.x - st.at[0], P.z - st.at[2]) > 1.5) continue;
    return { text: () => `${KEY()} Ramasser · ${it.name}`, use: () => pickItem(it.id) };
  }
  // mur du plan
  if (inPlan() && Q.power === 0 && Math.hypot(P.x - PLAN_WALL.x, P.z - (PLAN_WALL.z + 1.3)) < 3.4) {
    const c = carried().length, miss = 3 - placed() - c;
    if (c) return { text: () => `${KEY()} Poser ${c > 1 ? 'les ' + c + ' pièces' : 'la pièce'} sur le plan` + (miss ? ` <span class="no">· il en manque ${miss}</span>` : ''), use: placeItems };
    return { text: () => `<span class="no">Il manque ${miss} pièce${miss > 1 ? 's' : ''}</span> · plan du complexe`, use: () => SND.deny() };
  }
  // distributeurs de sérums
  for (const s of SERUMS) {
    if (Math.hypot(P.x - s.use.x, P.z - s.use.z) > 1.3) continue;
    if (P.perks.includes(s.id)) return { text: () => `${s.name} · <span class="no">déjà bu</span>`, use: () => {} };
    if (Q.power < 2) return { text: () => `<span class="no">Pas de courant</span> · ${s.name}`, use: () => { SND.deny(); emit('message', { text: 'PAS DE COURANT', color: '#ff6450' }); } };
    return {
      text: () => `${KEY()} Boire · ${s.name} <em>[${s.cost}]</em> · ${s.what}` + (P.points < s.cost ? ' <span class="no">· pas assez</span>' : ''),
      use: () => { if (pay(s.cost)) drinkSerum(s); },
    };
  }
  return null;
}

export function pickItem(id) {
  const st = Q.it[id]; if (st.st !== 'cachee') return;
  st.st = 'portee'; st.m.visible = false; st.halo.visible = false;
  SND.pickup();
  const n = ITEMS.filter((it) => Q.it[it.id].st !== 'cachee').length, it = ITEMS.find((x) => x.id === id);
  emit('message', { text: it.name.toUpperCase() + ' · ' + n + '/3', color: '#ffd84a' });
  paintInventory();
}
function placeItems() {
  for (const it of carried()) {
    Q.it[it.id].st = 'posee';
    const s = sockets[ITEMS.indexOf(it)]; s.m.visible = true; s.glow.material.opacity = 0.35;
  }
  SND.clunk(); rumble(0.4, 0.3, 120);
  paintInventory();
  if (placed() === 3) powerOn();
  else emit('message', { text: 'PLAN · ' + placed() + '/3', color: '#e8e0c0' });
}
/** Le courant revient : néons qui clignotent puis s'allument, distributeurs, puis la porte secrète. */
export function powerOn(now) {
  if (Q.power) return;
  Q.power = 1; Q.powerT = now ? 3 : 0;
  if (!now) { SND.power(); emit('message', { text: 'LE COURANT REVIENT…', color: '#8cff5c' }); }
}
function drinkSerum(s) {
  P.perks.push(s.id);
  if (s.id === 'vital') { P.hpMax = 175; P.hp = P.hpMax; }
  else if (s.id === 'celerite') P.spdK = 1.25;
  else if (s.id === 'dexterite') P.relK = 0.5;
  else if (s.id === 'frenesie') P.rofK = 1.3;
  SND.drink();
  emit('message', { text: s.name.toUpperCase(), color: s.color });
  paintInventory();
}

// ------------------------------------------------------------------ chaque image
export function updateQuest(dt, time) {
  // pièces : elles tournent un peu et luisent ; une étincelle de temps en temps pour les repérer
  for (const it of ITEMS) {
    const st = Q.it[it.id]; if (st.st !== 'cachee') continue;
    st.m.rotation.y += dt * 0.6;
    const k = 0.5 + 0.5 * Math.sin(time * 3 + st.sp * 6);
    st.halo.material.opacity = 0.35 + k * 0.45;
    st.beam.visible = tOn('see');
    st.sp -= dt;
    if (st.sp <= 0) { st.sp = rand(0.5, 1.2); SPARK.emit(st.at[0] + rand(-0.1, 0.1), st.at[1] + 0.15, st.at[2] + rand(-0.1, 0.1), rand(-0.3, 0.3), rand(0.4, 1), rand(-0.3, 0.3), rand(0.4, 0.8), 0.06, 0.01, [1, 0.85, 0.5], [1, 0.5, 0.15], 1, 0.6, 0.5); }
  }
  // le courant revient
  if (Q.power === 1) {
    Q.powerT += dt;
    const t = Q.powerT;
    Q.flickT -= dt;
    if (t < 2.4) { if (Q.flickT <= 0) { Q.flickT = rand(0.05, 0.14); POWER.value = t > 0.5 && Math.random() < t / 2.4 ? 1 : rand(0, 0.15); } }
    else POWER.value = 1;
    for (const s of SERUMS) { const on = POWER.value > 0.5; s.mat.emissiveIntensity = on ? 1.1 : 0.04; s.lamp.color.set(on ? s.col : 0x1a1a1a); }
    if (t >= 2.4 && !Q.lit) { Q.lit = true; emit('message', { text: 'COURANT RÉTABLI', color: '#8cff5c' }); }
    if (t >= 3.4) {
      Q.power = 2; Q.lit = false;
      revealSecret(SECRET); SND.door(); rumble(1, 0.8, 600); P.shake = Math.max(P.shake, 0.3);
      spike(1.5, 'courant');
      emit('message', { text: 'UN PASSAGE S\'OUVRE DANS LE MUR', color: '#ffd84a' });
    }
  }
  // poussière pendant que le pan de mur descend
  if (SECRET.reveal >= 0 && SECRET.reveal < 1 && Math.random() < 0.7) {
    const [x0, z0, x1, z1] = SECRET.r;
    SMOKE.emit(x1 + 0.2, rand(0, 3), rand(z0, z1), rand(0.2, 1), rand(-0.2, 0.4), rand(-0.3, 0.3), rand(1.2, 2.2), 0.4, 1.6, [0.45, 0.43, 0.4], [0.3, 0.29, 0.27], 0.5, 0, 0.6);
  }
  // distributeurs allumés : petit scintillement
  if (Q.power === 2) for (const s of SERUMS) s.mat.emissiveIntensity = 1 + Math.sin(time * 9 + s.x) * 0.06;
  paintInventory();
}

// ------------------------------------------------------------------ mode démo
export function giveItems() { for (const it of ITEMS) if (Q.it[it.id].st === 'cachee') pickItem(it.id); }
export function powerNow() { for (const it of ITEMS) { if (Q.it[it.id].st === 'cachee') pickItem(it.id); } placeItems(); }
/** Démo : courant rétabli et porte secrète ouverte tout de suite. */
export function openSecretNow() {
  if (Q.power < 2) {
    for (const it of ITEMS) { if (Q.it[it.id].st === 'cachee') pickItem(it.id); }
    for (const it of carried()) { Q.it[it.id].st = 'posee'; const s = sockets[ITEMS.indexOf(it)]; s.m.visible = true; s.glow.material.opacity = 0.35; }
    Q.power = 2; POWER.value = 1;
    for (const s of SERUMS) { s.mat.emissiveIntensity = 1.1; s.lamp.color.set(s.col); }
    revealSecret(SECRET); SECRET.reveal = 1; for (const m of SECRET.patch) m.visible = false;
    paintInventory();
  }
  if (!SECRET.open) openDoor(SECRET);
}
export const questState = () => ({ items: Object.fromEntries(ITEMS.map((it) => [it.id, Q.it[it.id].st])), power: Q.power, placed: placed(), carried: carried().length });
