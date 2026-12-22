extends Node3D
## Ceux que Julien sauve et qui l'accompagnent (G.equipe) :
##  - Camille (gymnase de l'école), Marc (réserve de la pharmacie), Inès (secouriste, hôpital), Sami (école) ;
##  - Élise, libérée à la radio du camp : elle reste au poste et le guide à la radio ;
##  - ils suivent à pied (le même champ de chemins que les zombies), ouvrent l'œil, tirent quand un mort approche, le
##    repoussent quand il est sur Julien ; Inès soigne, Sami repousse plus souvent ;
##  - ordres (touche « ordre », N) : suivre, attendre, discret (armes baissées), défendre (rester là et tirer) ;
##  - trop loin ou dans un autre monde (égouts), ils rejoignent Julien hors de sa vue.

const LIEUX := {
	"camille": Vector2(59.3, 46.0), "marc": Vector2(13.4, 62.4), "ines": Vector2(51.6, 109.4), "sami": Vector2(43.0, 45.9),
	"hubert": Club.HUBERT,
}
const ARMES := {"camille": "xd", "marc": "xd", "ines": "xd", "sami": "xd", "hubert": "xd"}
const BAVARDS := ["camille", "marc", "hubert"]      # ceux qui commentent le combat
const ORDRES := ["suivre", "attendre", "discret", "défendre"]
const PORTEE := 13.0
const DEGATS := 55.0

var gens := {}                        # nom → Allie
var elise := 0                        # 0 prisonnière, 1 libre (à la radio du camp)
var elise_corps: Humain
var ordre := 0
var soin_t := 0.0
var _suit_n := 0

class Allie extends Node3D:
	var nom := ""
	var etat := 0                     # 0 caché, 1 attend qu'on le sauve, 2 avec Julien
	var h: Humain
	var son: AudioStreamPlayer3D
	var x := 0.0
	var z := 0.0
	var yaw := 0.0
	var v := Vector2.ZERO
	var tir := 0.0
	var pousse := 0.0
	var cible = null
	var perdu := 0.0
	var rang := 0
	var balles := 12
	var recharge := 0.0
	var bloque := 0.0
	var decal := 0.0

	func dire_ligne(id: String, dur: float, s: AudioStream) -> void:
		if s != null:
			son.stream = s
			son.play()
		if h: h.dire(id, dur, son)

	func se_taire() -> void:
		son.stop()
		if h: h.taire()

func build() -> void:
	for n in LIEUX:
		var a := Allie.new()
		a.nom = n
		a.name = "Allie_" + n
		a.son = AudioStreamPlayer3D.new()
		a.son.bus = "Dialogue"
		a.son.unit_size = 7.0
		a.son.max_distance = 45.0
		a.son.position.y = 1.6
		a.add_child(a.son)
		a.visible = false
		add_child(a)
		gens[n] = a
	print("EQUIPE %d survivants" % gens.size())

func _corps(a: Allie) -> void:
	if a.h == null and Humain.existe(a.nom):
		a.h = Humain.creer(a.nom)
		a.add_child(a.h)
		a.h.armer(ARMES[a.nom])

func reset() -> void:
	ordre = 0; elise = 0; soin_t = 40.0; _suit_n = 0
	for n in gens:
		var a: Allie = gens[n]
		a.etat = 0; a.visible = false; a.cible = null; a.balles = 12; a.recharge = 0.0
		a.se_taire()
	if elise_corps: elise_corps.queue_free(); elise_corps = null

func corps_de(nom: String) -> Variant:
	if gens.has(nom) and gens[nom].etat == 2 and gens[nom].visible: return gens[nom]
	return null

func sauves() -> Array:
	return gens.keys().filter(func(n): return gens[n].etat == 2)

func proches(r := 11.0) -> Array:
	var P = G.player
	return gens.keys().filter(func(n): return gens[n].etat == 2 and gens[n].visible and Vector2(gens[n].x - P.x, gens[n].z - P.z).length() < r)

