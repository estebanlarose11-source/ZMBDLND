// Le plan du complexe, en mètres (x vers l'est, z vers le sud ; le joueur démarre en regardant le nord).
// Une pièce = un rectangle [x0, z0, x1, z1] ; deux pièces qui se touchent communiquent.
// Pour agrandir la carte : ajouter des pièces, une porte entre elles et des brèches (apparitions).

export const BOUNDS = { x0: -9, z0: -42, x1: 61, z1: 17 };

/** Zones du complexe (affichées en haut de l'écran quand on y entre). */
export const ZONES = {
  sas:      { name: 'SECTEUR A · SAS D\'ENTRÉE',       open: true },
  galeries: { name: 'SECTEUR A · GALERIES DE SERVICE', open: false },
  labo:     { name: 'SECTEUR B · LABORATOIRE 1',       open: false },
};

// sol : 'beton' ou 'hangar' ; ceil : hauteur du plafond ; lamps : écart entre néons, part de néons rouges / en panne
export const ROOMS = [
  { zone: 'sas',      r: [0, 0, 18, 14],     ceil: 4.2, floor: 'beton',  lamps: { sp: 5, red: 0, broken: 0.1 } },
  { zone: 'galeries', r: [7, -26, 11, -1],   ceil: 3.4, floor: 'beton',  lamps: { sp: 6, red: 0.4, broken: 0.25 } },
  { zone: 'galeries', r: [11, -26, 34, -21], ceil: 3.4, floor: 'beton',  lamps: { sp: 6, red: 0.4, broken: 0.25 } },
  { zone: 'galeries', r: [-6, -19, 6, -8],   ceil: 3.6, floor: 'beton',  lamps: { sp: 5, red: 0.2, broken: 0.3 } },
  { zone: 'galeries', r: [6, -15, 7, -11],   ceil: 3.0, floor: 'beton',  lamps: null },
  { zone: 'labo',     r: [35, -39, 58, -12], ceil: 5.0, floor: 'hangar', lamps: { sp: 5.5, red: 0.1, broken: 0.15 } },
];

/**
 * Portes blindées. cost = prix pour l'ouvrir ; locked = pas encore accessible (prochaines étapes).
 * Ouvrir une porte = pic de tension (des zombies arrivent de la nouvelle zone).
 */
export const DOORS = [
  { id: 'd1', r: [8, -1, 10, 0],   cost: 750,  zones: ['sas', 'galeries'],  label: 'GALERIES DE SERVICE' },
  { id: 'd2', r: [34, -25, 35, -22], cost: 1250, zones: ['galeries', 'labo'], label: 'LABORATOIRE 1' },
  { id: 'l1', r: [18, 5, 19, 8],   locked: true, label: 'SECTEUR TECHNIQUE' },
  { id: 'l2', r: [45, -40, 48, -39], locked: true, label: 'SECTEUR C · CONFINEMENT' },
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
];

export const START = { x: 9.5, z: 11.5, yaw: 0 };
