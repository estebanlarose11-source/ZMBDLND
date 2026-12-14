// Son : tout est fabriqué en direct (Web Audio), aucun fichier.
import { clamp, rand } from './util.js';
import { settings } from './settings.js';

let ctx = null, out = null, noise = null, humG = null;
const ok = () => ctx && ctx.state === 'running';

export function init() {
  if (ctx) { if (ctx.state !== 'running') ctx.resume(); return; }
  const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return;
  ctx = new AC();
  const comp = ctx.createDynamicsCompressor(); comp.threshold.value = -12; comp.ratio.value = 4;
  out = ctx.createGain(); out.gain.value = settings.vol; out.connect(comp); comp.connect(ctx.destination);
  const len = ctx.sampleRate * 2; noise = ctx.createBuffer(1, len, ctx.sampleRate);
  const d = noise.getChannelData(0); for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;
  ambience();
}
export const setVolume = (v) => { if (out) out.gain.value = v; };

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
// [fréquence du claquement, durée, grave, volume] ; en intérieur, une queue d'écho plus longue
const GUN = { pistol: [2600, 0.18, 150, 0.6], smg: [2300, 0.13, 120, 0.45], shotgun: [1400, 0.5, 75, 0.85], rifle: [1700, 0.55, 85, 0.85], mg: [2000, 0.14, 105, 0.45], ar: [2100, 0.2, 110, 0.55] };
export function shot(kind) {
  if (!ok()) return; const t = ctx.currentTime;
  if (kind === 'wind') {   // Le Souffleur : coup sourd, puis bourrasque qui part au loin
    osc(t, 0.6, { f: 95, f2: 28, g: 0.9, a: 0.004 }); nz(t, 0.12, { f: 900, f2: 200, g: 0.7, a: 0.001 });
    nz(t, 0.9, { f: 380, f2: 2600, type: 'bandpass', q: 0.9, g: 0.55, a: 0.02 }); nz(t + 0.1, 1.3, { f: 1800, f2: 300, type: 'bandpass', q: 0.7, g: 0.25, a: 0.08 });
    return;
  }
  if (kind === 'zap') { osc(t, 0.4, { f: 1900, f2: 110, type: 'sawtooth', g: 0.22 }); osc(t, 0.25, { f: 700, f2: 2600, type: 'square', g: 0.07 }); nz(t, 0.3, { f: 3800, type: 'bandpass', q: 2, g: 0.3 }); osc(t, 0.5, { f: 70, f2: 35, g: 0.4 }); return; }
  const [f, d, b, g] = GUN[kind] || GUN.pistol;
  nz(t, d, { f, f2: 280, g, a: 0.001 });
  nz(t, 0.035, { f: 7000, type: 'highpass', g: g * 0.5, a: 0.0005 });
  osc(t, d * 0.8, { f: b, f2: 38, g: g * 0.9, a: 0.002 });
  nz(t + 0.05, d * 4, { f: 700, f2: 150, g: g * 0.16, a: 0.02 });       // écho des couloirs
}
export const click = () => { if (ok()) nz(ctx.currentTime, 0.03, { f: 3000, type: 'bandpass', q: 3, g: 0.3 }); };
export function reload(dur) { if (!ok()) return; const t = ctx.currentTime; nz(t + 0.15, 0.05, { f: 1800, type: 'bandpass', q: 4, g: 0.35 }); nz(t + dur * 0.55, 0.06, { f: 1100, type: 'bandpass', q: 4, g: 0.4 }); nz(t + dur * 0.9, 0.05, { f: 2600, type: 'bandpass', q: 5, g: 0.45 }); }
export function groan(dist, pan, run) {
  if (!ok()) return; const g = Math.pow(clamp(1 - dist / 28, 0, 1), 1.4) * 0.55; if (g < 0.01) return;
  const t = ctx.currentTime, to = dest(pan, g), f = run ? rand(150, 240) : rand(68, 112), d = rand(0.6, 1.4);
  const o = ctx.createOscillator(); o.type = 'sawtooth'; o.frequency.setValueAtTime(f, t); o.frequency.linearRampToValueAtTime(f * rand(0.6, 0.85), t + d);
  const lfo = ctx.createOscillator(); lfo.frequency.value = rand(5, 9); const lg = ctx.createGain(); lg.gain.value = f * 0.07; lfo.connect(lg); lg.connect(o.frequency);
  const bp = ctx.createBiquadFilter(); bp.type = 'bandpass'; bp.frequency.value = run ? 950 : rand(420, 650); bp.Q.value = 3;
  const e = ctx.createGain(); e.gain.setValueAtTime(0.0001, t); e.gain.exponentialRampToValueAtTime(0.7, t + 0.12); e.gain.exponentialRampToValueAtTime(0.0001, t + d);
  o.connect(bp); bp.connect(e); e.connect(to); o.start(t); lfo.start(t); o.stop(t + d + 0.05); lfo.stop(t + d + 0.05);
  nz(t, d * 0.8, { f: run ? 2400 : 1100, type: 'bandpass', q: 1.5, g: 0.16, a: 0.08, to });
}
export function vent(dist, pan) {   // un zombie sort d'une bouche d'aération / d'une brèche
  if (!ok()) return; const g = Math.pow(clamp(1 - dist / 35, 0, 1), 1.2) * 0.6; if (g < 0.02) return;
  const t = ctx.currentTime, to = dest(pan, g);
  for (let i = 0; i < 3; i++) nz(t + i * 0.12, 0.12, { f: rand(500, 900), type: 'bandpass', q: 3, g: 0.6, to });
  osc(t, 0.4, { f: 90, f2: 50, type: 'triangle', g: 0.4, to });
}
export function flesh(head) { if (!ok()) return; const t = ctx.currentTime; nz(t, 0.09, { f: 420, g: 0.45 }); if (head) nz(t, 0.06, { f: 3200, type: 'bandpass', q: 2, g: 0.35 }); }
export function tick(kill) { if (ok()) osc(ctx.currentTime, 0.05, { f: kill ? 900 : 1900, type: 'square', g: 0.04 }); }
export function hurt() { if (!ok()) return; const t = ctx.currentTime; nz(t, 0.22, { f: 320, g: 0.7 }); osc(t, 0.3, { f: 120, f2: 55, type: 'sawtooth', g: 0.18 }); }
export function heart() { if (!ok()) return; const t = ctx.currentTime; osc(t, 0.15, { f: 58, f2: 40, g: 0.5 }); osc(t + 0.22, 0.15, { f: 52, f2: 38, g: 0.4 }); }
export function buy() { if (!ok()) return; const t = ctx.currentTime; for (let i = 0; i < 5; i++) osc(t + i * 0.05, 0.3, { f: rand(1800, 3400), type: 'triangle', g: 0.1 }); nz(t, 0.08, { f: 4000, type: 'highpass', g: 0.2 }); }
export function deny() { if (!ok()) return; const t = ctx.currentTime; osc(t, 0.14, { f: 150, type: 'square', g: 0.1 }); osc(t + 0.17, 0.2, { f: 120, type: 'square', g: 0.1 }); }
export function knife() { if (!ok()) return; nz(ctx.currentTime, 0.16, { f: 800, f2: 4000, type: 'bandpass', q: 1.5, g: 0.35 }); }
export function pickup() {   // pièce ramassée : petit carillon
  if (!ok()) return; const t = ctx.currentTime;
  [784, 988, 1319].forEach((f, i) => osc(t + i * 0.07, 0.5, { f, type: 'triangle', g: 0.12 }));
  nz(t, 0.08, { f: 2500, type: 'bandpass', q: 2, g: 0.15 });
}
export function clunk() {    // pièce posée dans son emplacement
  if (!ok()) return; const t = ctx.currentTime;
  nz(t, 0.12, { f: 600, g: 0.7, a: 0.001 }); osc(t, 0.25, { f: 160, f2: 60, type: 'square', g: 0.15 }); osc(t + 0.05, 0.4, { f: 1200, type: 'triangle', g: 0.06 });
}
export function power() {    // le courant revient : générateur qui démarre, relais, bourdonnement
  if (!ok()) return; const t = ctx.currentTime;
  osc(t, 2.6, { f: 18, f2: 100, type: 'sawtooth', g: 0.22, a: 0.3 }); nz(t, 2.6, { f: 120, f2: 900, type: 'bandpass', q: 1.5, g: 0.25, a: 0.3 });
  for (let i = 0; i < 7; i++) nz(t + 0.5 + i * rand(0.15, 0.35), 0.05, { f: 2200, type: 'bandpass', q: 3, g: 0.35 });
  nz(t + 2.4, 0.5, { f: 260, g: 0.8, a: 0.002 }); osc(t + 2.4, 1.6, { f: 100, type: 'sawtooth', g: 0.08, a: 0.05 });
}
export function drink() {    // sérum : on décapsule, on boit, ça monte
  if (!ok()) return; const t = ctx.currentTime;
  nz(t, 0.06, { f: 3000, type: 'bandpass', q: 3, g: 0.3 });
  for (let i = 0; i < 4; i++) nz(t + 0.2 + i * 0.18, 0.12, { f: 500, f2: 300, type: 'bandpass', q: 2, g: 0.25 });
  osc(t + 0.9, 0.8, { f: 220, f2: 880, type: 'triangle', g: 0.12, a: 0.05 });
}
/** Caisse mystère : le couvercle se lève, petite boîte à musique qui tourne (dur s), puis l'arme sort. */
export function boxRoll(dur) {
  if (!ok()) return; const t = ctx.currentTime;
  nz(t, 0.4, { f: 400, f2: 1200, type: 'bandpass', q: 2, g: 0.3 });
  const notes = [523, 659, 784, 659, 587, 740, 880, 740, 523, 659, 784, 1047];
  let u = 0.1, i = 0;
  while (u < dur) { const f = notes[i % notes.length]; osc(t + u, 0.35, { f, type: 'triangle', g: 0.07 }); osc(t + u, 0.25, { f: f * 2.01, type: 'sine', g: 0.025 }); u += 0.09 + (u / dur) * 0.22; i++; }
  osc(t + dur, 0.9, { f: 392, type: 'triangle', g: 0.12 }); osc(t + dur, 0.9, { f: 523, type: 'triangle', g: 0.1 }); osc(t + dur, 0.9, { f: 659, type: 'triangle', g: 0.08 });
}
export function door() {   // porte blindée qui se lève : moteur + chocs
  if (!ok()) return; const t = ctx.currentTime;
  osc(t, 1.6, { f: 55, f2: 80, type: 'sawtooth', g: 0.12, a: 0.1 });
  nz(t, 1.6, { f: 300, f2: 900, type: 'bandpass', q: 2, g: 0.25, a: 0.1 });
  nz(t + 1.55, 0.4, { f: 200, g: 0.7 }); osc(t + 1.55, 0.5, { f: 70, f2: 35, g: 0.5 });
}
/** Alarme : pic de tension (porte ouverte, objectif, extraction…). */
export function alarm(n = 3) {
  if (!ok()) return; const t = ctx.currentTime;
  for (let i = 0; i < n; i++) { osc(t + i * 0.9, 0.7, { f: 620, f2: 440, type: 'square', g: 0.07, a: 0.02 }); osc(t + i * 0.9, 0.7, { f: 625, f2: 445, type: 'sawtooth', g: 0.04, a: 0.02 }); }
  osc(t, 1.4, { f: 70, f2: 32, g: 0.45, a: 0.01 });
}
export function sting() {   // début de partie
  if (!ok()) return; const t = ctx.currentTime;
  [73.4, 110, 146.8, 174.6].forEach((f) => {
    const to = dest(0, 0.2), o = ctx.createOscillator(); o.type = 'sawtooth'; o.frequency.value = f; o.detune.value = rand(-9, 9);
    const lp = ctx.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.setValueAtTime(180, t); lp.frequency.linearRampToValueAtTime(1400, t + 1.6); lp.frequency.linearRampToValueAtTime(260, t + 4.2);
    const e = ctx.createGain(); e.gain.setValueAtTime(0.0001, t); e.gain.exponentialRampToValueAtTime(0.5, t + 0.9); e.gain.exponentialRampToValueAtTime(0.0001, t + 4.6);
    o.connect(lp); lp.connect(e); e.connect(to); o.start(t); o.stop(t + 4.7);
  });
  osc(t, 1.3, { f: 90, f2: 28, g: 0.8, a: 0.01 }); nz(t, 1.1, { f: 220, f2: 40, g: 0.5, a: 0.01 });
}
function ambience() {
  // ronflement des ventilations + bourdonnement électrique 50 Hz des néons
  const s = ctx.createBufferSource(); s.buffer = noise; s.loop = true;
  const lp = ctx.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = 220;
  const wg = ctx.createGain(); wg.gain.value = 0.07; s.connect(lp); lp.connect(wg); wg.connect(out); s.start();
  humG = ctx.createGain(); humG.gain.value = 0.012; humG.connect(out);
  for (const f of [50, 100, 150]) { const o = ctx.createOscillator(); o.type = 'sine'; o.frequency.value = f; const g = ctx.createGain(); g.gain.value = 1 / (f / 50); o.connect(g); g.connect(humG); o.start(); }
}
/** Montée de la menace : le bourdonnement grossit un peu. */
export function tension(k) { if (humG) humG.gain.value = 0.012 + clamp(k, 0, 1) * 0.02; }