## Combien montent dans l'hélicoptère : Julien, Élise et ceux qu'il a sauvés.
func passagers() -> int:
	return 1 + (1 if elise > 0 else 0) + sauves().size()

## Une case libre et atteignable près d'un point.
func libre(p: Vector2, rmin := 0.0, rmax := 5.0) -> Vector2:
	var best := p
	var bd := 1e9
	for dj in range(-6, 7):
		for di in range(-6, 7):
			var q := Vector2(floorf(p.x) + di + 0.5, floorf(p.y) + dj + 0.5)
			var d := q.distance_to(p)
			if d < rmin or d > rmax: continue
			if not Grid.walkable(Grid.cell_at(q.x, q.y)) or Grid.walk_dist(q.x, q.y) < 0.0: continue
			if d < bd: bd = d; best = q
	return best

## Il est sauvé : il apparaît à cet endroit et suit Julien.
func sauver(nom: String, at = null) -> void:
	var a: Allie = gens[nom]
	if a.etat == 2: return
	_corps(a)
	a.etat = 2
	a.rang = sauves().size() - 1
	var p := libre(at if at != null else LIEUX[nom], 0.0, 6.0)
	_poser(a, p)
	a.balles = 12; a.tir = 1.5
	G.hud.map_dirty = true

func _poser(a: Allie, p: Vector2) -> void:
	a.x = p.x; a.z = p.y
	a.v = Vector2.ZERO
	a.yaw = atan2(G.player.x - p.x, G.player.z - p.y)
	a.position = Vector3(a.x, Rues.floor_y(a.x, a.z), a.z)
	a.rotation.y = a.yaw
	a.visible = true
	a.perdu = 0.0
	a.reset_physics_interpolation()

## Élise est sortie de l'infirmerie : elle tient la radio du camp.
func liberer_elise() -> void:
	if elise > 0: return
	elise = 1
	poser_elise()

func poser_elise() -> void:
	if elise_corps or not Humain.existe("elise"): return
	elise_corps = Humain.creer("elise")
	add_child(elise_corps)
	var r = G.refuges.at("camp")
	var p := libre(Vector2(r.p.x, r.p.z), 1.0, 3.5)
	elise_corps.position = Vector3(p.x, Rues.floor_y(p.x, p.y), p.y)
	elise_corps.rotation.y = atan2(G.player.x - p.x, G.player.z - p.y)

## À côté d'un survivant, au calme : on lui parle.
func interact() -> Variant:
	if G.voix == null or G.voix.occupe() or G.voix.radio_parle() or G.voix._nb > 0: return null
	var P = G.player
	var vue := Vector2(-sin(P.yaw), -cos(P.yaw))
	for n in gens:
		var a: Allie = gens[n]
		if a.etat != 2 or not a.visible: continue
		var v := Vector2(a.x - P.x, a.z - P.z)
		if v.length() > 2.2 or v.normalized().dot(vue) < 0.8: continue
		var k: String = G.shop.key()
		var nom: String = {"ines": "Inès"}.get(n, String(n).capitalize())
		return {"text": func(): return k + "  Parler à " + nom, "use": func(): G.voix.parler_avec(n)}
	return null

func changer_ordre() -> void:
	if sauves().is_empty():
		G.say("PERSONNE AVEC TOI", Color("#c8c0a8"))
		return
	ordre = (ordre + 1) % ORDRES.size()
	G.say("ORDRE · " + String(ORDRES[ordre]).to_upper(), Color("#cfe0c0"))
	Sfx.play("tick", -8.0)
	var P = G.player
	for n in gens:
		var a: Allie = gens[n]
		if a.etat == 2 and a.h: a.h.regarde = Relief.p(P.x, 1.6, P.z)
	for n in ["ines", "sami"]:
		if gens[n].etat == 2 and ordre in [0, 1]:
			G.radio.say(n + ("_suit" if ordre == 0 else "_reste"))
			break

