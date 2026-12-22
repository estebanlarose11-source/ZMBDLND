extends Node3D
## Les armes de corps à corps (G.melee) : onze à trouver sur la carte, plus le couteau et la tronçonneuse.
##  - Touche 3 (croix droite à la manette) : prendre l'arme en main, puis changer pour la suivante. Tir = frapper,
##    viser = coup lourd. V (○, R1) : un coup rapide sans ranger l'arme à feu.
##  - On frappe là où l'on regarde : à hauteur de tête, de bras, de jambes.
##  - Les lames détachent têtes, bras et jambes (assets/gore, tools/morceaux.gd) ; les masses éclatent ; le club de
##    golf envoie la tête au loin ; la tronçonneuse coupe en deux.
##  - Les morceaux volent, rebondissent, saignent ; les moignons giclent.
## Modèles : assets/melee/<arme>.glb (tools/sketchfab/melee.mjs) : main droite à l'origine, pointe vers +Y, tranchant -Z.

## sorte : lame (coupe), masse (éclate), golf (arrache la tête), scie. g2 : la main gauche le long du manche.
const ARMES := {
	"couteau": {"nom": "Couteau", "sorte": "lame", "dmg": 150.0, "portee": 2.0, "duree": 0.46, "cibles": 1, "coupe": 0.12, "styles": ["estoc", "gauche"], "poids": 0, "son": "stab"},
	"machette": {"nom": "Machette", "sorte": "lame", "dmg": 230.0, "portee": 2.3, "duree": 0.55, "cibles": 2, "coupe": 0.85, "styles": ["droite", "gauche", "haut"], "poids": 0, "son": "tranche"},
	"hachoir": {"nom": "Hachoir de boucher", "sorte": "lame", "dmg": 210.0, "portee": 1.95, "duree": 0.46, "cibles": 1, "coupe": 0.8, "styles": ["haut", "droite"], "poids": 0, "son": "tranche"},
	"katana": {"nom": "Sabre de collection", "sorte": "lame", "dmg": 340.0, "portee": 2.75, "duree": 0.6, "cibles": 4, "coupe": 1.0, "styles": ["droite", "gauche", "haut"], "poids": 1, "g2": -0.13, "son": "tranche"},
	"hache": {"nom": "Hache de pompier", "sorte": "lame", "dmg": 420.0, "portee": 2.5, "duree": 0.86, "cibles": 2, "coupe": 1.0, "styles": ["haut", "droite"], "poids": 2, "g2": 0.26, "son": "tranche"},
	"batte": {"nom": "Batte à barbelés", "sorte": "masse", "dmg": 290.0, "portee": 2.5, "duree": 0.66, "cibles": 3, "coupe": 0.15, "styles": ["droite", "gauche", "haut"], "poids": 1, "g2": 0.11, "son": "ecrase", "voix": "batte"},
	"golf": {"nom": "Club de golf", "sorte": "golf", "dmg": 260.0, "portee": 2.7, "duree": 0.7, "cibles": 1, "coupe": 1.0, "styles": ["golf", "gauche"], "poids": 1, "g2": 0.11, "son": "golf_ping"},
	"barre": {"nom": "Pied-de-biche", "sorte": "masse", "dmg": 200.0, "portee": 2.2, "duree": 0.55, "cibles": 1, "coupe": 0.1, "styles": ["droite", "haut", "gauche"], "poids": 0, "son": "ecrase"},
	"cle": {"nom": "Clé de plombier", "sorte": "masse", "dmg": 210.0, "portee": 2.1, "duree": 0.58, "cibles": 1, "coupe": 0.1, "styles": ["haut", "droite"], "poids": 0, "son": "ecrase"},
	"poele": {"nom": "Poêle en fonte", "sorte": "masse", "dmg": 190.0, "portee": 2.0, "duree": 0.55, "cibles": 1, "coupe": 0.0, "styles": ["droite", "gauche"], "poids": 0, "son": "poele_gong", "voix": "poele"},
	"pelle": {"nom": "Pelle", "sorte": "lame", "dmg": 300.0, "portee": 2.7, "duree": 0.8, "cibles": 2, "coupe": 0.55, "styles": ["droite", "haut"], "poids": 2, "g2": 0.32, "son": "ecrase"},
	"tronco": {"nom": "Tronçonneuse", "sorte": "scie", "dmg": 46.0, "portee": 2.15, "duree": 0.1, "cibles": 3, "coupe": 1.0, "styles": ["droite"], "poids": 2, "g2": 0.2, "son": "tranche"},
	"aspire": {"nom": "Aspire Z", "sorte": "aspire", "dmg": 60.0, "portee": 9.5, "duree": 0.1, "cibles": 5, "coupe": 0.0, "styles": ["droite"], "poids": 2, "g2": 0.36, "son": "ecrase"},
}
const ORDRE := ["couteau", "barre", "cle", "poele", "hachoir", "machette", "batte", "golf", "pelle", "hache", "katana", "tronco", "aspire"]
## Où elles sont : point de fouille (l'arme est posée à côté) → arme ; « coffre » : dedans, il faut l'ouvrir.
const LIEUX := {
	"tech_outils": "barre", "egout_outils1": "cle", "maison_armoire": "poele", "super_stock": "hachoir", "ecole_casier1": "batte",
	"hop_casier": "hache", "q6_33_0": "machette", "q6_08_0": "pelle", "q6_18_0": "katana", "q6_26_3": "tronco",
}
## Bidons d'essence pour la tronçonneuse.
const BIDONS := ["station_trousse", "q6_01_0", "q6_11_0", "q6_16_0", "q6_31_0", "metro_caisse", "camp_medic"]
const NEAR := 1.7
const MOTS := ["lame", "masse", "golf", "scie", "aspire", "knife", "smash"]          # « comment » : au corps à corps
const OSN := {"tete": "Head", "bras_g": "LeftForeArm", "bras_d": "RightForeArm", "jambe_g": "LeftLeg", "jambe_d": "RightLeg", "buste": "Spine1"}

