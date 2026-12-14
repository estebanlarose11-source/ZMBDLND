// Le plan du complexe, en mètres (x vers l'est, z vers le sud ; le joueur démarre en regardant le nord).
// Une pièce = un rectangle [x0, z0, x1, z1] ; deux pièces qui se touchent communiquent.
// Pour agrandir la carte : ajouter des pièces, une porte entre elles et des brèches (apparitions).

export const BOUNDS = { x0: -9, z0: -70, x1: 66, z1: 17 };

/** Zones du complexe (affichées en haut de l'écran quand on y entre). */
export const ZONES = {
  sas:      { name: 'SECTEUR A · SAS D\'ENTRÉE',       open: true },
  galeries: { name: 'SECTEUR A · GALERIES DE SERVICE', open: false },
  labo:     { name: 'SECTEUR B · LABORATOIRE 1',       open: false },
  // secteur C (demande du propriétaire du 14 décembre 2026) : 4 couloirs derrière le labo, un seul mène à la salle du plan
  c1:       { name: 'SECTEUR C · COULOIR A',           open: false },
  c2:       { name: 'SECTEUR C · COULOIR B',           open: false },
  c3:       { name: 'SECTEUR C · COULOIR C',           open: false },
  c4:       { name: 'SECTEUR C · COULOIR D',           open: false },
  plan:     { name: 'SECTEUR C · SALLE DU PLAN',       open: false },
  forte:    { name: 'SECTEUR C · SALLE FORTE',         open: false },
};

// sol : 'beton' ou 'hangar' ; ceil : hauteur du plafond ; lamps : écart entre néons, part de néons rouges / en panne
export const ROOMS = [
  { zone: 'sas',      r: [0, 0, 18, 14],     ceil: 4.2, floor: 'beton',  lamps: { sp: 5, red: 0, broken: 0.1 } },
  { zone: 'galeries', r: [7, -26, 11, -1],   ceil: 3.4, floor: 'beton',  lamps: { sp: 6, red: 0.4, broken: 0.25 } },
  { zone: 'galeries', r: [11, -26, 34, -21], ceil: 3.4, floor: 'beton',  lamps: { sp: 6, red: 0.4, broken: 0.25 } },
  { zone: 'galeries', r: [-6, -19, 6, -8],   ceil: 3.6, floor: 'beton',  lamps: { sp: 5, red: 0.2, broken: 0.3 } },
  { zone: 'galeries', r: [6, -15, 7, -11],   ceil: 3.0, floor: 'beton',  lamps: null },
  { zone: 'labo',     r: [35, -39, 58, -12], ceil: 5.0, floor: 'hangar', lamps: { sp: 5.5, red: 0.1, broken: 0.15 } },
  // secteur C : sans courant au départ (power : néons éteints, quelques veilleuses rouges) jusqu'au mur du plan
  { zone: 'c1',       r: [36, -48, 38, -40], ceil: 3.2, floor: 'beton',  lamps: { sp: 4, red: 0, broken: 0.1 }, power: true },
  { zone: 'c1',       r: [29, -50, 38, -48], ceil: 3.2, floor: 'beton',  lamps: { sp: 4, red: 0, broken: 0.1 }, power: true },
  { zone: 'c2',       r: [41, -53, 43, -40], ceil: 3.2, floor: 'beton',  lamps: { sp: 4, red: 0, broken: 0.1 }, power: true },
  { zone: 'c3',       r: [47, -46, 49, -40], ceil: 3.2, floor: 'beton',  lamps: { sp: 4, red: 0, broken: 0.1 }, power: true },
  { zone: 'c3',       r: [47, -48, 57, -46], ceil: 3.2, floor: 'beton',  lamps: { sp: 4, red: 0, broken: 0.1 }, power: true },
  { zone: 'c3',       r: [55, -56, 57, -48], ceil: 3.2, floor: 'beton',  lamps: { sp: 4, red: 0, broken: 0.1 }, power: true },
  { zone: 'c4',       r: [53, -45, 55, -40], ceil: 3.2, floor: 'beton',  lamps: { sp: 4, red: 0, broken: 0.1 }, power: true },
  { zone: 'c4',       r: [55, -45, 64, -43], ceil: 3.2, floor: 'beton',  lamps: { sp: 4, red: 0, broken: 0.1 }, power: true },
  { zone: 'plan',     r: [46, -68, 62, -56], ceil: 4.5, floor: 'hangar', lamps: { sp: 5, red: 0, broken: 0 },    power: true },
  { zone: 'forte',    r: [34, -68, 45, -58], ceil: 4.0, floor: 'hangar', lamps: { sp: 4.5, red: 0, broken: 0 },  power: true },
];

/**
 * Portes blindées. cost = prix pour l'ouvrir ; locked = pas encore accessible (prochaines étapes).
 * Ouvrir une porte = pic de tension (des zombies arrivent de la nouvelle zone).
 */