func _tick_soin(dt: float) -> void:
	var a: Allie = gens.ines
	if a.etat != 2: return
	soin_t -= dt
	var P = G.player
	if soin_t <= 0.0 and P.alive and P.hp < P.hp_max * 0.7 and Vector2(a.x - P.x, a.z - P.z).length() < 3.0:
		soin_t = 90.0
		P.heal_left = maxf(P.heal_left, 20.0)
		if G.bless.bleed > 0: G.bless.bleed = 0
		G.radio.say("ines_soin")
		G.say("INÈS TE SOIGNE", Color("#8cff9c"))

func tick(dt: float) -> void:
	var P = G.player
	if G.inp.ordre_p:
		if G.reseau.invite and G.reseau.ami_la(): G.reseau.changer_ordre()
		else: changer_ordre()
	var bouge := Vector2(P.vx, P.vz).length()
	var i := 0
	for n in gens:
		var a: Allie = gens[n]
		if a.etat != 2: continue
		if G.reseau.invite: G.reseau.compagnon(a, dt)      # l'hôte les mène
		else: _un(a, i, dt, bouge)
		i += 1
	_tick_soin(dt)
	if elise_corps:
		var d := Vector2(elise_corps.position.x - P.x, elise_corps.position.z - P.z).length()
		elise_corps.regarde = Vector3(P.x, P.y + 1.6, P.z) if d < 9.0 else null
		elise_corps.visible = d < 90.0 and G.zone == "ville"

func _un(a: Allie, i: int, dt: float, _bouge: float) -> void:
	var P = G.player
	var to := Vector2(P.x - a.x, P.z - a.z)
	var d := to.length()
	# il est resté loin derrière, ou dans un autre lieu : il rejoint Julien hors de sa vue
	if ordre in [0, 2]:
		var loin: bool = d > 30.0 or Grid.walk_dist(a.x, a.z) < 0.0
		a.perdu = a.perdu + dt if loin else 0.0
		if a.perdu > 1.2:
			if _rejoindre(a): return
	# un mort à portée
	a.cible = _cible(a) if ordre != 2 else null
	a.tir -= dt; a.pousse -= dt
	if a.recharge > 0.0:
		a.recharge -= dt
		if a.recharge <= 0.0: a.balles = 12
	var but := Vector2.ZERO
	var v := 0.0
	var ecart := 2.3 + 0.9 * i
	if ordre in [0, 2] and d > ecart + (0.0 if a.v.length() > 0.3 else 1.2):
		if d < 7.0 and Grid.walk_clear(a.x, a.z, P.x - to.x / d * 0.6, P.z - to.y / d * 0.6):
			# côte à côte, pas en file dans le dos
			var cote := Vector2(cos(P.yaw), -sin(P.yaw)) * (1.5 if i % 2 == 0 else -1.5)
			var cp := Vector2(P.x, P.z) + cote
			var w := cp - Vector2(a.x, a.z)
			but = w.normalized() if w.length() > 0.5 and Grid.walkable(Grid.cell_at(cp.x, cp.y)) else to / d
		else:
			var s = Grid.next_step(a.x, a.z)
			but = (Vector2(s.x - a.x, s.y - a.z)).normalized() if s != null else to / maxf(d, 0.01)
		v = clampf((d - ecart) * 1.5 + 0.7, 0.8, 1.55)
		if d > 5.5 or P.sprinting: v = 3.6 if d < 9.0 else 5.4
	# s'écarter des autres et du joueur
	var ec := Vector2.ZERO
	if d < 0.95 and d > 0.01: ec -= to / d * (0.95 - d) * 4.0
	for m in gens:
		var o: Allie = gens[m]
		if o == a or o.etat != 2: continue
		var e := Vector2(a.x - o.x, a.z - o.z)
		if e.length() < 0.85 and e.length() > 0.01: ec += e.normalized() * (0.85 - e.length()) * 3.0
	var vv := but * v + ec
	a.v = a.v.lerp(vv, 1.0 - exp(-7.0 * dt))
	var ax := a.x; var az := a.z
	var c := Grid.glisse(Vector2(a.x, a.z), Vector2(a.x + a.v.x * dt, a.z + a.v.y * dt), 0.28)
	a.x = c.x; a.z = c.y
	if v > 0.5 and Vector2(a.x - ax, a.z - az).length() < v * dt * 0.15:
		a.bloque += dt
		if a.bloque > 1.5: a.perdu = 9.0; a.bloque = 0.0
	else: a.bloque = maxf(0.0, a.bloque - dt)
	var y: float = Rues.floor_y(a.x, a.z)
	a.position = Vector3(a.x, lerpf(a.position.y, y, 1.0 - exp(-12.0 * dt)), a.z)
	var sp := a.v.length()
	var want := a.yaw
	if a.cible != null: want = atan2(a.cible.x - a.x, a.cible.z - a.z)
	elif sp > 0.35: want = atan2(a.v.x, a.v.y)
	elif d < 5.0 and absf(wrapf(atan2(to.x, to.y) - a.yaw, -PI, PI)) > 1.3: want = atan2(to.x, to.y)
	a.yaw += wrapf(want - a.yaw, -PI, PI) * minf(1.0, dt * 7.0)
	a.rotation.y = a.yaw
	a.visible = d < 70.0
	if a.h == null: return
	a.h.process_mode = Node.PROCESS_MODE_INHERIT if d < 28.0 else Node.PROCESS_MODE_DISABLED
	if not a.h.parle() or sp > 0.3:
		if sp > 0.25: a.h.marcher(sp)
		elif a.cible != null: a.h.jouer("nerveux", 0.3)
		else: a.h.jouer("repos" if G.voix.calme_t < 12.0 or i % 2 == 0 else "regarde", 0.5)
	a.h.humeur = "peur" if a.cible != null and a.nom == "camille" else ("dur" if a.cible != null else "neutre")
	if a.cible != null:
		a.h.vise = Vector3(a.cible.x, a.cible.gy() + 1.25, a.cible.z)
		a.h.regarde = a.h.vise
		_combat(a, d)
	else:
		a.h.vise = null
		a.h.regarde = Vector3(P.x, P.y + 1.6, P.z) if d < 6.0 and (a.h.parle() or int(G.time * 0.13 + i * 3.7) % 3 == 0) else null

