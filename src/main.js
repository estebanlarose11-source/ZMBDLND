// ZMBLAND · LA BRÈCHE — FPS solo de survie dans un complexe de confinement. Pas de manches : une menace continue.
// Ce fichier relie les modules : chargement, choix du mode, boucle de jeu, pause, fin de partie.
import * as T from 'three';
import { $, clamp, DEBUG } from './core/util.js';
import { on, emit } from './core/events.js';
import { settings, saveSettings, TEST, CHEAT } from './core/settings.js';
import { renderer, camera, view, QL, BASE_EXPOSURE, GRADE, vmRim, applyQuality, autoScale, render, scene } from './core/engine.js';
import { loadAll, L } from './core/assets.js';
import { I, poll, dev, hooks, lockPointer, unlockPointer } from './core/input.js';
import { TOUCH, showTouch, touchUse, touchAds, goFull } from './core/touch.js';
import * as SND from './core/audio.js';
import { MODES, TEST_PTS } from './game/config.js';
import { P, G, resetState, gun } from './game/state.js';
import { initZombies, updateZombies, clearZombies, Zombie } from './game/zombies.js';
import { initWeapons, warmViewmodels, takeGun, fireNow } from './game/weapons.js';
import { updatePlayer, updateCamera } from './game/player.js';
import { threat, resetDirector, updateDirector, spike } from './game/director.js';
import { buildStations, nearInteract, updateStations, resetShop, addPts, openDoor } from './game/shop.js';
import { buildMap, updateLights, updateDoors } from './world/map.js';
import { buildQuest, resetQuest, questInteract, updateQuest, giveItems, powerNow, openSecretNow, questState, Q } from './game/quest.js';
import { buildBox, resetBox, boxInteract, updateBox, makeSouffleur, boxState } from './game/mystery.js';
import { updateFlow, zoneOf, cellAt } from './world/grid.js';
import { updateFX, clearFX, fxScale } from './fx/particles.js';
import { H, updateHUD, show, paintModes, showOver, message } from './ui/hud.js';
import { START, DOORS } from './world/layout.js';

