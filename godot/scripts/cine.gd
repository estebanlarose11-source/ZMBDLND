extends Node3D
## Les cinématiques, faites dans le moteur, aux vrais endroits de la carte (G.cine) : de vrais acteurs (Humain), des
## cadres de film (champ, contrechamp, plan large), mouvements de caméra lents, jamais de secousse, bandes noires,
## voix et sous-titres. Maintenir « utiliser » pour passer.
## Une scène = un plateau (point + angle), des acteurs posés dessus (repère du plateau : x à droite, z vers le fond),
## des plans. Un plan de réplique cadre tout seul celui qui parle, par-dessus l'épaule de celui qui écoute.

signal finie(id: String)

const RADIOS := ["ROUSSEL", "VALCOURT", "PILOTE", "OPÉRATEUR", "ROUSSEL · CANAL INTERNE"]
var QUI := {"JULIEN": "julien", "ÉLISE": "elise", "CAMILLE": "camille", "MARC": "marc", "ROUSSEL": "roussel",
	"VALCOURT": "valcourt", "PILOTE": "pilote", "INÈS": "ines", "HUBERT": "hubert", "SAMI": "sami", "ROUSSEL · CANAL INTERNE": "roussel"}
var COUL := {"JULIEN": Color("#e8e0c8"), "ÉLISE": Color("#9fd8e8"), "CAMILLE": Color("#e8b8a0"), "MARC": Color("#b8d8a0"),
	"VALCOURT": Color("#8fc8f0"), "PILOTE": Color("#d0c0f0"), "HUBERT": Color("#e0c070")}

var actif := false
var scene_id := ""
var plans: Array = []
var i_plan := -1
var pt := 0.0                         # temps dans le plan
var pdur := 0.0
var acteurs := {}                     # nom → Humain
var plateau := Transform3D()
var apres: Callable
var file: Array = []                  # scènes en attente : [id, après]
var _avant := {}                      # l'état du joueur avant la scène
var _a: Vector3                       # caméra : de _a à _b, regard de _la à _lb
var _b: Vector3
var _la: Vector3
var _lb: Vector3
var _fov := 40.0
var _fov2 := 40.0
var objet: Node3D                      # un objet montré par la scène (la tronçonneuse)
var boucle: AudioStreamPlayer
var son: AudioStreamPlayer
var cle: OmniLight3D
var contre: OmniLight3D
var ui: CanvasLayer
var haut: ColorRect
var bas: ColorRect
var noir: ColorRect
var titre: Label
var qui_l: Label
var txt_l: Label
var passe_l: Label
var _bandes := 0.0
var _noir := 0.0
var _noir_but := 0.0
var _passe := 0.0
var _axe := 1.0
var _mobile: Node3D = null            # plateau qui bouge (la cabine de l'hélicoptère) : acteurs et caméra le suivent
var _pl0 := Transform3D()
var _suite := ""                      # mode du jeu après la scène ("" : on rejoue)
var vues: Array = []                  # scènes déjà jouées (sauvegardées)
var rapide := false                   # essais : tout défile vite

func build() -> void:
	son = AudioStreamPlayer.new()
	son.bus = "Dialogue"
	add_child(son)
	boucle = AudioStreamPlayer.new()
	boucle.bus = "SFX"; boucle.volume_db = -16.0
	add_child(boucle)
	for l in [0, 1]:
		var o := OmniLight3D.new()
		o.shadow_enabled = false
		o.omni_attenuation = 1.3
		o.light_cull_mask = 4 | 2
		o.light_specular = 0.35
		o.visible = false
		add_child(o)
		if l == 0: cle = o
		else: contre = o
	cle.light_color = Color(1.0, 0.93, 0.84); cle.omni_range = 4.5
	contre.light_color = Color(0.62, 0.76, 1.0); contre.omni_range = 4.0
	ui = CanvasLayer.new()
	ui.layer = 30
	ui.visible = false
	add_child(ui)
	noir = _rect()
	haut = _rect(); bas = _rect()
	titre = _lab(34, Color("#efe9dc"))
	qui_l = _lab(17, Color("#e8e0c8"))
	txt_l = _lab(25, Color("#f4f1ea"))
	txt_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	passe_l = _lab(15, Color(1, 1, 1, 0.55))

func _rect() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color.BLACK
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(r)
	return r

