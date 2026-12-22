extends Node3D
## Étape 14 bis f : les quêtes de la carte agrandie (G.quetes), entre la maison du docteur et le camp médical.
##  Quête 4 · la pharmacie : la clé de la réserve est sur le pharmacien (un zombie en blouse blanche, plus coriace) ;
##    tué, il la lâche ; la réserve s'ouvre avec, le stabilisant est sur les cartons.
##  Quête 5 · l'hôpital : on entre par le quai de livraison ; au labo de recherche, la première dose et le stabilisant
##    vont dans la machine de synthèse ; elle tourne 90 s (elle fait du bruit : ils arrivent), puis on prend le vaccin fini.
##  Quête 6 · le commissariat : le plan des égouts et la clé de la plaque, sur un bureau.
##  Quête 7 · le souterrain : la plaque devant le commissariat (scellée sans la clé), les égouts, le métro, l'escalier
##    qui ressort derrière le barrage (souterrain.gd).
##  À côté : le survivant du gymnase (il donne le code de l'armurerie à travers la porte), le jerrican de la station
##    (porté au groupe électrogène du camp, il allume les projecteurs du combat final).
## L'histoire suit radio.gd (les étapes) ; la sauvegarde garde tout (state() / restore()).

const MACHINE := Vector3(50.38, 0.0, 100.9)       # face avant de la machine de synthèse (labo de l'hôpital)
const MACHINE_T := 90.0
const LAB := Rect2(41.0, 98.0, 10.0, 5.0)
const HOSP := Rect2(40.0, 97.0, 38.0, 16.0)
const DOCK := Vector2(70.5, 114.2)                # devant le quai de livraison (ruelle du barrage)
const STAB := Vector3(13.4, 0.5, 60.1)            # le stabilisant, sur un carton de la réserve
const RESERVE := Vector2(13.0, 64.4)
const PLAN := Vector3(-17.45, 0.79, 64.2)         # sur le bureau du fond du commissariat (à côté de l'écran)
const POLICE := Rect2(-20.0, 57.0, 18.0, 15.0)
const POLICE_DOOR := Vector2(-11.5, 72.8)
const MANHOLE := Vector2(-5.5, 84.5)
const ARMORY := Vector2(-9.9, 68.0)
const GYM := Vector2(59.3, 46.0)
const JERRY := Vector3(-31.2, 0.0, 98.2)
const GENE := Vector2(23.4, 146.0)                # le groupe électrogène du camp
const CODE := "4071"
## Où le pharmacien erre (rues autour de la pharmacie)
const PHARMA_SPOTS := [[9.0, 79.0], [2.5, 80.0], [16.5, 79.5], [-1.0, 76.5], [20.5, 76.0], [9.0, 52.5]]
const PHARMA := Vector2(9.0, 65.5)          # milieu de la pharmacie

var L: Node3D
var M := {}
var key := 0                  # clé de la réserve : 0 pas encore là, 1 sur le pharmacien, 2 par terre, 3 en poche
var key_at := Vector3.ZERO
var pharmacist = null
var stab := 0                 # 0 dans la réserve, 1 en poche, 2 dans la machine
var lab_seen := false
var machine := 0              # 0 arrêtée, 1 tourne, 2 finie, 3 vaccin pris
var machine_t := 0.0
var wave_t := 0.0
var wave_left := 0
var plan := false
var sous := 0                 # 0 pas descendu, 1 les égouts, 2 le métro, 3 ressorti derrière le barrage
var survivor := 0             # 0 caché, 1 il a donné le code
var jerrican := 0             # 0 à la station, 1 porté, 2 au groupe électrogène
var _t := 0.0

var key_node: Node3D
var stab_node: Node3D
var plan_node: Node3D
var jerry_node: Node3D
var vial_node: Node3D
var screen: Label3D
var led: MeshInstance3D
var glows := {}               # objet → OmniLight3D (une lueur pour qu'on le voie dans le noir)
var floods: Array = []        # projecteurs du camp


