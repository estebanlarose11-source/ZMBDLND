extends Node
## La voix de Julien (le joueur) et ses échanges avec ceux qui l'accompagnent (G.voix) :
##  - il réagit à ce qui lui arrive (data/julien.json, événement → répliques) : coup reçu, morsure, chargeur vide, horde,
##    lampe qui lâche, meuble vide, porte fermée… jamais la même phrase deux fois de suite, jamais bavard ;
##  - entre deux combats, il parle avec Camille ou Marc quand ils sont là (événement « parler », plusieurs répliques) ;
##  - il se tait dès que la radio ou une cinématique parle.
## Personne ne parle par-dessus un autre : une seule file, un seul lecteur par corps (le son vient du compagnon).

## événement → [chance, pause propre (s)] ; les événements forts passent toujours.
const REGLES := {
	"kill": [0.22, 22.0], "close": [0.4, 18.0], "head": [0.2, 24.0], "rise": [0.5, 45.0], "rush": [0.45, 40.0],
	"horde": [1.0, 80.0], "quiet": [1.0, 90.0], "end": [0.8, 70.0], "low": [1.0, 70.0], "empty": [0.75, 18.0],
	"reload": [0.16, 45.0], "hurt": [0.6, 11.0], "bite": [1.0, 20.0], "heal": [0.7, 30.0], "tired": [0.8, 60.0],
	"dark": [1.0, 40.0], "loot": [0.3, 50.0], "find": [0.25, 50.0], "bag": [0.8, 45.0], "door": [0.55, 30.0],
	"body": [0.5, 90.0], "alone": [1.0, 170.0], "elise": [1.0, 260.0], "sewer": [1.0, 400.0], "boss": [1.0, 90.0],
	# au corps à corps (melee.gd) : c'est là qu'il se lâche
	"melee": [0.4, 13.0], "decapite": [0.75, 11.0], "golf": [0.85, 9.0], "membre": [0.55, 14.0], "poele": [0.8, 11.0], "batte": [0.7, 24.0],
	"bow_entre": [1.0, 9999.0], "bow_grenier": [1.0, 9999.0], "bow_mezz": [1.0, 9999.0], "bow_disco": [1.0, 60.0], "bow_passage": [1.0, 5.0], "bow_serrure": [1.0, 20.0], "bow_boule": [0.7, 90.0], "bow_cle": [1.0, 5.0],
	"bow_zombie": [1.0, 12.0], "bow_strike": [1.0, 8.0], "bow_spare": [0.8, 25.0], "bow_rigole": [0.8, 30.0], "bow_triche": [1.0, 60.0], "esprit_debut": [1.0, 20.0], "esprit_encore": [1.0, 20.0],
	"boite": [0.8, 25.0], "boite_nain": [1.0, 10.0], "aspire": [0.7, 12.0], "aspire_prise": [1.0, 5.0], "aspire_plein": [0.9, 25.0], "aspire_crache": [0.9, 12.0],
	"scie": [0.6, 13.0], "scie_prise": [1.0, 5.0], "scie_vide": [1.0, 30.0], "arme_trouvee": [1.0, 12.0], "serie": [0.9, 22.0], "rate": [1.0, 60.0],
}
const CORPS := ["melee", "decapite", "golf", "membre", "poele", "batte", "scie", "scie_prise", "scie_vide", "arme_trouvee", "serie", "bow_cle", "bow_zombie", "bow_strike", "bow_passage", "esprit_debut", "esprit_encore", "aspire", "aspire_prise", "aspire_plein", "aspire_crache"]
const FORTS := ["bite", "hurt", "empty", "boss", "horde", "dark"]
const SOUFFLE := 6.5                  # silence entre deux réactions ordinaires

var par_event := {}                   # événement → [entrée…]
var sons := {}                        # ligne → AudioStream (chargé à la demande)
var _lit := {}                        # ligne → fichier en cours de lecture
var lecteur: AudioStreamPlayer        # Julien
var file: Array = []                  # répliques à dire : {id, txt, dur, who, dit}
var cours = null                      # celle qu'on entend
var reste := 0.0
var cd := {}                          # événement → temps restant
var repos := 6.0                      # temps avant la prochaine réaction ordinaire
var recents: Array = []               # dernières entrées dites
var parler_t := 70.0
var seul_t := 60.0
var calme_t := 0.0                    # temps sans aucun zombie proche
var _hp := 100.0
var _reload := false
var _winded := false
var _lampe := 100.0
var _bite := false
var _heal := 0.0
var _nb := 0
var _eliminations := 0
var _boss := false
var journal: Array = []               # ce qui a été dit (essais)

func _ready() -> void:
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/julien.json"))
	for e in j:
		if not par_event.has(e.event): par_event[e.event] = []
		par_event[e.event].append(e)
	lecteur = AudioStreamPlayer.new()
	lecteur.bus = "Dialogue"
	add_child(lecteur)
	G.kill.connect(_on_kill)
	G.player_hurt.connect(_on_hurt)

