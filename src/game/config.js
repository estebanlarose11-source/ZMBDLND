// Tous les réglages du jeu au même endroit : modes de difficulté, courbe de la menace, points, armes.
// Changer un chiffre ici suffit, le reste du code lit ces tables.

/**
 * Modes de difficulté. La menace (threatLevel) est un nombre qui monte sans arrêt :
 *   menace = minutes écoulées × perMin + zombies tués × perKill + pics de tension en cours
 * Tout le reste en découle (nombre de zombies en même temps, délai de réapparition, vie, vitesse).
 */
export const MODES = {
  normal: {
    name: 'NORMAL',
    desc: 'La menace monte doucement. Le temps d\'explorer, d\'acheter des armes et de viser l\'extraction.',
    perMin: 0.55,          // menace gagnée par minute
    perKill: 0.018,        // menace gagnée par zombie tué
    maxActive: [3, 1.5, 18],   // [au départ, + par point de menace, plafond] zombies en même temps
    respawn: [7, 0.16, 1.4],   // [délai au départ (s), baisse par point de menace (exponentielle), délai minimum]
    hp: [110, 0.16],           // [vie au départ, + 16 % par point de menace]
    speed: 1,                  // multiplicateur des vitesses
    joggers: 2, runners: 4.5,  // menace à partir de laquelle des zombies trottinent / courent
    damage: 28,                // dégâts d'un coup de zombie (sur 100)
    regenDelay: 3, regen: 30,  // la santé remonte après 3 s sans coup, à 30 / s
  },
  hard: {
    name: 'COMPLIQUÉ',
    desc: 'La menace monte vite avec le temps et chaque zombie tué. Zombies plus rapides et plus coriaces, plus tôt.',
    perMin: 1.0,
    perKill: 0.032,
    maxActive: [5, 2.1, 28],
    respawn: [4.5, 0.2, 0.6],
    hp: [140, 0.2],
    speed: 1.1,
    joggers: 0.8, runners: 2.5,
    damage: 40,
    regenDelay: 4.5, regen: 22,
  },
};

/** Garde-fous communs aux deux modes. */
export const THREAT = {
  grace: 6,            // secondes sans aucun zombie au tout début
  firstWave: 2,        // zombies déjà là au bout de la grâce
  minSpawnDist: 13,    // jamais d'apparition à moins de 13 m (à pied) du joueur…
  maxSpawnDist: 48,    // …ni trop loin (les zombies arrivent vite au contact)
  spikeDecay: 40,      // un pic de tension s'efface en ~40 s (retour à la courbe normale)
  spikeMax: 4,         // jamais plus de +4 de menace en pics cumulés
  levels: [[0, 'FAIBLE', '#7fd36a'], [2.5, 'MODÉRÉE', '#e5d14a'], [5, 'ÉLEVÉE', '#f29a3a'], [8, 'CRITIQUE', '#ff4a3a']],
};

/** Points gagnés. */
export const POINTS = { start: 500, hit: 10, kill: 60, head: 100, knife: 130, brute: 150 };
/** Mode test / Démo : points de départ, et de nouveau ce total dès qu'un achat ferait passer sous TEST_LOW. */
export const TEST_PTS = 80000, TEST_LOW = 10000;

/**
 * Armes (vrais modèles des années 40, modélisés dans Blender).
 * rpm = cadence, dmg = dégâts au corps, head = multiplicateur tête, mag / res = chargeur / réserve,
 * rel = rechargement (s), spr / ads = dispersion à la hanche / en visant (radians), rec = recul,
 * pen = zombies traversés, pel = plombs (fusils à pompe), range = distance où les dégâts commencent à baisser.
 */
