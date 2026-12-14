// Entrées : clavier (codes physiques : ZQSD en AZERTY = WASD en QWERTY), souris, manette Xbox.
// Chaque image, poll() remplit I (état) ; les champs en …P sont « vient d'être appuyé ».
import { canvas } from './engine.js';

export const I = {};
export const dev = { last: 'kb' };          // 'kb' ou 'pad' : pour afficher les bonnes touches
export const hooks = { playing: () => false, onUnlock: () => {}, onPad: () => {} };

const keys = {}, kbEdge = {};
let mdx = 0, mdy = 0, mouseL = false, mouseR = false, wheel = 0, locked = false;
let pad = null; const padPrev = [];

addEventListener('keydown', (e) => {
  if (!keys[e.code]) kbEdge[e.code] = true;
  keys[e.code] = true; dev.last = 'kb';
  if (['Space', 'ArrowUp', 'ArrowDown', 'Tab'].includes(e.code)) e.preventDefault();
});
addEventListener('keyup', (e) => { keys[e.code] = false; });
addEventListener('blur', () => { for (const k in keys) keys[k] = false; mouseL = mouseR = false; });
addEventListener('mousemove', (e) => { if (locked) { mdx += e.movementX; mdy += e.movementY; dev.last = 'kb'; } });
canvas.addEventListener('mousedown', (e) => {
  dev.last = 'kb';
  if (hooks.playing() && !locked) { lockPointer(); return; }
  if (e.button === 0) { mouseL = true; kbEdge.Mouse0 = true; } if (e.button === 2) mouseR = true;
});
addEventListener('mouseup', (e) => { if (e.button === 0) mouseL = false; if (e.button === 2) mouseR = false; });
addEventListener('contextmenu', (e) => e.preventDefault());
addEventListener('wheel', (e) => { if (hooks.playing()) wheel += Math.sign(e.deltaY); }, { passive: true });
export function lockPointer() { try { const p = canvas.requestPointerLock(); if (p && p.catch) p.catch(() => {}); } catch (e) { /* refusé */ } }
export function unlockPointer() { if (document.pointerLockElement) document.exitPointerLock(); }
document.addEventListener('pointerlockchange', () => {
  locked = document.pointerLockElement === canvas;
  if (!locked && dev.last === 'kb') hooks.onUnlock();
});
addEventListener('gamepadconnected', () => { dev.last = 'pad'; hooks.onPad(); });

const dz = (v, d = 0.14) => (Math.abs(v) < d ? 0 : Math.sign(v) * (Math.abs(v) - d) / (1 - d));

export function poll() {
  pad = null;
  const pads = navigator.getGamepads ? navigator.getGamepads() : [];
  for (const g of pads) if (g && g.connected !== false && g.buttons && g.buttons.length >= 12) { pad = g; break; }
  const b = (i) => !!(pad && pad.buttons[i] && (pad.buttons[i].pressed || pad.buttons[i].value > 0.5));
  const bv = (i) => (pad && pad.buttons[i] ? pad.buttons[i].value : 0);
  const be = (i) => b(i) && !padPrev[i];
  const k = (c) => !!keys[c], ke = (c) => !!kbEdge[c];
  let mx = (k('KeyD') || k('ArrowRight') ? 1 : 0) - (k('KeyA') || k('ArrowLeft') ? 1 : 0);
  let mz = (k('KeyW') || k('ArrowUp') ? 1 : 0) - (k('KeyS') || k('ArrowDown') ? 1 : 0);
  let lx = 0, ly = 0;
  if (pad) {
    const ax = pad.axes;
    const sx = dz(ax[0] || 0), sy = dz(ax[1] || 0);
    if (sx || sy) { mx = sx; mz = -sy; }
    const rx = dz(ax[2] || 0, 0.12), ry = dz(ax[3] || 0, 0.12);
    lx = Math.sign(rx) * rx * rx; ly = Math.sign(ry) * ry * ry;      // courbe : précis au centre, rapide au bord
    if (sx || sy || rx || ry || pad.buttons.some((x) => x.pressed)) dev.last = 'pad';
  }
  const ml = Math.hypot(mx, mz); if (ml > 1) { mx /= ml; mz /= ml; }
  Object.assign(I, {
    mx, mz, padLx: lx, padLy: ly, mouseX: mdx, mouseY: mdy,
    fire: mouseL || bv(7) > 0.3, fireP: ke('Mouse0') || (bv(7) > 0.3 && !padPrev.rt),
    ads: mouseR || bv(6) > 0.3 || !!I.adsForce,
    jumpP: ke('Space') || be(0),
    useP: ke('KeyE') || ke('KeyF'), xP: be(2), reloadP: ke('KeyR'),
    swapP: be(3) || ke('Digit1') || ke('Digit2') || wheel !== 0, swapTo: ke('Digit1') ? 0 : ke('Digit2') ? 1 : -1,
    knifeP: be(1) || be(5) || be(11) || ke('KeyV'),
    sprintP: be(10), sprintK: k('ShiftLeft') || k('ShiftRight'),
    pauseP: be(9) || be(8) || ke('KeyP') || ke('Escape'),
    // menus
    aP: be(0) || ke('Enter') || ke('Space'), bP: be(1), yP: be(3),
    left: be(14) || ke('ArrowLeft') || ke('KeyA'), right: be(15) || ke('ArrowRight') || ke('KeyD'),
    up: be(12), down: be(13), one: ke('Digit1') || ke('Numpad1'), two: ke('Digit2') || ke('Numpad2'),
  });
  mdx = mdy = 0; wheel = 0;
  if (pad) { for (let i = 0; i < pad.buttons.length; i++) padPrev[i] = b(i); padPrev.rt = bv(7) > 0.3; }
  for (const c in kbEdge) delete kbEdge[c];
}

export function rumble(strong, weak, ms) {
  const a = pad && pad.vibrationActuator;
  if (a && a.playEffect) { try { a.playEffect('dual-rumble', { duration: ms, strongMagnitude: strong, weakMagnitude: weak }).catch(() => {}); } catch (e) { /* pas de vibreur */ } }
}
