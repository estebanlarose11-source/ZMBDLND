// Réglages du joueur, gardés dans le navigateur.
import { clamp, Q } from './util.js';

const KEY = 'zmbland_breche_settings';
export const settings = Object.assign(
  { sensPad: 1, sensMouse: 1, vol: 0.8, bright: 1, invert: false, q: 0, auto: true, mode: 'normal' },
  (() => { try { return JSON.parse(localStorage.getItem(KEY) || '{}'); } catch (e) { return {}; } })(),
);
if (Q.has('hd')) settings.q = 2;
settings.q = clamp(+settings.q || 0, 0, 2);

export function saveSettings() { try { localStorage.setItem(KEY, JSON.stringify(settings)); } catch (e) { /* navigation privée */ } }