export const DOORS = [
  { id: 'd1', r: [8, -1, 10, 0],   cost: 750,  zones: ['sas', 'galeries'],  label: 'GALERIES DE SERVICE' },
  { id: 'd2', r: [34, -25, 35, -22], cost: 1250, zones: ['galeries', 'labo'], label: 'LABORATOIRE 1' },
  { id: 'l1', r: [18, 5, 19, 8],   locked: true, label: 'SECTEUR TECHNIQUE' },
  // les 4 portes du nord du labo (toutes pareilles : un seul couloir mène plus loin)
  { id: 'p1', r: [36, -40, 38, -39], cost: 1000, zones: ['labo', 'c1'], label: 'COULOIR A' },
  { id: 'p2', r: [41, -40, 43, -39], cost: 1000, zones: ['labo', 'c2'], label: 'COULOIR B' },
  { id: 'p3', r: [47, -40, 49, -39], cost: 1000, zones: ['labo', 'c3', 'plan'], label: 'COULOIR C' },
  { id: 'p4', r: [53, -40, 55, -39], cost: 1000, zones: ['labo', 'c4'], label: 'COULOIR D' },
  // porte secrète : un mur comme les autres tant que le courant n'est pas rétabli (quest.js la fait apparaître)
  { id: 's1', r: [45, -63, 46, -61], cost: 0, secret: true, zones: ['plan', 'forte'], label: 'SALLE FORTE' },
  { id: 'l3', r: [6, 14, 12, 15],  locked: true, sealed: true, label: 'SORTIE CONDAMNÉE' },
];

/** Obstacles au sol (on tourne autour ; les balles passent au-dessus si elles visent plus haut que h). */
export const OBSTACLES = [
  // sas : banque d'accueil, caisses
  { r: [6, 5, 11, 6], h: 1.05, kind: 'desk' },
  { r: [2, 2, 3, 3], h: 0.9, kind: 'crate' }, { r: [3, 2, 4, 3], h: 0.9, kind: 'crate2' },
  { r: [15, 2, 16, 3], h: 1.0, kind: 'barrel' }, { r: [15, 10, 17, 11], h: 1.2, kind: 'crates' },
  { r: [2, 10, 3, 11], h: 1.0, kind: 'barrel' },
  // galeries
  { r: [7, -7, 8, -6], h: 0.9, kind: 'crate' }, { r: [10, -12, 11, -11], h: 0.9, kind: 'crate2' },
  { r: [7, -18, 8, -17], h: 1.0, kind: 'barrel' }, { r: [20, -26, 21, -25], h: 0.9, kind: 'crate' },
  { r: [27, -22, 28, -21], h: 1.0, kind: 'barrel' }, { r: [30, -26, 32, -25], h: 1.2, kind: 'crates' },
  // dépôt : étagères
  { r: [-4, -17, 4, -16], h: 2.2, kind: 'shelf' }, { r: [-4, -12, 4, -11], h: 2.2, kind: 'shelf' },
  // labo : paillasses
  { r: [38, -34, 46, -33], h: 1.0, kind: 'bench' }, { r: [49, -34, 56, -33], h: 1.0, kind: 'bench' },
  { r: [38, -27, 46, -26], h: 1.0, kind: 'bench' }, { r: [49, -27, 56, -26], h: 1.0, kind: 'bench' },
  { r: [38, -19, 46, -18], h: 1.0, kind: 'bench' }, { r: [49, -19, 56, -18], h: 1.0, kind: 'bench' },
  { r: [36, -16, 37, -15], h: 1.0, kind: 'barrel' }, { r: [56, -37, 57, -36], h: 1.2, kind: 'crates' },
  // secteur C : couloirs (éboulements au bout des culs-de-sac), salle du plan, salle forte
  { r: [36, -45, 37, -44], h: 0.9, kind: 'crate' }, { r: [33, -50, 34, -49], h: 1.0, kind: 'barrel' },
  { r: [41, -53, 43, -52], h: 1.4, kind: 'rubble' }, { r: [42, -45, 43, -44], h: 1.0, kind: 'barrel' },
  { r: [52, -48, 53, -47], h: 0.9, kind: 'crate2' },
  { r: [63, -45, 64, -43], h: 1.4, kind: 'rubble' }, { r: [57, -44, 58, -43], h: 0.9, kind: 'crate' },
  { r: [51, -63, 57, -61], h: 1.0, kind: 'bench' }, { r: [47, -58, 48, -57], h: 1.2, kind: 'crates' },
  { r: [60, -67, 61, -66], h: 1.0, kind: 'barrel' }, { r: [60, -60, 61, -59], h: 0.9, kind: 'crate2' },
  { r: [38, -68, 40, -67], h: 0.85, kind: 'box' },
  { r: [35, -60, 36, -59], h: 1.0, kind: 'barrel' }, { r: [43, -67, 44, -66], h: 1.2, kind: 'crates' },
];

