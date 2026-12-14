// Affichage en jeu (HUD) et écrans (titre + choix du mode, pause, fin de partie).
import { $, clamp, lerp, rand, fmtTime } from '../core/util.js';
import { on } from '../core/events.js';
import * as SND from '../core/audio.js';
import { WEAPONS, MODES } from '../game/config.js';
import { P, G, gun } from '../game/state.js';
import { threat, threatLabel } from '../game/director.js';
import { ZONES, ITEMS } from '../world/layout.js';
import { Q } from '../game/quest.js';

export const H = {};
['hud', 'pts', 'pops', 'wname', 'mag', 'res', 'prompt', 'msg', 'cross', 'hit', 'dmg', 'fps', 'hpbar', 'tip', 'title', 'pause', 'over', 'load',
  'thr', 'thrFill', 'thrLbl', 'clock', 'kills', 'zone', 'obj', 'hdir'].forEach((k) => (H[k] = $(k)));

const cache = {};
const setText = (el, k, v) => { if (cache[k] !== v) { cache[k] = v; el.textContent = v; } };
const setHTML = (el, k, v) => { if (cache[k] !== v) { cache[k] = v; el.innerHTML = v; } };

export function message(t, col = '#e8e0c0') { H.msg.textContent = t; H.msg.style.color = col; H.msg.classList.remove('show'); void H.msg.offsetWidth; H.msg.classList.add('show'); }
function popup(n) {
  const s = document.createElement('div'); s.className = 'pop big';
  s.textContent = (n > 0 ? '+' : '') + n; s.style.color = n > 0 ? '#ffd84a' : '#ff5040'; s.style.right = rand(0, 50) + 'px';
  H.pops.appendChild(s); setTimeout(() => s.remove(), 950);
}
let hitT = 0, zoneT = 0;
on('points', popup);
on('hit', () => { hitT = 0.14; H.hit.classList.remove('kill'); SND.tick(false); });
on('kill', () => { hitT = 0.18; H.hit.classList.add('kill'); SND.tick(true); });
on('message', ({ text, color }) => message(text, color));
on('spike', ({ reason }) => message(reason === 'porte' ? 'ALERTE · CONFINEMENT ROMPU' : 'ALERTE', '#ff5a40'));
on('zoneEnter', (z) => { setText(H.zone, 'zone', ZONES[z].name); H.zone.classList.remove('show'); void H.zone.offsetWidth; H.zone.classList.add('show'); zoneT = 4; });
on('gunTaken', (id) => message(WEAPONS[id].name.toUpperCase(), '#e8e0c0'));

export function updateHUD(dt, prompt, fps) {
  const g = gun(), w = WEAPONS[g.id];
  setText(H.pts, 'pts', String(P.points));
  setText(H.wname, 'wn', w.name);
  setText(H.mag, 'mag', String(g.mag)); H.mag.classList.toggle('low', g.mag <= Math.ceil(w.mag * 0.25));
  setText(H.res, 'res', '/ ' + g.res);
  const moving = Math.hypot(P.vx, P.vz) > 1;
  const spread = lerp(w.spr, w.ads, P.ads) * (moving ? 1.35 : 1) + P.spreadBoost;
  H.cross.style.setProperty('--s', (4 + spread * 650) + 'px');
  H.cross.style.opacity = P.ads > 0.5 || P.sprinting || P.reload > 0 ? 0 : 1;
  hitT -= dt; H.hit.style.opacity = hitT > 0 ? 1 : 0;
  H.dmg.style.opacity = clamp((1 - P.hp / P.hpMax) / 0.75, 0, 1) * (G.mode === 'dead' ? 1.4 : 1);
  H.hpbar.style.opacity = P.hp < P.hpMax - 1 ? 1 : 0; H.hpbar.firstChild.style.width = (P.hp / P.hpMax * 100) + '%';
  // d'où vient le coup
  H.hdir.style.opacity = P.hitDirT; H.hdir.style.transform = `rotate(${(-(P.hitDir - P.yaw + Math.PI)) * 180 / Math.PI}deg)`;
  // menace : jauge continue (pas de manches)
  const [, lbl, col] = threatLabel(threat.level);
  H.thrFill.style.width = clamp(threat.level / 10, 0.02, 1) * 100 + '%'; H.thrFill.style.background = col;
  setText(H.thrLbl, 'thr', 'MENACE · ' + lbl); H.thrLbl.style.color = col;
  H.thr.classList.toggle('alarm', threat.alarmT > 0);
  setText(H.clock, 'clk', fmtTime(G.time));
  setText(H.kills, 'kl', G.kills + ' éliminés');
  setHTML(H.prompt, 'prompt', prompt ? prompt.text() : '');
  let obj = 'OBJECTIF · Explorer le complexe et s\'équiper';
  const found = ITEMS.filter((it) => Q.it[it.id] && Q.it[it.id].st !== 'cachee').length;
  if (!ZONES.galeries.open) obj = 'OBJECTIF · Ouvrir la porte des galeries (750 points)';
  else if (!ZONES.labo.open) obj = 'OBJECTIF · Atteindre le laboratoire 1';
  else if (!ZONES.plan.open) obj = 'OBJECTIF · Trouver le bon couloir · 4 portes au nord du labo';
  else if (Q.power === 0) obj = `OBJECTIF · Poser les 3 pièces sur le plan (salle du plan) · ${found}/3 trouvées`;
  else if (!ZONES.forte.open) obj = 'OBJECTIF · Le courant est revenu : passer la porte secrète de la salle du plan';
  else obj = 'OBJECTIF · Tenter la caisse mystère de la salle forte';
  setText(H.obj, 'obj', obj);
  let tip = '';
  if (G.time < 16) tip = 'Tire sur les zombies pour gagner des points · 3 pièces sont cachées dans le complexe : trouve-les';
  setText(H.tip, 'tip', tip);
  zoneT -= dt;
  if (fps != null) setText(H.fps, 'fps', fps);
}

// ------------------------------------------------------------------ écrans
export function show(id) { for (const k of ['title', 'pause', 'over']) H[k].classList.toggle('hide', k !== id); H.hud.classList.toggle('hide', id === 'title' || id === 'over'); }
export function paintModes(sel) {
  for (const k of Object.keys(MODES)) $('m_' + k).classList.toggle('sel', k === sel);
}
export function showOver() {
  $('oTitle').textContent = G.win ? 'EXTRACTION RÉUSSIE' : 'TU ES MORT';
  $('oTitle').style.color = G.win ? '#7fd36a' : '#b10d0a';
  const guns = G.gunsGot.map((id) => WEAPONS[id].name).join(' · ');
  $('oStats').innerHTML = `
    <tr><td>Mode</td><td>${MODES[G.diff].name}</td></tr>
    <tr><td>Temps survécu</td><td>${fmtTime(G.time)}</td></tr>
    <tr><td>Zombies éliminés</td><td>${G.kills} <small>(${G.heads} à la tête)</small></td></tr>
    <tr><td>Menace atteinte</td><td>${threatLabel(threat.level)[1]} <small>(${threat.level.toFixed(1)})</small></td></tr>
    <tr><td>Armes obtenues</td><td>${guns}</td></tr>
    <tr><td>Points</td><td>${P.points}</td></tr>`;
  show('over');
}
