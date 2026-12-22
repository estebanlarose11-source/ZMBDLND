extends CanvasLayer
## Le ZMBD MENU (G.zmbd) : un panneau de triches comme dans les parties trafiquées d'autrefois. F1 (touche changeable) ou, à la
## manette, viser et cliquer le stick droit. Le jeu ne s'arrête pas : flèches ou croix pour bouger, Entrée ou ✕ pour
## choisir, Retour arrière ou ○ pour revenir ; gauche et droite changent une valeur.
## Le reste du jeu demande G.za("nom") (interrupteur) et G.zn("nom") (nombre, 1 = normal). Une partie où il a servi
## n'entre pas dans les records.

const LARG := 452.0
const LIGNE := 43.0
const VUES := 14                       # lignes montrées à la fois
const DEFAUT := {"vitesse": 1.0, "saut": 1.0, "gravite": 1.0, "zombies": 1.0, "temps": 1.0, "tete": 1.0, "taille": 1.0,
	"cadence": 1.0, "vision": 0.0, "degats": 1.0, "envol": 1.0}
const THEMES := [["Rouge sang", Color("#e01818")], ["Bleu électrique", Color("#1e90ff")], ["Vert toxique", Color("#4be01e")],
	["Violet", Color("#a63cff")], ["Or", Color("#ffb91e")], ["Rose", Color("#ff3c9e")], ["Arc-en-ciel", Color.WHITE]]
## Lieux : [nom, x, z, cap]. Une place libre est cherchée tout autour.
const LIEUX := [["Sas de départ", -4.0, 8.0, 0.0], ["Salle forte (établi)", 42.0, -65.0, 0.0], ["Laboratoire", 47.5, -30.0, 0.0], ["Le bourg", 28.0, 22.0, PI],
	["Maison de Valcourt", 68.0, 75.0, 0.0], ["Pharmacie", 9.0, 76.5, 0.0], ["Hôpital", 70.5, 114.6, 0.0], ["Commissariat", -11.5, 73.6, 0.0],
	["Camp médical", 18.0, 133.5, PI], ["Bowling", 167.0, 56.0, PI / 2], ["Bijouterie", 232.0, 108.0, 0.0], ["Horlogerie", 185.0, 72.0, 0.0],
	["Mini-golf", -169.0, -44.0, 0.0], ["Clubhouse", -178.0, -74.0, PI / 2], ["Maison Mercier", -180.0, 52.0, 0.0], ["Usine", 205.0, -48.0, 0.0],
	["Gare", 180.0, 152.0, 0.0], ["Poste militaire", 45.0, 238.0, PI]]

var ouvert := false
var on := {}
var val := DEFAUT.duplicate()
var pile: Array = [["accueil", 0]]
var garde = null                        # la place gardée : [x, y, z, cap]
var theme := 0
var gauche := false
var sans_chute := 0.0
var _k := 0.0                            # 0 = rentré, 1 = sorti
var _bar := 0.0                          # la barre glisse d'une ligne à l'autre
var _haut := 0.0
var _t := 0.0
var _rep := {}                           # touche tenue → temps avant de répéter
var _dit := ""                           # le message du bas
var _dit_t := 0.0
var _accueil_t := -1.0
var _p: Control
var _vis: ColorRect
var _vis_l: CanvasLayer
var _corps: Node3D
var _h: Humain
var _arme_vue := ""
var _place := Vector3.ZERO               # vol : la dernière place sûre
var _menu_prev := false

class Peintre extends Control:
	var m
	func _draw() -> void: m._peindre(self)

func _ready() -> void:
	layer = 24
	process_mode = Node.PROCESS_MODE_ALWAYS
	_p = Peintre.new(); _p.m = self
	_p.set_anchors_preset(Control.PRESET_FULL_RECT)
	_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_p)
	_vis_l = CanvasLayer.new(); _vis_l.layer = 2
	add_child(_vis_l)
	_vis = ColorRect.new(); _vis.set_anchors_preset(Control.PRESET_FULL_RECT); _vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = VISIONS
	_vis.material = m; _vis.visible = false
	_vis_l.add_child(_vis)
	theme = clampi(int(G.settings.get("zmbd_theme", 0)), 0, THEMES.size() - 1)
	gauche = bool(G.settings.get("zmbd_gauche", false))

func reset() -> void:
	on.clear(); val = DEFAUT.duplicate(); garde = null; sans_chute = 0.0
	ouvert = false; pile = [["accueil", 0]]
	_appliquer()

# ------------------------------------------------------------------ les pages
func _i(k: String, t: String, d := "", f := Callable()) -> Dictionary: return {"s": "inter", "k": k, "t": t, "d": d, "f": f}
func _c(k: String, t: String, noms: Array, vals: Array, d := "") -> Dictionary: return {"s": "choix", "k": k, "t": t, "n": noms, "v": vals, "d": d}
func _v(page: String, t: String, d := "") -> Dictionary: return {"s": "page", "p": page, "t": t, "d": d}
func _a(t: String, f: Callable, d := "") -> Dictionary: return {"s": "acte", "t": t, "f": f, "d": d}

const TITRES := {"accueil": "MENU PRINCIPAL", "joueur": "JOUEUR", "armes": "ARMES", "feu": "ARMES À FEU", "cac": "CORPS À CORPS", "tirs": "TIRS TRUQUÉS",
	"zombies": "ZOMBIES", "appel": "FAIRE APPARAÎTRE", "monde": "MONDE", "lieux": "TÉLÉPORTATION", "histoire": "HISTOIRE", "duo": "À DEUX", "theme": "STYLE DU MENU"}

