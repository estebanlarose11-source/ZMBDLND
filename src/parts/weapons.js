
// ---------------------------------------------------------------- armes (modèles 3D cuits dans Blender, vraies armes des années 40)
const W = {
  p38:      { name: 'Walther P38',        snd: 'pistol',  auto: 0, rpm: 400,  dmg: 40,   head: 3,   mag: 8,   res: 80,  rel: 1.6, spr: 0.012, ads: 0.003, rec: 0.022, pen: 1, pistol: 1 },
  thompson: { name: 'Thompson M1928',     snd: 'smg',     auto: 1, rpm: 720,  dmg: 40,   head: 2.5, mag: 20,  res: 160, rel: 2.3, spr: 0.03,  ads: 0.012, rec: 0.011, pen: 1, fg: 1 },
  trench:   { name: 'Fusil à pompe M97',  snd: 'shotgun', auto: 0, rpm: 85,   dmg: 45,   head: 1.6, mag: 6,   res: 60,  rel: 2.8, spr: 0.075, ads: 0.055, rec: 0.07,  pen: 1, pel: 8 },
  mosin:    { name: 'Mosin-Nagant',       snd: 'rifle',   auto: 0, rpm: 55,   dmg: 330,  head: 3,   mag: 5,   res: 50,  rel: 2.5, spr: 0.04,  ads: 0,     rec: 0.06,  pen: 3, zoom: 1 },
  stg44:    { name: 'StG 44',             snd: 'ar',      auto: 1, rpm: 560,  dmg: 60,   head: 2.5, mag: 30,  res: 180, rel: 2.4, spr: 0.028, ads: 0.006, rec: 0.013, pen: 1 },
  bar:      { name: 'BAR',                snd: 'ar',      auto: 1, rpm: 480,  dmg: 80,   head: 2.4, mag: 20,  res: 180, rel: 2.6, spr: 0.03,  ads: 0.007, rec: 0.017, pen: 2 },
  mg42:     { name: 'MG42',               snd: 'mg',      auto: 1, rpm: 1150, dmg: 60,   head: 2,   mag: 125, res: 375, rel: 5,   spr: 0.045, ads: 0.02,  rec: 0.009, pen: 2 },
  dbl:      { name: 'Fusil double canon', snd: 'shotgun', auto: 0, rpm: 320,  dmg: 60,   head: 1.5, mag: 2,   res: 60,  rel: 2.2, spr: 0.09,  ads: 0.07,  rec: 0.09,  pen: 1, pel: 10 },
  ppsh:     { name: 'PPSh-41',            snd: 'smg',     auto: 1, rpm: 1000, dmg: 38,   head: 2.5, mag: 71,  res: 284, rel: 2.9, spr: 0.036, ads: 0.014, rec: 0.008, pen: 1 },
  fulg:     { name: 'Le Fulgurant',       snd: 'zap',     auto: 0, rpm: 190,  dmg: 1600, head: 1,   mag: 20,  res: 160, rel: 2.4, spr: 0.004, ads: 0.002, rec: 0.035, pen: 1, splash: 2.8, sdmg: 700, rare: 1 },
};
const BOX_POOL = ['thompson', 'trench', 'mosin', 'stg44', 'bar', 'mg42', 'dbl', 'ppsh', 'fulg'];

const ARMS = {}; L.arms.scene.traverse((o) => { if (o.isMesh) ARMS[o.name] = o; });
for (const k in ARMS) { ARMS[k].material.envMapIntensity = 0.4; }
function anchorsOf(root) { const a = {}; root.traverse((o) => { const n = o.name.replace(/[._]\d+$/, ''); if (['muzzle', 'sight', 'front', 'rh', 'lh'].includes(n)) a[n] = o.position.clone(); }); return a; }
function gunInstance(id, hands) {
  const sc = L['gun_' + id].scene.clone(true);
  const a = anchorsOf(sc);
  sc.traverse((o) => {
    if (!o.isMesh) return;
    o.castShadow = !hands; o.receiveShadow = !hands;
    if (o.name.startsWith('glow')) { o.material = o.material.clone(); o.material.emissiveIntensity = 4; o.material.toneMapped = false; }
    else o.material.envMapIntensity = hands ? 0.9 : 0.6;
  });
  const g = new T.Group(); g.add(sc);
  if (hands) {
    if (a.rh) { const h = ARMS.arm_grip.clone(); h.position.copy(a.rh); sc.add(h); }
    if (a.lh && id !== 'p38' && id !== 'knife') { const h = (W[id] && W[id].fg ? ARMS.arm_gripL : ARMS.arm_support).clone(); h.position.copy(a.lh); sc.add(h); }
  }
  const muzzle = a.muzzle || new T.Vector3(0, 0.03, -0.5);
  const sightY = a.sight ? a.sight.y : 0.06, sightZ = a.sight ? a.sight.z : 0;
  return { g, a, muzzle, sy: sightY, sz: sightZ };
}

const TXF = ctex(128, 128, (g) => {
  g.translate(64, 64);
  for (let i = 0; i < 7; i++) { g.rotate(Math.PI * 2 / 7); g.beginPath(); g.moveTo(-6, 0); g.lineTo(0, -rand(40, 62)); g.lineTo(6, 0); g.closePath(); g.fillStyle = 'rgba(255,220,150,.9)'; g.fill(); }
  blot(g, 0, 0, 30, 'rgba(255,255,230,1)', 'rgba(255,170,60,0)');
}, { srgb: false });
const FLASHM = new T.MeshBasicMaterial({ map: TXF, transparent: true, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide, color: 0xffd0a0, toneMapped: false });

// arme en main
const VM = { root: new T.Group(), models: {}, cur: null, kick: 0, kickR: 0, flashT: 0, sway: new T.Vector2(), swayV: new T.Vector2() };
vmScene.add(VM.root);
function vmModel(id) {
  if (!VM.models[id]) {
    const m = gunInstance(id, true); m.g.visible = false; VM.root.add(m.g);
    m.fl = new T.Mesh(new T.PlaneGeometry(0.22, 0.22), FLASHM); m.fl.position.copy(m.muzzle); m.fl.position.z -= 0.02; m.fl.visible = false; m.g.add(m.fl);
    m.fl2 = new T.Mesh(new T.PlaneGeometry(0.11, 0.34), FLASHM); m.fl2.position.copy(m.muzzle); m.fl2.position.z -= 0.16; m.fl2.rotation.x = Math.PI / 2; m.fl2.visible = false; m.g.add(m.fl2);
    VM.models[id] = m;
  }
  return VM.models[id];
}
const knifeM = gunInstance('knife', true); const knifeG = knifeM.g; knifeG.visible = false; vmScene.add(knifeG);