## Gestes (repère de la caméra) : [instant, place de la main droite, vers où pointe l'arme, vers où regarde le tranchant].
const GESTES := {
	"droite": [[0.30, Vector3(0.33, -0.12, -0.34), Vector3(0.72, 0.62, 0.22), Vector3(-0.6, 0.4, -0.7)], [0.46, Vector3(0.06, -0.15, -0.52), Vector3(0.15, 0.24, -0.96), Vector3(-1, 0, 0)],
		[0.60, Vector3(-0.17, -0.2, -0.42), Vector3(-0.85, 0.12, -0.5), Vector3(-0.5, -0.1, 0.86)]],
	"gauche": [[0.28, Vector3(-0.12, -0.13, -0.36), Vector3(-0.78, 0.58, 0.1), Vector3(0.6, 0.5, -0.6)], [0.45, Vector3(0.05, -0.15, -0.52), Vector3(-0.1, 0.26, -0.96), Vector3(1, 0, 0)],
		[0.62, Vector3(0.29, -0.2, -0.40), Vector3(0.85, 0.16, -0.45), Vector3(0.5, 0, 0.86)]],
	"haut": [[0.34, Vector3(0.14, 0.02, -0.36), Vector3(0.12, 0.78, 0.6), Vector3(0, 0.6, -0.78)], [0.48, Vector3(0.06, -0.13, -0.50), Vector3(0, 0.18, -0.98), Vector3(0, -1, -0.18)],
		[0.60, Vector3(0.0, -0.3, -0.45), Vector3(-0.05, -0.55, -0.83), Vector3(0, -0.83, 0.55)]],
	"golf": [[0.32, Vector3(0.24, -0.08, -0.32), Vector3(0.75, 0.62, 0.24), Vector3(0.3, -0.7, -0.6)], [0.42, Vector3(0.14, -0.26, -0.42), Vector3(0.5, -0.72, -0.48), Vector3(-0.85, -0.5, 0.0)],
		[0.50, Vector3(0.02, -0.16, -0.50), Vector3(0.05, 0.2, -0.98), Vector3(-0.35, 0.93, 0.17)], [0.66, Vector3(-0.12, -0.02, -0.40), Vector3(-0.6, 0.78, 0.12), Vector3(-0.3, 0.1, 0.95)]],
	"estoc": [[0.22, Vector3(0.24, -0.2, -0.30), Vector3(-0.1, 0.35, -0.93), Vector3(0, -0.9, -0.4)], [0.44, Vector3(0.05, -0.12, -0.62), Vector3(-0.05, 0.06, -1), Vector3(0, -1, -0.06)],
		[0.62, Vector3(0.07, -0.14, -0.56), Vector3(-0.05, 0.06, -1), Vector3(0.3, -1, -0.06)]],
}
const REPOS1 := [Vector3(0.21, -0.215, -0.47), Vector3(-0.24, 0.80, -0.55), Vector3(-0.1, -0.5, -0.86)]
const REPOS2 := [Vector3(0.17, -0.25, -0.46), Vector3(-0.22, 0.80, -0.56), Vector3(-0.15, -0.46, -0.87)]
const REPOSC := [Vector3(0.20, -0.22, -0.45), Vector3(-0.12, 0.5, -0.86), Vector3(0, -0.86, -0.5)]
const REPOSA := [Vector3(0.22, -0.375, -0.33), Vector3(-0.17, 0.15, -0.97), Vector3(0.10, -1.0, -0.14)]
const REPOST := [Vector3(0.16, -0.38, -0.44), Vector3(-0.42, 0.62, -0.66), Vector3(0.75, -0.3, -0.7)]

var sac := 0.0                          # l'Aspire Z : combien de morts dans le bocal
const SAC := 8.0
var force_feu := false                  # essais
var _asp: AudioStreamPlayer
var _bip := 0.0
var _tire_t := 0.0
var P
var possede: Array = ["couteau"]
var arme := "couteau"
var en_main := false                    # l'arme de corps à corps est l'arme en main
var essence := 100.0
var coup = null                         # {arme, style, t, dur, lourd, fait, gel, rapide}
var _suite := 0
var _attente := false                   # coup demandé pendant le geste d'avant
var moteur := 0                         # tronçonneuse : 0 éteinte, 1 démarre, 2 tourne
var demarre_t := 0.0
var regime := 0.0                       # 0 ralenti, 1 à fond
var _coupe_t := 0.0
var _mord := 0.0                        # elle est dans la viande
var _tick_scie := 0.0
var _alerte := 0.0
var ramasses: Array = []                # {cle, arme, p, node, pris, cache}
var pris: Array = []
var bouts: Array = []                   # morceaux qui volent
var jets: Array = []                    # moignons qui giclent
var _res := {}
var _mats := {}
var _bones := {}
var _chair: StandardMaterial3D
var _os: StandardMaterial3D
var _sp: SphereMesh
var _cy: CylinderMesh
var sang := 0.0                         # l'arme est pleine de sang
var _ral: AudioStreamPlayer
var _fond: AudioStreamPlayer
var _via: AudioStreamPlayer
var serie: Array = []                   # heures des derniers morts au corps à corps
var dernier := ""                      # essais : le membre visé par le dernier coup
var journal := {}                       # essais : ce qui a été coupé

func build() -> void:
	P = G.player
	_chair = StandardMaterial3D.new()
	_chair.albedo_color = Color(0.2, 0.012, 0.01); _chair.roughness = 0.25; _chair.metallic_specular = 0.7
	_os = StandardMaterial3D.new(); _os.albedo_color = Color(0.72, 0.62, 0.5); _os.roughness = 0.5
	_sp = SphereMesh.new(); _sp.radius = 1.0; _sp.height = 2.0; _sp.radial_segments = 14; _sp.rings = 7
	_cy = CylinderMesh.new(); _cy.top_radius = 1.0; _cy.bottom_radius = 1.0; _cy.height = 1.0; _cy.radial_segments = 10; _cy.rings = 1
	_ral = _boucle("tronco_ralenti"); _fond = _boucle("tronco_fond"); _via = _boucle("tronco_coupe")
	_asp = _boucle("aspire_fond")
	for sp in G.fouille.spots:
		var id := String(sp.id)
		if LIEUX.has(id):
			var a: String = LIEUX[id]
			if a == "tronco":
				_poser(id, a, Vector3(sp.p.x, _dessus(sp) + 0.13, sp.p.z), sp.yaw, true)
			else:
				var at: Vector2 = G.caches._beside(sp.front, sp.yaw)
				_poser(id, a, Vector3(at.x, Rues.floor_y(at.x, at.y) + 0.04, at.y), randf() * TAU, false)
		if id in BIDONS:
			var b: Vector2 = G.caches._beside(sp.front, sp.yaw + PI)
			_poser(id, "bidon", Vector3(b.x, Rues.floor_y(b.x, b.y), b.y), randf() * TAU, false)
	var g := _poser("club_ratelier", "golf", Vector3(-186.2, Club.H + Relief.HAUT + 1.02, -81.11), 0.0, false)      # au râtelier du clubhouse
	g.node.rotation = Vector3(PI, PI / 2 + 0.2, 0.0)
	_liste()
	print("MELEE %d armes et bidons" % ramasses.size())

func _dessus(sp: Dictionary) -> float:
	return maxf(sp.p.y + 0.1, G.docs.top_at(sp.p.x, sp.p.z).y) if G.docs else sp.p.y + 0.1

func _boucle(n: String) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new(); a.bus = "Armes"; a.volume_db = -60.0
	var s = Sfx.pick(n)
	if s is AudioStreamOggVorbis: s.loop = true
	a.stream = s; add_child(a)
	return a

## Le modèle d'une arme (repère : main droite à l'origine).
func modele(a: String) -> Node3D:
	if a == "aspire": return Aspire.modele()
	var p := "res://assets/melee/%s.glb" % a
	if _lit_k == a and _lit != "": _fini()
	if not _res.has(a): _res[a] = load(p) if ResourceLoader.exists(p) else null
	if _res[a] == null: return null
	var n: Node3D = _res[a].instantiate()
	if a == "tronco": _chaine(n)
	return n

func _poser(cle: String, a: String, p: Vector3, yaw: float, cache: bool) -> Dictionary:
	var r := Node3D.new(); r.position = p; add_child(r)
	if a == "bidon":
		var id: String = Cat.first(["ph/metal_jerrycan", "ph/plastic_jerrycan", "rue/jerrican"])
		var o: Node3D = Cat.inst(id) if id != "" else null
		if o == null:
			var mi := MeshInstance3D.new(); mi.mesh = Bloc.box(Vector3(0.34, 0.44, 0.16), 0.03); mi.position.y = 0.22
			mi.material_override = Mat.detail(Color(0.5, 0.05, 0.03), 0.3, 0.45, 12.0); o = Node3D.new(); o.add_child(mi)
		r.add_child(o); r.rotation.y = yaw
	else:
		var m := modele(a)
		if m: r.add_child(m)
		# couchée à plat, le tranchant sur le côté
		r.basis = Basis(Vector3.UP, yaw) * (Basis(Vector3(0, 0, 1), PI / 2) if a in ["hache", "barre", "katana", "hachoir", "cle", "machette", "golf"] else Basis(Vector3(1, 0, 0), PI / 2 * (-1.0 if a == "tronco" else 1.0)))
	for g in r.find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).visibility_range_end = 45.0
	var e := {"cle": cle, "arme": a, "p": p, "node": r, "pris": false, "cache": cache}
	r.visible = not cache
	ramasses.append(e)
	return e

