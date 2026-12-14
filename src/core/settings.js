// Réglages du joueur, gardés dans le navigateur.
import { clamp, Q } from './util.js';

const KEY = 'zmbland_breche_settings';
export const settings = Object.assign(
  { sensPad: 1, sensMouse: 1, vol: 0.8, bright: 1, invert: false, q: 0, auto: true, mode: 'normal', tPts: true, tGod: true, tNoZ: false },
  (() => { try { return JSON.parse(localStorage.getItem(KEY) || '{}'); } catch (e) { return {}; } })(),
);
if (Q.has('hd')) settings.q = 2;
settings.q = clamp(+settings.q || 0, 0, 2);

// Mode test (demande du propriétaire du 14 décembre 2026 : « de l'argent presque illimité sur le lien de test… ouvrir
// les portes sans jouer, je me balade ») : points illimités, invincible, sans zombies, réglables dans la pause.
// Seulement dans la version de test : tools/build.py pose ZMB_TEST (false avec --release).
// eslint-disable-next-line no-undef
export const TEST = ZMB_TEST;
export const tOn = (k) => TEST && !!settings[k];

export function saveSettings() { try { localStorage.setItem(KEY, JSON.stringify(settings)); } catch (e) { /* navigation privée */ } }
