extends Node3D
## L'histoire du chapitre 1 par-dessus les quêtes (G.cendres) : « Opération Cendres ».
##  Julien Mercier cherche sa sœur Élise, biologiste au complexe. Le lieutenant Roussel le guide… pour récupérer le
##  vaccin, puis faire disparaître les témoins. En chemin Julien sauve Camille, Marc, Inès et Sami, trouve l'ordre signé
##  au commissariat, libère Élise au camp, et remet la mallette : Roussel ouvre la grille du Colosse. Élise retransmet
##  l'ordre à la pilote, qui se pose quand même.
## Porté de UZProgressionSubsystem (ZCendres.cpp) ; les étapes et objectifs restent dans radio.gd.

const RESERVE := Vector2(13.4, 60.1)
const POLICE := Vector2(-17.45, 64.2)
const DEPOT := Vector2(19.5, 140.1)

var photo := false                    # la photo du labo (Élise et lui, les gobelets)
var preuve := false                   # le registre Cendres photographié
var onde := false                     # la voix d'Élise pendant la synthèse
var aveu := false                     # Valcourt avoue
var ville := false
var ordre := false                    # Roussel a donné l'ordre
var sortie := false                   # l'issue de secours du sas est ouverte
var trousse := false                  # la trousse de Marc a servi
var phase2 := false
var annule := false                   # Roussel a voulu annuler l'hélicoptère
var draps := false
var appels := {}                      # Marc, Inès, Sami : ils ont déjà appelé
var _draps_t := -1.0

func reset() -> void:
	photo = false; preuve = false; onde = false; aveu = false; ville = false; ordre = false; sortie = false
	trousse = false; phase2 = false; annule = false; draps = false; appels = {}; _draps_t = -1.0

## Début d'une partie neuve : le monte-charge, l'effondrement.
func commencer() -> void:
	if G.demo: return
	G.cine.jouer("prologue")

func _pres(p: Vector2, r: float) -> bool:
	return Vector2(G.player.x, G.player.z).distance_to(p) < r

func _dire(ids: Array) -> void:
	for id in ids: G.radio.say(id)

func radio_occupee() -> bool:
	return G.radio.playing != "" or not G.radio.queue.is_empty()

# ------------------------------------------------------------------ ce qu'on peut faire
func interact() -> Variant:
	if G.zone != "ville": return null
	var k: String = G.shop.key()
	var Q = G.quetes
	var E = G.equipe
	if Q.stab >= 1 and E.gens.marc.etat != 2 and _pres(RESERVE, 2.8):
		return {"text": func(): return k + "  Tirer le verrou de la réserve · sauver Marc", "use": sauver_marc}
	if Q.plan and not preuve and _pres(POLICE, 2.6):
		return {"text": func(): return k + "  Photographier le registre Cendres", "use": photographier}
	for n in ["ines", "sami"]:
		if E.gens[n].etat != 2 and appels.has(n) and _pres(E.LIEUX[n], 2.6):
			return {"text": func(): return k + "  Aider " + ("Inès" if n == "ines" else "Sami"), "use": sauver_autre.bind(n)}
	if Q.machine >= 3 and E.elise == 0:
		var r = G.refuges.at("camp")
		if r != null and _pres(Vector2(r.p.x, r.p.z), 2.0):
			return {"text": func(): return k + "  Déverrouiller l'infirmerie · libérer Élise", "use": liberer}
	if G.campagne.final == 1 and ordre and not sortie and _pres(DEPOT, 3.0):
		return {"text": func(): return k + "  Actionner la poignée de secours", "use": ouvrir_sortie}
	return null

func sauver_camille() -> void:
	var P = G.player
	G.cine.jouer("camille", func():
		G.equipe.sauver("camille", Vector2(P.x, P.z) if G.cine.rapide else null)
		G.say("CAMILLE T'ACCOMPAGNE · %s : ORDRES" % G.key_name("ordre"), Color("#e8b8a0"))
		_dire(["cam_ok"] + (["seul", "mensonge"] if G.equipe.gens.marc.etat != 2 else []))
		_draps_t = 70.0)

func sauver_marc() -> void:
	G.cine.jouer("marc", func():
		G.equipe.sauver("marc", Vector2(G.player.x, G.player.z))
		G.say("MARC T'ACCOMPAGNE · %s : ORDRES" % G.key_name("ordre"), Color("#b8d8a0"))
		if G.equipe.gens.camille.etat != 2: _dire(["seul", "mensonge"]))

func sauver_autre(n: String) -> void:
	G.cine.jouer(n, func():
		G.equipe.sauver(n, Vector2(G.player.x, G.player.z))
		G.say("%s T'ACCOMPAGNE" % {"ines": "INÈS", "sami": "SAMI", "hubert": "HUBERT"}[n], Color("#cfe0c0")))

func photographier() -> void:
	preuve = true
	Sfx.play("tick", -2.0)
	if G.hud.has_method("flash_black"): G.hud.flash_black(0.25)
	G.say("REGISTRE « OPÉRATION CENDRES » PHOTOGRAPHIÉ", Color("#ffd84a"))
	_dire(["registre", "preuve"])