func reset() -> void:
	P = G.player
	possede = ["couteau"]; arme = "couteau"; en_main = false; essence = 100.0; coup = null; pris = []; sang = 0.0
	sac = 0.0; force_feu = false
	moteur = 0; regime = 0.0; serie.clear(); journal.clear()
	for e in ramasses: e.pris = false; e.cache = e.arme == "tronco"; e.node.visible = not e.cache
	for b in bouts: b.n.queue_free()
	bouts.clear(); jets.clear()

func state() -> Dictionary:
	return {"a": possede.duplicate(), "arme": arme, "main": en_main, "essence": essence, "pris": pris.duplicate()}

func restore(s) -> void:
	reset()
	if typeof(s) != TYPE_DICTIONARY: return
	for a in s.get("a", []):
		if ARMES.has(String(a)) and not String(a) in possede: possede.append(String(a))
	arme = String(s.get("arme", "couteau"))
	if not arme in possede: arme = "couteau"
	en_main = bool(s.get("main", false)); essence = float(s.get("essence", 100.0))
	for k in s.get("pris", []):
		pris.append(String(k))
		for e in ramasses:
			if e.cle + e.arme == String(k): e.pris = true; e.node.visible = false

# ------------------------------------------------------------------ trouver, prendre
## Le coffre vient d'être fouillé : ce qu'il cachait apparaît.
func on_search(id: String) -> void:
	for e in ramasses:
		if e.cle == id and e.cache and not e.pris:
			e.cache = false; e.node.visible = true
			Sfx.play3d("horror_metal", e.p, -8.0)

func interact() -> Variant:
	var best = null
	var bd := NEAR
	for e in ramasses:
		if e.pris or e.cache or absf(e.p.y - P.y) > 1.9: continue
		var d := Vector2(e.p.x - P.x, e.p.z - P.z).length()
		if d < bd: bd = d; best = e
	if best == null: return null
	var k: String = G.shop.key()
	if best.arme == "bidon":
		if not "tronco" in possede or essence > 95.0: return null
		return {"text": func(): return k + "  Faire le plein de la tronçonneuse", "use": prendre.bind(best)}
	return {"text": func(): return k + "  Prendre · " + ARMES[best.arme].nom, "use": prendre.bind(best)}

func prendre(e: Dictionary) -> void:
	e.pris = true; e.node.visible = false; pris.append(e.cle + e.arme)
	Sfx.play("pickup", -6.0)
	if e.arme == "bidon":
		essence = minf(100.0, essence + 60.0)
		G.say("ESSENCE · %d %%" % int(essence), Color("#e8d8a8"))
		return
	if e.arme == "tronco" and G.cine and not "tronco" in G.cine.vues and G.mode == "play":
		G.cine.jouer("tronco", donner.bind("tronco"))
	else: donner(e.arme)

func donner(a: String) -> void:
	if not a in possede: possede.append(a)
	possede.sort_custom(func(x, y): return ORDRE.find(x) < ORDRE.find(y))
	arme = a; en_main = true; coup = null; sang = 0.0
	P.reload = 0.0
	if a == "tronco": essence = maxf(essence, 100.0)
	if a == "aspire": G.say("TIR : ASPIRER  ·  VISER : TOUT RECRACHER", Color("#8fdcff"))
	G.say(String(ARMES[a].nom).to_upper(), Color("#ffd84a"))
	G.hud.toast_melee(a)
	if G.voix and not (a in ["tronco", "aspire"] and G.cine and a in G.cine.vues and DisplayServer.get_name() != "headless"):
		G.voix.cd.erase("scie_prise"); G.voix.repos = 0.0
		G.voix.dire({"tronco": "scie_prise", "aspire": "aspire_prise"}.get(a, "arme_trouvee"))

# ------------------------------------------------------------------ changer d'arme
## Vrai si le changement d'arme est réglé ici (weapons.swap_to_idx ne fait rien d'autre).
func changer(vers: int) -> bool:
	if coup != null and coup.t < coup.dur * 0.6: return true
	if vers == 2:                                        # touche 3 : la prendre, puis la suivante
		if en_main and possede.size() > 1: arme = possede[(possede.find(arme) + 1) % possede.size()]
		_prendre_en_main()
		return true
	if vers < 0:                                         # △, molette : les armes à feu puis celle-ci
		if en_main: _ranger(); return P.guns.size() < 2 or _au_premier()
		if P.cur == P.guns.size() - 1 and P.swap <= 0.0: _prendre_en_main(); return true
		return false
	if en_main:
		_ranger()
		return vers == P.cur or vers >= P.guns.size()
	return false

func _au_premier() -> bool:
	P.cur = 0
	return true

func _prendre_en_main() -> void:
	en_main = true; coup = null; P.reload = 0.0; P.swap = 0.0; P.ads = 0.0
	Sfx.play("swap", -8.0)
	if arme in ["tronco", "aspire"]: moteur = 0
	G.hud.toast_melee(arme)

func _ranger() -> void:
	en_main = false; coup = null; moteur = 0
	P.swap = 0.25; P.swap_to = -1
	Sfx.play("swap", -8.0)

func montree() -> bool: return en_main or coup != null

# ------------------------------------------------------------------ frapper
func frapper(lourd := false, rapide := false) -> void:
	if coup != null:
		if coup.t > coup.dur * 0.55: _attente = true
		return
	var a := arme
	if a in ["tronco", "aspire"]: a = "couteau"
	var A: Dictionary = ARMES[a]
	var st: Array = A.styles
	var s: String = st[_suite % st.size()]
	if a == "golf": s = "golf"
	elif lourd: s = "haut" if "haut" in st else st[0]
	_suite += 1
	var fatigue := 1.35 if P.winded else 1.0
	coup = {"arme": a, "style": s, "t": 0.0, "dur": float(A.duree) * (1.4 if lourd else 1.0) * fatigue, "lourd": lourd, "fait": false, "gel": 0.0, "rapide": rapide and not en_main}
	P.reload = 0.0
	if not G.t_on("god"):
		P.stamina = maxf(0.0, P.stamina - [0.03, 0.05, 0.08][int(A.poids)] * (1.8 if lourd else 1.0)); P.stam_wait = 0.5
		if P.stamina <= 0.0: P.winded = true
	G.noise(Vector3(P.x, P.y, P.z), 2.5, "pas")

## Chaque image de jeu. Rend vrai si l'arme à feu ne doit pas tirer.
func tick(dt: float, I) -> bool:
	_tick_bouts(dt)
	if coup != null:
		var c: Dictionary = coup
		if c.gel > 0.0: c.gel -= dt
		else: c.t += dt
		var inst: float = GESTES[c.style][-2][0] * c.dur
		var A: Dictionary = ARMES[c.arme]
		if not c.has("siffle") and c.t > inst - 0.13:
			c["siffle"] = true
			Sfx.play("elan_lourd" if int(A.poids) > 0 else "elan_leger", -9.0, 0.9 if c.lourd else 1.0)
		if not c.fait and c.t >= inst:
			c.fait = true; _porter(c)
		if c.t >= c.dur:
			coup = null
			if _attente: _attente = false; frapper(false, not en_main)
	P.knife = 0.0 if coup == null else maxf(0.02, coup.dur - coup.t)
	if not en_main or arme != "aspire": _souffle(dt, 0.0)
	if not en_main:
		_moteur(dt, false)
		return coup != null
	if arme == "tronco": _scier(dt, I); return true
	if arme == "aspire": _moteur(dt, false); _aspirer(dt, I); return true
	_moteur(dt, false)
	if P.swap <= 0.0:
		if I.fire_p or (I.fire and coup == null): frapper(I.ads)
	return true