func page(p: String) -> Array:
	var l: Array = []
	match p:
		"accueil":
			l = [_v("joueur", "Joueur", "God mode, vol libre, 3e personne…"), _v("armes", "Armes", "Tout l'arsenal, munitions, tirs truqués"),
				_v("zombies", "Zombies", "Geler, agrandir, faire danser, tout tuer"), _v("monde", "Monde", "Temps, gravité, visions"),
				_v("lieux", "Téléportation", "Aller n'importe où"), _v("histoire", "Histoire", "Sauter des étapes")]
			if G.reseau and G.reseau.ami_la(): l.append(_v("duo", "À deux", "Ton coéquipier"))
			l.append(_v("theme", "Style du menu", "Couleur et côté"))
			l.append(_a("Tout remettre à zéro", _zero, "Coupe toutes les triches"))
		"joueur":
			l = [_i("god", "God mode", "Plus rien ne te blesse"), _i("fantome", "Invisible", "Les zombies ne te voient plus"),
				_i("vol", "Vol libre", "Traverse les murs. Regarde où tu vas, Espace ou ✕ : monter"), _i("vue3", "Vue 3e personne", "Tu te vois de dos"),
				_i("souffle", "Endurance infinie", "Cours sans t'arrêter"),
				_c("vitesse", "Vitesse", ["Normale", "x1,5", "x2", "x3", "Fusée"], [1.0, 1.5, 2.0, 3.0, 5.0]),
				_c("saut", "Saut", ["Normal", "Haut", "Très haut", "Lune"], [1.0, 1.6, 2.4, 3.6], "Aucun mal en retombant"),
				_i("lampe", "Lampe éternelle", "La pile ne baisse plus"),
				_a("Me soigner", _soigner, "Vie, plaies, jambe, infection"), _a("Remplir les poches", _poches, "Trousses, piles, bouteilles"),
				_a("Fermer les yeux un instant", func(): G.director.calm(60.0), "Une minute sans arrivée de zombies")]
		"armes":
			l = [_v("feu", "Armes à feu"), _v("cac", "Corps à corps", "Tronçonneuse, Aspire Z, batte…"), _v("tirs", "Tirs truqués", "Explosifs, un coup = un mort"),
				_a("Tout l'arsenal", _arsenal, "Toutes les armes d'un coup"), _a("Remplir les munitions", _munitions),
				_i("infini", "Munitions infinies", "Ne recharge plus jamais")]
		"feu":
			for id in _armes(): l.append(_a(String(G.WEAPONS[id].name), _donner.bind(id)))
		"cac":
			for id in G.melee.ORDRE:
				if id != "couteau": l.append(_a(String(G.melee.ARMES[id].nom), _donner_cac.bind(id)))
		"tirs":
			l = [_i("tue", "Un coup = un mort"), _i("boum", "Balles explosives", "Attention aux vitres"), _i("auto", "Tout en automatique", "Reste appuyé"),
				_c("cadence", "Cadence de tir", ["Normale", "x2", "x4", "Folle"], [1.0, 2.0, 4.0, 8.0]),
				_i("laser", "Aucun recul", "Les balles vont tout droit"),
				_c("envol", "Corps projetés", ["Normal", "Loin", "Très loin", "Satellite"], [1.0, 3.0, 6.0, 12.0])]
		"zombies":
			l = [_v("appel", "Faire apparaître"), _a("Tous les tuer", _tuer), _a("Les amener devant moi", _amener),
				_c("zombies", "Leur vitesse", ["Gelés", "Au ralenti", "Normale", "Sous café", "Enragés"], [0.0, 0.35, 1.0, 1.7, 2.6]),
				_c("tete", "Leur tête", ["Normale", "Grosse", "Énorme", "Toute petite"], [1.0, 1.9, 3.0, 0.55]),
				_c("taille", "Leur taille", ["Normale", "Petits", "Minuscules", "Grands", "Géants"], [1.0, 0.65, 0.4, 1.35, 1.9]),
				_i("danse", "Ils dansent", "Boule à facettes non fournie"), _i("noz", "Aucun zombie", "Plus une seule arrivée")]
		"appel":
			l = [_a("Un zombie", _appel.bind("", 1)), _a("Dix zombies", _appel.bind("", 10)), _a("Un coureur", _appel.bind("coureur", 1)),
				_a("Un hurleur", _appel.bind("hurleur", 1)), _a("Un gonflé", _appel.bind("gonfle", 1)), _a("Un rampant", _appel.bind("rampant", 1)),
				_a("Une brute", _appel.bind("brute", 1)), _a("Un esprit", _appel.bind("esprit", 1), "Venu du grenier du bowling"),
				_a("Le Colosse", _appel.bind("colosse", 1), "Bonne chance")]
		"monde":
			l = [_c("temps", "Temps", ["Normal", "Ralenti", "Très lent", "Accéléré"], [1.0, 0.5, 0.25, 1.6]),
				_c("gravite", "Gravité", ["Terre", "Mars", "Lune", "Plomb"], [1.0, 0.5, 0.2, 2.2]),
				_c("vision", "Vision", ["Normale", "Plein jour", "Jumelles de nuit", "Chaleur", "Film muet", "Bande dessinée", "Mauvais café"], [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0]),
				_i("nu", "Cacher l'interface", "Pour de belles photos")]
		"lieux":
			l = [_a("Garder ma place", _garder, "Pour y revenir plus tard"), _a("Revenir à ma place", _revenir)]
			for e in LIEUX: l.append(_a(e[0], _aller.bind(e)))
			l.append(_a("Grenier du bowling", _grenier, "Chut…"))
		"histoire":
			l = [_a("Ouvrir toutes les portes", _histoire.bind("doors")), _a("Donner les pièces du plan", _histoire.bind("items")), _a("Rétablir le courant", _histoire.bind("power")),
				_a("Toutes les pièces de l'établi", _histoire.bind("pieces")), _a("Ouvrir la ville", _histoire.bind("turbine"), "L'histoire avance d'un coup"),
				_a("Vaccin prêt", _histoire.bind("vaccin")), _a("Combat du Colosse", _histoire.bind("colosse"), "Presque la fin du chapitre")]
		"duo":
			l = [_a("Rejoindre mon coéquipier", _rejoindre)]
		"theme":
			for i in THEMES.size(): l.append(_a(THEMES[i][0] + ("  ·" if i == theme else ""), _theme.bind(i)))
			l.append(_a("Menu à droite" if gauche else "Menu à gauche", _cote))
	return l

