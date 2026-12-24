class_name AeroHistoire
extends Node3D
## Le chapitre 2, étape par étape : l'épave → le fret → les voiturettes → la route verte → le Satellite (la lumière) → le terminal 2 →
## l'hôtel des survivants → le sous-sol → la tour → le carburant → le petit avion de l'aube.

## [quête, objectif, repère visé, heure du ciel]
const ETAPES := [
	[1, "Aide Élise à se relever", "elise", 18.3],
	[1, "Cherche une arme dans les hangars du fret", "fret1", 18.45],
	[2, "Rejoins le dépôt des voiturettes", "voiturettes", 18.6],
	[2, "Prends une clé au bureau d'accueil", "bureau_navettes", 18.7],
	[2, "Monte dans une voiturette qui roule encore (voyant vert)", "voiturettes", 18.75],
	[2, "Suis la route verte jusqu'au Satellite", "rampe_satellite", 19.3],
	[3, "Traverse le Satellite jusqu'aux baies vitrées de l'est", "vue_t2", 20.4],
	[4, "Rejoins le terminal 2", "pharmacie2", 20.6],
	[4, "Soigne la jambe d'Élise à la pharmacie", "pharmacie2", 20.8],
	[5, "Prends l'ascenseur de l'hôtel Le Zénith", "ascenseur_hotel", 21.0],
	[5, "Parle au chef des survivants", "chef", 21.4],
	[6, "Remets le courant au sous-sol du terminal 1", "courant1", 23.0],
	[6, "Trouve le dossier médical d'Élise au laboratoire", "labo", 24.0],
	[7, "Monte à la vigie et rallume la radio", "radio_tour", 26.0],
	[8, "Défends l'entrée de l'hôtel", "ascenseur_hotel", 26.4],
	[9, "Remplis les jerricans au dépôt de carburant", "carburant", 27.0],
	[9, "Prends le camion des pompiers à la caserne", "pompiers", 27.4],
	[9, "Dégage la piste nord : pousse les trois épaves dans l'herbe", "pompiers", 27.9],
	[9, "Rallume le balisage : trois armoires au bord de la piste nord", "balise1", 28.3],
	[10, "Rapporte le carburant au petit avion du hangar 3", "petit_avion", 29.0],
	[10, "Décolle", "petit_avion", 30.0],
]
enum {RADIO = 13, DEFENSE, CARBURANT, CAMION, PISTE, BALISES, PLEIN_AVION, DECOLLE}
const PLEIN := 60.0                    # secondes de pompe
static var _donnees := {}

var M: AeroMonde
var main
var etape := 0
var vus := {}
var heure := 18.3
var heure_but := 18.3
var pompe := 0.0                       # temps restant à pomper (0 = arrêtée)
var kerven: Humain
var gens: Array = []                   # survivants de l'hôtel {h, ligne}
var _dit_t := 0.0
var _parle := 0
var reprise := false                    # une partie rechargée : pas de scène d'ouverture
var _bidons: Node3D

static func donnees() -> Dictionary:
	if _donnees.is_empty(): _donnees = JSON.parse_string(FileAccess.get_file_as_string("res://data/aero.json"))
	return _donnees

func batir() -> void:
	# les survivants de l'hôtel
	var noms := ["sv_a", "sv_b", "sv_c", "sv_d", "sv_e"]
	var gestes := ["repos", "regarde", "assis", "parler", "nerveux"]
	for i in 5:
		if not M.reperes.has("survivant%d" % i): continue
		var h := _humain(noms[i], "survivant%d" % i, "repos" if gestes[i] == "assis" else gestes[i])
		gens.append({"h": h, "ligne": ["c2_sv1", "c2_sv2", "c2_sv3", "c2_if0", "c2_sv4"][i], "rep": "survivant%d" % i})
	kerven = _humain("kerven", "chef", "repos", 1.7)

func _humain(id: String, rep: String, geste: String, devant := 0.0) -> Humain:
	var r: Dictionary = M.reperes[rep]
	var h := Humain.creer(id); add_child(h)
	var f := Vector2(-sin(r.yaw), -cos(r.yaw))
	h.position = Vector3(r.x + f.x * devant, r.y, r.z + f.y * devant); h.rotation.y = float(r.yaw) + (0.0 if devant > 0.0 else PI)
	h.jouer(geste, 0.0); h.set_meta("n", r.n)
	return h