# ------------------------------------------------------------------ construction
func _plain(col: Color, rough := 0.7, metal := 0.0, e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = rough; m.metallic = metal
	if e > 0.0:
		m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = e
	return m

func _mi(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = mat; m.position = pos; m.rotation = rot
	parent.add_child(m)
	return m

func _box(x: float, y: float, z: float) -> Mesh:
	return Bloc.box(Vector3(x, y, z))          # R5 b : pièce taillée (scripts/bloc.gd)

func _cyl(r: float, h: float, seg := 12) -> Mesh:
	return Bloc.cyl(r, h, seg)

func _text(t: String, size: int, col: Color, pos: Vector3, rot: Vector3, parent: Node3D) -> Label3D:
	var lb: Label3D = L.label(t, size, col, 0.0)
	lb.shaded = true
	lb.position = pos; lb.rotation = rot
	parent.add_child(lb)
	return lb

func _glow(id: String, at: Vector3, col: Color, e := 0.35) -> void:
	var o := OmniLight3D.new()
	o.light_color = col; o.light_energy = e; o.omni_range = 1.3; o.shadow_enabled = false
	o.position = at + Vector3(0, 0.25, 0)
	add_child(o)
	glows[id] = o

func build() -> void:
	L = G.level
	M.paper = _plain(Color(0.82, 0.8, 0.72), 0.9)
	M.brass = _plain(Color(0.72, 0.58, 0.3), 0.3, 1.0, 0.25)       # laiton : un petit reflet pour qu'on la voie par terre
	M.white = _plain(Color(0.86, 0.87, 0.86), 0.45)
	M.blue = _plain(Color(0.12, 0.35, 0.75), 0.5)
	M.red = _plain(Color(0.7, 0.08, 0.05), 0.6)
	M.led_r = _plain(Color(1.0, 0.15, 0.1), 0.4, 0.0, 3.0)
	M.led_o = _plain(Color(1.0, 0.6, 0.1), 0.4, 0.0, 3.0)
	M.led_g = _plain(Color(0.25, 1.0, 0.35), 0.4, 0.0, 3.0)
	M.vial = _plain(Color(0.35, 0.75, 1.0), 0.15, 0.0, 1.2)
	# la clé de la réserve (laiton, étiquette rouge) : posée là où le pharmacien tombe
	key_node = Node3D.new(); add_child(key_node); key_node.visible = false
	key_node.scale = Vector3.ONE * 1.5          # une grosse clé de réserve, avec son étiquette
	if Cat.has("butin/cles"):                   # le vrai trousseau (Sketchfab), couché par terre
		var km := Cat.inst("butin/cles"); km.rotation = Vector3(-PI / 2, PI / 2, 0.0); km.position = Vector3(0.0, 0.025, 0.0); key_node.add_child(km)
	else:
		_mi(_box(0.085, 0.008, 0.02), M.brass, Vector3(0, 0.006, 0), key_node)
		for t in 3: _mi(_box(0.008, 0.008, 0.012), M.brass, Vector3(0.02 + t * 0.018, 0.006, 0.014), key_node)
		_mi(_cyl(0.022, 0.008, 14), M.brass, Vector3(-0.055, 0.006, 0), key_node)
	if not Cat.has("butin/cles"):
		var ring := Bloc.torus(0.022, 0.027, 24, 8)
		_mi(ring, M.brass, Vector3(-0.09, 0.004, 0.0), key_node)
	_mi(_box(0.065, 0.004, 0.04), M.red, Vector3(-0.15, 0.004, 0.012), key_node, Vector3(0, 0.4, 0))
	_text("RÉSERVE", 9, Color("#f4e8d0"), Vector3(-0.15, 0.0075, 0.012), Vector3(-PI / 2, 0.4, 0), key_node)
	_glow("key", Vector3.ZERO, Color(1.0, 0.85, 0.45), 0.22)
	# le stabilisant : une mallette isotherme blanche à bande bleue
	stab_node = Node3D.new(); stab_node.position = STAB; add_child(stab_node)
	_mi(_box(0.32, 0.14, 0.22), M.white, Vector3(0, 0.07, 0), stab_node)
	_mi(_box(0.325, 0.03, 0.225), M.blue, Vector3(0, 0.08, 0), stab_node)
	for k in 3: Modeles.pose(stab_node, "objet/fiole", Vector3(-0.08 + k * 0.08, 0.14, -0.05), k * 1.1)
	Modeles.pose(stab_node, "objet/seringue", Vector3(0, 0.145, 0.075))
	_text("STABILISANT", 20, Color("#123a7a"), Vector3(0, 0.145, 0), Vector3(-PI / 2, 0, 0), stab_node)
	_glow("stab", STAB, Color(0.6, 0.8, 1.0))
	# le plan des égouts et la clé de la plaque, sur un bureau du commissariat
	plan_node = Node3D.new(); plan_node.position = PLAN; add_child(plan_node)
	# un tirage bleu plié en quatre (les plis se voient), lignes blanches des galeries, tampon rouge de la police
	var blue_p := _plain(Color(0.16, 0.3, 0.52), 0.85)
	var ink := _plain(Color(0.85, 0.9, 0.95), 0.8)
	for f in 4:
		var fx := (f % 2) * 0.21 - 0.105
		var fz := (f / 2) * 0.15 - 0.075
		_mi(_box(0.205, 0.004, 0.145), blue_p, Vector3(fx, 0.002 + (f % 2) * 0.001, fz).rotated(Vector3.UP, 0.25), plan_node, Vector3(0.012 * (1 - 2 * (f % 2)), 0.25, 0))
	# le titre se lit depuis la chaise du bureau (côté -z)
	var pl := _text("PLAN DES ÉGOUTS · SECTEUR 4", 14, Color("#e8f0f8"), Vector3(0, 0.0055, 0.11).rotated(Vector3.UP, 0.25), Vector3(-PI / 2, PI + 0.25, 0), plan_node)
	pl.shaded = true
	for k in 5:
		_mi(_box(0.3, 0.002, 0.005), ink, Vector3(-0.02, 0.0055, -0.04 + k * 0.035).rotated(Vector3.UP, 0.25), plan_node, Vector3(0, 0.25 + (k % 2) * 0.6, 0))
	_mi(_cyl(0.03, 0.002, 16), M.red, Vector3(0.13, 0.0055, 0.07).rotated(Vector3.UP, 0.25), plan_node)
	# la clé de la plaque : une grosse clé à béquille, en acier, posée sur le plan
	var steel := _plain(Color(0.42, 0.43, 0.45), 0.35, 1.0)
	_mi(_box(0.2, 0.014, 0.016), steel, Vector3(0.05, 0.012, 0.11), plan_node, Vector3(0, -0.5, 0))
	_mi(_box(0.016, 0.014, 0.09), steel, Vector3(-0.04, 0.012, 0.06), plan_node, Vector3(0, -0.5, 0))
	_glow("plan", PLAN, Color(1.0, 0.9, 0.7), 0.3)
	# le jerrican de la station-service
	jerry_node = L.fit("metal_jerrycan", 0.35, 0.45, 0.2)
	jerry_node.position = JERRY; jerry_node.rotation.y = 0.6
	add_child(jerry_node)
	_glow("jerry", JERRY, Color(1.0, 0.85, 0.6), 0.25)
	# la machine de synthèse : écran, voyant, le flacon du vaccin derrière la vitre
	# l'écran : verre noir mat dans un cadre gris, texte qui éclaire (lisible même à la lampe)
	var bez := _mi(_box(0.012, 0.47, 0.74), _plain(Color(0.2, 0.21, 0.22), 0.5, 0.6), Vector3(MACHINE.x - 0.028, 1.275, 100.6), self)
	bez.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gl := _plain(Color(0.015, 0.02, 0.025), 0.12, 0.0)
	gl.metallic_specular = 0.8
	var glass := _mi(_box(0.006, 0.39, 0.66), gl, Vector3(MACHINE.x - 0.036, 1.275, 100.6), self)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen = _text("PRÊTE", 46, Color("#7fe0ff"), Vector3(MACHINE.x - 0.041, 1.3, 100.6), Vector3(0, -PI / 2, 0), self)
	screen.shaded = false
	var sub := _text("VX-26 · SYNTHÈSE ASSISTÉE", 16, Color("#4a8fa8"), Vector3(MACHINE.x - 0.041, 1.14, 100.6), Vector3(0, -PI / 2, 0), self)
	sub.shaded = false
	led = _mi(SphereMesh.new(), M.led_r, Vector3(MACHINE.x - 0.03, 1.55, 100.35), self)
	led.scale = Vector3.ONE * 0.035
	vial_node = Node3D.new(); vial_node.position = Vector3(MACHINE.x + 0.15, 0.5, 101.38); add_child(vial_node); vial_node.visible = false
	if not Modeles.pose(vial_node, "objet/fiole", Vector3.ZERO):
		_mi(_cyl(0.022, 0.1, 12), M.vial, Vector3(0, 0.05, 0), vial_node)
		_mi(_cyl(0.024, 0.025, 12), M.blue, Vector3(0, 0.11, 0), vial_node)
	# les projecteurs du camp (éteints tant que le groupe électrogène n'a pas de carburant)
	for f in [[Vector3(5.0, 0, 139.5), Vector3(17.0, 0, 135.5)], [Vector3(31.5, 0, 144.5), Vector3(22.0, 0, 136.0)],
			[Vector3(43.5, 0, 132.5), Vector3(28.0, 0, 135.0)]]:
		var at: Vector3 = f[0]
		var mast := _mi(_cyl(0.06, 3.6, 8), _plain(Color(0.3, 0.32, 0.3), 0.6, 0.8), at + Vector3(0, 1.8, 0), self)
		mast.layers = 1 | 1024
		var head: Node3D = L.fit("flood_lights", 0.9, 0.6, 0.4)
		head.position = at + Vector3(0, 3.6, 0)
		head.rotation.y = atan2(f[1].x - at.x, f[1].z - at.z) + PI
		add_child(head)
		var sp := SpotLight3D.new()
		sp.light_color = Color(1.0, 0.96, 0.88); sp.light_energy = 0.0; sp.spot_range = 38.0; sp.spot_angle = 42.0
		sp.shadow_enabled = false; sp.light_cull_mask = 0xFFFFF
		sp.position = at + Vector3(0, 3.7, 0)
		add_child(sp)
		sp.look_at(f[1], Vector3.UP)
		floods.append(sp)
	reset()

func reset() -> void:
	key = 0; key_at = Vector3.ZERO; pharmacist = null
	stab = 0; lab_seen = false; machine = 0; machine_t = 0.0; wave_t = 0.0; wave_left = 0
	plan = false; sous = 0; survivor = 0; jerrican = 0
	if key_node == null: return
	key_node.visible = false
	stab_node.visible = true; plan_node.visible = true; jerry_node.visible = true; vial_node.visible = false
	for id in glows: glows[id].visible = id != "key"
	screen.text = "PRÊTE"; screen.modulate = Color("#7fe0ff")
	led.material_override = M.led_r
	for sp in floods: sp.light_energy = 0.0


# ------------------------------------------------------------------ où l'on en est
func fini() -> bool:
	return machine >= 3

func in_rect(r: Rect2) -> bool:
	return r.has_point(Vector2(G.player.x, G.player.z))

## Les objets portés, pour l'écran (hud.gd)
func bag() -> Array:
	var C = G.campagne
	var out := []
	if C and C.vaccine == 1: out.append("Vaccin VX-26 terminé" if fini() else "Première dose du vaccin")
	if key == 3 and not G.batiments.unlocked.has("RÉSERVE"): out.append("Clé de la réserve")
	if stab == 1: out.append("Stabilisant")
	if plan and sous < 1: out.append("Plan des égouts · clé de la plaque")
	if survivor >= 1 and not G.batiments.unlocked.has("ARMURERIE"): out.append("Code de l'armurerie : " + CODE)
	if jerrican == 1: out.append("Jerrican de carburant")
	return out

func pharmacist_at() -> Variant:
	if key == 2: return Vector2(key_at.x, key_at.z)
	if pharmacist != null and is_instance_valid(pharmacist) and not pharmacist.dead: return Vector2(pharmacist.x, pharmacist.z)
	return Vector2(9.0, 76.0)

func reserve_at() -> Variant:
	if G.batiments.unlocked.has("RÉSERVE"): return Vector2(STAB.x, STAB.z)
	return RESERVE

func hospital_at() -> Variant:
	return Vector2(MACHINE.x - 0.8, MACHINE.z) if in_rect(HOSP) else DOCK

func machine_at() -> Variant:
	return Vector2(MACHINE.x - 0.8, MACHINE.z) if in_rect(HOSP) else DOCK

func plan_at() -> Variant:
	return Vector2(PLAN.x, PLAN.z) if in_rect(POLICE) else POLICE_DOOR

func manhole_at() -> Variant:
	return MANHOLE

func metro_at() -> Variant:
	return Vector2(-65.0, -46.5)

func stairs_at() -> Variant:
	return Vector2(-46.5, -60.0)

func machine_obj() -> String:
	return "Tenir pendant que la machine finit le vaccin · %d s" % ceili(machine_t)


# ------------------------------------------------------------------ les gestes
func interact() -> Variant:
	var P = G.player
	var me := Vector2(P.x, P.z)
	var k: String = G.shop.key()
	var B = G.batiments
	if key == 2 and me.distance_to(Vector2(key_at.x, key_at.z)) < 1.5:
		return {"text": func(): return k + "  Ramasser la clé de la réserve", "use": _take_key}
	if key == 3 and not B.unlocked.has("RÉSERVE") and me.distance_to(RESERVE) < 1.6:
		return {"text": func(): return k + "  Ouvrir la réserve avec la clé", "use": func(): B.open_lock("RÉSERVE"); G.say("RÉSERVE OUVERTE", Color("#8cff5c"))}
	if stab == 0 and stab_node.visible and me.distance_to(Vector2(STAB.x, STAB.z)) < 1.5 and B.unlocked.has("RÉSERVE"):
		return {"text": func(): return k + "  Prendre le stabilisant", "use": _take_stab}
	if me.distance_to(Vector2(MACHINE.x - 0.6, MACHINE.z)) < 1.6:
		if machine == 0:
			if G.campagne.vaccine == 1 and stab == 1:
				return {"text": func(): return k + "  Mettre la dose et le stabilisant, lancer la machine", "use": _start_machine}
			var need := "la première dose" if G.campagne.vaccine != 1 else "le stabilisant"
			return {"text": func(): return "Machine de synthèse · il manque " + need, "use": _deny}
		if machine == 2:
			return {"text": func(): return k + "  Prendre le vaccin fini", "use": _take_vaccine}
	if not plan and me.distance_to(Vector2(PLAN.x, PLAN.z)) < 1.5:
		return {"text": func(): return k + "  Prendre le plan des égouts et la clé de la plaque", "use": _take_plan}
	if survivor == 0 and me.distance_to(GYM) < 1.6:
		return {"text": func(): return k + "  Frapper à la porte du gymnase", "use": _knock}
	if survivor >= 1 and me.distance_to(GYM) < 1.6:      # H2 : il troque à travers la porte (troc.gd)
		return {"text": func(): return k + "  Troquer · la réserve du gymnase", "use": func(): G.main.open_troc("gymnase")}
	if survivor >= 1 and not B.unlocked.has("ARMURERIE") and me.distance_to(ARMORY) < 1.6:
		return {"text": func(): return k + "  Taper le code " + CODE + " · ouvrir l'armurerie", "use": func(): Sfx.play("tick", -6.0); B.open_lock("ARMURERIE"); G.say("ARMURERIE OUVERTE", Color("#8cff5c"))}
	if jerrican == 0 and me.distance_to(Vector2(JERRY.x, JERRY.z)) < 1.4:
		return {"text": func(): return k + "  Prendre le jerrican de carburant", "use": _take_jerry}
	if jerrican == 1 and me.distance_to(GENE) < 1.9:
		return {"text": func(): return k + "  Verser le carburant dans le groupe électrogène", "use": _fuel}
	return null

func _deny() -> void:
	Sfx.play("deny", -4.0)

func _take_key() -> void:
	key = 3; key_node.visible = false; glows.key.visible = false
	Sfx.play("pickup", -2.0)
	G.say("CLÉ DE LA RÉSERVE", Color("#ffd84a"))

func _take_stab() -> void:
	stab = 1; stab_node.visible = false; glows.stab.visible = false
	Sfx.play("pickup", -2.0)
	G.say("STABILISANT", Color("#6fd0ff"))

func _start_machine() -> void:
	stab = 2; machine = 1; machine_t = MACHINE_T
	wave_left = 12 if G.diff == "normal" else 20
	wave_t = 4.0
	led.material_override = M.led_o
	Sfx.play3d("power", Vector3(MACHINE.x, 1.2, MACHINE.z), 2.0)
	G.say("SYNTHÈSE EN COURS", Color("#6fd0ff"))
	G.director.spike(2.5, "machine")
	G.shot_t = G.time                    # le bruit de la machine : la horde l'entend comme un coup de feu

func _take_vaccine() -> void:
	machine = 3; vial_node.visible = false
	screen.text = "VIDE"
	Sfx.play("pickup", -2.0)
	G.player.rumble(0.3, 0.2, 0.15)
	G.say("VACCIN VX-26 TERMINÉ · À LIVRER AU CAMP", Color("#6fd0ff"))

func _take_plan() -> void:
	plan = true; plan_node.visible = false; glows.plan.visible = false
	Sfx.play("pickup", -2.0)
	G.say("PLAN DES ÉGOUTS · CLÉ DE LA PLAQUE", Color("#ffd84a"))

func _knock() -> void:
	survivor = 1
	Sfx.play3d("horror_coups", Vector3(GYM.x, 1.2, GYM.y), -8.0)
	G.cendres.sauver_camille()
	G.say("CODE DE L'ARMURERIE : " + CODE, Color("#ffd84a"))

func _take_jerry() -> void:
	jerrican = 1; jerry_node.visible = false; glows.jerry.visible = false
	Sfx.play("pickup", -2.0)
	G.say("JERRICAN DE CARBURANT · POUR LE CAMP", Color("#ffd84a"))
	G.radio.event("jerrican")

func _fuel() -> void:
	jerrican = 2
	_lights_on(false)
	G.say("LES PROJECTEURS DU CAMP S'ALLUMENT", Color("#8cff5c"))
	G.radio.event("projecteurs")

func _lights_on(now: bool) -> void:
	Sfx.play3d("power", Vector3(GENE.x, 1.0, GENE.y), 0.0)
	for sp in floods:
		if now: sp.light_energy = 7.0
		else: create_tween().tween_property(sp, "light_energy", 7.0, 1.5)


# ------------------------------------------------------------------ chaque image
func tick(dt: float, _now: float) -> void:
	_t += dt
	var P = G.player
	var C = G.campagne
	var z := Grid.zone_at(P.x, P.z)
	# le souterrain
	if z == "egouts": sous = maxi(sous, 1)
	elif z == "metro": sous = maxi(sous, 2)
	elif sous >= 2 and z == "ville" and P.z > 117.5: sous = 3
	if in_rect(LAB): lab_seen = true
	# le pharmacien : il erre dans le quartier dès que la première dose est prise
	if key == 0 and C.vaccine == 1 and stab == 0:
		key = 1
	if key == 1:
		if pharmacist != null and is_instance_valid(pharmacist):
			if pharmacist.dead:
				key = 2
				key_at = _drop_at(pharmacist.x, pharmacist.z)
				key_node.position = key_at; key_node.rotation.y = randf() * TAU; key_node.visible = true
				glows.key.position = key_at + Vector3(0, 0.25, 0); glows.key.visible = true
				G.say("LE PHARMACIEN A LÂCHÉ UNE CLÉ", Color("#ffd84a"))
				G.radio.event("cle_tombee")
		elif z == "ville" and not G.t_on("noz") and (not G.reseau.invite or G.reseau.ami.zone != "ville"):
			_spawn_pharmacist()
	# la machine de synthèse
	if machine == 1:
		machine_t -= dt
		var pct := clampi(int(round((1.0 - machine_t / MACHINE_T) * 100.0)), 0, 99)
		screen.text = "SYNTHÈSE  %d %%" % pct
		led.visible = fmod(_t, 0.6) < 0.35
		if fmod(_t, 9.0) < dt: G.shot_t = G.time
		wave_t -= dt
		if wave_left > 0 and wave_t <= 0.0 and G.reseau.meneur(Vector2(MACHINE.x, MACHINE.z)) and G.director.alive_count() < 14 and not G.t_on("noz"):
			wave_t = randf_range(3.0, 6.0)
			var s = G.director.pick_spawn(P.x, P.z)
			if s:
				var m := G.md()
				var st: Dictionary = G.director.zombie_stats(G.director.curves(maxf(G.director.level, 5.0), m), m)
				if randf() < 0.4: st.kind = "run"
				G.director.spawn(s.x + 0.5, s.z + 0.5, st)
				wave_left -= 1
		if machine_t <= 0.0:
			machine = 2
			led.visible = true; led.material_override = M.led_g
			screen.text = "TERMINÉ"; screen.modulate = Color("#8cff5c")
			vial_node.visible = true
			Sfx.play3d("relay", Vector3(MACHINE.x, 1.2, MACHINE.z), 2.0)
			G.say("LE VACCIN EST PRÊT", Color("#8cff5c"))
	# le flacon fini brille un peu derrière la vitre
	if machine == 2:
		vial_node.rotation.y += dt * 0.6

## La clé tombe à côté du corps (pas dessous, le corps s'étale en tombant) : du côté du joueur, à 1,3–1,6 m.
func _drop_at(x: float, z: float) -> Vector3:
	var to_p := atan2(G.player.z - z, G.player.x - x)
	for k in 12:
		var a := to_p + randf_range(-0.7, 0.7) * (1.0 + k * 0.3)
		var r := randf_range(1.3, 1.6)
		var c := Grid.cell_at(x + cos(a) * r, z + sin(a) * r)
		if c >= 0 and Grid.walkable(c): return Vector3(x + cos(a) * r, 0.0, z + sin(a) * r)
	return Vector3(x, 0.0, z)

func _spawn_pharmacist() -> void:
	var P = G.player
	# d'abord les coins de rue préparés, puis n'importe quelle case libre du quartier (côté ville du barrage)
	var spots := PHARMA_SPOTS.duplicate()
	spots.shuffle()
	for k in 40:
		var a := randf() * TAU
		var r := randf_range(9.0, 28.0)
		spots.append([PHARMA.x + cos(a) * r, PHARMA.y + sin(a) * r])
	for s in spots:
		var c := Grid.cell_at(s[0], s[1])
		if c < 0 or not Grid.walkable(c) or Grid.zone_of[c] != "ville" or Grid.ceil[c] > 0.0: continue
		if s[1] > act2_barrage() - 2.0: continue
		if Vector2(s[0] - P.x, s[1] - P.z).length() < 14.0: continue
		var m := G.md()
		var st: Dictionary = G.director.zombie_stats(G.director.curves(G.director.level, m), m)
		st.type = "blouse"; st.kind = "walk"; st.speed = 1.15; st.hp = float(st.hp) * 3.0; st.pharmacien = true
		pharmacist = G.director.spawn(s[0], s[1], st)
		return

func act2_barrage() -> float:
	return float(G.act2.BARRAGE_Z)


# ------------------------------------------------------------------ sauvegarde
func state() -> Dictionary:
	return {"key": key, "key_at": [key_at.x, key_at.z], "stab": stab, "lab": lab_seen, "machine": machine, "machine_t": machine_t,
		"plan": plan, "sous": sous, "survivor": survivor, "jerrican": jerrican,
		"doors": G.batiments.unlocked.keys()}

func restore(d: Dictionary) -> void:
	key = int(d.get("key", 0)); stab = int(d.get("stab", 0)); lab_seen = bool(d.get("lab", false))
	machine = int(d.get("machine", 0)); plan = bool(d.get("plan", false)); sous = int(d.get("sous", 0))
	survivor = int(d.get("survivor", 0)); jerrican = int(d.get("jerrican", 0))
	for txt in d.get("doors", []): G.batiments.open_lock(String(txt), true)
	if key == 1: pharmacist = null
	if key == 2:
		var ka: Array = d.get("key_at", [9.0, 76.0])
		key_at = Vector3(float(ka[0]), 0.0, float(ka[1]))
		key_node.position = key_at; key_node.visible = true
		glows.key.position = key_at + Vector3(0, 0.25, 0); glows.key.visible = true
	stab_node.visible = stab == 0; glows.stab.visible = stab == 0
	plan_node.visible = not plan; glows.plan.visible = not plan
	jerry_node.visible = jerrican == 0; glows.jerry.visible = jerrican == 0
	if machine == 1:
		machine_t = maxf(10.0, float(d.get("machine_t", MACHINE_T))); wave_left = 8; led.material_override = M.led_o
	elif machine >= 2:
		led.material_override = M.led_g; screen.text = "TERMINÉ" if machine == 2 else "VIDE"; screen.modulate = Color("#8cff5c")
		vial_node.visible = machine == 2
	if jerrican >= 2: _lights_on(true)

## Raccourcis du mode démo : tout ce qu'il faut pour être à l'étape voulue.
func give(what: String) -> void:
	match what:
		"stab":
			key = 3; stab = 1; stab_node.visible = false; glows.stab.visible = false
			G.batiments.open_lock("RÉSERVE", true)
		"fini":
			give("stab")
			stab = 2; machine = 3; led.material_override = M.led_g; screen.text = "VIDE"; lab_seen = true
		"plan":
			give("fini")
			plan = true; plan_node.visible = false; glows.plan.visible = false
