// Directeur de la menace : PAS de manches. Un niveau de menace monte en continu avec le temps et les kills,
// et décide combien de zombies peuvent être là en même temps, à quel rythme ils réapparaissent, leur vie, leur vitesse.
//
//   threatLevel = elapsedTime (min) × perMin + totalKills × perKill + pics de tension (qui s'effacent tout seuls)
//
// Garde-fous : plafond de zombies actifs, délai de réapparition minimum, jamais d'apparition près du joueur
// ni sous ses yeux, petites différences d'un zombie à l'autre.
import { rand, clamp, pick } from '../core/util.js';
import { tOn } from '../core/settings.js';
import { on, emit } from '../core/events.js';
import * as SND from '../core/audio.js';
import { camera } from '../core/engine.js';
import { THREAT } from './config.js';
import { G, P, D } from './state.js';
import { Zombie, aliveCount } from './zombies.js';
import { SPAWNS, ZONES } from '../world/layout.js';
import { walkDist, lineOfSight } from '../world/grid.js';

export const threat = { level: 0, base: 0, spike: 0, maxActive: 0, respawnDelay: 0, cooldown: 0, alarmT: 0 };

export function resetDirector() {
  Object.assign(threat, { level: 0, base: 0, spike: 0, cooldown: THREAT.grace, alarmT: 0, firstDone: false });
}

/** Pic de tension ponctuel (porte ouverte, boîte mystère, objectif, extraction…), puis retour à la courbe. */
export function spike(amount, reason) {
  threat.spike = Math.min(THREAT.spikeMax, threat.spike + amount);
  threat.cooldown = Math.min(threat.cooldown, 0.4);       // les renforts arrivent tout de suite
  threat.alarmT = 6;
  SND.alarm(3);
  emit('spike', { amount, reason });
}
// un zombie tué n'est remplacé qu'après le délai de réapparition (qui raccourcit avec la menace)
on('kill', () => { threat.cooldown = Math.max(threat.cooldown, threat.respawnDelay * rand(0.8, 1.2)); });

/** Courbes : tout dépend du niveau de menace et du mode. */
export function curves(level, m = D()) {
  const [a0, per, cap] = m.maxActive, [r0, k, rMin] = m.respawn;
  return {
    maxActive: Math.min(cap, Math.floor(a0 + level * per)),
    respawnDelay: Math.max(rMin, r0 * Math.exp(-k * level)),
    hp: m.hp[0] * (1 + m.hp[1] * level),
    pJog: clamp((level - m.joggers) * 0.25, 0, 0.7),
    pRun: clamp((level - m.runners) * 0.12, 0, 0.75),
  };
}

function zombieStats(c, m) {
  const u = Math.random();
  const kind = u < c.pRun ? 'run' : u < c.pRun + c.pJog * (1 - c.pRun) ? 'jog' : 'walk';
  const base = kind === 'run' ? rand(3.3, 4.0) : kind === 'jog' ? rand(2.1, 2.6) : rand(1.05, 1.5);
  return { kind, speed: base * m.speed * (1 + Math.min(0.15, threat.level * 0.012)), hp: Math.round(c.hp * rand(0.88, 1.12)), level: threat.level };
}

/** Choisit une brèche : zone ouverte, assez loin à pied, pas trop loin, et de préférence hors de vue du joueur. */
function pickSpawn(px, pz) {
  const ok = [], hidden = [];
  for (const s of SPAWNS) {
    if (!ZONES[s.zone].open) continue;
    const x = s.x + 0.5, z = s.z + 0.5, wd = walkDist(x, z);
    if (wd < 0 || wd < THREAT.minSpawnDist || wd > THREAT.maxSpawnDist) continue;
    ok.push(s);
    // vu par le joueur ? (devant lui et rien entre les deux)
    const dx = x - px, dz = z - pz, dl = Math.hypot(dx, dz);
    const fx = -Math.sin(P.yaw), fz = -Math.cos(P.yaw);
    const inFront = (dx * fx + dz * fz) / dl > 0.35;
    if (!inFront || !lineOfSight(camera.position.x, camera.position.y, camera.position.z, x, 1.0, z)) hidden.push(s);
  }
  if (hidden.length) return pick(hidden);
  if (ok.length) return pick(ok);
  return null;
}

export function updateDirector(dt, px, pz) {
  const m = D();
  threat.base = (G.time / 60) * m.perMin + G.kills * m.perKill;
  threat.spike *= Math.exp(-dt * 3 / THREAT.spikeDecay);
  threat.level = threat.base + threat.spike;
  const c = curves(threat.level, m);
  threat.maxActive = c.maxActive; threat.respawnDelay = c.respawnDelay;
  threat.alarmT = Math.max(0, threat.alarmT - dt);
  SND.tension(threat.level / 10);

  threat.cooldown -= dt;
  if (tOn('tNoZ')) return;            // mode test : balade sans zombies
  if (threat.cooldown > 0) return;
  const alive = aliveCount();
  if (alive >= c.maxActive) { threat.cooldown = 0.25; return; }
  const s = pickSpawn(px, pz);
  if (!s) { threat.cooldown = 1; return; }
  G.zombies.push(new Zombie(s.x + 0.5 + rand(-0.15, 0.15), s.z + 0.5 + rand(-0.15, 0.15), zombieStats(c, m)));
  // au tout début, les premiers arrivent ensemble ; ensuite au rythme du délai de réapparition
  if (!threat.firstDone && aliveCount() < THREAT.firstWave) threat.cooldown = 0.8;
  else { threat.firstDone = true; threat.cooldown = c.respawnDelay * rand(0.7, 1.3); }
}

/** Libellé de la menace pour l'écran. */
export function threatLabel(level) {
  let r = THREAT.levels[0];
  for (const l of THREAT.levels) if (level >= l[0]) r = l;
  return r;
}
