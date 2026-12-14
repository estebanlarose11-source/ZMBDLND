// Bus d'événements : les modules se parlent sans se connaître.
// Événements utilisés : 'kill' (zombie, { head, how }), 'hit', 'doorOpen' (porte), 'zoneEnter' (zone),
// 'spike' ({ amount, reason }), 'buy' (arme), 'playerHurt', 'gameOver' ({ win }).
const handlers = new Map();

export function on(name, fn) {
  if (!handlers.has(name)) handlers.set(name, []);
  handlers.get(name).push(fn);
  return () => off(name, fn);
}
export function off(name, fn) {
  const l = handlers.get(name); if (!l) return;
  const i = l.indexOf(fn); if (i >= 0) l.splice(i, 1);
}
export function emit(name, data) {
  const l = handlers.get(name); if (!l) return;
  for (const fn of l.slice()) fn(data);
}
