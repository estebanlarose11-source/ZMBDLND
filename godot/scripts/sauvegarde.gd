extends Node
## Sauvegarde de la partie dans user://sauvegarde.json (G.sauve).
## Écrite toute seule à chaque nouvelle étape de la radio (radio.gd), et à la main depuis la pause.
## On recharge en repartant d'une partie neuve puis en remettant chaque chose en place (comme demo_do de main.gd) :
## joueur, portes, courant, pièces du plan, acte 2, campagne, quêtes 4 à 7 (clé, stabilisant, machine, plan, portes
## ouvertes, jerrican), pièces de craft et armes fabriquées.
## Pas de sauvegarde en mode démo ; effacée à la victoire.

const PATH := "user://sauvegarde.json"
var chemin := PATH                     # le chapitre 2 a la sienne (aero/sauvegarde_aero.gd)
const VERSION := 2                    # H7 : v2 = écrite à un refuge (« refuge ») ; les v1 se lisent encore
## armes remplacées : une ancienne sauvegarde reçoit la nouvelle (le Benelli M4 → le SPAS-12, 16 décembre 2026)
const OLD_IDS := {"benelli": "spas12", "m134": "m4a1", "fulg": "ak74", "souffleur": "spas12"}   # H3 : armes retirées
const RADIO := preload("res://scripts/radio.gd")

func exists() -> bool:
	return FileAccess.file_exists(chemin)

func erase() -> void:
	if exists(): DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))

## Quelques mots pour le bouton « Continuer » : quête, temps de jeu.
func summary() -> String:
	var d = _read()
	if d == null: return ""
	var q: int = d.get("act", 1)
	if not d.has("quetes") and q == 5: q = RADIO.LAST_ACT      # sauvegarde d'avant les 8 quêtes : le Colosse est la quête 8
	var t: int = int(d.get("time", 0.0))
	var md: Dictionary = G.MODES.get(d.get("diff", "normal"), {"name": ""})
	return "%s · %d min de jeu · %s" % [RADIO.QUESTS[clampi(q, 1, RADIO.LAST_ACT)], t / 60, md.name]

func _read() -> Variant:
	if not exists(): return null
	var f := FileAccess.open(chemin, FileAccess.READ)
	if f == null: return null
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or not int(d.get("v", 0)) in [1, VERSION]: return null
	return d

func _v3(v: Vector3) -> Array: return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