func _lab(taille: int, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ls := LabelSettings.new()
	ls.font = Paint.font("inter_s" if taille < 20 else "inter")
	ls.font_size = taille
	ls.font_color = col
	ls.shadow_color = Color(0, 0, 0, 0.85); ls.shadow_size = 5; ls.shadow_offset = Vector2(0, 1)
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(l)
	return l

func reset() -> void:
	if actif: _nettoyer()
	actif = false
	file.clear()
	vues.clear()
	ui.visible = false

# ------------------------------------------------------------------ les scènes
## Point de vue du plateau : « v(x, y, z) » dans le repère de la scène.
static func v(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)

func _scene(id: String) -> Dictionary:
	match id:
		"prologue":
			return {"at": Vector2(9.5, 9.0), "yaw": 0.0, "acteurs": {"julien": [0.0, 0.0, 0.25, "inquiet"]}, "noir": true, "plans": [
				{"titre": "BELLEVIGNE, 2026", "dur": 3.4, "noir": true},
				{"cam": [v(0.9, 1.75, 2.9), v(0.55, 1.66, 2.0)], "vise": [v(0, 1.5, 0), v(0, 1.58, 0)], "fov": 44, "ligne": "pro_1"},
				{"ligne": "pro_2", "sur": "julien"},
				{"ligne": "pro_3", "sur": "julien", "humeur": "dur"},
				{"cam": [v(-2.6, 1.2, 1.6), v(-2.1, 1.3, 1.9)], "vise": [v(0, 1.3, 0), v(0, 1.4, 0)], "fov": 46, "ligne": "pro_4"},
				{"ligne": "pro_5", "sur": "julien", "humeur": "triste", "pres": true},
				{"cam": [v(1.6, 0.6, 2.4), v(1.6, 0.6, 2.3)], "vise": [v(0, 1.5, 0), v(0, 1.9, 0)], "fov": 50, "ligne": "pro_6", "geste": ["julien", "accroupi"], "humeur": "peur", "son": "explosion", "poussiere": true},
				{"ligne": "pro_7", "noir": true, "queue": 0.8}]}
		"ville":
			return {"at": Vector2(28.0, 40.0), "yaw": 0.0, "acteurs": {}, "plans": [
				{"cam": [v(0, 7.5, -12), v(0, 9.5, -8)], "vise": [v(2, 3, 26), v(3, 4, 30)], "fov": 52, "ligne": "vil_1", "queue": 1.0},
				{"cam": [v(5, 1.0, 14), v(3.6, 1.15, 16)], "vise": [v(-3, 2.6, 34), v(-3, 3.0, 36)], "fov": 46, "ligne": "vil_2", "queue": 1.0}]}
		"camille":
			return {"face": "camille", "acteurs": {"julien": [0, -0.75, 0.0, "neutre"], "camille": [0, 0.75, PI, "peur"]}, "plans": [
				{"ligne": "survivant", "sur": "julien"},
				{"large": true, "dur": 1.6, "son": "clunk"},
				{"ligne": "cam_1"}, {"ligne": "cam_2"}, {"ligne": "cam_3", "humeur": "triste"},
				{"ligne": "cam_4", "humeur": "sourire"}, {"large": true, "dur": 1.8}]}
		"marc":
			return {"face": "marc", "acteurs": {"julien": [0, -0.75, 0.0, "neutre"], "marc": [0, 0.75, PI, "inquiet"]}, "plans": [
				{"large": true, "dur": 1.4, "son": "clunk"},
				{"ligne": "marc_ok"}, {"ligne": "marc_1"}, {"ligne": "marc_2", "humeur": "sourire"}, {"ligne": "marc_3", "humeur": "neutre"}]}
		"ines", "sami":
			return {"face": id, "acteurs": {"julien": [0, -0.75, 0.0, "neutre"], id: [0, 0.75, PI, "inquiet"]}, "plans": [
				{"large": true, "dur": 1.2}, {"ligne": id + "_ok", "humeur": "sourire"}]}
		"hubert":
			return {"face": "hubert", "acteurs": {"julien": [0, -0.8, 0.0, "neutre"], "hubert": [0, 0.8, PI, "dur"]}, "plans": [
				{"ligne": "jn_056_1", "sur": "hubert", "humeur": "dur"},
				{"ligne": "jn_056_2", "sur": "julien"},
				{"large": true, "ligne": "jn_056_3"},
				{"ligne": "jn_056_4", "sur": "hubert", "humeur": "neutre", "pres": true},
				{"ligne": "jn_056_5", "sur": "julien", "humeur": "inquiet"},
				{"ligne": "jn_056_6", "sur": "hubert", "humeur": "triste", "queue": 0.6},
				{"ligne": "jn_056_7", "sur": "julien", "humeur": "sourire"},
				{"ligne": "jn_057_1", "sur": "hubert", "humeur": "sourire"},
				{"ligne": "jn_057_2", "sur": "hubert", "pres": true},
				{"ligne": "jn_057_3", "sur": "julien", "humeur": "inquiet"},
				{"ligne": "jn_057_4", "sur": "hubert", "humeur": "sourire", "queue": 0.5}]}
		"tronco":                                         # dans le coffre du bijoutier : le coup de foudre
			return {"acteurs": {"julien": [0, -0.2, 0.0, "inquiet"]}, "objet": "tronco", "plans": [
				{"cam": [v(0.32, 0.95, 1.5), v(0.22, 1.12, 1.25)], "vise": [v(0, 1.5, -0.2), v(0, 1.56, -0.2)], "fov": 40, "ligne": "jn_028_1", "sur": "julien", "humeur": "sourire", "queue": 0.4},
				{"cam": [v(0.85, 0.95, 1.25), v(0.7, 1.0, 1.1)], "vise": [v(-0.1, 1.22, 0.15), v(-0.08, 1.28, 0.15)], "fov": 44, "dur": 1.9, "son": "tronco_demarre", "tient": true},
				{"cam": [v(0.55, 0.8, 1.75), v(0.35, 0.9, 1.5)], "vise": [v(0, 1.4, 0), v(0, 1.45, 0)], "fov": 42, "ligne": "jn_026_1", "sur": "julien", "humeur": "sourire", "tient": true, "boucle": "tronco_ralenti"},
				{"ligne": "jn_027_1", "sur": "julien", "pres": true, "humeur": "sourire", "queue": 0.7, "tient": true, "boucle": "tronco_fond"}]}
		"ouija":                                          # le grenier du bowling : une seule main, une seule lettre à la fois
			return {"at": Bowling.PLANCHE, "yaw": 0.0, "acteurs": {"julien": [0.0, 0.98, PI, "neutre"]}, "plans": [
				{"cam": [v(1.75, 1.75, -1.75), v(1.35, 1.65, -1.5)], "vise": [v(0, 1.25, 0.5), v(0, 1.3, 0.5)], "fov": 44, "ligne": "bw_001_1", "sur": "julien", "humeur": "sourire", "queue": 0.4},
				{"cam": [v(0.0, 1.62, 0.34), v(0.0, 1.50, 0.26)], "vise": [v(0, 0.75, 0.0), v(0, 0.75, -0.01)], "fov": 40, "dur": 5.0, "ecrit": "BOUH", "lum": 0.03},
				{"ligne": "bw_002_1", "sur": "julien", "humeur": "neutre", "queue": 0.5},
				{"cam": [v(-1.9, 1.0, -1.7), v(-1.6, 1.1, -1.5)], "vise": [v(0.2, 1.3, 0.6), v(0.1, 1.45, 0.6)], "fov": 50, "dur": 2.4, "son": "esprit_seance", "evt": "bleu"},
				{"ligne": "bw_003_1", "sur": "julien", "pres": true, "humeur": "peur", "queue": 0.3}]}
		"aspire":                                         # le placard de Gégé
			return {"at": Bowling.PLACARD + Vector2(0.0, 1.9), "yaw": 0.0, "acteurs": {"julien": [0, 0.0, 0.0, "neutre"]}, "objet": "aspire", "plans": [
				{"cam": [v(0.42, 1.25, 1.55), v(0.30, 1.35, 1.35)], "vise": [v(0, 1.45, 0), v(0, 1.5, 0)], "fov": 40, "ligne": "bw_010_1", "sur": "julien", "humeur": "sourire", "queue": 0.3},
				{"cam": [v(0.95, 0.95, 1.2), v(0.75, 1.0, 1.05)], "vise": [v(-0.05, 1.2, 0.2), v(-0.05, 1.25, 0.2)], "fov": 44, "dur": 1.8, "son": "aspire_demarre", "tient": true},
				{"cam": [v(0.6, 0.85, 1.75), v(0.4, 0.95, 1.5)], "vise": [v(0, 1.38, 0), v(0, 1.42, 0)], "fov": 42, "ligne": "bw_011_1", "sur": "julien", "humeur": "sourire", "tient": true, "boucle": "aspire_fond"},
				{"ligne": "bw_012_1", "sur": "julien", "pres": true, "humeur": "sourire", "queue": 0.6, "tient": true}]}
		"aveu":
			return {"at": Vector2(39.2, 133.0), "yaw": 0.35, "acteurs": {"valcourt": [0, 0, 0.0, "inquiet"]}, "plans": [
				{"cam": [v(1.5, 1.5, 3.1), v(1.1, 1.55, 2.3)], "vise": [v(0, 1.45, 0), v(0, 1.55, 0)], "fov": 42, "ligne": "aveu_1"},
				{"ligne": "aveu_2", "sur": "valcourt"},
				{"ligne": "aveu_3", "humeur": "triste", "pres": true}]}
		"elise":
			return {"face": "radio", "acteurs": {"julien": [0, -0.62, 0.0, "inquiet"], "elise": [0, 0.62, PI, "peur"]}, "plans": [
				{"large": true, "dur": 1.8, "son": "clunk"},
				{"ligne": "retrouve", "humeur": "inquiet"},
				{"ligne": "debut" if not G.equipe.sauves().is_empty() else "ensemble", "humeur": "sourire"},
				{"ligne": "eli_1", "humeur": "triste", "pres": true},
				{"ligne": "eli_2", "humeur": "dur"}, {"ligne": "eli_3", "humeur": "dur"}, {"ligne": "poste", "humeur": "neutre"}]}
		"trahison":
			return {"at": Vector2(19.5, 138.9), "yaw": 0.0, "acteurs": {"julien": [0, 0.2, 0.0, "neutre"], "roussel": [16.0, -7.0, 2.3, "dur"]}, "plans": [
				{"cam": [v(-2.4, 1.9, -2.6), v(-1.9, 1.8, -2.1)], "vise": [v(0, 1.35, 0.4), v(0, 1.4, 0.4)], "fov": 46, "dur": 1.8, "son": "clunk"},
				{"ligne": "depot_ok", "sur": "roussel"},
				{"ligne": "pourquoi", "sur": "julien", "humeur": "dur"},
				{"ligne": "ordre", "sur": "roussel", "pres": true, "humeur": "dur"},
				{"ligne": "operateur", "sur": "roussel"},
				{"ligne": "ouvrez", "sur": "roussel", "pres": true, "humeur": "dur"},
				{"cam": [v(2.8, 2.6, -3.2), v(2.2, 2.3, -2.6)], "vise": [v(0, 1.2, 0), v(0, 1.4, 0)], "fov": 48, "dur": 1.6, "son": "alarm"}]}
		"colosse":
			return {"boss": true, "acteurs": {}, "plans": [
				{"cam": [v(0.9, 0.7, 5.6), v(0.7, 0.9, 4.6)], "vise": [v(0, 2.0, 0), v(0, 2.3, 0)], "fov": 46, "ligne": "col_1", "son": "brute", "queue": 1.0}]}
		"final":
			return _final()
	return {}

## La fin du chapitre 1 : la cabine, ceux qu'on a sauvés, la main de la pilote… et Roussel.
func _final() -> Dictionary:
	var A := {"julien": [0.02, -1.42, 0.0, "neutre", "assis", 0.0], "elise": [-0.62, -1.42, 0.0, "inquiet", "assis", 0.0],
		"pilote": [-0.55, 2.12, 0.0, "neutre", "assis", 0.02]}
	var places := [[-0.62, 0.98], [0.02, 0.98], [0.66, 0.98], [0.66, -1.42], [0.55, 2.12]]      # le cinquième monte devant, à côté de la pilote
	var i := 0
	for n in G.equipe.sauves():
		if i < places.size(): A[n] = [places[i][0], places[i][1], 0.0 if places[i][1] < 0.0 or places[i][1] > 2.0 else PI, "triste" if n == "camille" else "neutre", "assis", 0.0]
		i += 1
	var P := [
		{"cam": [v(1.12, 1.5, 0.35), v(0.95, 1.45, 0.2)], "vise": [v(-0.2, 1.0, -1.3), v(-0.3, 1.02, -1.35)], "fov": 62, "dur": 3.4},
		{"cam": [v(0.35, 1.42, -0.5), v(0.45, 1.4, -0.4)], "vise": [v(3.0, 0.2, 2.2), v(3.0, 0.1, 1.6)], "fov": 58, "dur": 3.2},
		{"sur": "julien", "ligne": "compter" if i > 0 else "oublie", "humeur": "dur"},
	]
	if i > 0: P.append({"cam": [v(0.85, 1.35, -0.55), v(0.6, 1.33, -0.5)], "vise": [v(-0.1, 1.05, 0.98), v(-0.25, 1.05, 0.98)], "fov": 52, "dur": 3.0})
	P.append_array([
		{"sur": "elise", "humeur": "triste", "dur": 2.4, "pres": true},
		{"sur": "julien", "ligne": "fin_1", "humeur": "sourire", "pres": true, "queue": 1.6},
		{"cam": [v(0.25, 1.32, 1.05), v(0.12, 1.28, 1.35)], "vise": [v(-0.62, 0.75, 2.5), v(-0.68, 0.7, 2.5)], "fov": 42, "dur": 3.2, "son": "coeur"},
		{"sur": "elise", "ligne": "fin_2", "humeur": "peur", "pres": true},
		{"cam": [v(0.32, 1.32, 2.75), v(0.2, 1.3, 2.72)], "vise": [v(-0.55, 1.2, 2.1), v(-0.55, 1.22, 2.1)], "fov": 40, "sur": "pilote", "ligne": "fin_3", "humeur": "inquiet", "queue": 1.0},
		{"sur": "elise", "humeur": "peur", "dur": 1.8, "pres": true},
		{"noir": true, "ligne": "fin_4", "queue": 1.2},
		{"noir": true, "titre": "À SUIVRE", "dur": 4.2}])
	return {"dans": G.extraction.cabine, "acteurs": A, "suite": "fin", "plans": P}

func existe(id: String) -> bool:
	return not _scene(id).is_empty()

## Joue une scène (après celle en cours s'il y en a une), puis appelle « puis ».
func jouer(id: String, puis := Callable()) -> void:
	if G.demo or id in vues or DisplayServer.get_name() == "headless" and not rapide:
		if not id in vues: vues.append(id)
		if puis.is_valid(): puis.call()
		return
	if actif:
		file.append([id, puis])
		return
	var S := _scene(id)
	if S.is_empty() or S.has("boss") and G.campagne.boss == null or S.has("dans") and S.dans == null:      # décor pas là : on ne bloque pas l'histoire
		if puis.is_valid(): puis.call()
		return
	vues.append(id)
	actif = true
	scene_id = id
	apres = puis
	plans = S.plans
	i_plan = -1
	_passe = 0.0
	var P = G.player
	_avant = {"x": P.x, "z": P.z, "yaw": P.yaw, "pitch": P.pitch, "y": P.y, "torche": P.torch.visible}
	G.mode = "cine"
	_mobile = S.get("dans"); _suite = S.get("suite", "")
	if G.voix: G.voix.taire()
	G.radio.skip()
	_plateau(S)
	for nom in S.acteurs:
		if not Humain.existe(nom): continue
		var e: Array = S.acteurs[nom]
		var h := Humain.creer(nom)
		if _mobile:
			_mobile.add_child(h)
			h.position = Vector3(e[0], e[5], e[1]); h.rotation.y = float(e[2])
		else:
			add_child(h)
			var p: Vector3 = plateau * Vector3(e[0], 0, e[1])
			h.global_position = Vector3(p.x, Rues.floor_y(p.x, p.z), p.z)
			h.rotation.y = plateau.basis.get_euler().y + float(e[2])
		h.humeur = e[3]
		h.jouer(e[4] if e.size() > 4 else "repos", 0.0)
		acteurs[nom] = h
	if S.has("objet"):
		objet = G.melee.modele(S.objet)
		if objet:
			add_child(objet)
			objet.visible = false
	if G.equipe:
		for a in G.equipe.gens.values():
			if a.visible and a.position.distance_to(plateau.origin) < 5.0: a.visible = false
	G.weapons.vm_root.visible = false
	G.mains.visible = false; G.mains.k = 0.0; G.melee.coup = null
	P.torch.visible = false
	G.hud.visible = false
	for zb in G.zombies:
		if Vector2(zb.x - plateau.origin.x, zb.z - plateau.origin.z).length() < 14.0 and not zb.boss: zb.visible = false
	cle.visible = true; contre.visible = true
	ui.visible = true
	_noir = 1.0 if S.get("noir", false) else 0.0
	_noir_but = 0.0
	_bandes = 0.0
	_passe_dit = false
	_attend = 0.0
	if id in A_DEUX and G.reseau.ami_la():      # à deux : on attend que l'autre soit prêt lui aussi
		G.reseau.cine_debut(id, plateau)
		_attend = ATTENTE; _noir = 1.0
	if _attend <= 0.0: _suivant()

## À deux, ces scènes se regardent ensemble (reseau.gd) : départ au même moment, et il faut être deux pour les passer.
const A_DEUX := ["camille", "marc", "ines", "sami", "hubert", "elise", "trahison", "aveu", "ville",
	"c2_lumiere", "c2_pharmacie", "c2_kerven", "c2_dossier", "c2_depart"]
const ATTENTE := 5.0                    # secondes au plus derrière le noir
var lieu = null                         # Transform3D : là où l'autre joue la scène
var ami_pret := ""                      # la scène qu'il a préparée
var ami_passe := ""                     # la scène qu'il veut passer
var _attend := 0.0
var _passe_dit := false

## Où se passe la scène : un point fixe, un face-à-face là où se tient Julien, ou devant le Colosse.
func _plateau(S: Dictionary) -> void:
	var P = G.player
	var at := Vector2(P.x, P.z)
	var yaw := 0.0
	if S.has("dans"):
		plateau = S.dans.global_transform; _pl0 = plateau
		return
	if lieu != null:                                   # à deux : la même place que chez l'autre
		plateau = lieu
		P.x = plateau.origin.x; P.z = plateau.origin.z
		return
	if S.has("at"):
		at = S.at; yaw = S.yaw
	elif S.has("boss"):
		var b = G.campagne.boss
		at = Vector2(b.x, b.z); yaw = atan2(P.x - b.x, P.z - b.z)
	else:
		# la direction la plus dégagée pour deux personnes face à face et la caméra de côté
		var best := -1.0
		for q in [at, G.equipe.libre(at, 0.8, 3.0), G.equipe.libre(at, 1.6, 4.0)]:
			for k in 12:
				var a := k * TAU / 12.0
				var o := Vector3(q.x, 1.5, q.y)
				var s := 0.0
				for d in [[a, 2.2, 1.6], [a + PI, 2.2, 1.6], [a + PI / 2, 2.6, 1.0], [a - PI / 2, 1.6, 0.4]]:
					s += minf(Grid.ray_t(o, Vector3(sin(d[0]), 0, cos(d[0])), d[1]), d[1]) * d[2]
				s -= q.distance_to(at) * 0.4
				if s > best: best = s; at = q; yaw = a
	plateau = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, Rues.floor_y(at.x, at.y), at.y))
	# tout ce qui dépend du joueur (lumières, brouillard, zones) suit le plateau
	P.x = at.x; P.z = at.y