func _cible(a: Allie) -> Variant:
	if a.cible != null and is_instance_valid(a.cible) and not a.cible.dead and a.cible.active:
		var k := Vector2(a.cible.x - a.x, a.cible.z - a.z).length()
		if k < PORTEE + 1.0 and int(G.time * 4.0) % 2 == 0: return a.cible
	var best = null
	var bd := PORTEE
	for zb in G.zombies:
		if zb.dead or not zb.active or zb.statue > 0.0 or zb.dormant: continue
		if not zb.state in ["chase", "attack", "slam"]: continue
		var d := Vector2(zb.x - a.x, zb.z - a.z).length()
		if d < bd and Grid.line_of_sight(Relief.p(a.x, 1.5, a.z), Relief.p(zb.x, 1.2, zb.z)):
			bd = d; best = zb
	return best

func _combat(a: Allie, _d: float) -> void:
	var P = G.player
	var zb = a.cible
	var dz := Vector2(zb.x - a.x, zb.z - a.z).length()
	var dj := Vector2(zb.x - P.x, zb.z - P.z).length()
	# il est sur Julien (ou sur lui) : on le repousse
	if a.pousse <= 0.0 and dz < 1.7 and not zb.boss and not zb.loin:
		a.pousse = 8.0 if a.nom == "sami" else 12.0
		zb.stag_dir = Vector2(zb.x - a.x, zb.z - a.z).normalized(); zb.stag_dur = 1.0; zb.stag_t = 1.0; zb.state = "chase"
		Sfx.play3d("zhit", Relief.p(zb.x, 1.2, zb.z), -4.0)
		if a.nom == "sami": G.radio.say("sami_pousse")
		return
	if a.recharge > 0.0 or a.tir > 0.0: return
	if absf(wrapf(atan2(zb.x - a.x, zb.z - a.z) - a.yaw, -PI, PI)) > 0.35 or a.h._vise_k < 0.9: return
	# jamais à travers Julien
	var t := Vector2(P.x - a.x, P.z - a.z).dot(Vector2(zb.x - a.x, zb.z - a.z)) / maxf(dz * dz, 0.01)
	if t > 0.05 and t < 1.0:
		var pr := Vector2(a.x, a.z) + Vector2(zb.x - a.x, zb.z - a.z) * t
		if pr.distance_to(Vector2(P.x, P.z)) < 0.6: return
	a.tir = randf_range(0.9, 1.5)
	a.balles -= 1
	var o := Vector3(a.x, a.position.y + 1.45, a.z)
	if a.h.arme: o = a.h.arme.global_position
	Sfx.play3d("shot_xd", o, 0.0)
	G.fx.flame_glow(o + a.h._but * 0.2, o + a.h._but * 0.2, a.h._but)
	G.fx.muzzle_smoke(o + a.h._but * 0.24, a.h._but, false)
	G.noise(o, 22.0, "tir")
	if randf() < clampf(0.92 - dz * 0.03, 0.5, 0.9):
		var tete := randf() < 0.12
		toucher(zb, DEGATS * (2.4 if tete else 1.0), tete)
	if a.nom in BAVARDS:
		var no: String = a.nom.capitalize()
		if zb.dead: G.voix.compagnon(no, "kill")
		elif dj < 3.0 and absf(wrapf(atan2(P.x - zb.x, P.z - zb.z) - P.yaw, -PI, PI)) > 1.7: G.voix.compagnon(no, "danger")
		elif randf() < 0.25: G.voix.compagnon(no, "tir")
	if a.balles <= 0:
		a.recharge = 3.2
		if a.nom in BAVARDS: G.voix.compagnon(a.nom.capitalize(), "vide")