func _armes() -> Array:
	return G.WEAPONS.keys().filter(func(id): return not id in ["impulsion", "acide"])

# ------------------------------------------------------------------ les actes
func dire(t: String) -> void: _dit = t; _dit_t = 2.6

func _zero() -> void:
	var g = garde
	reset(); garde = g; ouvert = true
	for k in ["god", "noz", "see"]: G.main.set_cheat(k, false)
	dire("Tout est redevenu normal. Enfin, presque : il y a encore des zombies.")

func _soigner() -> void:
	var P = G.player
	P.hp = P.hp_max; P.stamina = 1.0; P.winded = false
	G.bless.reset(); dire("Comme neuf")

func _poches() -> void:
	G.player.meds = G.player.MEDS_MAX; G.player.battery = 100.0
	while G.player.jets.size() < 4: G.player.jets.append(["bouteille", "brique"].pick_random())
	dire("Poches pleines")

func _donner(id: String) -> void:
	var P = G.player
	G.melee.en_main = false
	for i in P.guns.size():
		if P.guns[i].id == id:
			P.guns[i] = _plein(id); P.cur = i; P.reload = 0.0; Sfx.play("swap", -6.0); dire(G.WEAPONS[id].name); return
	P.guns.append(_plein(id)); P.cur = P.guns.size() - 1; P.swap = 0.25; P.swap_to = -1; P.reload = 0.0
	if not id in G.guns_got: G.guns_got.append(id)
	_reserve(id); Sfx.play("swap", -6.0); dire(G.WEAPONS[id].name)

func _plein(id: String) -> Dictionary:
	var g: Dictionary = G.weapons.new_gun(id)
	if g.has("mags"): g.mags = [int(G.WEAPONS[id].mag), int(G.WEAPONS[id].mag), int(G.WEAPONS[id].mag)]
	return g

func _reserve(id: String) -> void:
	var c: String = G.weapons.cal(id)
	if c != "": G.player.ammo[c] = maxi(int(G.player.ammo.get(c, 0)), 60)

func _donner_cac(id: String) -> void:
	G.melee.donner(id); dire(G.melee.ARMES[id].nom)

func _arsenal() -> void:
	var P = G.player
	for id in _armes():
		if P.guns.filter(func(g): return g.id == id).is_empty(): P.guns.append(_plein(id))
		_reserve(id)
	for a in G.melee.ORDRE:
		if not a in G.melee.possede: G.melee.possede.append(a)
	G.melee.possede.sort_custom(func(x, y): return G.melee.ORDRE.find(x) < G.melee.ORDRE.find(y))
	G.melee.essence = 100.0
	Sfx.play("pickup", -4.0); dire("%d armes sur le dos. Et il court encore." % (P.guns.size() + G.melee.possede.size()))

func _munitions() -> void:
	for i in G.player.guns.size():
		var g: Dictionary = _plein(G.player.guns[i].id)
		G.player.guns[i] = g; _reserve(g.id)
	G.melee.essence = 100.0; Sfx.play("pickup", -6.0); dire("Le plein est fait")

func _tuer() -> void:
	var n := 0
	for zb in G.zombies.duplicate():
		if zb.dead: continue
		n += 1
		G.weapons.damage_zombie(zb, 1e7, randf() < 0.5, "boom", Vector3(zb.x, zb.gy() + 1.2, zb.z))
	dire("%d de moins" % n if n > 0 else "Il n'y a personne à tuer")

func _amener() -> void:
	var P = G.player; var n := 0
	for zb in G.zombies:
		if zb.dead or zb.loin: continue
		var a: float = P.yaw + (n % 7 - 3) * 0.22
		var d := 5.0 + 1.2 * floorf(n / 7.0)
		var q: Vector2 = Grid.collide(Vector2(P.x - sin(a) * d, P.z - cos(a) * d), 0.3)
		zb.x = q.x; zb.z = q.y; zb.vx = 0.0; zb.vz = 0.0; zb.dormant = false
		if zb.state == "erre": zb.spot()
		n += 1
	dire("Livraison : %d" % n if n > 0 else "Aucun zombie dans le coin")

func _appel(quoi: String, n: int) -> void:
	var P = G.player
	if G.zombies.size() + n > 60: dire("Il y en a déjà bien assez"); return
	if quoi == "colosse" and G.reseau.ami_la(): dire("Le Colosse ne vient qu'en solo"); return
	for i in n:
		var a: float = P.yaw + (i - (n - 1) * 0.5) * 0.17
		var q: Vector2 = Grid.collide(Vector2(P.x - sin(a) * 7.0, P.z - cos(a) * 7.0), 0.35)
		var st := {"kind": "walk", "speed": randf_range(1.1, 1.5), "hp": 200.0, "level": 3.0}
		match quoi:
			"coureur": st.kind = "run"; st.speed = 3.7
			"brute": st.type = "brute"
			"hurleur", "gonfle", "rampant": st.special = quoi; st.type = G.speciaux.MODEL[quoi]; st.kind = "jog" if quoi == "hurleur" else "walk"
			"esprit":
				if G.esprits: G.esprits.appeler(q, "ame"); continue
			"colosse": st = {"kind": "walk", "speed": 1.25, "hp": 9000.0, "level": 5.0, "type": "brute", "boss": true}
		var zb = G.director.spawn(q.x, q.y, st)
		if quoi == "colosse": G.campagne.boss = zb
	dire("Il ne fallait pas" if quoi == "colosse" else "Servi")