func reset() -> void:
	etape = 0; vus.clear(); pompe = 0.0; _dit_t = 0.0; _parle = 0
	heure = ETAPES[0][3]; heure_but = heure

## Le début : la scène du crash, puis Julien debout près de l'épave.
func lever() -> void:
	if G.demo or main.essai != null or reprise: return
	G.cine.jouer("c2_ouverture")

func occupe() -> bool: return G.radio.playing != "" or not G.radio.queue.is_empty() or G.cine.actif

## Passe à l'étape i (jamais en arrière).
func va(i: int) -> void:
	if i <= etape: return
	etape = i
	heure_but = ETAPES[mini(i, ETAPES.size() - 1)][3]
	G.hud.map_dirty = false
	if main.essai == null: G.sauve.write.call_deferred("étape")

func dit(l: Array) -> void:
	var R = G.reseau
	for id in l: if not R.deja_dit(id): G.radio.say(id)
	R.dit(l)

## À deux : l'autre en est à l'étape e, on le rejoint (les scènes, elles, se regardent ensemble).
func rattrape(e: int, ici: Vector2) -> void:
	if e <= etape: return
	if e >= 1 and G.equipe.gens.elise.etat != 2: G.equipe.sauver("elise", ici)
	if e >= 9: G.equipe.boite = false
	if e >= 12 and not main.courant_ok: main.courant()
	va(e)

## L'objectif en toutes lettres : il suit ce que l'on fait.
func objectif() -> String:
	var F: AeroFinal = main.final
	match etape:
		1: if not vus.has("vc"): return "Prends la voiturette près de l'abri, puis cherche une arme au fret"
		DEFENSE: return F.texte_defense()
		CARBURANT: if pompe > 0.0: return "Tiens bon pendant que la pompe tourne"
		PISTE:
			if not main.voit is AeroCamion and G.reseau.conduit() == null: return "Remonte dans le camion des pompiers"
			return "Pousse les épaves hors de la piste nord · %d sur 3" % F.degagees()
		BALISES: return "Rallume le balisage de la piste nord · %d sur 3" % F.allumees()
	return ETAPES[mini(etape, ETAPES.size() - 1)][1]

## Les scènes qui font avancer l'histoire.
func scene(id: String) -> void:
	match id:
		"c2_lumiere":
			vus["lumiere"] = true
			heure = 20.4; heure_but = 20.4; main.ciel_force()
			G.cine.jouer(id, func(): va(7))
		"c2_pharmacie": G.cine.jouer(id, func(): G.equipe.boite = false; va(9); dit(["c2_as1"]))
		"c2_kerven": G.cine.jouer(id, func(): va(11); dit(["c2_bo0"]); main.missions.ouvrir("boites"))
		"c2_dossier": G.cine.jouer(id, func(): va(13); dit(["c2_to1"]))
		"c2_depart": G.cine.jouer(id, func(): main.envol.commencer())

func une_fois(k: String) -> bool:
	if vus.has(k): return false
	vus[k] = true; return true

func pres(rep: String, r: float) -> bool:
	if not M.reperes.has(rep): return false
	var q: Dictionary = M.reperes[rep]
	return q.n == AeroNiveau.actuel and Vector2(G.player.x - q.x, G.player.z - q.z).length() < r and absf(G.player.y - q.y) < 3.0

## Où aller : le repère, ou le passage (ascenseur, escalier) qui mène à son niveau.
func cible() -> Variant:
	var F: AeroFinal = main.final
	match etape:
		1:
			if not vus.has("vc") and not main.voit: return vers(F.navette.x, F.navette.z, M.dehors)
		4:
			var b = main.voiturette_proche(false, 400.0, true)
			if b: return vers(b.x, b.z, M.dehors)
		CAMION: return vers(F.camion.x, F.camion.z, M.dehors)
		PISTE:
			var e = F.epave_suivante()
			if e and (main.voit is AeroCamion or G.reseau.conduit() is AeroCamion): return vers(e.x, e.z, M.dehors)
			return vers(F.camion.x, F.camion.z, M.dehors)
		BALISES:
			var q = F.balise_suivante()
			if q != null: return vers(q.x, q.y, M.dehors)
	var e: Array = ETAPES[mini(etape, ETAPES.size() - 1)]
	if not M.reperes.has(e[2]): return null
	var q: Dictionary = M.reperes[e[2]]
	return vers(q.x, q.z, q.n)