## Le coup arrive : qui est devant, à quelle hauteur ?
func _devant(portee: float, arc: float) -> Array:
	var l := []
	var o: Vector3 = G.camera.global_position
	for zb in G.zombies:
		if not zb.active: continue
		var v := Vector2(zb.x - P.x, zb.z - P.z)
		var d := v.length()
		if d > portee + zb.body_r: continue
		var c: float = (v.x * P.fwd.x + v.y * P.fwd.z) / maxf(d, 0.01)
		if c < arc and d > 0.55: continue
		if d > 0.9 and not Grid.line_of_sight(o, Vector3(zb.x, zb.gy() + 1.2, zb.z)): continue
		l.append([d - c * 1.6, zb, d])
	l.sort_custom(func(a, b): return a[0] < b[0])
	return l

func _hauteur(zb, d: float) -> float:
	return clampf(G.camera.global_position.y + tan(P.pitch) * maxf(0.6, d), zb.gy() + 0.25, zb.head_pos().y + 0.1)

func _porter(c: Dictionary) -> void:
	var A: Dictionary = ARMES[c.arme]
	var l := _devant(A.portee, 0.5)
	var n := 0
	var cote: Vector3 = P.right * (-1.0 if c.style == "droite" else (1.0 if c.style == "gauche" else 0.0))
	for e in l:
		if n >= int(A.cibles) + (1 if c.lourd else 0): break
		var zb = e[1]
		var y := _hauteur(zb, e[2])
		var hy: float = zb.head_pos().y
		if n > 0: y = minf(y, hy - randf_range(0.0, 0.7))
		var tete: bool = not zb.headless and (y > hy - 0.24 * zb.scale_k or c.style == "golf")
		var pt: Vector3 = Vector3(zb.x, hy if tete else y, zb.z)
		pt += Vector3(P.x - zb.x, 0, P.z - zb.z).normalized() * zb.body_r * 0.7
		zb.part = "tete" if tete else _membre_a(zb, y, c.style)
		zb.coup_dir = (cote * 1.0 + P.fwd * 0.8 + Vector3.UP * (1.6 if c.style == "golf" else 0.35)).normalized()
		var dm: float = A.dmg * (1.6 if c.lourd else 1.0) * (1.6 if tete else 1.0) * (0.65 if P.winded else 1.0) * (1.0 if n == 0 else 0.75)
		if zb.boss: dm = minf(dm, 240.0)
		Sfx.play3d(A.son, pt, 2.0)
		if A.son in ["golf_ping", "poele_gong"]: Sfx.play3d("ecrase", pt, 0.0)
		if zb.special != "esprit": _eclabousse(pt, zb.coup_dir, 1.4 if A.sorte != "masse" else 1.0)
		var avant: bool = zb.dead
		if zb.part.begins_with("bras") and not zb.loin and zb.hp > dm and not zb.boss and randf() < float(A.coupe) * 0.45: couper(zb, zb.part, zb.coup_dir)
		G.weapons.damage_zombie(zb, dm, tete, String(A.sorte), pt)
		if zb.dead and not avant: _compte(c.arme, tete)
		n += 1
	if n > 0:
		c.gel = 0.05 + 0.025 * int(A.poids)             # l'arme s'arrête un instant dans la viande
		sang = minf(1.0, sang + 0.25)
		P.rumble(0.8, 0.5, 0.14)
		if not l.is_empty() and float(l[0][2]) > 1.5 and P.on_ground:        # un pas dans le coup
			P.vx += P.fwd.x * 2.4; P.vz += P.fwd.z * 2.4
		return
	var o: Vector3 = G.camera.global_position
	var f: Vector3 = -G.camera.global_transform.basis.z
	var t: float = Grid.ray_t(o, f, A.portee)
	if G.vitres.balle(o, o + f * t, f): c.gel = 0.05; P.rumble(0.4, 0.2, 0.08); return
	if t < A.portee - 0.05:
		var q := o + f * t
		Sfx.play3d("metal_mur", q, -5.0)
		for i in 9: G.fx.spark(q, -f * randf_range(1, 3) + Vector3(randf_range(-2, 2), randf_range(0, 2.5), randf_range(-2, 2)), randf_range(0.15, 0.4), 0.025, Color(1, 0.8, 0.4), Color(1, 0.3, 0.1), 9.0)
		c.gel = 0.05; P.rumble(0.4, 0.2, 0.08)
		G.noise(q, 9.0, "pas")
	elif G.voix and randf() < 0.2 and not G.zombies.is_empty(): G.voix.dire("rate")

func _membre_a(zb, y: float, style: String) -> String:
	var c := "g" if (style != "droite") == (randf() < 0.8) else "d"
	return ("jambe_" if y - zb.gy() < zb.H * 0.47 else "bras_") + c

func _compte(a: String, tete: bool) -> void:
	serie.append(G.time)
	while not serie.is_empty() and G.time - float(serie[0]) > 4.5: serie.pop_front()
	if not G.voix: return
	if serie.size() >= 3 and G.voix.dire("serie"): return
	var ev := "melee"
	var s: String = ARMES[a].sorte
	if ARMES[a].has("voix") and randf() < 0.5: ev = ARMES[a].voix
	elif s == "golf": ev = "golf"
	elif s == "scie": ev = "scie"
	elif s == "aspire": ev = "aspire"
	elif tete and s == "lame": ev = "decapite"
	elif s == "lame" and randf() < 0.5: ev = "membre"
	if not G.voix.dire(ev) and tete and G.equipe:
		var l: Array = G.equipe.proches()
		if not l.is_empty() and randf() < 0.35: G.voix.compagnon(String(l.pick_random()).capitalize(), "bravo")

# ------------------------------------------------------------------ la tronçonneuse
func _moteur(dt: float, on: bool) -> void:
	if not on: moteur = 0
	var tourne := moteur == 2
	regime = move_toward(regime, 0.0 if not tourne else regime, dt * 4.0)
	for x in [[_ral, 1.0 - regime, -13.0], [_fond, regime * (1.0 - _mord), -9.0], [_via, regime * _mord, -7.0]]:
		var a: AudioStreamPlayer = x[0]
		if a.stream == null: continue
		var k: float = float(x[1]) if tourne else 0.0
		if k > 0.02 and G.mode == "play":
			if not a.playing: a.play()
			a.volume_db = float(x[2]) + linear_to_db(maxf(k, 0.01))
		elif a.playing: a.stop()