func _garder() -> void:
	garde = [G.player.x, G.player.y, G.player.z, G.player.yaw]; dire("Place gardée")

func _revenir() -> void:
	if garde == null: dire("Aucune place gardée"); return
	var P = G.player
	P.x = garde[0]; P.y = garde[1]; P.z = garde[2]; P.yaw = garde[3]; _arrive()

func _arrive() -> void:
	var P = G.player
	P.vx = 0.0; P.vy = 0.0; P.vz = 0.0; P.pitch = 0.0
	P.y = maxf(P.y, Rues.floor_y(P.x, P.z)); P.eye_y = P.y
	_place = Vector3(P.x, P.y, P.z)
	Grid.flow_now(P.x, P.z); sans_chute = 2.0
	if G.reseau: G.reseau.set("_t_moi", 0.0)
	Sfx.play("tick", -4.0, 0.6)

func _aller(e: Array) -> void:
	if e[2] > 18.0 or absf(e[1]) > 90.0: _ville()
	var P = G.player
	P.x = e[1]; P.z = e[2]; P.yaw = e[3]; P.y = 0.0
	var q := libre(Vector2(P.x, P.z))
	P.x = q.x; P.z = q.y; _arrive()
	dire(e[0])

func _grenier() -> void:
	if G.bowling == null: return
	_ville()
	var P = G.player; var p: Vector3 = G.bowling.GRENIER_IN
	P.x = p.x; P.y = p.y; P.z = p.z; P.yaw = -PI / 2; G.bowling.ouvrir_passage(); _arrive(); dire("Tu sens ce courant d'air ?")

## Aller en ville : le portail et le courant suivent, sinon l'histoire se perd.
func _ville() -> void:
	if G.act2.city_seen: return
	G.quest.power_now(); G.main._open_doors(); G.act2.done_now()
	if G.radio: G.radio.skip()

func _histoire(id: String) -> void:
	G.main.demo_do(id)
	if G.radio: G.radio.skip()
	dire("C'est fait")

func _rejoindre() -> void:
	var a = G.reseau.ami
	var P = G.player
	var q := libre(Vector2(a.x, a.z) + Vector2(1.0, 0.0))
	P.x = q.x; P.z = q.y; P.y = a.y; _arrive(); dire("Me voilà")

func _theme(i: int) -> void:
	theme = i; G.settings.zmbd_theme = i; G.save_settings()

func _cote() -> void:
	gauche = not gauche; G.settings.zmbd_gauche = gauche; G.save_settings()

## La place libre la plus proche (on ne finit jamais dans un mur).
func libre(p: Vector2) -> Vector2:
	var q := Grid.collide(p, 0.36)
	if q.distance_to(p) < 0.01 and Grid.walkable(Grid.cell_at(p.x, p.y)): return p
	for r in range(1, 40):
		for i in r * 6:
			var a := i * TAU / (r * 6)
			var o := p + Vector2(cos(a), sin(a)) * r * 0.5
			var c := Grid.cell_at(o.x, o.y)
			if c >= 0 and Grid.walkable(c) and Grid.zone_of[c] != "" and Grid.collide(o, 0.36).distance_to(o) < 0.01: return o
	return q

# ------------------------------------------------------------------ interrupteurs
func a(k: String) -> bool: return bool(on.get(k, false))
func n(k: String) -> float: return float(val.get(k, 1.0))

func etat(k: String) -> bool: return G.t_on(k) if k in ["god", "noz", "see"] else a(k)

func basculer(k: String) -> void:
	var v := not etat(k)
	if k in ["god", "noz", "see"]: G.main.set_cheat(k, v)
	else: on[k] = v
	G.cheated = true
	if k == "vol":
		if v: _place = Vector3(G.player.x, G.player.y, G.player.z)
		else:
			var q := libre(Vector2(G.player.x, G.player.z))
			G.player.x = q.x; G.player.z = q.y; sans_chute = 4.0
	elif k == "fantome" and v:
		for zb in G.zombies: _perdu(zb)
	_appliquer()

## Invisible : ceux qui te chassaient ne savent plus où tu es.
func _perdu(zb) -> void:
	if zb.dead or zb.loin or zb.boss or zb.special != "" or zb.state in ["rise", "erre", "dead"] or zb.dormant: return
	zb.state = "erre"; zb.erre_home = Vector2(zb.x, zb.z); zb.erre_to = zb.erre_home; zb.erre_wait = randf_range(0.0, 2.0); zb.erre_pose = ""; zb.alert_t = 0.0
	zb.atk_t = -1.0

func regler(e: Dictionary, s: int) -> void:
	var i: int = _rang(e)
	val[e.k] = float(e.v[posmod(i + s, e.v.size())])
	if e.k == "temps" and G.reseau.ami_la(): val.temps = 1.0; dire("Le temps ne se plie pas à deux")
	G.cheated = true
	_appliquer()

func _rang(e: Dictionary) -> int:
	for i in e.v.size():
		if is_equal_approx(float(e.v[i]), n(e.k)): return i
	return 0

func _appliquer() -> void:
	Engine.time_scale = n("temps")
	var v := int(n("vision")) if val.vision > 0.0 else 0
	if _vis:
		_vis.visible = v > 0
		_vis.material.set_shader_parameter("mode", v)
	for zb in G.zombies: mesurer(zb)
	if not a("vue3"): _ranger_corps()