# ------------------------------------------------------------------ écrire
func write(why := "") -> bool:
	if G.demo or G.mode == "title" or G.mode == "dead" or G.win: return false
	if not G.player.alive: return false
	if G.reseau and G.reseau.invite:          # à deux, la partie est chez l'hôte : c'est lui qui l'écrit
		return G.reseau.demander_sauvegarde() if why.begins_with("refuge") else false
	var d := etat(why)
	if G.reseau and not G.reseau.perso_ami.is_empty(): d.ami = G.reseau.perso_ami
	var f := FileAccess.open(chemin, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	return true

## Toute la partie en cours (sauvegarde ; aussi envoyée au joueur qui rejoint, reseau.gd).
func etat(why := "") -> Dictionary:
	var P = G.player
	var d := {"v": VERSION, "why": why, "date": Time.get_datetime_string_from_system(), "diff": G.diff,
		"time": G.time, "kills": G.kills, "heads": G.heads, "act": G.radio.steps[G.radio._current()].act,
		"player": {"x": P.x, "z": P.z, "yaw": P.yaw, "hp": P.hp, "meds": P.meds, "jets": P.jets.duplicate(), "battery": P.battery, "torch": P.torch_on, "perks": P.perks.duplicate(),
			"guns": P.guns.map(func(g): return {"id": g.id, "mag": g.mag, "mags": Array(g.get("mags", [])).duplicate(), "wear": float(g.get("wear", 0.0)), "jam": bool(g.get("jam", false))}),
			"ammo": P.ammo.duplicate(), "cur": P.cur, "got": G.guns_got.duplicate()},
		"chargeurs": G.weapons.drops_state(),
		"fouille": G.fouille.done.duplicate(),
		"acces": G.acces.state(),
		"caches": G.caches.state(), "melee": G.melee.state(), "bowling": G.bowling.state() if G.bowling else {}, "esprits": G.esprits.state() if G.esprits else {}, "boites": G.boites.state() if G.boites else {},
		"troc": G.troc.state(), "vitres": G.vitres.state(),
		"sac": G.sac.state(),
		"blessures": G.bless.state(),
		"refuge": G.refuges.last if G.refuges else "",
		"documents": G.docs.found.duplicate(),
		"doors": G.D.DOORS.filter(func(dd): return dd.open).map(func(dd): return dd.id),
		"quest": {"power": G.quest.power, "items": {}},
		"act2": {"valves": G.act2.valves.map(func(v): return v.open), "turbine": G.act2.turbine, "city": G.act2.city_seen},
		"camp": {"vaccine": G.campagne.vaccine, "house": G.campagne.house_in, "final": G.campagne.final},
		"quetes": G.quetes.state(),
		"equipe": G.equipe.state(), "cendres": G.cendres.state(), "quartiers": G.act2.quartiers.state(), "barricades": G.barricades.state(), "coffre": G.refuges.coffre.duplicate(),
		"craft": {"made": G.craft.made.duplicate(), "parts": {}},
		"director": {"level": G.director.level, "base": G.director.base}}
	for one in G.D.ITEMS:
		var st: Dictionary = G.quest.it[one.id]
		d.quest.items[one.id] = {"st": st.st, "at": st.at}
	for pid in G.craft.PARTS:
		var cs: Dictionary = G.craft.it[pid]
		d.craft.parts[pid] = {"st": cs.st, "at": _v3(cs.at)}
	return d

# ------------------------------------------------------------------ relire
func load_game() -> bool:
	var d = _read()
	if d == null: return false
	charger(d)
	if G.reseau: G.reseau.perso_ami = d.get("ami", {})
	G.say("PARTIE REPRISE", Color("#8cff5c"))
	return true

func charger(d: Dictionary) -> void:
	G.main.start_game(String(d.get("diff", "normal")), false)
	var P = G.player
	# pièces du plan et courant
	var Q = G.quest
	for id in d.quest.items:
		if not Q.it.has(id): continue
		var s: Dictionary = d.quest.items[id]
		var st: Dictionary = Q.it[id]
		st.at = s.at
		st.m.position = Vector3(s.at[0], s.at[1], s.at[2])
	if int(d.quest.power) > 0:
		Q.open_secret_now()
	else:
		for id in d.quest.items:
			if Q.it.has(id) and d.quest.items[id].st != "cachee":
				Q.it[id].st = "portee"; Q.it[id].m.visible = false
	# portes (H1 : badges, outils et codes de cette partie d'abord, les voyants des lecteurs suivent)
	G.acces.restore(d.get("acces"))
	for dd in G.D.DOORS:
		if dd.id in d.doors and not dd.open:
			if dd.get("secret", false): continue
			G.shop.open_door(dd)
	G.acces.restore(d.get("acces"))
	# acte 2
	var A = G.act2
	if int(d.act2.turbine) >= 2:
		A.done_now()
	else:
		var vs: Array = d.act2.valves
		for i in mini(vs.size(), A.valves.size()):
			if vs[i]: A._open_valve(A.valves[i])
	A.city_seen = bool(d.act2.city)
	# campagne
	var C = G.campagne
	C.house_in = bool(d.camp.house)
	if int(d.camp.vaccine) >= 1 or int(d.camp.final) >= 1: C.give_vaccine()
	# quêtes 4 à 7 (étape 14 bis f) ; une sauvegarde d'avant elles, vaccin déjà livré : tout est fait
	if d.has("quetes"): G.quetes.restore(d.quetes)
	elif int(d.camp.vaccine) >= 2 or int(d.camp.final) >= 1: G.quetes.give("plan")
	if int(d.camp.vaccine) >= 2 or int(d.camp.final) >= 1: C.deliver()
	if int(d.camp.final) >= 2:
		# sauvé après le Colosse : on reprend à la fusée verte (sans le Colosse ni sa vague)
		C.final = 2; C.boss_t = -1.0; C.final_left = 0
		G.extraction.begin()
	# craft
	var K = G.craft
	for pid in d.craft.parts:
		if not K.it.has(pid): continue
		var s2: Dictionary = d.craft.parts[pid]
		K.place(pid, Vector3(s2.at[0], s2.at[1], s2.at[2]), String(s2.st))
	K.made = Array(d.craft.made)
	# joueur
	var pd: Dictionary = d.player
	for s3 in G.D.SERUMS:
		if s3.id in pd.perks: Q.drink(s3)
	P.x = pd.x; P.z = pd.z; P.yaw = pd.yaw; P.pitch = 0.0; P.vx = 0.0; P.vz = 0.0
	P.hp = minf(float(pd.hp), P.hp_max); P.meds = int(pd.meds)
	P.jets = Array(pd.get("jets", ["bouteille"])).map(func(j): return String(j))
	P.battery = float(pd.get("battery", 100.0)); P.torch_on = bool(pd.get("torch", true))
	P.ammo = {}
	var am = pd.get("ammo", {})
	if typeof(am) == TYPE_DICTIONARY:
		for c in am:
			if G.weapons.CAL.has(String(c)) and int(am[c]) > 0: P.ammo[String(c)] = int(am[c])
	G.weapons.drops_restore(d.get("chargeurs"))
	G.fouille.restore(Array(d.get("fouille", [])))
	G.troc.restore(d.get("troc"))
	G.bless.restore(d.get("blessures"))
	if G.refuges: G.refuges.last = String(d.get("refuge", ""))
	G.sac.restore(d.get("sac"))
	G.melee.restore(d.get("melee"))
	if G.bowling: G.bowling.restore(d.get("bowling", {}))
	if G.esprits: G.esprits.restore(d.get("esprits", {}))
	if G.boites: G.boites.restore(d.get("boites", {}))
	G.caches.restore(d.get("caches"))          # après la fouille : les caisses déjà fouillées montrent leur arme
	G.docs.restore(Array(d.get("documents", [])))
	P.guns = []
	var Wp = G.weapons
	for g in pd.guns:
		var gid := String(OLD_IDS.get(String(g.id), g.id))
		if not G.WEAPONS.has(gid): continue
		var w: Dictionary = G.WEAPONS[gid]
		var ng: Dictionary = Wp.new_gun(gid, mini(int(g.mag), int(w.mag)), g.get("mags", []), float(g.get("wear", 0.0)))
		ng.jam = bool(g.get("jam", false))
		if g.has("res") and not g.has("mags"):      # H5 : ancienne sauvegarde (une réserve) → chargeurs pleins, le reste en vrac
			var r: int = int(g.res)
			if Wp.feed(gid) == "mag":
				while r >= int(w.mag) and ng.mags.size() < int(w.get("mags", 3)):
					ng.mags.append(int(w.mag)); r -= int(w.mag)
			if Wp.feed(gid) in ["mag", "tube"]: Wp.add_loose(Wp.cal(gid), r)
		P.guns.append(ng)
	if P.guns.is_empty(): P.guns = [Wp.new_gun(G.D.START_WEAPON)]
	P.cur = clampi(int(pd.cur), 0, P.guns.size() - 1); P.swap = 0.0; P.swap_to = -1; P.reload = 0.0
	G.guns_got = Array(pd.got).map(func(i): return String(OLD_IDS.get(String(i), i)))
	G.time = float(d.time); G.kills = int(d.kills); G.heads = int(d.heads)
	G.director.level = float(d.director.level); G.director.base = float(d.director.base)
	Grid.flow_now(P.x, P.z)
	G.main.clear_zombies()
	G.cendres.restore(d.get("cendres"))
	G.act2.quartiers.restore(d.get("quartiers"))
	G.barricades.restore(d.get("barricades"))
	G.vitres.restore(d.get("vitres"))
	G.refuges.coffre = (d.get("coffre", []) as Array).duplicate(true)
	G.refuges.equiper()
	G.equipe.restore(d.get("equipe"))
	G.radio.skip()
	G.hud.map_dirty = true