func reset() -> void:
	taire()
	cd.clear(); recents.clear(); journal.clear()
	repos = 12.0; parler_t = 70.0; seul_t = 90.0; calme_t = 0.0
	_hp = G.player.hp; _reload = false; _winded = false; _lampe = 100.0; _bite = false; _heal = 0.0; _nb = 0
	_eliminations = 0; _boss = false

func taire() -> void:
	file.clear()
	if cours != null and cours.has("corps") and is_instance_valid(cours.corps): cours.corps.se_taire()
	cours = null; reste = 0.0
	lecteur.stop()

func occupe() -> bool:
	return cours != null or not file.is_empty()

func radio_parle() -> bool:
	return G.radio.playing != "" or not G.radio.queue.is_empty() or G.radio.sub_left > 0.0

## Quelque chose arrive : Julien réagit (ou pas).
func dire(ev: String) -> bool:
	if not par_event.has(ev) or G.mode != "play" or not G.player.alive: return false
	if radio_parle() or occupe() or (G.cine and G.cine.actif): return false
	var r: Array = REGLES.get(ev, [1.0, 30.0])
	if cd.get(ev, 0.0) > 0.0: return false
	if repos > (3.5 if ev in CORPS else 0.0) and not ev in FORTS: return false
	if randf() > float(r[0]):
		cd[ev] = 2.5
		return false
	var e = _choisir(par_event[ev], "Julien", "")
	if e == null: return false
	cd[ev] = float(r[1]) * randf_range(0.85, 1.25)
	repos = SOUFFLE * randf_range(0.8, 1.5)
	_lancer(e)
	return true

## Un compagnon réagit (équipe : « tir », « danger », « touche »…).
func compagnon(nom: String, ev: String) -> bool:
	if not par_event.has(ev) or G.mode != "play": return false
	if radio_parle() or occupe() or (G.cine and G.cine.actif): return false
	var k := nom + ev
	if cd.get(k, 0.0) > 0.0: return false
	var e = _choisir(par_event[ev], nom, "")
	if e == null: return false
	cd[k] = randf_range(24.0, 48.0) if ev != "danger" else 12.0
	_lancer(e)
	return true

func _choisir(l: Array, qui: String, cond: String, avec := "") -> Variant:
	var ok := []
	for e in l:
		if String(e.lines[0].who) != qui: continue
		if cond != "" and String(e.condition) != cond: continue
		if avec != "":
			var la := false
			for x in e.lines: la = la or String(x.who) == avec
			if not la: continue
		if e.id in recents: continue
		ok.append(e)
	if ok.is_empty():
		for e in l:
			if String(e.lines[0].who) == qui and (cond == "" or e.condition == cond) and avec == "": ok.append(e)
	return ok.pick_random() if not ok.is_empty() else null

func _lancer(e: Dictionary) -> void:
	recents.append(e.id)
	if recents.size() > 60: recents.pop_front()
	journal.append(e.id)
	for x in e.lines: file.append(x); _demander(x.audio)

## Les voix se lisent sur le disque pendant qu'on joue, sur un fil à part : le jeu ne s'arrête jamais pour en attendre une.
func _demander(id: String) -> void:
	if sons.has(id) or _lit.has(id): return
	var p := "res://assets/repliques/%s.ogg" % id
	if not ResourceLoader.exists(p): sons[id] = null
	elif ResourceLoader.load_threaded_request(p) == OK: _lit[id] = p