func _tete(h: Humain) -> Vector3:
	return h._bp(h.skel.find_bone("Bip01 Head")) + Vector3(0, 0.09, 0)

## La caméra ne traverse pas les murs : on la rapproche du sujet s'il le faut.
func _libre(sujet: Vector3, cam: Vector3) -> Vector3:
	if _mobile:                                       # dans la cabine : entre les parois
		var c := plateau.affine_inverse() * cam
		return plateau * Vector3(clampf(c.x, -1.14, 1.2), clampf(c.y, 0.3, 1.68), clampf(c.z, -1.6, 2.8))
	var d := cam - sujet
	var l := d.length()
	if l < 0.05: return cam
	var t := Grid.ray_t(sujet, d / l, l + 0.2)
	return sujet + d / l * maxf(0.55, minf(l, t - 0.2))

var dates := {}                         # quand chaque scène a commencé (essai à deux)
func _suivant() -> void:
	i_plan += 1
	if i_plan == 0: dates[scene_id] = Time.get_unix_time_from_system()
	pt = 0.0
	if _mobile: plateau = _mobile.global_transform; _pl0 = plateau
	qui_l.text = ""; txt_l.text = ""; titre.text = ""
	if i_plan >= plans.size():
		_fin()
		return
	var p: Dictionary = plans[i_plan]
	_noir_but = 1.0 if p.get("noir", false) else 0.0
	pdur = float(p.get("dur", 2.5))
	if p.has("titre"): titre.text = p.titre
	if p.has("son"): Sfx.play(p.son, -4.0)
	if p.has("ecrit") and G.esprits: G.esprits.ecrire(p.ecrit)
	if p.has("evt") and G.esprits: G.esprits.eteindre()
	if objet:                                          # tenu à deux mains devant lui
		var t: bool = p.get("tient", false)
		objet.visible = t
		objet.global_transform = plateau * Transform3D(Basis(Vector3.BACK, 0.32) * Basis(Vector3.RIGHT, 0.55), v(-0.06, 1.08, 0.36))
		if acteurs.has("julien"): acteurs.julien.vise = plateau * v(0.05, 1.12, 1.6) if t else null
	var bo: String = p.get("boucle", "")
	if bo != "" and Sfx.groups.has(bo): boucle.stream = Sfx.groups[bo][0]; boucle.play()
	else: boucle.stop()
	if p.get("poussiere", false):
		for k in 6: G.fx.dust(plateau * Vector3(randf_range(-2, 2), 2.6, randf_range(-2, 2)), 8)
	var nom := ""
	if p.has("ligne"):
		var L = G.radio.lines.get(p.ligne)
		if L == null and G.voix: L = G.voix.ligne(p.ligne)
		if L == null: pdur = 0.1
		else:
			pdur = float(L.dur) + 0.35 + float(p.get("queue", 0.0))
			nom = QUI.get(L.who, "")
			son.stop()
			if L.s != null:
				son.stream = L.s
				son.play()
			qui_l.text = L.who
			qui_l.label_settings.font_color = COUL.get(L.who, Color("#e0b060"))
			txt_l.text = L.txt
			if acteurs.has(nom): acteurs[nom].dire(p.ligne, float(L.dur), son)
	var sur: String = p.get("sur", nom)
	if p.has("humeur") and acteurs.has(sur): acteurs[sur].humeur = p.humeur
	if p.has("geste") and acteurs.has(p.geste[0]): acteurs[p.geste[0]].jouer(p.geste[1], 0.3)
	# le cadre
	if p.has("cam"):
		_a = plateau * p.cam[0]; _b = plateau * p.cam[1]
		_la = plateau * p.vise[0]; _lb = plateau * p.vise[1]
		_fov = p.get("fov", 42.0); _fov2 = _fov
		_a = _libre(_la, _a); _b = _libre(_lb, _b)
	elif p.get("large", false):
		_a = _libre(plateau * v(0, 1.4, 0), plateau * v(2.5 * _axe, 1.72, -0.5))
		_b = _libre(plateau * v(0, 1.4, 0), plateau * v(2.3 * _axe, 1.62, 0.35))
		_la = plateau * v(0, 1.32, 0); _lb = _la
		_fov = 48.0; _fov2 = 46.0
	elif acteurs.has(sur): _portrait(sur, p.get("pres", false))
	elif not acteurs.is_empty(): _portrait(acteurs.keys()[0], false)
	for n in acteurs:
		var h: Humain = acteurs[n]
		var autre = null
		for m in acteurs:
			if m != n and acteurs[m].global_position.distance_to(h.global_position) < 4.0: autre = acteurs[m]
		h.regarde = _tete(autre) if autre != null else (h.global_position + Vector3(0, 1.6, 0) + h.global_transform.basis.z * 3.0 + h.global_transform.basis.x * 0.4)
	_cadrer(0.0)