export const WEAPONS = {
  p38:      { name: 'Walther P38',        snd: 'pistol',  auto: 0, rpm: 400,  dmg: 40,   head: 3,   mag: 8,   res: 64,  rel: 1.6, spr: 0.012, ads: 0.003, rec: 0.022, pen: 1, range: 18, pistol: 1 },
  mosin:    { name: 'Mosin-Nagant',       snd: 'rifle',   auto: 0, rpm: 55,   dmg: 300,  head: 3,   mag: 5,   res: 50,  rel: 2.5, spr: 0.04,  ads: 0,     rec: 0.06,  pen: 3, range: 80, zoom: 1 },
  thompson: { name: 'Thompson M1928',     snd: 'smg',     auto: 1, rpm: 720,  dmg: 40,   head: 2.5, mag: 20,  res: 160, rel: 2.3, spr: 0.03,  ads: 0.012, rec: 0.011, pen: 1, range: 20, fg: 1 },
  trench:   { name: 'Fusil à pompe M97',  snd: 'shotgun', auto: 0, rpm: 85,   dmg: 48,   head: 1.6, mag: 6,   res: 60,  rel: 2.8, spr: 0.075, ads: 0.055, rec: 0.07,  pen: 1, range: 7, pel: 8 },
  stg44:    { name: 'StG 44',             snd: 'ar',      auto: 1, rpm: 560,  dmg: 62,   head: 2.5, mag: 30,  res: 180, rel: 2.4, spr: 0.028, ads: 0.006, rec: 0.013, pen: 1, range: 35 },
  bar:      { name: 'BAR',                snd: 'ar',      auto: 1, rpm: 480,  dmg: 85,   head: 2.4, mag: 20,  res: 180, rel: 2.6, spr: 0.03,  ads: 0.007, rec: 0.017, pen: 2, range: 45 },
  // pour la boîte mystère (étape suivante)
  mg42:     { name: 'MG42',               snd: 'mg',      auto: 1, rpm: 1150, dmg: 62,   head: 2,   mag: 125, res: 375, rel: 5,   spr: 0.045, ads: 0.02,  rec: 0.009, pen: 2, range: 40 },
  dbl:      { name: 'Fusil double canon', snd: 'shotgun', auto: 0, rpm: 320,  dmg: 62,   head: 1.5, mag: 2,   res: 60,  rel: 2.2, spr: 0.09,  ads: 0.07,  rec: 0.09,  pen: 1, range: 6, pel: 10 },
  ppsh:     { name: 'PPSh-41',            snd: 'smg',     auto: 1, rpm: 1000, dmg: 40,   head: 2.5, mag: 71,  res: 284, rel: 2.9, spr: 0.036, ads: 0.014, rec: 0.008, pen: 1, range: 20 },
  fulg:     { name: 'Le Fulgurant',       snd: 'zap',     auto: 0, rpm: 190,  dmg: 1600, head: 1,   mag: 20,  res: 160, rel: 2.4, spr: 0.004, ads: 0.002, rec: 0.035, pen: 1, range: 99, splash: 2.8, sdmg: 700 },
  // l'arme rare de la caisse mystère (demande du propriétaire du 14 décembre 2026) : une bourrasque qui projette les
  // zombies en arrière et les tue d'un coup, dans un cône devant soi (blast = portée en m, cone = cos du demi-angle)
  souffleur: { name: 'Le Souffleur',      snd: 'wind',    auto: 0, rpm: 70,   dmg: 0,    head: 1,   mag: 3,   res: 15,  rel: 3.0, spr: 0,     ads: 0,     rec: 0.1,   pen: 99, range: 16, blast: 16, cone: 0.8, fg: 1 },
};
/** Caisse mystère : prix et chances de chaque arme (le Souffleur ≈ 1 fois sur 40). */
export const BOX_COST = 950;
export const BOX_POOL = [['thompson', 10], ['trench', 10], ['stg44', 10], ['bar', 9], ['mosin', 6], ['mg42', 9], ['dbl', 8], ['ppsh', 9], ['fulg', 5], ['souffleur', 2]];
export const START_WEAPON = 'p38';
export const MAX_GUNS = 2;