func liberer() -> void:
	G.cine.jouer("elise", func():
		G.equipe.liberer_elise()
		G.say("ÉLISE EST LIBRE", Color("#9fd8e8"))
		if G.equipe.gens.camille.etat == 2: _dire(["poste_cam"])
		if G.equipe.gens.marc.etat == 2: _dire(["poste_marc"]))

## Le dépôt : peut-on remettre la mallette ?
func depot_ok() -> String:
	if G.quetes.fini() and G.equipe.elise == 0: return "Sas de dépôt · libérer Élise d'abord, à la radio du camp"
	return ""

## La mallette est remise : le piège se referme. « puis » lance le combat.
func trahison(puis: Callable) -> void:
	if G.equipe.elise == 0: G.equipe.liberer_elise()
	G.cine.jouer("trahison", func():
		ordre = true
		sortie = false
		if G.equipe.gens.camille.etat == 2:
			sortie = true
			_dire(["issue", "qui", "fenetre"])
			puis.call()
		else:
			G.say("LA GRILLE S'OUVRE · CHERCHE UNE ISSUE", Color("#ff5a40")))
	_puis = puis

var _puis: Callable
func ouvrir_sortie() -> void:
	sortie = true
	Sfx.play("clunk", 0.0)
	G.say("ISSUE DE SECOURS OUVERTE", Color("#8cff5c"))
	_dire(["mardi" if G.equipe.gens.marc.etat == 2 else "liste"])
	if _puis.is_valid(): _puis.call()

func colosse_sorti() -> void:
	G.cine.jouer("colosse", func(): _dire(["colosse"]))

func tick(dt: float) -> void:
	var P = G.player
	var Q = G.quetes
	var C = G.campagne
	if C.final == 0:
		if not photo and G.zone == "labo" and G.shop.zone_open("labo") and not radio_occupee() and _calme(9.0):
			photo = true
			_dire(["photo", "dimanche", "ficelle"])
		if not onde and Q.machine == 1 and Q.machine_t < 78.0:
			onde = true
			_dire(["onde", "interdit", "gaffe", "doute"])
		if not aveu and Q.machine >= 3 and not radio_occupee() and _calme(12.0):
			aveu = true
			G.cine.jouer("aveu")
		if G.zone == "ville":
			if not ville and G.act2.city_seen and _calme(10.0):
				ville = true
				G.cine.jouer("ville")
			_appel("marc", "marc_appel", 7.0, Q.stab >= 1)
			_appel("ines", "ines_appel", 24.0, true)
			_appel("sami", "sami_appel", 26.0, true)
		if _draps_t > 0.0:
			_draps_t -= dt
			if _draps_t <= 0.0 and G.equipe.proches().has("camille") and not radio_occupee(): _dire(["draps"])
			elif _draps_t <= 0.0: _draps_t = 15.0
		return
	if C.final == 1 and C.boss_alive():
		if not phase2 and C.boss.hp < C.boss.max_hp * 0.5:
			phase2 = true
			_dire(["phase"])
		if not trousse and G.equipe.gens.marc.etat == 2 and P.alive and P.hp < P.hp_max * 0.4:
			trousse = true
			P.heal_left = maxf(P.heal_left, P.hp_max * 0.35)
			G.say("TROUSSE DE MARC · +35 %", Color("#8cff9c"))
			_dire(["soin"])
	if C.final >= 2 and not annule and G.extraction.st == 2 and G.extraction.hold > G.extraction.hold_max * 0.55:
		annule = true
		_dire(["annule", "pilote"])

## Un survivant qui entend Julien passer l'appelle au secours (une fois).
func _appel(n: String, ligne: String, r: float, cond: bool) -> void:
	if not cond or appels.has(n) or G.equipe.gens[n].etat == 2: return
	var at: Vector2 = RESERVE if n == "marc" else G.equipe.LIEUX[n]
	if _pres(at, r) and not radio_occupee():
		appels[n] = true
		_dire([ligne])
		if n != "marc": G.say("QUELQU'UN APPELLE À L'AIDE", Color("#ffd84a"))

func _calme(r: float) -> bool:
	var P = G.player
	for zb in G.zombies:
		if not zb.dead and zb.state in ["chase", "attack"] and Vector2(zb.x - P.x, zb.z - P.z).length() < r: return false
	return true

func state() -> Dictionary:
	return {"photo": photo, "preuve": preuve, "onde": onde, "aveu": aveu, "ville": ville, "ordre": ordre, "sortie": sortie,
		"trousse": trousse, "appels": appels.keys(), "vues": G.cine.vues.duplicate()}

func restore(d) -> void:
	if typeof(d) != TYPE_DICTIONARY: return
	for k in ["photo", "preuve", "onde", "aveu", "ville", "ordre", "sortie", "trousse"]: set(k, bool(d.get(k, false)))
	for n in d.get("appels", []): appels[String(n)] = true
	for i in d.get("vues", []):
		if not i in G.cine.vues: G.cine.vues.append(String(i))