func vers(x: float, z: float, n: AeroNiveau) -> Vector2:
	if n == AeroNiveau.actuel: return Vector2(x, z)
	for vise in [n, M.dehors]:
		var best = null; var bd := 1e9
		var l := []
		for p in M.portes:
			if vise in [p.bas, p.haut] and AeroNiveau.actuel in [p.bas, p.haut]: l.append(Vector2((p.r[0] + p.r[2]) * 0.5, (p.r[1] + p.r[3]) * 0.5))
		for a in M.ascenseurs:
			if vise in [a.bas, a.haut] and AeroNiveau.actuel in [a.bas, a.haut]: l.append(Vector2(a.x, a.z))
		for c in l:
			# le plus court en tout : jusqu'au passage, puis du passage au but
			var d: float = c.distance_to(Vector2(G.player.x, G.player.z)) + c.distance_to(Vector2(x, z))
			if d < bd: bd = d; best = c
		if best != null: return best
	return Vector2(x, z)

# ------------------------------------------------------------------ parler, prendre, allumer
func _act(t: String, f: Callable, hold := 0.0, id := "") -> Dictionary:
	var k: String = G.shop.key()
	var d := {"text": func(): return (k if hold <= 0.0 else "[b]Maintenir %s[/b]" % ("X" if G.inp.dev == "pad" else G.key_name("utiliser"))) + "  " + t, "use": f}
	if hold > 0.0: d.hold = hold; d.id = id; d.start = func(): Sfx.play("tick", -10.0)
	return d

func interact() -> Variant:
	if G.cine.actif: return null
	match etape:
		0: if pres("elise", 4.0): return _act("Aider Élise", _relever)
		3: if pres("bureau_navettes", 3.2): return _act("Prendre la clé des navettes", func(): Sfx.play("pickup"); G.say("CLÉ DES NAVETTES", Color("#e8d8a8")); va(4); dit(["c2_dep2"]))
		8: if pres("pharmacie2", 4.5): return _act("Soigner Élise", _soigner)
		10: if pres("chef", 4.0): return _act("Parler à Kerven", scene.bind("c2_kerven"))
		11: if pres("courant1", 3.2): return _act("Remettre le courant", _courant, 2.5, "courant")
		12: if pres("labo", 4.0): return _act("Ouvrir le dossier 0611", scene.bind("c2_dossier"))
		13: if pres("radio_tour", 3.5) or pres("vigie", 4.0): return _act("Rallumer la radio", func(): Sfx.play("clunk"); dit(["c2_to2", "c2_to3"]); va(DEFENSE))
		CARBURANT: if pompe <= 0.0 and pres("carburant", 5.0): return _act("Ouvrir la vanne", _vanne, 1.5, "vanne")
		PLEIN_AVION: if pres("petit_avion", 6.0): return _act("Faire le plein du petit avion", _plein, 2.0, "plein")
	return null

## Parler aux survivants de l'hôtel (après ce qu'il y a à faire tout près).
func interact_gens() -> Variant:
	if AeroNiveau.actuel != M.dehors and not occupe():
		for g in gens:
			if g.h.get_meta("n") == AeroNiveau.actuel and Vector2(g.h.position.x - G.player.x, g.h.position.z - G.player.z).length() < 2.0:
				return _act("Parler", func(): main.missions.parler(g))
	return null

func _relever() -> void:
	G.equipe.sauver("elise", Vector2(M.reperes.elise.x, M.reperes.elise.z))
	va(1); dit(["c2_fret", "c2_fret2", "c2_fret3", "c2_vc1"])
func _soigner() -> void:
	scene("c2_pharmacie")