func _scier(dt: float, I) -> void:
	if moteur == 0:
		if essence <= 0.0:
			if I.fire_p: Sfx.play("dry", -6.0); G.say("PLUS D'ESSENCE", Color("#ff8a5a")); if G.voix: G.voix.dire("scie_vide")
			_moteur(dt, false); return
		moteur = 1; demarre_t = 1.75
		Sfx.play("tronco_demarre", -5.0)
	if moteur == 1:
		demarre_t -= dt
		if demarre_t <= 0.0: moteur = 2; if G.voix: G.voix.dire("scie")
	var fond: bool = moteur == 2 and I.fire and not P.sprinting
	regime = move_toward(regime, 1.0 if fond else 0.0, dt * (5.0 if fond else 2.6))
	_mord = move_toward(_mord, 0.0, dt * 3.5)
	_moteur(dt, true)
	if moteur != 2: return
	if not G.t_on("god"): essence = maxf(0.0, essence - dt * (1.5 if fond else 0.12))
	if essence <= 0.0:
		moteur = 0
		if G.voix: G.voix.dire("scie_vide")
		return
	_alerte -= dt
	if _alerte <= 0.0:
		_alerte = 1.2; G.noise(Relief.p(P.x, 1.0, P.z), 30.0 if fond else 14.0, "tir")
	if regime < 0.55: return
	P.rumble(0.25, 0.1 + _mord * 0.7, 0.06)
	_tick_scie -= dt
	if _tick_scie > 0.0: return
	_tick_scie = 0.085
	var A: Dictionary = ARMES.tronco
	var n := 0
	for e in _devant(A.portee, 0.6):
		if n >= int(A.cibles): break
		n += 1
		var zb = e[1]
		var y := _hauteur(zb, e[2])
		var hy: float = zb.head_pos().y
		var tete: bool = not zb.headless and y > hy - 0.2 * zb.scale_k
		var vers := Vector3(P.x - zb.x, 0, P.z - zb.z).normalized()
		var pt: Vector3 = Vector3(zb.x, hy if tete else y, zb.z) + vers * zb.body_r * 0.6
		var h: float = (y - zb.gy()) / zb.H
		zb.part = "tete" if tete else ("jambe_" + ["g", "d"].pick_random() if h < 0.42 else ("buste" if h < 0.74 else "bras_" + ["g", "d"].pick_random()))
		zb.coup_dir = (P.right * -0.5 + Vector3.UP * 0.7 - vers * 0.4).normalized()
		_mord = 1.0; sang = 1.0
		# la chaîne arrache : la giclée remonte vers celui qui tient la scie
		for k in (0 if zb.special == "esprit" else 7):
			G.fx.GORE.emit(pt, vers * randf_range(0.5, 3.4) + P.right * randf_range(-1.8, 1.8) + Vector3.UP * randf_range(0.8, 4.2), randf_range(0.3, 0.7), randf_range(0.03, 0.085), 0.02,
				Color(0.34, 0.012, 0.008, 0.95), Color(0.14, 0.008, 0.006, 0.9), 9.8, 0.5)
		if randf() < 0.3: Sfx.play3d("tranche", pt, -8.0, randf_range(0.8, 1.2))
		if randf() < 0.22: G.fx.blood_pool(Vector3(zb.x + randf_range(-0.8, 0.8), zb.gy(), zb.z + randf_range(-0.8, 0.8)), randf_range(0.5, 1.1))
		zb.vx *= 0.1; zb.vz *= 0.1; zb.atk_t = -1.0
		if not zb.boss: zb.stag_t = maxf(zb.stag_t, 0.25); zb.stag_dur = maxf(zb.stag_dur, 0.5)
		if not zb.loin and not zb.boss and zb.hp < zb.max_hp * 0.6 and zb.part.begins_with("bras") and randf() < 0.3: couper(zb, zb.part, zb.coup_dir)
		var avant: bool = zb.dead
		G.weapons.damage_zombie(zb, A.dmg * (1.0 if not zb.boss else 0.6), tete, "scie", pt)
		if zb.dead and not avant: _compte("tronco", tete)

# ------------------------------------------------------------------ l'Aspire Z
var _reg := 0.0                         # le moteur de l'aspirateur, 0 à 1
func _souffle(dt: float, but: float) -> void:
	_reg = move_toward(_reg, but, dt * (3.2 if but > _reg else 1.9))
	if _asp.stream == null: return
	if _reg > 0.02 and G.mode == "play":
		if not _asp.playing: _asp.play()
		_asp.pitch_scale = 0.45 + 0.6 * _reg + 0.05 * _mord; _asp.volume_db = -7.0 + linear_to_db(maxf(_reg, 0.01))
	elif _asp.playing: _asp.stop()

## Le bout de l'embout, là où on le voit.
func _nez() -> Vector3:
	var c: Transform3D = G.camera.global_transform
	return c.origin - c.basis.z * 0.95 + c.basis.x * 0.07 - c.basis.y * 0.12

## Vers quel embout file un mort avalé : le mien, ou celui de l'autre joueur.
func embout(zb) -> Vector3:
	if G.reseau and G.reseau.ami_la() and zb.loin == (zb.tueur == ""):
		var A = G.reseau.ami
		return Vector3(A.x - sin(A.yaw) * 0.8, A.y + 1.25, A.z - cos(A.yaw) * 0.8)
	return _nez()

func _aspirer(dt: float, I) -> void:
	_mord = move_toward(_mord, 0.0, dt * 2.5)
	if I.ads and sac > 0.4: recracher(); return
	var feu: bool = (I.fire or force_feu) and P.swap <= 0.0 and not P.sprinting
	if feu and sac >= SAC:
		feu = false; _bip -= dt
		if _bip <= 0.0:
			_bip = 1.1; Sfx.play("aspire_plein", -4.0); G.say("BOCAL PLEIN  ·  VISER POUR TOUT RECRACHER", Color("#ff8a5a"))
			if G.voix: G.voix.dire("aspire_plein")
	if feu and _reg < 0.05: Sfx.play("aspire_demarre", -5.0)
	_souffle(dt, 1.0 if feu else 0.0)
	regime = _reg
	if _reg < 0.45: return
	P.rumble(0.15, 0.25 + _mord * 0.5, 0.06)
	_alerte -= dt
	if _alerte <= 0.0: _alerte = 1.2; G.noise(Relief.p(P.x, 1.0, P.z), 22.0, "tir")
	var nez := _nez()
	var f: Vector3 = -G.camera.global_transform.basis.z
	for k in 2:                                          # l'air qui file vers l'embout
		var q: Vector3 = nez + f * randf_range(1.2, 5.0) + Vector3(randf_range(-1, 1), randf_range(-0.7, 0.7), randf_range(-1, 1)) * 0.9
		G.fx.spark(q, (nez - q) * 3.4, 0.27, 0.010, Color(0.85, 0.9, 0.95, 0.35), Color(0.9, 0.95, 1.0, 0.0), 0.0)
	_tire_t -= dt
	var envoie := _tire_t <= 0.0
	if envoie: _tire_t = 0.09
	var A: Dictionary = ARMES.aspire
	for e in _devant(A.portee, 0.86):
		var zb = e[1]; var d: float = e[2]
		var vers := Vector2(P.x - zb.x, P.z - zb.z) / maxf(d, 0.01)
		if zb.dormant: zb.wake(0.0)
		elif zb.state == "erre": zb.spot()
		if zb.boss or zb.special == "esprit" and zb.chef:              # trop gros : il y laisse des morceaux
			_mord = maxf(_mord, 0.6)
			if d < 6.0 and envoie: G.weapons.damage_zombie(zb, 9.0 if zb.boss else 14.0, false, "scie" if zb.boss else "aspire", Vector3(zb.x, zb.gy() + zb.H * 0.6, zb.z))
			continue
		var lourd: float = 0.5 if zb.type == "brute" or zb.special == "gonfle" else 1.0
		var v: Vector2 = vers * (2.0 + 7.5 * (1.0 - d / (A.portee + 0.5))) * lourd * _reg
		if zb.loin: if envoie: G.reseau.tirer(zb, v)
		zb.tirer(v)
		if d > 1.75: continue
		zb.set_meta("happe", float(zb.get_meta("happe", 0.0)) + dt)
		_mord = 1.0; zb.atk_t = -1.0
		if zb.special != "esprit" and randf() < 0.5: G.fx.GORE.emit(Vector3(zb.x, zb.gy() + 1.2, zb.z), (nez - Vector3(zb.x, zb.gy() + 1.2, zb.z)) * 4.0, 0.25, 0.05, 0.01, Color(0.34, 0.012, 0.008, 0.95), Color(0.14, 0.008, 0.006, 0.9), 0.0, 0.5)
		if float(zb.get_meta("happe")) < (0.9 if lourd < 1.0 else 0.12): continue
		zb.set_meta("happe", -9.0)
		_happe(1.6 if lourd < 1.0 else 1.0)
		G.weapons.damage_zombie(zb, 1e6, false, "aspire", Vector3(zb.x, zb.gy() + 1.1, zb.z))
		if zb.dead: _compte("aspire", false)
	# les corps qui traînent y passent aussi
	for zb in G.zombies:
		if not zb.dead or zb.avale >= 0.0 or zb.special == "esprit" or zb.boss or zb.t < 0.6 or sac >= SAC: continue
		var w := Vector2(zb.x - P.x, zb.z - P.z)
		if w.length() < 2.6 and (w.x * P.fwd.x + w.y * P.fwd.z) / maxf(w.length(), 0.01) > 0.8 and absf(zb.position.y - P.y) < 1.5:
			zb.tueur = ""; zb.loin = false; zb.avaler(); _happe(0.35)
			break