## Gros plan sur celui qui parle : de trois quarts, par-dessus l'épaule de l'autre, toujours du même côté de l'axe.
func _portrait(nom: String, pres: bool) -> void:
	var h: Humain = acteurs[nom]
	var t := _tete(h)
	var av := h.global_transform.basis.z.normalized()
	var cote := plateau.basis.x * _axe
	var autre := false
	for m in acteurs:
		if m != nom and acteurs[m].global_position.distance_to(h.global_position) < 4.0: autre = true
	var r := 1.02 if pres else 1.45
	var c := t + av * r + cote * (0.62 if autre else 0.45) + Vector3(0, 0.03, 0)
	_a = _libre(t, c)
	_b = _libre(t, c - av * 0.14 - cote * 0.04)
	var bas_ := Vector3(0, -0.06 if pres else -0.13, 0)
	_la = t + bas_; _lb = _la
	_fov = 30.0 if pres else 34.0
	_fov2 = _fov - 1.2

func _cadrer(k: float) -> void:
	var cam: Camera3D = G.camera
	k = smoothstep(0.0, 1.0, k)
	var o := _a.lerp(_b, k)
	var l := _la.lerp(_lb, k)
	if _mobile:
		var suit := _mobile.global_transform * _pl0.affine_inverse()
		o = suit * o; l = suit * l
	if o.distance_to(l) < 0.05: return
	cam.global_transform = Transform3D(Basis.looking_at(l - o, Vector3.UP), o)
	cam.fov = lerpf(_fov, _fov2, k)
	# lumière de cinéma : une clé douce près de la caméra, un contre bleuté derrière
	var dehors: bool = G.zone == "ville" and Grid.ceil[maxi(0, Grid.cell_at(l.x, l.z))] <= 0.0
	var d := (l - o).normalized()
	var r := d.cross(Vector3.UP).normalized()
	cle.global_position = l - d * 1.25 + r * 0.85 * _axe + Vector3(0, 0.55, 0)
	contre.global_position = l + d * 0.95 - r * 0.9 * _axe + Vector3(0, 0.6, 0)
	var gl := 0.45 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0      # exposition plus forte
	cle.light_energy = (0.28 if dehors else 0.75) * gl
	contre.light_energy = (0.3 if dehors else 0.7) * gl
	if i_plan >= 0 and i_plan < plans.size() and plans[i_plan].has("lum"): cle.light_energy *= float(plans[i_plan].lum); contre.light_energy *= float(plans[i_plan].lum)
	var at := cam.attributes as CameraAttributesPractical
	if at: at.dof_blur_near_enabled = false