## Leur taille (aussi à l'arrivée d'un zombie : director.gd).
func mesurer(zb) -> void:
	if zb.dead: return
	var k: float = n("taille") / float(zb.get_meta("zmbd", 1.0))
	if absf(k - 1.0) < 0.001: return
	zb.set_meta("zmbd", n("taille"))
	zb.scale_k *= k; zb.H *= k; zb.body_r *= k; zb.body_h *= k; zb.scale *= k

## Un zombie danse au lieu de chasser (main.gd). Vrai : il a fait sa danse.
func danser(zb, dt: float) -> bool:
	var disque: bool = G.bowling != null and G.bowling.disque > 0.0 and Bowling.dans(zb.x, zb.z)      # le jukebox du Cosmos
	if not (a("danse") or disque) or zb.dead or zb.state == "rise" or zb.doll != null or zb.anim == null: return false
	zb.t += dt; zb.vx = 0.0; zb.vz = 0.0
	var b: float = _t * TAU * 1.05 + zb.x * 0.7
	zb.yaw += dt * (2.6 if sin(_t * 0.7 + zb.z) > 0.0 else -2.6)
	if zb.atk_t < 0.0 and sin(b * 0.5) > 0.96: zb.atk_t = 0.0; zb.atk_dur = zb.atk_len; zb.atk_var = "attack2" if zb.anim.lengths.has("attack2") and randf() < 0.5 else "attack"
	if zb.atk_t >= 0.0:
		zb.atk_t += dt
		if zb.atk_t > zb.atk_dur: zb.atk_t = -1.0
	zb.position = Vector3(zb.x, zb.gy() + absf(sin(b)) * 0.16, zb.z)
	zb.animate(dt, 0.0, false)
	zb.tilt.rotation.z = sin(b) * 0.24
	return true

## Un zombie vient de mourir : il part plus loin que prévu.
func envoler(zb) -> void:
	var k := n("envol")
	if k <= 1.0 or zb.doll == null: return
	var d := Vector3(zb.x - G.player.x, 0.0, zb.z - G.player.z).normalized()
	zb.doll.impulse((d * 1.6 + Vector3.UP * 1.3) * k)

# ------------------------------------------------------------------ chaque image (main.gd, juste après les commandes)
func _tenue(nom: String, dt: float, tenu: bool) -> bool:
	if not tenu: _rep.erase(nom); return false
	if not _rep.has(nom): _rep[nom] = 0.32; return true
	_rep[nom] -= dt
	if _rep[nom] <= 0.0: _rep[nom] = 0.075; return true
	return false

func commandes(I, raw: float) -> void:
	var dt := raw / maxf(0.05, Engine.time_scale)
	_t += dt; _dit_t -= dt
	if _accueil_t >= 0.0: _accueil_t += dt
	var pad: int = I._pad
	var jb := func(b: int) -> bool: return pad >= 0 and Input.is_joy_button_pressed(pad, b)
	var combo: bool = I.ads and jb.call(JOY_BUTTON_RIGHT_STICK)
	var veut: bool = I._ke(G.key_of("menu")) or (combo and not _menu_prev)
	_menu_prev = combo
	if combo: I.knife_p = false
	if G.mode == "play" and veut:
		ouvert = not ouvert
		Sfx.play("zmbd_ouvre" if ouvert else "zmbd_ferme", -8.0)
		if ouvert and _accueil_t < 0.0: _accueil_t = 0.0
	if ouvert and G.mode != "play": ouvert = false
	if ouvert: _naviguer(I, dt, jb)
	_k = move_toward(_k, 1.0 if ouvert else 0.0, dt * 5.5)
	_p.visible = (_k > 0.001 or (_accueil_t >= 0.0 and _accueil_t < 5.0)) and G.mode == "play"
	if _p.visible: _p.queue_redraw()
	if G.mode == "play": _effets(dt)
	var pause: bool = G.mode in ["cine", "fin", "title", "over"]
	Engine.time_scale = 1.0 if pause or G.reseau.ami_la() else n("temps")
	_vis_l.visible = not pause
	if G.mode == "play": G.hud.hud.visible = not a("nu")

func _naviguer(I, dt: float, jb: Callable) -> void:
	var P = G.player
	var l := page(pile[-1][0])
	var i: int = clampi(pile[-1][1], 0, l.size() - 1)
	var hb: int = int(_tenue("bas", dt, I._k(KEY_DOWN) or jb.call(JOY_BUTTON_DPAD_DOWN))) - int(_tenue("haut", dt, I._k(KEY_UP) or jb.call(JOY_BUTTON_DPAD_UP)))
	var gd: int = int(_tenue("droite", dt, I._k(KEY_RIGHT) or jb.call(JOY_BUTTON_DPAD_RIGHT))) - int(_tenue("gauche", dt, I._k(KEY_LEFT) or jb.call(JOY_BUTTON_DPAD_LEFT)))
	if hb != 0:
		i = posmod(i + hb, l.size()); pile[-1][1] = i; Sfx.play("zmbd_ligne", -14.0)
	var e: Dictionary = l[i]
	if gd != 0 and e.s == "choix": regler(e, gd); Sfx.play("zmbd_choix", -10.0)
	var ok := _tenue("ok", 0.0, I._k(KEY_ENTER) or I._k(KEY_KP_ENTER) or jb.call(JOY_BUTTON_A))
	var non := _tenue("non", 0.0, I._k(KEY_BACKSPACE) or jb.call(JOY_BUTTON_B))
	if ok: choisir(e)
	elif non:
		if pile.size() > 1: pile.pop_back(); _bar = pile[-1][1]; Sfx.play("zmbd_retour", -10.0)
		else: ouvert = false; Sfx.play("zmbd_ferme", -8.0)
	# ce que le menu prend ne sert plus au jeu
	if jb.call(JOY_BUTTON_A) or _rep.has("ok"): I.jump_p = I.jump_p and I.dev != "pad"
	I.knife_p = I.knife_p and I.dev != "pad"
	if I.dev == "pad": I.heal_p = false; I.torch_p = false; I.shake_p = false; I.melee_p = false
	for k in [[KEY_UP, "avancer", 1], [KEY_DOWN, "reculer", 1], [KEY_LEFT, "gauche", 0], [KEY_RIGHT, "droite", 0]]:
		if I._k(k[0]):
			I.mx = (1.0 if I._k(G.key_of("droite")) else 0.0) - (1.0 if I._k(G.key_of("gauche")) else 0.0)
			I.mz = (1.0 if I._k(G.key_of("avancer")) else 0.0) - (1.0 if I._k(G.key_of("reculer")) else 0.0)
	if P == null: return