func _happe(k: float) -> void:
	sac = minf(SAC, sac + k); sang = minf(1.0, sang + 0.2)
	Sfx.play("aspire_avale", 0.0, randf_range(0.92, 1.1)); P.rumble(0.8, 0.8, 0.22)
	if k >= 1.0 and randf() < 0.3: get_tree().create_timer(0.9).timeout.connect(func(): Sfx.play("aspire_rot", -3.0, randf_range(0.85, 1.1)))

## Tout ressort d'un coup, dans l'ordre inverse.
func recracher() -> void:
	var k := clampf(sac / SAC, 0.12, 1.0)
	var nez := _nez(); var f: Vector3 = -G.camera.global_transform.basis.z
	sac = 0.0; _reg = 0.0
	Sfx.play("aspire_crache", 0.0); P.rumble(1.0, 1.0, 0.35)
	P.vx -= f.x * 4.0 * k; P.vz -= f.z * 4.0 * k
	G.noise(Relief.p(P.x, 1.0, P.z), 40.0, "tir")
	for i in int(40 + 90 * k):
		var v: Vector3 = f * randf_range(5.0, 17.0) + Vector3(randf_range(-1, 1), randf_range(-0.6, 1.4), randf_range(-1, 1)) * 2.4
		if i % 3: G.fx.GORE.emit(nez, v, randf_range(0.4, 0.9), randf_range(0.04, 0.12), 0.02, Color(0.34, 0.012, 0.008, 0.95), Color(0.14, 0.008, 0.006, 0.9), 9.8, 0.4)
		else: G.fx.DEBRIS.emit(nez, v, randf_range(0.8, 1.5), randf_range(0.02, 0.06), 0.02, Color(0.75, 0.65, 0.52) if i % 2 else Color(0.5, 0.1, 0.07), Color(0.25, 0.03, 0.02), 9.8, 0.3)
	var mur: float = Grid.ray_t(nez, f, 9.0)
	for i in int(3 + 5 * k): G.fx.blood_pool(Relief.p(P.x, 0, P.z) + Vector3(f.x, 0, f.z).normalized() * randf_range(1.2, maxf(1.4, mur)) + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8)), randf_range(0.6, 1.5))
	var n := 0
	for e in _devant(5.0 + 4.0 * k, 0.72):
		var zb = e[1]
		zb.coup_dir = (f + Vector3.UP * 0.4).normalized()
		G.weapons.damage_zombie(zb, (900.0 if not zb.boss else 260.0) * k * (1.0 - float(e[2]) * 0.05) + 60.0, false, "masse", Vector3(zb.x, zb.gy() + 1.2, zb.z)); n += 1
	if G.voix and n > 0: G.voix.dire("aspire_crache")

# ------------------------------------------------------------------ couper
func _bone(zb, part: String) -> int:
	var k: String = zb.mkey + part
	if not _bones.has(k): _bones[k] = Poupee._find(zb.skel, OSN[part])
	return _bones[k]

## Détache un morceau : l'os disparaît, le morceau vole, le moignon gicle. Rend faux si ce n'est pas possible.
func couper(zb, part: String, dir: Vector3, force := 1.0) -> bool:
	if zb.skel == null or zb.special == "esprit": return false
	var b := _bone(zb, part)
	if b < 0 or zb.skel.get_bone_pose_scale(b).x < 0.5: return false
	var T: Transform3D = zb.skel.global_transform * zb.skel.get_bone_global_pose(b)
	if part == "buste": _moitie(zb, T, dir)
	else:
		var am := _mesh(zb.mkey, part)
		if am == null: return false
		var mi := MeshInstance3D.new()
		mi.mesh = am; mi.layers = 4
		var src: Array = am.get_meta("src")
		for s in am.get_surface_count(): mi.set_surface_override_material(s, _mat(zb, src[s]))
		var c := am.get_aabb().get_center()
		var n := Node3D.new(); add_child(n)
		n.global_position = T * c
		n.add_child(mi)
		mi.transform = Transform3D(T.basis, T.basis * -c)
		var ray := 0.105 if part == "tete" else (0.045 if part.begins_with("bras") else 0.06)
		_bout_chair(n, T.origin - n.global_position, ray * (0.62 if part == "tete" else 0.95))
		var v := dir * randf_range(3.2, 5.0) * force + Vector3(zb.vx, 0, zb.vz) * 0.5
		_lancer(n, v, ray * zb.scale_k, part != "tete", Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)))
	zb.skel.set_bone_pose_scale(b, Vector3.ONE * 0.001)
	if not b in zb.coupes: zb.coupes.append(b)
	_moignon(zb, b, part)
	Sfx.play3d("arrache", T.origin, 1.0)
	_eclabousse(T.origin, dir, 2.0)
	journal[part] = int(journal.get(part, 0)) + 1
	if G.reseau and G.reseau.has_method("membre") and not zb.dead: G.reseau.membre(zb, part, dir)
	return true

## Prêts à l'avance : les armes de corps à corps et les morceaux d'infectés se lisent un par un sur un fil à part, dès le
## menu ; ni le premier coup ni le premier membre coupé n'attendent le disque.
var _avance: Array = []
var _lit := ""
var _lit_k := ""
func avance() -> void:
	if _lit != "":
		if ResourceLoader.load_threaded_get_status(_lit) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		_fini()
	while not _avance.is_empty():
		var e: Array = _avance.pop_back()
		if _res.has(e[0]) or ResourceLoader.load_threaded_request(e[1]) != OK: continue
		_lit_k = e[0]; _lit = e[1]; return

func _fini() -> void:
	var r = ResourceLoader.load_threaded_get(_lit)
	if not _res.has(_lit_k): _res[_lit_k] = r
	_lit = ""

func _liste() -> void:
	for f in ResourceLoader.list_directory("res://assets/gore"):
		if f.ends_with(".res"): _avance.append([f.get_basename(), "res://assets/gore/" + f])
	for a in ARMES:
		var q := "res://assets/melee/%s.glb" % a
		if ResourceLoader.exists(q): _avance.append([a, q])

func _mesh(mkey: String, part: String) -> ArrayMesh:
	var k := mkey + "_" + part
	if _lit_k == k and _lit != "": _fini()
	if not _res.has(k):
		var p := "res://assets/gore/%s.res" % k
		_res[k] = load(p) if ResourceLoader.exists(p) else null
	return _res[k]

func _mat(zb, src: Array) -> Material:
	var k: String = "%s|%s|%d" % [zb.mkey, src[0], src[1]]
	if not _mats.has(k):
		_mats[k] = _chair
		for m in zb.model.find_children(String(src[0]), "MeshInstance3D", true, false):
			var mt = m.get_active_material(int(src[1]))
			if mt is BaseMaterial3D: mt = mt.duplicate(); mt.cull_mode = BaseMaterial3D.CULL_DISABLED
			if mt: _mats[k] = mt
	return _mats[k]