func tick(dt: float) -> void:
	if not actif: return
	if _mobile: _mobile.avance(dt)
	var vs := ui.get_viewport().get_visible_rect().size
	if _attend > 0.0:                                  # l'autre prépare la scène : tout attend derrière le noir
		_attend -= dt
		_noir = 1.0; noir.size = vs; noir.modulate.a = 1.0
		if ami_pret == scene_id or not G.reseau.ami_la(): _attend = 0.0
		if _attend > 0.0: return
		_suivant()
	pt += dt * (12.0 if rapide else 1.0)
	_bandes = move_toward(_bandes, 1.0, dt * 1.6)
	_noir = move_toward(_noir, _noir_but, dt * (1.4 if _noir_but < _noir else 6.0))
	var hb := maxf(0.0, (vs.y - vs.x / 2.2) * 0.5) * smoothstep(0.0, 1.0, _bandes)
	noir.size = vs; noir.modulate.a = _noir
	haut.size = Vector2(vs.x, hb)
	bas.size = Vector2(vs.x, hb); bas.position.y = vs.y - hb
	titre.size = Vector2(vs.x, 60); titre.position.y = vs.y * 0.46
	titre.modulate.a = clampf(pt / 0.9, 0.0, 1.0) * clampf((pdur - pt) / 0.9, 0.0, 1.0)
	var lw := minf(vs.x * 0.72, 980.0)
	txt_l.size = Vector2(lw, 70); txt_l.position = Vector2((vs.x - lw) * 0.5, vs.y - maxf(hb, 104.0) + 30.0)      # dans la bande noire : toujours lisible
	qui_l.size = Vector2(vs.x, 24); qui_l.position.y = txt_l.position.y - 25.0
	# passer
	_passe = _passe + dt if G.inp.use_h or G.inp.a_p or Input.is_action_pressed("ui_cancel") else 0.0
	passe_l.text = "%s  Maintenir pour passer%s" % [G.key_name("utiliser") if G.inp.dev != "pad" else "X", " " + "·".repeat(clampi(int(_passe * 5.0), 0, 4)) if _passe > 0.05 else ""]
	passe_l.size = Vector2(vs.x - 24.0, 22); passe_l.position.y = 12.0
	passe_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if _passe > 0.75 or _passe_dit:
		if scene_id in A_DEUX and G.reseau.ami_la() and ami_passe != scene_id:
			if not _passe_dit: G.reseau.cine_passe(scene_id)
			_passe_dit = true
			passe_l.text = "On attend %s pour passer · 1/2" % G.reseau.ami.nom
		else:
			_fin()
			return
	elif ami_passe == scene_id and G.reseau.ami_la(): passe_l.text = "%s veut passer · 1/2   " % G.reseau.ami.nom + passe_l.text
	if i_plan >= 0 and i_plan < plans.size(): _cadrer(clampf(pt / maxf(pdur, 0.01), 0.0, 1.0))
	if pt >= pdur: _suivant()