func choisir(e: Dictionary) -> void:
	match e.s:
		"page": pile.append([e.p, 0]); _bar = 0.0; _haut = 0.0; Sfx.play("zmbd_choix", -10.0)
		"inter":
			basculer(e.k)
			Sfx.play("zmbd_oui" if etat(e.k) else "zmbd_non", -8.0)
			if e.f.is_valid(): e.f.call()
		"choix": regler(e, 1); Sfx.play("zmbd_choix", -10.0)
		"acte":
			G.cheated = true
			Sfx.play("zmbd_oui", -9.0)
			e.f.call()

func _effets(dt: float) -> void:
	var P = G.player
	sans_chute = maxf(0.0, sans_chute - dt)
	if a("souffle"): P.stamina = 1.0; P.winded = false
	if a("lampe"): P.battery = 100.0
	if a("infini"):
		for g in P.guns:
			g.mag = G.weapons.cap(g); g.jam = false
			if g.has("wear"): g.wear = 0.0
		G.melee.essence = 100.0
	if a("vue3"): _dos(dt)

## Ne se fait pas mal en tombant (blessures.gd).
func amorti() -> bool: return a("vol") or n("saut") > 1.0 or n("gravite") < 1.0 or sans_chute > 0.0

# ------------------------------------------------------------------ la vue de dos
func _ranger_corps() -> void:
	if _corps == null: return
	_corps.queue_free(); _corps = null; _h = null; _arme_vue = ""
	if G.weapons.vm_root and G.mode == "play": G.weapons.vm_root.visible = true

func _dos(dt: float) -> void:
	var P = G.player
	if G.reseau.terre: _ranger_corps(); return
	if _corps == null:
		_corps = Node3D.new(); G.main.add_child(_corps)
		if Humain.existe("julien"):
			_h = Humain.creer("julien"); _corps.add_child(_h)
			for g in _h.find_children("*", "GeometryInstance3D", true, false): g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	G.weapons.vm_root.visible = false
	if _h == null: return
	_corps.position = Vector3(P.x, P.y, P.z)
	var dir := Vector3(-sin(P.yaw) * cos(P.pitch), sin(P.pitch), -cos(P.yaw) * cos(P.pitch))
	_h.rotation.y = lerp_angle(_h.rotation.y, P.yaw + PI, minf(1.0, dt * 14.0))
	var v := Vector2(P.vx, P.vz).length()
	if v > 0.3 and P.on_ground: _h.marcher(v)
	else: _h.jouer("repos", 0.25)
	var o := Vector3(P.x, P.y + 1.42, P.z)
	_h.vise = o + dir * 8.0; _h.regarde = o + dir * 6.0; _h.humeur = "dur"
	var M = G.melee
	var cac: String = (M.coup.arme if M.coup != null else M.arme) if M.montree() else ""
	var w: String = "+" + cac if cac != "" else String(P.gun().id)
	if w != _arme_vue:
		_arme_vue = w
		if _h.arme: _h.arme.queue_free(); _h.arme = null
		if cac != "": _h.armer_melee(cac)
		else: _h.armer(w)
	_h.lame = null
	if cac != "":
		var av := Vector3(dir.x, 0.0, dir.z).normalized(); var cote := av.cross(Vector3.UP); var k := 0.0
		if M.coup != null: k = sin(clampf(M.coup.t / M.coup.dur, 0.0, 1.0) * PI)
		_h.vise = o + (av + Vector3.UP * lerpf(0.05, -0.45, k) + cote * lerpf(0.45, -0.35, k)) * 8.0
		_h.lame = (Vector3.UP + av * -0.35 + cote * 0.3).lerp(av + Vector3.DOWN * 0.45 - cote * 0.5, k)

## La caméra recule derrière l'épaule, sans passer dans un mur (player.gd, à la fin de update_camera).
func reculer(cam: Camera3D) -> void:
	if not a("vue3") or _corps == null or G.mode != "play": return
	var o := cam.position
	var B := cam.global_transform.basis
	var kv: float = 1.0 - 0.45 * G.player.ads
	var d := B.z * 2.3 * kv + B.x * 0.62 + Vector3.UP * 0.12
	var L := d.length()
	var t := Grid.ray_t(o, d / L, L + 0.25)
	cam.position = o + d / L * maxf(0.0, minf(L, t - 0.25))
	_corps.visible = cam.position.distance_to(o) > 0.75

# ------------------------------------------------------------------ le dessin
func teinte() -> Color:
	return Color.from_hsv(fposmod(_t * 0.12, 1.0), 0.85, 1.0) if theme == THEMES.size() - 1 else THEMES[theme][1]

