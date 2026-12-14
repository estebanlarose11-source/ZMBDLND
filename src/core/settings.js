// Réglages du joueur, gardés dans le navigateur.
import { clamp, Q } from './util.js';

const KEY = 'zmbland_breche_settings';
export const settings = Object.assign(
  { sensPad: 1, sensMouse: 1, vol: 0.8, bright: 1, invert: false, q: 0, auto: true, mode: 'normal' },
  (() => { try { return JSON.parse(localStorage.getItem(KEY) || '{}'); } catch (e) { return {}; } })(),
);
if (Q.has('hd')) settings.q = 2;
settings.q = clamp(+settings.q || 0, 0, 2);

// Mode test / Démo (demandes du propriétaire du 14 décembre 2026 : « de l'argent presque illimité sur le lien de test…
// je me balade », puis « un bouton Mode Démo / Test qui me donne 80 000 crédits dès le départ ») : le mode DÉMO de l'écran
// titre lance une partie avec points illimités (80 000), invincible, sans zombies et objets repérés ; tout se change
// dans la pause, pour la partie en cours (les modes Normal / Compliqué démarrent sans triche).
// Seulement dans la version de test : tools/build.py pose ZMB_TEST (false avec --release).
// eslint-disable-next-line no-undef
export const TEST = ZMB_TEST;
export const CHEAT = { pts: false, god: false, noz: false, see: false };
export const tOn = (k) => TEST && !!CHEAT[k];

export function saveSettings() { try { localStorage.setItem(KEY, JSON.stringify(settings)); } catch (e) { /* navigation privée */ } }