func _nettoyer() -> void:
	son.stop(); boucle.stop()
	if objet: objet.queue_free(); objet = null
	for n in acteurs: acteurs[n].queue_free()
	acteurs.clear()
	cle.visible = false; contre.visible = false
	for zb in G.zombies: zb.visible = true
	G.weapons.vm_root.visible = not G.reseau.terre
	G.hud.visible = true
	ami_pret = ""; ami_passe = ""; _attend = 0.0

func _fin() -> void:
	var P = G.player
	var id := scene_id
	_nettoyer()
	if _suite != "":                                   # la fin du chapitre : le jeu ne reprend pas
		ui.visible = false
		actif = false
		G.mode = _suite
		G.hud.visible = false; G.weapons.vm_root.visible = false
		_suite = ""; _mobile = null
		var g := apres
		apres = Callable()
		if g.is_valid(): g.call()
		finie.emit(id)
		return
	P.x = _avant.x; P.z = _avant.z; P.yaw = _avant.yaw; P.pitch = _avant.pitch
	P.torch.visible = _avant.torche
	P.vx = 0.0; P.vz = 0.0
	Grid.flow_now(P.x, P.z)
	ui.visible = false
	actif = false
	G.mode = "play"
	P.update_camera(0.0)
	if G.hud.has_method("flash_black") and not rapide: G.hud.flash_black(0.5)
	# on ne reprend pas nez à nez avec un mort
	for zb in G.zombies:
		if not zb.boss and Vector2(zb.x - P.x, zb.z - P.z).length() < 7.0: G.director.relocate(zb, true)
	var f := apres
	apres = Callable()
	if f.is_valid(): f.call()
	finie.emit(id)
	if not file.is_empty():
		var s: Array = file.pop_front()
		jouer(s[0], s[1])