func _peindre(c: Control) -> void:
	var T := c.size
	var C := teinte()
	var bebas := Paint.font("bebas"); var gras := Paint.font("inter_b"); var fin := Paint.font("inter_s")
	if _accueil_t >= 0.0 and _accueil_t < 5.0:                            # la toute première fois : la phrase qui se tape au clavier
		var txt := "BIENVENUE DANS LE ZMBD MENU"
		var s := txt.substr(0, int(_accueil_t * 22.0)) + ("_" if fposmod(_accueil_t, 0.5) < 0.25 else "")
		var al := clampf(5.0 - _accueil_t, 0.0, 1.0)
		var w := bebas.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x
		var at := Vector2((T.x - w) * 0.5, T.y * 0.24)
		c.draw_string_outline(bebas, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 58, 14, Color(C.r, C.g, C.b, 0.35 * al))
		c.draw_string(bebas, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 58, Color(1, 1, 1, al))
	if _k <= 0.001: return
	var e := G.smooth(_k)
	var x0 := (90.0 - (1.0 - e) * (LARG + 120.0)) if gauche else (T.x - LARG - 90.0 + (1.0 - e) * (LARG + 120.0))
	var fond := Rect2(x0, -4.0, LARG, T.y + 8.0)
	c.draw_rect(fond, Color(0.012, 0.012, 0.016, 0.94))      # le compteur de balles ne se lit plus au travers
	# un reflet qui descend le long du panneau, et les deux barres de couleur
	var ry := fposmod(_t * 160.0, T.y + 300.0) - 150.0
	var c0 := Color(C.r, C.g, C.b, 0.0); var c1 := Color(C.r, C.g, C.b, 0.07)
	for s in [0.0, 1.0]: c.draw_polygon(PackedVector2Array([Vector2(x0, ry + 72.0 * s), Vector2(x0 + LARG, ry + 72.0 * s), Vector2(x0 + LARG, ry + 72.0 * s + 72.0), Vector2(x0, ry + 72.0 * s + 72.0)]), PackedColorArray([c0, c0, c1, c1] if s == 0.0 else [c1, c1, c0, c0]))
	for s in [x0 - 4.0, x0 + LARG]:
		c.draw_rect(Rect2(s, 0, 4.0, T.y), C)
		c.draw_rect(Rect2(s - 5.0, 0, 14.0, T.y), Color(C.r, C.g, C.b, 0.13))
	# le titre
	var g := 0.5 + 0.5 * sin(_t * 3.2)
	c.draw_rect(Rect2(x0, 0, LARG, 150.0), Color(C.r * 0.35, C.g * 0.35, C.b * 0.35, 0.75))
	c.draw_rect(Rect2(x0, 146.0, LARG, 4.0), C)
	_centre(c, bebas, "ZMBD MENU", x0, 98.0, 92, Color.WHITE, C, 10 + int(g * 8.0))
	_centre(c, gras, "T H E   L A S T   B R E A T H", x0, 130.0, 14, Color(1, 1, 1, 0.75), Color.BLACK, 3)
	_centre(c, bebas, TITRES.get(pile[-1][0], ""), x0, 192.0, 36, C.lightened(0.25), Color.BLACK, 6)
	# les lignes : la barre glisse
	var l := page(pile[-1][0])
	var sel: int = clampi(pile[-1][1], 0, l.size() - 1)
	_bar = G.damp(_bar, float(sel), 22.0, 0.016)
	_haut = G.damp(_haut, clampf(sel - VUES * 0.5, 0.0, maxf(0.0, l.size() - VUES)), 16.0, 0.016)
	var y0 := 214.0
	var by := y0 + (_bar - _haut) * LIGNE
	var cg := Color(C.r, C.g, C.b, 0.85); var cd := Color(C.r, C.g, C.b, 0.30)      # un seul dégradé, sans rayures
	c.draw_polygon(PackedVector2Array([Vector2(x0, by), Vector2(x0 + LARG, by), Vector2(x0 + LARG, by + LIGNE - 4.0), Vector2(x0, by + LIGNE - 4.0)]), PackedColorArray([cg, cd, cd, cg]))
	c.draw_rect(Rect2(x0, by, LARG, 1.5), Color(1, 1, 1, 0.55)); c.draw_rect(Rect2(x0, by + LIGNE - 5.5, LARG, 1.5), Color(1, 1, 1, 0.25))
	for i in l.size():
		var y := y0 + (i - _haut) * LIGNE
		if y < y0 - 8.0 or y > y0 + VUES * LIGNE - LIGNE * 0.5: continue
		var it: Dictionary = l[i]
		var on_l := i == sel
		var ts := 25 if on_l else 22
		var col := Color.WHITE if on_l else Color(0.82, 0.82, 0.84, 0.92)
		var ty := y + LIGNE * 0.5 + ts * 0.33 - 2.0
		c.draw_string_outline(gras if on_l else fin, Vector2(x0 + 26.0, ty), it.t, HORIZONTAL_ALIGNMENT_LEFT, LARG - 40.0, ts, 5, Color(0, 0, 0, 0.8))
		c.draw_string(gras if on_l else fin, Vector2(x0 + 26.0, ty), it.t, HORIZONTAL_ALIGNMENT_LEFT, LARG - 40.0, ts, col)
		var d := ""; var dc := Color.WHITE
		match it.s:
			"page": d = "»"
			"inter":
				var v := etat(it.k); d = "OUI" if v else "NON"; dc = Color("#5cff5c") if v else Color("#ff5a4a")
			"choix":
				var r := _rang(it); d = ("‹ %s ›" % it.n[r]) if on_l else String(it.n[r]); dc = Color("#ffe27a") if r > 0 else Color(0.8, 0.8, 0.8)
		if d != "":
			var w := gras.get_string_size(d, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			c.draw_string_outline(gras, Vector2(x0 + LARG - 24.0 - w, ty - 1.0), d, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color(0, 0, 0, 0.85))
			c.draw_string(gras, Vector2(x0 + LARG - 24.0 - w, ty - 1.0), d, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, dc)
	if l.size() > VUES:
		var hh := VUES * LIGNE
		c.draw_rect(Rect2(x0 + LARG - 9.0, y0 + hh * _haut / l.size(), 4.0, hh * VUES / l.size()), Color(C.r, C.g, C.b, 0.9))
	# en bas : l'explication de la ligne, les touches, le texte qui défile
	var yb := T.y - 150.0
	c.draw_rect(Rect2(x0, yb, LARG, 2.0), Color(C.r, C.g, C.b, 0.7))
	var ex: String = _dit if _dit_t > 0.0 else String(l[sel].get("d", ""))
	if ex != "": c.draw_multiline_string(fin, Vector2(x0 + 26.0, yb + 30.0), ex, HORIZONTAL_ALIGNMENT_LEFT, LARG - 52.0, 17, 2, Color("#ffe27a") if _dit_t > 0.0 else Color(1, 1, 1, 0.8))
	var pad: bool = G.inp.dev == "pad"
	_centre(c, fin, "Flèches : choisir  ·  ✕ : valider  ·  ○ : retour" if pad else "Flèches : choisir  ·  Entrée : valider  ·  Retour ←", x0, yb + 88.0, 15, Color(1, 1, 1, 0.6), Color.BLACK, 3)
	c.draw_rect(Rect2(x0, T.y - 52.0, LARG, 52.0), Color(C.r * 0.5, C.g * 0.5, C.b * 0.5, 0.85))
	var def := "ZMBD MENU  •  The Last Breath  •  Pas de record tant que tu triches  •  Les zombies, eux, ne trichent jamais  •  Ferme la porte en sortant  •  "
	var wd := gras.get_string_size(def, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	var dx := fposmod(_t * 70.0, wd)
	# découpé à la largeur du panneau : on n'écrit que les lettres qui y tiennent
	var px := x0 - dx
	for tour in 3:
		for ch in def:
			var cw := gras.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			if px >= x0 + 4.0 and px + cw <= x0 + LARG - 4.0: c.draw_string(gras, Vector2(px, T.y - 19.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE)
			px += cw
		if px > x0 + LARG: break

func _centre(c: Control, f: Font, t: String, x0: float, y: float, s: int, col: Color, bord: Color, eb: int) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var p := Vector2(x0 + (LARG - w) * 0.5, y)
	c.draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, eb, Color(bord.r, bord.g, bord.b, 0.55 * bord.a))
	c.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)

const VISIONS := """shader_type canvas_item;
uniform int mode = 0;
uniform sampler2D ecran : hint_screen_texture, repeat_disable, filter_linear;
float h(vec2 v){ return fract(sin(dot(v, vec2(12.9898, 78.233))) * 43758.5453); }
float g(vec3 c){ return dot(c, vec3(.3, .59, .11)); }
void fragment(){
	vec2 u = SCREEN_UV; vec2 px = SCREEN_PIXEL_SIZE; vec3 c = texture(ecran, u).rgb;
	float gr = h(floor(FRAGCOORD.xy / 2.0) + floor(TIME * 24.0) * vec2(3.1, 7.7));
	float bord = 1.0 - smoothstep(.45, .95, length((u - .5) * vec2(1.25, 1.05)));
	if (mode == 1) c = pow(c, vec3(.52)) * 1.12;
	else if (mode == 2) { float l = pow(g(c), .42) * 1.25; l *= .9 + .1 * sin(FRAGCOORD.y * 1.6); c = vec3(.18, 1., .28) * (l + (gr - .5) * .14) * (.25 + .75 * bord); }
	else if (mode == 3) { float l = clamp(pow(g(c), .55) * 1.2, 0., 1.); c = mix(vec3(.02, .0, .22), vec3(.55, .0, .55), smoothstep(0., .3, l)); c = mix(c, vec3(1., .35, .0), smoothstep(.25, .6, l)); c = mix(c, vec3(1., 1., .6), smoothstep(.6, .95, l)); }
	else if (mode == 4) { float l = pow(g(c), .7); l = (l - .5) * 1.25 + .55; float ray = step(.9965, h(vec2(floor(FRAGCOORD.x / 2.), floor(TIME * 9.)))); c = vec3(1., .94, .82) * (l * (.92 + .08 * h(vec2(floor(TIME * 14.), 1.))) + (gr - .5) * .12 - ray * .35) * (.3 + .7 * bord); }
	else if (mode == 5) {
		float a = g(texture(ecran, u + vec2(px.x * 1.5, 0.)).rgb) - g(texture(ecran, u - vec2(px.x * 1.5, 0.)).rgb);
		float b = g(texture(ecran, u + vec2(0., px.y * 1.5)).rgb) - g(texture(ecran, u - vec2(0., px.y * 1.5)).rgb);
		float tr = smoothstep(.035, .11, length(vec2(a, b)));
		c = pow(c, vec3(.62)); float l = max(g(c), .001); c = mix(vec3(l), c, 1.7) * (floor(l * 5. + .5) / 5. + .06) / l; c = mix(clamp(c, 0., 1.), vec3(.02), tr);
	} else if (mode == 6) {
		vec2 w = u + .012 * vec2(sin(u.y * 14. + TIME * 1.7), cos(u.x * 12. + TIME * 1.3));
		c = vec3(texture(ecran, w + vec2(.004, 0.)).r, texture(ecran, w).g, texture(ecran, w - vec2(.004, 0.)).b);
		float a = TIME * .7 + g(c) * 3.; float k = cos(a), s = sin(a); vec3 q = vec3(.57735);
		c = pow(c, vec3(.75)); c = c * k + cross(q, c) * s + q * dot(q, c) * (1. - k); c = clamp(c * 1.15, 0., 1.);
	}
	COLOR = vec4(c, 1.);
}"""
