// État de la partie, partagé par les modules (joueur P, partie G).
import { MODES, POINTS, START_WEAPON, WEAPONS, TEST_PTS } from './config.js';
import { tOn } from '../core/settings.js';
import { START } from '../world/layout.js';

export const P = {};          // le joueur
export const G = {            // la partie
  mode: 'title',              // 'title' | 'play' | 'pause' | 'dead' | 'over'
  diff: 'normal',             // clé de MODES
  zombies: [],
  time: 0,                    // temps de jeu écoulé (s) — elapsedTime
  kills: 0, heads: 0,         // totalKills
  gunsGot: [],                // armes obtenues pendant la partie (écran de fin)
  zone: null,
  win: false,
};
export const D = () => MODES[G.diff];   // réglages du mode choisi

export function resetState(diff) {
  G.diff = diff; G.zombies.length = 0; G.time = 0; G.kills = 0; G.heads = 0; G.gunsGot = [START_WEAPON]; G.zone = null; G.win = false;
  Object.assign(P, {
    x: START.x, z: START.z, y: 0, vy: 0, vx: 0, vz: 0, yaw: START.yaw, pitch: 0, recoil: 0,
    hp: 100, hurtT: -99, alive: true, points: tOn('pts') ? TEST_PTS : POINTS.start,
    hpMax: 100, spdK: 1, relK: 1, rofK: 1, perks: [],
    guns: [{ id: START_WEAPON, mag: WEAPONS[START_WEAPON].mag, res: WEAPONS[START_WEAPON].res }], cur: 0,
    ads: 0, sprint: false, sprinting: false, nextShot: 0, reload: 0, relDur: 0, swap: 0, swapTo: -1, knife: 0, knifeHit: false,
    bob: 0, shake: 0, spreadBoost: 0, heartT: 0, onGround: true, deadT: 0, hitDir: 0, hitDirT: 0,
  });
}
export const gun = () => P.guns[P.cur];