func _courant() -> void:
	Sfx.play("clunk", 2.0); main.courant(); va(12); dit(["c2_ss3"])
	G.noise(Vector3(G.player.x, G.player.y + 1.0, G.player.z), 60.0, "cri"); G.director.spike_v += 1.5
func _vanne() -> void:
	pompe = PLEIN; dit(["c2_ca1"]); Sfx.play3d("clunk", Vector3(G.player.x, 1.0, G.player.z), 2.0)
func _plein() -> void:
	scene("c2_depart")

const ELISE := ["c2_rou1", "c2_rou3", "c2_sat1", "c2_ph3", "c2_ss1"]
func parler_elise() -> void:
	var id: String = ["c2_fret", "c2_dep4", "c2_rou1", "c2_sat1", "c2_lum5", "c2_as1", "c2_ss1", "c2_do4"][clampi(etape / 2, 0, 7)] if etape <= RADIO else ["c2_df2", "c2_ca2", "c2_cm2", "c2_cm2", "c2_ba1", "c2_do4", "c2_do4"][etape - DEFENSE]
	dit([id])
	var a = G.equipe.gens.elise
	if a.h: a.h.dire(id, float(G.radio.lines[id].dur))

# ------------------------------------------------------------------ les déclencheurs
func tick(dt: float) -> void:
	heure = move_toward(heure, heure_but, dt * 0.02)
	var P = G.player
	var z: String = Grid.zone_at(P.x, P.z)
	var v = main.voit
	match etape:
		1:
			if v and une_fois("vc"): dit(["c2_vc2"])
			if pres("voiturettes", 34.0): va(2)
			elif pres("fret1", 16.0) or P.guns.size() > 1: va(2)
		2:
			if pres("voiturettes", 34.0): dit(["c2_dep1"]); va(3)
		4:
			if v and v != main.final.navette: dit(["c2_dep3", "c2_dep4"]); va(5)
		5:
			if v and v.parcours > 140.0 and une_fois("rou1"): dit(["c2_rou1", "c2_rou2"])
			if v and v.parcours > 520.0 and une_fois("rou2"): dit(["c2_rou3", "c2_rou4"])
			if z == "satellite": dit(["c2_sat1", "c2_sat2"]); va(6)
		6:
			if pres("vue_t2", 9.0) and une_fois("lumiere"): scene("c2_lumiere")
		7:
			if z == "terminal2" or pres("pharmacie2", 30.0): dit(["c2_t21", "c2_ph1"]); va(8)
		9:
			if AeroNiveau.actuel != M.dehors and M.reperes.chef.n == AeroNiveau.actuel: va(10)
		11:
			if M.reperes.courant1.n == AeroNiveau.actuel and une_fois("ss"): dit(["c2_ss1", "c2_ss2"])
		CARBURANT:
			if pompe > 0.0:
				pompe = maxf(0.0, pompe - dt)
				G.hud.lieu("Jerricans · %d %%" % int((1.0 - pompe / PLEIN) * 100.0))
				if int(pompe / 6.0) != int((pompe + dt) / 6.0): G.noise(Vector3(P.x, 1.0, P.z), 45.0, "cri")
				if pompe <= 0.0: dit(["c2_ca2", "c2_ca3", "c2_ca4"]); va(CAMION); G.say("JERRICANS PLEINS", Color("#cfe0c0"))
	# arrivé au Satellite sans passer par le dépôt : l'histoire continue d'ici
	if etape >= 1 and etape < 5 and z == "satellite": dit(["c2_sat1", "c2_sat2"]); va(6)
	if v and v == main.final.navette and v.batterie < 0.05 and une_fois("vc3"): dit(["c2_vc3"])
	# ceux de l'hôtel regardent qui passe
	for g in gens + [{"h": kerven}]:
		var h: Humain = g.h
		if h == null: continue
		var d := h.position.distance_to(Vector3(P.x, P.y, P.z))
		h.visible = d < 90.0 and not (h == kerven and G.cine.actif)
		h.process_mode = Node.PROCESS_MODE_INHERIT if d < 30.0 else Node.PROCESS_MODE_DISABLED
		h.regarde = Vector3(P.x, P.y + 1.6, P.z) if d < 5.0 else null