## Chair et os au bout coupé.
func _bout_chair(n: Node3D, at: Vector3, r: float) -> void:
	var a := MeshInstance3D.new(); a.mesh = _sp; a.material_override = _chair; a.layers = 4; n.add_child(a)
	a.position = at; a.scale = Vector3(r, r * 0.75, r)
	var d := at.normalized() if at.length() > 0.01 else Vector3.DOWN
	var o := MeshInstance3D.new(); o.mesh = _cy; o.material_override = _os; o.layers = 4; n.add_child(o)
	o.transform = Transform3D(Basis(Quaternion(Vector3.UP, d) if d.y > -0.999 else Quaternion(Vector3.RIGHT, PI)).scaled_local(Vector3(r * 0.3, r * 1.1, r * 0.3)), at + d * r * 0.6)

func _moignon(zb, b: int, part: String) -> void:
	var pb: int = zb.skel.get_bone_parent(b)
	if pb < 0: return
	var ba := BoneAttachment3D.new(); ba.bone_idx = pb
	zb.skel.add_child(ba)
	ba.transform = zb.skel.get_bone_global_pose(pb)
	var at: Vector3 = zb.skel.get_bone_pose_position(b)
	var u: float = maxf(1e-6, ba.global_transform.basis.get_scale().x)
	var n := Node3D.new(); ba.add_child(n)
	n.position = at; n.scale = Vector3.ONE / u * zb.scale_k
	var r: float = {"tete": 0.058, "buste": 0.13}.get(part, 0.045 if part.begins_with("bras") else 0.062)
	_bout_chair(n, Vector3.ZERO, r)
	jets.append({"n": n, "t": 0.0, "dur": 2.4 if part in ["tete", "buste"] else 1.5, "f": 0.0, "haut": part == "tete", "zb": zb})

## Coupé en deux : le haut du corps part d'un côté, les jambes restent.
func _moitie(zb, T: Transform3D, dir: Vector3) -> void:
	var cp: Node3D = zb.model.duplicate(0)
	for a in cp.find_children("*", "AnimationPlayer", true, false): a.free()
	var n := Node3D.new(); add_child(n)
	n.global_position = T.origin + Vector3.UP * 0.25
	n.add_child(cp)
	cp.global_transform = zb.model.global_transform
	var sk: Skeleton3D = cp.find_children("*", "Skeleton3D", true, false)[0]
	for a in sk.get_children():
		if a is BoneAttachment3D: a.free()
	for i in sk.get_bone_count():
		sk.set_bone_pose_position(i, zb.skel.get_bone_pose_position(i)); sk.set_bone_pose_rotation(i, zb.skel.get_bone_pose_rotation(i)); sk.set_bone_pose_scale(i, zb.skel.get_bone_pose_scale(i))
	for w in ["LeftUpLeg", "RightUpLeg"]:
		var j := Poupee._find(sk, w)
		if j >= 0: sk.set_bone_pose_scale(j, Vector3.ONE * 0.001)
	_bout_chair(n, Vector3(0, -0.28, 0), 0.12)
	_lancer(n, dir * 2.2 + Vector3(0, 1.0, 0), 0.17, true, Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))

func _lancer(n: Node3D, v: Vector3, r: float, couche: bool, w: Vector3) -> void:
	bouts.append({"n": n, "v": v, "w": w, "r": r, "t": 0.0, "b": 0, "couche": couche, "s": 0.0, "axe": _axe(n)})
	while bouts.size() > (12 if int(G.settings.quality) == 0 else 26):
		var b: Dictionary = bouts.pop_front(); b.n.queue_free()

func _axe(n: Node3D) -> Vector3:
	var g: MeshInstance3D = null
	for c in n.get_children():
		if c is MeshInstance3D and c.mesh is ArrayMesh: g = c
	if g == null: return Vector3.UP
	var s: Vector3 = g.mesh.get_aabb().size
	var a := Vector3.ZERO; a[s.max_axis_index()] = 1.0
	return (g.transform.basis * a).normalized()

## Giclée de sang dans le sens du coup, taches sur les murs et le sol.
func _eclabousse(p: Vector3, dir: Vector3, k: float) -> void:
	for i in int(26 * k):
		G.fx.GORE.emit(p, dir * randf_range(0.6, 5.0) + Vector3(randf_range(-1.4, 1.4), randf_range(-0.6, 2.4), randf_range(-1.4, 1.4)), randf_range(0.35, 0.95), randf_range(0.03, 0.09) , 0.02,
			Color(0.34, 0.012, 0.008, 0.95), Color(0.14, 0.008, 0.006, 0.9), 9.8, 0.5)
	for i in int(2 * k): G.fx.wall_splat(p, (dir + Vector3(randf_range(-0.4, 0.4), randf_range(-0.3, 0.2), randf_range(-0.4, 0.4))).normalized())
	G.fx.blood_pool(Vector3(p.x + dir.x * randf_range(0.3, 1.2), Rues.floor_y(p.x, p.z), p.z + dir.z * randf_range(0.3, 1.2)), randf_range(0.5, 1.0) * sqrt(k))

## Un zombie meurt (zombie.die) : la tête d'abord (avant la chute). Vrai si la tête est réglée ici.
func tete(zb) -> bool:
	var p: Vector3 = zb.head_pos()
	var d: Vector3 = zb.coup_dir
	if zb.arme in ["lame", "golf", "scie"]:
		if d.length() < 0.1: d = (zb.push_v.normalized() + Vector3.UP * 0.6).normalized()
		if couper(zb, "tete", d, 2.1 if zb.arme == "golf" else 1.0): return true
	# éclatée : morceaux d'os et de chair
	for i in 14:
		G.fx.DEBRIS.emit(p, Vector3(randf_range(-2.4, 2.4), randf_range(0.5, 4), randf_range(-2.4, 2.4)) + d * 2.0, randf_range(0.6, 1.3), randf_range(0.015, 0.045), 0.012,
			Color(0.5, 0.1, 0.07) if i % 3 else Color(0.75, 0.65, 0.52), Color(0.25, 0.03, 0.02), 9.8, 0.3)
	_eclabousse(p, d if d.length() > 0.1 else Vector3.UP, 1.5)
	zb.skel.set_bone_pose_scale(zb.bi.head, Vector3.ONE * 0.001)
	_moignon(zb, zb.bi.head, "tete")
	return true

## Après la chute lancée : un membre ou le corps en deux.
func membres(zb, head: bool) -> void:
	if zb.boss or zb.special == "gonfle": return
	var d: Vector3 = zb.coup_dir if zb.coup_dir.length() > 0.1 else Vector3.UP
	var part: String = zb.part
	dernier = part
	match zb.arme:
		"scie":
			if part == "" or part == "tete": part = "" if head else "buste"
			if part != "": couper(zb, part, d)
			if head and randf() < 0.4: couper(zb, ["bras_g", "bras_d"].pick_random(), d)
		"lame":
			if not head and randf() < 0.8 and part != "" and part != "tete": couper(zb, part, d)
		"golf", "masse":
			if not head and randf() < 0.12 and part != "" and part != "tete": couper(zb, part, d)

