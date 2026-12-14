// Commandes tactiles (téléphone, tablette) : stick à gauche (apparaît sous le pouce), glisser à droite pour regarder,
// boutons TIR (on peut aussi viser en glissant dessus), VISER, SAUT, RECHARGER, ARME, COUTEAU, ACTION, pause.
// Tout arrive dans l'état T, que poll() (input.js) mélange aux autres commandes.

export const TOUCH = typeof window !== 'undefined' && (matchMedia('(pointer: coarse)').matches || 'ontouchstart' in window) && !/[?&]nottouch/.test(location.search);
export const T = { mx: 0, mz: 0, lx: 0, ly: 0, fire: false, ads: false, sprint: false, edges: {} };

const STICK_R = 56;
let root, stick, knob, moveId = null, mx0 = 0, my0 = 0;
const looks = new Map();   // doigts qui font tourner la vue : id → dernière position

function btn(cls, label, key) {
  const b = document.createElement('div'); b.className = 'tb ' + cls; b.innerHTML = label; b.dataset.k = key; root.appendChild(b); return b;
}

export function initTouch(onAny) {
  if (!TOUCH) return;
  document.body.classList.add('touch');
  root = document.createElement('div'); root.id = 'touch'; root.className = 'hide';
  document.body.appendChild(root);
  stick = document.createElement('div'); stick.id = 'tstick'; knob = document.createElement('i'); stick.appendChild(knob); root.appendChild(stick);
  btn('fire', 'TIR', 'fire'); btn('ads', 'VISER', 'ads'); btn('jump', 'SAUT', 'jump'); btn('reload', '⟳', 'reload');
  btn('swap', 'ARME', 'swap'); btn('knife', '🔪', 'knife'); btn('use', 'ACTION', 'use'); btn('pause', 'II', 'pause');

  const opts = { passive: false };
  root.addEventListener('touchstart', (e) => {
    e.preventDefault(); onAny();
    for (const t of e.changedTouches) {
      const el = document.elementFromPoint(t.clientX, t.clientY), k = el && el.closest('.tb') && el.closest('.tb').dataset.k;
      if (k) {
        el.closest('.tb').classList.add('on');
        if (k === 'fire') { T.fire = true; T.edges.fireTap = true; looks.set(t.identifier, [t.clientX, t.clientY, 'fire']); }
        else if (k === 'ads') { T.ads = !T.ads; el.closest('.tb').classList.toggle('lock', T.ads); }
        else T.edges[k] = true;
        if (k !== 'fire') setTimeout(() => el.closest('.tb') && el.closest('.tb').classList.remove('on'), 120);
        continue;
      }
      if (t.clientX < innerWidth * 0.42 && moveId === null) {
        moveId = t.identifier; mx0 = t.clientX; my0 = t.clientY;
        stick.style.left = mx0 + 'px'; stick.style.top = my0 + 'px'; stick.classList.add('on'); knob.style.transform = '';
      } else looks.set(t.identifier, [t.clientX, t.clientY]);
    }
  }, opts);
  root.addEventListener('touchmove', (e) => {
    e.preventDefault();
    for (const t of e.changedTouches) {
      if (t.identifier === moveId) {
        let dx = t.clientX - mx0, dy = t.clientY - my0; const d = Math.hypot(dx, dy);
        if (d > STICK_R) { // le stick suit le pouce s'il dépasse
          mx0 += dx * (1 - STICK_R / d); my0 += dy * (1 - STICK_R / d); dx = t.clientX - mx0; dy = t.clientY - my0;
          stick.style.left = mx0 + 'px'; stick.style.top = my0 + 'px';
        }
        knob.style.transform = `translate(${dx}px,${dy}px)`;
        T.mx = dx / STICK_R; T.mz = -dy / STICK_R;
        T.sprint = d > STICK_R * 0.92 && -dy > Math.abs(dx) * 1.6;
        stick.classList.toggle('run', T.sprint);
      } else if (looks.has(t.identifier)) {
        const l = looks.get(t.identifier);
        T.lx += t.clientX - l[0]; T.ly += t.clientY - l[1]; l[0] = t.clientX; l[1] = t.clientY;
      }
    }
  }, opts);
  const end = (e) => {
    for (const t of e.changedTouches) {
      if (t.identifier === moveId) { moveId = null; T.mx = T.mz = 0; T.sprint = false; stick.classList.remove('on', 'run'); }
      const l = looks.get(t.identifier);
      if (l && l[2] === 'fire') { T.fire = false; root.querySelector('.tb.fire').classList.remove('on'); }
      looks.delete(t.identifier);
    }
  };
  root.addEventListener('touchend', end, opts); root.addEventListener('touchcancel', end, opts);
}

/** Affiche ou cache les commandes (seulement pendant la partie). */
export function showTouch(on) {
  if (!root) return;
  root.classList.toggle('hide', !on);
  if (!on) { moveId = null; looks.clear(); T.mx = T.mz = 0; T.fire = false; T.sprint = false; stick.classList.remove('on', 'run'); root.querySelectorAll('.tb.on').forEach((b) => b.classList.remove('on')); }
}
export function touchUse(on) { if (root) root.querySelector('.tb.use').classList.toggle('ready', !!on); }
export function touchAds(on) { T.ads = on; if (root) root.querySelector('.tb.ads').classList.toggle('lock', on); }

/** Plein écran et paysage (Android ; l'iPhone ne le permet pas pour une page). */
export function goFull() {
  if (!TOUCH) return;
  const d = document.documentElement;
  try { const p = (d.requestFullscreen || d.webkitRequestFullscreen).call(d, { navigationUI: 'hide' }); if (p && p.then) p.then(() => screen.orientation && screen.orientation.lock && screen.orientation.lock('landscape').catch(() => {})).catch(() => {}); } catch (e) { /* refusé */ }
}