/** Postes d'achat au mur : arme, prix, case au sol devant le mur, mur (N, S, E, O). */
export const STATIONS = [
  { gun: 'mosin',    cost: 400,  x: 0,  z: 7,   wall: 'O' },
  { gun: 'thompson', cost: 1000, x: 14, z: 0,   wall: 'N' },
  { gun: 'trench',   cost: 1500, x: -6, z: -14, wall: 'O' },
  { gun: 'stg44',    cost: 1800, x: 24, z: -22, wall: 'S' },
  { gun: 'bar',      cost: 2500, x: 57, z: -30, wall: 'E' },
];

/** Brèches : grilles au sol d'où sortent les zombies (seulement dans les zones ouvertes). */
export const SPAWNS = [
  { zone: 'sas', x: 1, z: 1 }, { zone: 'sas', x: 16, z: 1 }, { zone: 'sas', x: 1, z: 12 }, { zone: 'sas', x: 16, z: 13 },
  { zone: 'galeries', x: 8, z: -25 }, { zone: 'galeries', x: 32, z: -24 }, { zone: 'galeries', x: -5, z: -18 },
  { zone: 'galeries', x: -5, z: -9 }, { zone: 'galeries', x: 10, z: -4 }, { zone: 'galeries', x: 22, z: -25 },
  { zone: 'labo', x: 36, z: -38 }, { zone: 'labo', x: 57, z: -38 }, { zone: 'labo', x: 57, z: -13 },
  { zone: 'labo', x: 36, z: -13 }, { zone: 'labo', x: 46, z: -15 },
  { zone: 'c1', x: 35, z: -50 }, { zone: 'c1', x: 37, z: -42 }, { zone: 'c2', x: 41, z: -51 }, { zone: 'c3', x: 53, z: -48 },
  { zone: 'c4', x: 61, z: -45 }, { zone: 'plan', x: 47, z: -67 }, { zone: 'plan', x: 61, z: -57 }, { zone: 'plan', x: 61, z: -65 },
  { zone: 'forte', x: 34, z: -67 }, { zone: 'forte', x: 44, z: -59 },
];

/**
 * Les 3 pièces à retrouver (quest.js) : chacune est cachée, au début de chaque partie, à l'un de ses emplacements
 * (x, hauteur, z), tiré au hasard. La 3e peut être au bout d'un cul-de-sac du secteur C.
 */
export const ITEMS = [
  { id: 'fusible', name: 'Le fusible',      at: [[10.6, 1.05, 5.45], [16.2, 1.2, 10.45], [0.6, 0, 13.4], [17.4, 0, 0.6]] },
  { id: 'lampe',   name: 'La lampe à vide', at: [[5.4, 0, -18.4], [31.1, 1.2, -25.45], [-5.4, 0, -11.6], [10.4, 0, -20.6]] },
  { id: 'bobine',  name: 'La bobine',       at: [[45.5, 1.0, -26.45], [57.4, 0, -21.5], [31.5, 0, -49.6], [42.6, 0, -51.6], [62.4, 0, -43.6]] },
];

/**
 * Distributeurs de sérums, un par couloir du secteur C (éteints tant que le courant n'est pas revenu).
 * Case au sol devant le mur, mur (N, S, E, O), prix, effet (quest.js).
 */
export const SERUMS = [
  { id: 'vital',     name: 'Sérum Vital',      what: 'Vie maximale +75',            cost: 2500, color: '#ff3b30', x: 29, z: -49, wall: 'O' },
  { id: 'celerite',  name: 'Sérum Célérité',   what: 'Déplacements +25 %',          cost: 2000, color: '#7dff4a', x: 41, z: -48, wall: 'O' },
  { id: 'dexterite', name: 'Sérum Dextérité',  what: 'Rechargement 2 fois plus vite', cost: 3000, color: '#3fb6ff', x: 56, z: -52, wall: 'E' },
  { id: 'frenesie',  name: 'Sérum Frénésie',   what: 'Cadence de tir +30 %',        cost: 2500, color: '#ffa31a', x: 59, z: -44, wall: 'S' },
];

// chaque distributeur occupe sa case (on l'utilise depuis la case devant)
for (const s of SERUMS) OBSTACLES.push({ r: [s.x, s.z, s.x + 1, s.z + 1], h: 2.1, kind: 'serum' });

/** Le mur du plan (salle du plan, mur nord) : centre, largeur, hauteur ; les 3 emplacements des pièces. */
export const PLAN_WALL = { x: 54, z: -68, w: 7, h: 2.9, y: 2.05 };
/** La caisse mystère (salle forte). */
export const BOX = { x: 39, z: -67.5 };

export const START = { x: 9.5, z: 11.5, yaw: 0 };