# ------------------------------------------------------------------ les morceaux
func _tick_bouts(dt: float) -> void:
	var i := 0
	while i < jets.size():
		var j: Dictionary = jets[i]
		j.t += dt
		if j.t > j.dur or not is_instance_valid(j.n): jets.remove_at(i); continue
		i += 1
		j.f -= dt
		if j.f > 0.0: continue
		j.f = 0.03
		# le cœur bat encore : la giclée va et vient
		var k: float = (1.0 - j.t / j.dur) * (0.55 + 0.45 * sin(j.t * 13.0))
		var p: Vector3 = j.n.global_position
		var u: Vector3 = Vector3.UP if j.haut else (j.n.global_transform.basis.y.normalized() * -0.5 + Vector3.UP * 0.4)
		for q in 3:
			G.fx.GORE.emit(p, u * randf_range(1.6, 3.8) * k + Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7)), randf_range(0.4, 0.8), randf_range(0.03, 0.06), 0.02,
				Color(0.36, 0.012, 0.008, 0.95), Color(0.14, 0.008, 0.006, 0.9), 9.8, 0.4)
		if randf() < 0.05: G.fx.blood_pool(Vector3(p.x, Rues.floor_y(p.x, p.z), p.z), randf_range(0.4, 0.9))
	i = 0
	while i < bouts.size():
		var b: Dictionary = bouts[i]
		b.t += dt
		if b.t > 50.0: b.n.queue_free(); bouts.remove_at(i); continue
		i += 1
		if b.b >= 6: continue
		var n: Node3D = b.n
		b.v.y -= 12.0 * dt
		var p: Vector3 = n.global_position + b.v * dt
		var q := Grid.collide(Vector2(p.x, p.z), b.r * 0.6)
		if p.y - Relief.sol(p.x, p.z) < 2.6 and absf(q.x - p.x) + absf(q.y - p.z) > 1e-4:
			if b.v.length() > 2.5: G.fx.wall_splat(n.global_position, b.v.normalized())
			b.v.x *= -0.35; b.v.z *= -0.35; p.x = q.x; p.z = q.y
		var fy: float = Rues.floor_y(p.x, p.z) + b.r
		if p.y < fy:
			p.y = fy
			if b.v.y < -1.2:
				Sfx.play3d("morceau", p, -4.0 - 3.0 * b.b)
				if b.b < 3: G.fx.blood_pool(Vector3(p.x, fy - b.r, p.z), randf_range(0.3, 0.7))
				b.v.y *= -0.32
			else: b.v.y = 0.0
			b.b += 0 if b.v.y > 0.6 else (1 if Vector2(b.v.x, b.v.z).length() < 0.15 else 0)
			var fr := exp(-(4.5 if b.couche else 1.6) * dt) * 0.99
			b.v.x *= fr; b.v.z *= fr
			b.w = Vector3(b.v.z, 0, -b.v.x) / maxf(b.r, 0.05) * (0.25 if b.couche else 1.0)        # il roule
			if b.couche:                                 # un bras, un buste : à plat
				var a: Vector3 = n.global_transform.basis.orthonormalized() * b.axe
				var h := Vector3(a.x, 0, a.z)
				if h.length() < 0.05: h = Vector3(b.v.x + 0.1, 0, b.v.z)
				var qa := Quaternion(a.normalized(), h.normalized())
				n.quaternion = (Quaternion().slerp(qa, minf(1.0, dt * 9.0)) * n.quaternion).normalized()
		n.global_position = p
		var wl: float = b.w.length()
		if wl > 0.01: n.quaternion = (Quaternion(b.w / wl, wl * dt) * n.quaternion).normalized()
		b.s -= dt
		if b.s <= 0.0 and b.t < 2.2 and b.v.length() > 0.8:
			b.s = 0.035
			G.fx.GORE.emit(p, b.v * 0.2 + Vector3(randf_range(-0.5, 0.5), randf_range(-0.2, 0.8), randf_range(-0.5, 0.5)), 0.6, randf_range(0.025, 0.05), 0.015, Color(0.34, 0.012, 0.008, 0.95), Color(0.14, 0.008, 0.006, 0.9), 9.8, 0.4)

# ------------------------------------------------------------------ ce qu'on voit (mains.gd)
## Place de l'arme maintenant : [main, direction de l'arme, direction du tranchant] dans le repère de la caméra.
func pose() -> Array:
	var a: String = coup.arme if coup != null else arme
	var A: Dictionary = ARMES[a]
	var r: Array = REPOSA if a == "aspire" else REPOST if a == "tronco" else (REPOSC if a == "couteau" else (REPOS2 if A.has("g2") else REPOS1))
	var p: Vector3 = r[0]; var B := _base(r[1], r[2])
	if coup != null:
		var K: Array = GESTES[coup.style]
		var x: float = coup.t / coup.dur
		var t0 := 0.0; var p0 := p; var b0 := B
		var fini := false
		for k in K.size():
			var e: Array = K[k]
			var bk := _base(e[2], e[3])
			if x < float(e[0]):
				var f: float = (x - t0) / (float(e[0]) - t0)
				f = G.smooth(f) if k == 0 else (f * f if k == K.size() - 2 else (1.0 - (1.0 - f) * (1.0 - f) if k == K.size() - 1 else f))
				return [p0.lerp(_place_geste(e, A.has("g2"), k), f), Basis(b0.get_rotation_quaternion().slerp(bk.get_rotation_quaternion(), f))]
			t0 = e[0]; p0 = _place_geste(e, A.has("g2"), k); b0 = bk
		var g := G.smooth((x - t0) / (1.0 - t0))
		return [p0.lerp(p, g), Basis(b0.get_rotation_quaternion().slerp(B.get_rotation_quaternion(), g))]
	var marche: float = clampf(Vector2(P.vx, P.vz).length() / 6.0, 0.0, 1.0)
	p += Vector3(sin(P.bob) * 0.012, -absf(cos(P.bob)) * 0.014, 0) * marche + Vector3(0, sin(G.time * 1.6) * 0.004, 0)
	if P.sprinting: p += Vector3(0.02, -0.05, 0.02)
	if a == "aspire":
		var h := 0.0022 * _reg + 0.006 * _mord
		p += Vector3(-0.02, 0.03, -0.05) * _reg + Vector3(randf_range(-h, h), randf_range(-h, h), randf_range(-h, h) + 0.02 * _mord * sin(G.time * 21.0))
	if a == "tronco":
		var s := G.time
		if moteur == 1:                                  # il tire sur le lanceur
			p += Vector3(0, -0.03 + 0.03 * sin(demarre_t * 10.0), 0.02 * sin(demarre_t * 10.0))
		p += Vector3(0.012, 0.055, -0.13) * regime + Vector3(sin(s * 4.1) * 0.03, sin(s * 5.3) * 0.02, sin(s * 3.1) * 0.03) * _mord
		var f2: float = (0.0012 + 0.003 * regime + 0.004 * _mord) if moteur == 2 else 0.0
		p += Vector3(randf_range(-f2, f2), randf_range(-f2, f2), randf_range(-f2, f2))
		B = B.rotated(Vector3.RIGHT, 0.10 * regime + sin(s * 4.7) * 0.09 * _mord).rotated(Vector3.UP, 0.10 * regime + sin(s * 3.3) * 0.12 * _mord)
	return [p, B]

## À deux mains, les bras restent plus bas et plus loin : ils ne passent jamais devant les yeux.
func _place_geste(e: Array, deux: bool, k: int) -> Vector3:
	var q: Vector3 = e[1]
	if deux and k == 0: q += Vector3(0.0, -0.07, -0.14); q.y = minf(q.y, -0.16)
	return q

static func _base(u: Vector3, e: Vector3) -> Basis:
	var y := u.normalized()
	var z := -(e - y * e.dot(y)).normalized()
	return Basis(y.cross(z), y, z)

## La chaîne : des maillons qui courent autour du guide.
func _chaine(n: Node3D) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Bloc.box(Vector3(0.009, 0.013, 0.008), 0.001); mm.instance_count = 46
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = "Chaine"
	mi.material_override = Mat.detail(Color(0.55, 0.56, 0.58), 0.95, 0.28, 30.0)
	n.add_child(mi)
	mi.set_script(preload("res://scripts/chaine.gd"))