func _prete(id: String) -> bool:
	if not _lit.has(id): return true
	if ResourceLoader.load_threaded_get_status(_lit[id]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return false
	sons[id] = ResourceLoader.load_threaded_get(_lit[id]) if ResourceLoader.load_threaded_get_status(_lit[id]) == ResourceLoader.THREAD_LOAD_LOADED else null
	_lit.erase(id)
	return true

func _son(id: String) -> AudioStream:
	if _lit.has(id): sons[id] = ResourceLoader.load_threaded_get(_lit[id]); _lit.erase(id)
	if not sons.has(id):
		var p := "res://assets/repliques/%s.ogg" % id
		sons[id] = load(p) if ResourceLoader.exists(p) else null
	return sons[id]

## Une réplique par son numéro, au format de la radio (pour les cinématiques) ; null si elle n'existe pas.
func ligne(id: String) -> Variant:
	for ev in par_event:
		for e in par_event[ev]:
			for x in e.lines:
				if x.audio == id: return {"txt": x.txt, "dur": float(x.seconds), "who": String(x.who).to_upper(), "s": _son(id)}
	return null

func _suivant() -> void:
	if file.is_empty(): cours = null; return
	if not _prete(file[0].audio): cours = null; return          # encore sur le disque : elle part dès qu'elle est lue
	var x: Dictionary = file.pop_front()
	var c := {"id": x.audio, "txt": x.txt, "who": x.who, "dur": float(x.seconds)}
	var s := _son(x.audio)
	cours = c
	reste = c.dur + 0.28
	if x.who != "Julien" and G.equipe:
		var a = G.equipe.corps_de(String(x.who).to_lower())
		if a != null:
			c["corps"] = a
			a.dire_ligne(x.audio, c.dur, s)
			return
	if s != null:
		lecteur.stream = s
		lecteur.play()

func sous_titre() -> String:
	return String(cours.txt) if cours != null else ""

func parleur() -> String:
	return String(cours.who).to_upper() if cours != null else ""

func _on_kill(z, head: bool, how) -> void:
	_eliminations += 1
	if String(how) in G.melee.MOTS: return      # melee.gd choisit la réplique (tête, bras, club…)
	var P = G.player
	var d := Vector2(z.x - P.x, z.z - P.z).length()
	if d < 1.9: dire("close")
	elif head: dire("head")
	else: dire("kill")

func _on_hurt(_z) -> void:
	if G.bless.bite and not _bite:
		return                       # la morsure a ses propres mots (tick)
	dire("hurt")

func tick(dt: float) -> void:
	lecteur.stream_paused = G.mode != "play"
	if G.mode != "play": return
	if radio_parle() and occupe() and not (cours != null and reste < 1.2):
		taire()                       # la radio passe avant
	if cours != null:
		reste -= dt
		if reste <= 0.0: _suivant()
	elif not file.is_empty(): _suivant()
	for k in cd: cd[k] = maxf(0.0, cd[k] - dt)
	repos = maxf(0.0, repos - dt)
	var P = G.player
	if not P.alive: return
	# ce qui vient de changer
	if G.bless.bite and not _bite: dire("bite")
	_bite = G.bless.bite
	if P.heal_left > 0.0 and _heal <= 0.0: dire("heal")
	_heal = P.heal_left
	var rl: bool = P.reload > 0.0
	if rl and not _reload: dire("reload")
	_reload = rl
	if P.winded and not _winded: dire("tired")
	_winded = P.winded
	if P.battery <= 0.0 and _lampe > 0.0: dire("dark")
	_lampe = P.battery
	var g: Dictionary = P.gun()
	var w: Dictionary = G.WEAPONS[g.id]
	if not w.get("melee", 0) and not w.has("energy"):
		var r: int = int(g.mag) + G.weapons.spare(g)
		if r > 0 and r <= maxi(3, int(w.mag) / 3): dire("low")
		if int(g.mag) == 0 and G.inp.fire_p: dire("empty")
	var pres := 0
	var tout := 0
	for zb in G.zombies:
		if zb.dead or zb.statue > 0.0: continue
		var d := Vector2(zb.x - P.x, zb.z - P.z).length()
		if zb.state in ["chase", "attack"]:
			if d < 18.0: pres += 1
			if d < 7.0 and zb.kind == "run" and cd.get("rush", 0.0) <= 0.0: dire("rush")
		if d < 26.0: tout += 1
	if pres >= 7 and _nb < 7: dire("horde")
	if pres == 0 and _nb == 0:
		calme_t += dt
	elif pres > 0:
		calme_t = 0.0
	if _nb >= 4 and pres == 0: dire("end")
	_nb = pres
	var b: bool = G.campagne.boss_alive()
	if b and not _boss: dire("boss")
	_boss = b
	if G.zone == "egouts": dire("sewer")
	# les moments calmes : parler avec un compagnon, sinon tout seul
	if calme_t > 9.0 and tout < 3 and not radio_parle() and not occupe():
		parler_t -= dt
		seul_t -= dt
		if parler_t <= 0.0:
			parler_t = randf_range(75.0, 130.0)
			_parler()
		elif seul_t <= 0.0:
			seul_t = randf_range(110.0, 190.0)
			if G.equipe and G.equipe.proches().is_empty():
				var sait: bool = G.equipe.elise > 0
				dire("elise" if randf() < 0.45 and not sait else "alone")

## Une conversation avec un compagnon proche, selon la situation.
func _parler() -> void:
	if G.equipe == null: return
	var l: Array = G.equipe.proches()
	if not l.is_empty(): _parler_a(String(l.pick_random()).capitalize())

## Une phrase échangée avec lui : celles qu'on n'a pas encore entendues d'abord. Vrai s'il a quelque chose à dire.
func _parler_a(nom: String) -> bool:
	var cond := "egouts" if G.zone == "egouts" else ("arme" if randf() < 0.25 else "libre")
	var e = _choisir(par_event.parler, "Julien", cond, nom)
	if e == null: e = _choisir(par_event.parler, "Julien", "libre", nom)
	if e == null or randf() < 0.4:
		var f = _choisir(par_event.parler, nom, "")
		if f != null and not f.id in recents: e = f
	if e == null: return false
	_lancer(e)
	return true

## Le joueur va lui parler (touche « utiliser », à côté de lui).
func parler_avec(nom: String) -> void:
	if radio_parle() or occupe(): return
	nom = nom.capitalize()
	if not _parler_a(nom):                       # tout a été dit : on reprend depuis le début
		for e in par_event.parler:
			for x in e.lines:
				if x.who == nom: recents.erase(e.id)
		_parler_a(nom)
	parler_t = maxf(parler_t, 60.0)