async function main() {
  // ------------------------------------------------------------------ chargement et construction
  const bar = $('loadbar');
  try { await loadAll((k) => { bar.style.width = Math.round(k * 100) + '%'; }); }
  catch (e) { H.load.innerHTML = 'Erreur de chargement : ' + e.message; throw e; }
  buildMap();
  initZombies();
  makeSouffleur();
  initWeapons();
  buildStations();
  buildQuest();
  buildBox();
  warmViewmodels();
  applyQuality(true);
  resetState(settings.mode in MODES ? settings.mode : 'normal');

  // ------------------------------------------------------------------ états de la partie
  let selMode = G.diff;
  hooks.playing = () => G.mode === 'play';
  hooks.onUnlock = () => { if (G.mode === 'play') pause(); };
  hooks.onPad = () => message('MANETTE CONNECTÉE', '#8cff5c');

  document.addEventListener('visibilitychange', () => { if (document.hidden) pause(); });
  function kbDev() { if (!TOUCH) dev.last = 'kb'; }
  /** demo = mode Démo (version de test) : 80 000 points illimités, invincible, sans zombies, pièces repérées. */
  function startGame(diff = selMode, demo = false) {
    goFull(); touchAds(false);
    SND.init();
    if (!demo) { settings.mode = diff; saveSettings(); }
    Object.assign(CHEAT, { pts: demo, god: demo, noz: demo, see: demo });
    clearZombies(); clearFX(); resetShop();
    resetState(diff); resetDirector(); resetQuest(); resetBox();
    G.demo = demo;
    camera.rotation.set(0, START.yaw, 0);
    G.mode = 'play';
    show(null); showTouch(true);
    if (dev.last === 'kb') lockPointer();
    SND.sting();
    message(demo ? 'MODE DÉMO' : MODES[diff].name, demo ? '#8cff5c' : diff === 'hard' ? '#ff5a40' : '#e8e0c0');
  }
  function pause() { if (G.mode !== 'play') return; G.mode = 'pause'; show('pause'); showTouch(false); paintSettings(); unlockPointer(); }
  function resume() { G.mode = 'play'; show(null); showTouch(true); if (dev.last === 'kb') lockPointer(); }
  function toTitle() { showTouch(false); G.mode = 'title'; clearZombies(); show('title'); paintModes(selMode); unlockPointer(); }
  on('playerDead', () => { showTouch(false); G.mode = 'dead'; P.deadT = 0; G.win = false; emit('gameOver', { win: false }); });

  // boutons de l'écran titre / pause / fin
  for (const k of Object.keys(MODES)) $('m_' + k).addEventListener('click', () => { kbDev(); selMode = k; paintModes(k); startGame(k); });
  if (TEST) $('m_demo').addEventListener('click', () => { kbDev(); startGame('normal', true); });
  $('bAgain').addEventListener('click', () => { kbDev(); startGame(G.diff, G.demo); });
  $('bMenu').addEventListener('click', () => { kbDev(); toTitle(); });
  $('bResume').addEventListener('click', () => { kbDev(); resume(); });
  $('bRestart').addEventListener('click', () => { kbDev(); startGame(G.diff, G.demo); });
  $('bQuit').addEventListener('click', () => { kbDev(); toTitle(); });
  function setBright() { renderer.toneMappingExposure = BASE_EXPOSURE * (+settings.bright || 1); }
  setBright();
  function paintSettings() {
    $('sPad').value = settings.sensPad; $('vPad').textContent = (+settings.sensPad).toFixed(2);
    $('sMouse').value = settings.sensMouse; $('vMouse').textContent = (+settings.sensMouse).toFixed(2);
    $('sBright').value = settings.bright; $('vBright').textContent = Math.round(settings.bright * 100) + '%';
    $('sVol').value = settings.vol; $('vVol').textContent = Math.round(settings.vol * 100) + '%';
    $('sInv').checked = !!settings.invert;
    $('vQ').textContent = QL().name; $('sAuto').checked = !!settings.auto;
    for (const [id, k] of TCHK) $(id).checked = !!CHEAT[k];
  }
  // mode test / démo (version de test seulement) : triches de la partie en cours, réglées dans la pause
  const TCHK = [['tPts', 'pts'], ['tGod', 'god'], ['tNoZ', 'noz'], ['tSee', 'see']];
  document.body.classList.toggle('zt', TEST);
  for (const [id, k] of TCHK) $(id).addEventListener('change', (e) => {
    CHEAT[k] = e.target.checked;
    if (k === 'pts' && CHEAT.pts && G.mode !== 'title') P.points = Math.max(P.points, TEST_PTS);
    if (k === 'noz' && CHEAT.noz) clearZombies();
  });
  const openDoors = () => DOORS.filter((d) => !d.locked && !d.open && (!d.secret || d.shown)).forEach(openDoor);
  const GOTO = { labo: [47.5, -30, 0], plan: [54, -59, 0], forte: [39.5, -61, 0] };
  const TBTN = {
    bTDoors: () => openDoors(),
    bTItems: () => giveItems(),
    bTPower: () => powerNow(),
    bTZed: () => { const z = new Zombie(P.x - Math.sin(P.yaw) * 5, P.z - Math.cos(P.yaw) * 5, { kind: 'walk', speed: 0.9, hp: 400, level: threat.level }); z.t = 2; z.state = 'chase'; G.zombies.push(z); },
    bTWind: () => takeGun('souffleur'),
    bTLabo: () => { openDoors(); goTo('labo'); },
    bTPlan: () => { openDoors(); goTo('plan'); },
    bTForte: () => { openDoors(); openSecretNow(); goTo('forte'); },
  };
  function goTo(k) { const [x, z, yaw] = GOTO[k]; P.x = x; P.z = z; P.yaw = yaw; P.pitch = 0; P.vx = P.vz = 0; resume(); }
  for (const id in TBTN) $(id).addEventListener('click', (e) => { e.stopPropagation(); kbDev(); if (G.mode === 'pause') { TBTN[id](); if (G.mode === 'pause') resume(); } });
  paintSettings();
  $('bQ').addEventListener('click', () => { settings.q = (settings.q + 1) % 3; saveSettings(); applyQuality(); paintSettings(); });
  $('sAuto').addEventListener('change', (e) => { settings.auto = e.target.checked; if (!settings.auto) applyQuality(); saveSettings(); });
  for (const [id, key] of [['sPad', 'sensPad'], ['sMouse', 'sensMouse'], ['sVol', 'vol'], ['sBright', 'bright']]) $(id).addEventListener('input', (e) => { settings[key] = +e.target.value; if (key === 'vol') SND.setVolume(settings.vol); setBright(); saveSettings(); paintSettings(); });
  $('sInv').addEventListener('change', (e) => { settings.invert = e.target.checked; saveSettings(); });

  // alarme : lueur rouge sur l'arme
  on('spike', () => { vmRim.intensity = 2.5; });

  // ------------------------------------------------------------------ écran titre : la caméra flotte dans le sas
  let attractA = 0;
  function attract(dt) {
    attractA += dt * 0.08;
    camera.position.set(9 + Math.sin(attractA) * 4, 2.1 + Math.sin(attractA * 1.3) * 0.2, 12.5);
    camera.rotation.set(-0.08, Math.sin(attractA * 0.7) * 0.5, 0);
    if (Math.abs(camera.fov - 70) > 0.01) { camera.fov = 70; camera.updateProjectionMatrix(); }
  }

  // ce qu'on peut utiliser devant soi : porte, poste d'arme, pièce, plan, sérum, caisse mystère
  const interact = () => nearInteract() || questInteract() || boxInteract();

  // ------------------------------------------------------------------ boucle
  const clock = { last: performance.now(), fps: 0, n: 0, acc: 0 };
  function frame(now) {
    requestAnimationFrame(frame);
    const realDt = (now - clock.last) / 1000, raw = Math.min(0.05, realDt); clock.last = now;
    autoScale(Math.min(realDt, 0.5), G.mode === 'play');
    clock.acc += realDt; clock.n++; if (clock.acc > 0.5) { clock.fps = Math.round(clock.n / clock.acc); clock.n = 0; clock.acc = 0; }
    poll();
    if (DEBUG && window.__z?.bot && G.mode === 'play') bot();
    // menus au clavier / à la manette
    if (G.mode === 'title') {
      if (I.left || I.up) { selMode = 'normal'; paintModes(selMode); }
      if (I.right || I.down) { selMode = 'hard'; paintModes(selMode); }
      if (I.one) startGame('normal'); else if (I.two) startGame('hard'); else if (I.three && TEST) startGame('normal', true); else if (I.aP) startGame(selMode);
    } else if (G.mode === 'over') { if (I.aP) startGame(G.diff, G.demo); else if (I.bP) toTitle(); }
    else if (G.mode === 'pause') {
      if (I.aP || I.bP || I.pauseP) resume();
      else if (I.yP) startGame(G.diff, G.demo);
      else if (I.up || I.down) { settings.q = clamp(settings.q + (I.up ? 1 : -1), 0, 2); saveSettings(); applyQuality(); paintSettings(); }
      else if (I.left || I.right) { settings.sensPad = clamp(+settings.sensPad + (I.right ? 0.1 : -0.1), 0.3, 2.5); saveSettings(); paintSettings(); }
    } else if (G.mode === 'play' && I.pauseP) pause();

    const dt = G.mode === 'dead' ? raw * 0.4 : raw;
    let prompt = null;
    if (G.mode === 'play' || G.mode === 'dead') {
      G.time += G.mode === 'play' ? dt : 0;
      if (G.mode === 'play') {
        prompt = updatePlayer(dt, I, interact);
        const z = zoneOf[cellAt(P.x, P.z)];
        if (z && z !== G.zone) { G.zone = z; emit('zoneEnter', z); }
        updateFlow(P.x, P.z);
        updateDirector(dt, P.x, P.z);
      } else { P.deadT += Math.min(realDt, 0.25); if (P.deadT > 2.6) { G.mode = 'over'; showTouch(false); showOver(); unlockPointer(); } }
      updateZombies(dt, G.mode === 'play');
      updateDoors(dt); updateStations(); updateQuest(dt, now / 1000); updateBox(dt, now / 1000); updateFX(dt);
      updateCamera(dt);
      touchUse(prompt);
      updateHUD(raw, prompt, DEBUG ? `${clock.fps} i/s · ${QL().name} ${Math.round(view.rScale * 100)}% · ${G.zombies.length}/${threat.maxActive} z · menace ${threat.level.toFixed(2)} · réapparition ${threat.respawnDelay.toFixed(1)} s · ${renderer.info.render.calls} dessins` : null);
    } else if (G.mode === 'title') attract(raw);
    else if (G.mode === 'pause' || G.mode === 'over') updateHUD(0, null, null);
    updateLights(raw, camera.position.x, camera.position.z, now / 1000);
    fxScale(innerHeight * view.PR / (2 * Math.tan(camera.fov * Math.PI / 360)));
    const u = GRADE.uniforms;
    u.time.value = now / 1000;
    u.hurt.value = G.mode === 'title' ? 0 : clamp((1 - P.hp / P.hpMax) * 1.25, 0, 1);
    u.vig.value = G.mode === 'title' ? 1.2 : 1 + P.ads * 0.25;
    u.alarm.value = threat.alarmT > 0 ? (Math.sin(now / 1000 * 6.3) * 0.5 + 0.5) * Math.min(1, threat.alarmT / 2) : 0;
    render(raw, G.mode === 'play' || G.mode === 'dead' || G.mode === 'pause');
  }

  show('title'); paintModes(selMode);
  H.load.classList.add('hide');
  requestAnimationFrame(frame);

  // pilote automatique d'essai (?debug) : vise le zombie le plus proche et tire, recharge, utilise
  function bot() {
    const b = window.__z.bot; let best = null, bd = 1e9;
    for (const z of G.zombies) { if (z.dead || z.state === 'rise') continue; const d = Math.hypot(z.x - P.x, z.z - P.z); if (d < bd) { bd = d; best = z; } }
    if (best) {
      const dx = best.x - P.x, dz = best.z - P.z, dy = (b.head ? 1.62 : 1.2) - 1.6;
      P.yaw = Math.atan2(-dx, -dz); P.pitch = Math.atan2(dy, Math.hypot(dx, dz));
      const g = gun(); if (g.mag > 0) { I.fire = true; I.fireP = true; } else I.reloadP = true;
    }
    if (b.use) I.useP = true;
  }
  // outils d'essai : ?debug → window.__z
  if (DEBUG) window.__z = { spawn: (type, d = 4, kind = 'walk', speed = 1.2, o = 0) => { const z = new Zombie(P.x - Math.sin(P.yaw) * d + Math.cos(P.yaw) * o, P.z - Math.cos(P.yaw) * d - Math.sin(P.yaw) * o, { kind, speed, hp: 99999, type }); z.t = 2; z.state = 'chase'; G.zombies.push(z); return G.zombies.length; }, die: () => { P.hp = 0; P.alive = false; emit('playerDead'); }, T, L, scene, camera, renderer, P, G, I, threat, startGame, pause, takeGun, addPts, spike, openAll: openDoors, giveItems, powerNow, openSecretNow, goTo: (k) => { G.mode = 'pause'; goTo(k); }, quest: questState, box: boxState, Q, CHEAT, startDemo: () => startGame('normal', true), use: () => { const it = interact(); if (it) it.use(); return !!it; }, fire: fireNow, get mode() { return G.mode; }, view: (x, y, z, lx, ly, lz) => { G.mode = 'view'; show(null); H.hud.classList.add('hide'); camera.position.set(x, y, z); camera.lookAt(lx, ly, lz); } };
}
main();