## Balle d'un compagnon : mêmes effets que celles de Julien, sans compter pour lui ni faire parler Julien.
func toucher(zb, dmg: float, head: bool) -> void:
	var pt: Vector3 = zb.head_pos() if head else Vector3(zb.x, zb.gy() + 1.2, zb.z)
	var dir := (pt - G.camera.global_position).normalized()
	var vrai: float = dmg * (zb.max_hp / 150.0 if not zb.boss else 1.0) * 0.8
	if zb.loin:
		G.reseau.degats(zb, vrai, head, "allie", pt, dir)
		return
	zb.hp -= vrai
	G.fx.blood_burst(pt, 8, 1.0)
	Sfx.play3d("flesh", pt, -5.0)
	if zb.hp <= 0.0:
		zb.push_v = dir * 1.6; zb.push_pt = pt
		zb.die(head)
	else: zb.hit(pt, dmg, head, dir, false)

func _rejoindre(a: Allie) -> bool:
	var P = G.player
	var dos: float = P.yaw + PI
	for r in [7.0, 5.0, 9.0, 3.5]:
		for k in 12:
			var an: float = dos + (float((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0)) * 0.3
			var q := Vector2(P.x - sin(an) * r, P.z - cos(an) * r)
			var c := Grid.cell_at(q.x, q.y)
			if c < 0 or not Grid.walkable(c) or Grid.walk_dist(q.x, q.y) < 0.0 or Grid.walk_dist(q.x, q.y) > 26.0: continue
			var vu: bool = Vector2(-sin(P.yaw), -cos(P.yaw)).dot((q - Vector2(P.x, P.z)).normalized()) > 0.35 and Grid.line_of_sight(Relief.p(P.x, 1.6, P.z), Relief.p(q.x, 1.2, q.y))
			if vu: continue
			_poser(a, q)
			return true
	return false

func state() -> Dictionary:
	var d := {"ordre": ordre, "elise": elise, "gens": {}}
	for n in gens: d.gens[n] = gens[n].etat
	return d

func restore(d) -> void:
	if typeof(d) != TYPE_DICTIONARY: return
	ordre = int(d.get("ordre", 0))
	for n in d.get("gens", {}):
		if gens.has(n) and int(d.gens[n]) == 2: sauver(n, Vector2(G.player.x, G.player.z))
	if int(d.get("elise", 0)) > 0: liberer_elise()
