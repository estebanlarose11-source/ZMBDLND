class_name Boites
extends Node3D
## Les boîtes mystères (G.boites) : une au mini-golf, une à la bijouterie, une au bowling. On y glisse deux objets de
## troc (la première fois est offerte), les armes défilent au-dessus en musique, puis la boîte en propose une, neuve.
## Parfois c'est un nain de jardin : elle rend la mise. Un trait de lumière les montre de loin.

const LIEUX := [["golf", -190.9, -73.6, 0.0], ["bijouterie", 227.72, 101.0, PI / 2.0], ["bowling", 163.05, 37.5, -PI / 2.0]]
const TAILLE := Vector3(1.42, 0.56, 0.62)
const PRIX := 2
const TIRAGE := {"sniper": 8, "kdw": 8, "scorpion": 10, "saiga": 10, "spas12": 10, "m4a1": 11, "ak74": 11, "deagle": 7, "riveteuse": 5, "lancescie": 5, "chalumeau": 4, "arbalete": 6, "masse": 4, "baton": 3, "nain": 9}
const DEFILE := 3.4
const OFFRE := 10.0

var L: Array = []                       # {nom, p, yaw, n, couv, porte, lum, etat, t, id, arme, vu}
var offerte := true
var _or: ShaderMaterial

static func stamp() -> void:
	for l in LIEUX:
		var tourne: bool = absf(sin(l[3])) > 0.5
		var a: float = (TAILLE.z if tourne else TAILLE.x) * 0.5; var b: float = (TAILLE.x if tourne else TAILLE.z) * 0.5
		Grid.add_mince(l[1] - a, l[2] - b, l[1] + a, l[2] + b, 0.8)

## Où elles sont (à l'aéroport : une seule, boites_aero.gd).
func lieux() -> Array: return LIEUX

func build() -> void:
	var bois := StandardMaterial3D.new(); bois.albedo_texture = load("res://assets/ph/tex/weathered_plank_siding_diff.jpg") if ResourceLoader.exists("res://assets/ph/tex/weathered_plank_siding_diff.jpg") else null
	bois.albedo_color = Color(0.42, 0.27, 0.16) if bois.albedo_texture == null else Color(0.8, 0.66, 0.5); bois.roughness = 0.72; bois.uv1_triplanar = true; bois.uv1_scale = Vector3.ONE * 1.1
	var fer := StandardMaterial3D.new(); fer.albedo_color = Color(0.16, 0.15, 0.15); fer.metallic = 0.85; fer.roughness = 0.42
	var lueur := StandardMaterial3D.new(); lueur.albedo_color = Color(0.5, 0.28, 0.02); lueur.emission_enabled = true; lueur.emission = Color(1.0, 0.62, 0.12); lueur.emission_energy_multiplier = 1.5
	var rayon := ShaderMaterial.new(); rayon.shader = Shader.new()
	rayon.shader.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;\nuniform float k = 1.0;\nvoid fragment(){ float f = pow(abs(dot(NORMAL, VIEW)), 2.5); float d = clamp((length(VERTEX) - 5.0) / 14.0, 0.0, 1.0); ALBEDO = vec3(1.0, 0.72, 0.28); ALPHA = f * pow(UV.y, 1.6) * 0.16 * d * k * (0.88 + 0.12 * sin(TIME * 2.0)); }"
	for l in lieux():
		var n := Node3D.new(); n.position = Vector3(l[1], Rues.floor_y(l[1], l[2]), l[2]); n.rotation.y = l[3]; add_child(n)
		var vrai := Cat.has("objet/coffre") and Cat.has("objet/coffre_couvercle")
		if vrai: n.add_child(Cat.inst("objet/coffre"))
		else: _p(n, Bloc.box(Vector3(TAILLE.x, TAILLE.y, TAILLE.z), 0.012), bois, Vector3(0, TAILLE.y * 0.5, 0))
		if not vrai: for x in [-0.56, 0.0, 0.56]: _p(n, Bloc.box(Vector3(0.07, TAILLE.y + 0.02, TAILLE.z + 0.024), 0.006), fer, Vector3(x, TAILLE.y * 0.5, 0))
		if not vrai: for y in [0.05, TAILLE.y - 0.04]: _p(n, Bloc.box(Vector3(TAILLE.x + 0.024, 0.05, TAILLE.z + 0.03), 0.006), fer, Vector3(0, y, 0))
		var c := Node3D.new(); c.position = Vector3(0, TAILLE.y, -TAILLE.z * 0.5); n.add_child(c)            # le couvercle, ses charnières au fond
		if vrai:
			var co := Cat.inst("objet/coffre_couvercle"); co.position = -c.position; c.add_child(co)
		else: _p(c, Bloc.box(Vector3(TAILLE.x + 0.03, 0.09, TAILLE.z + 0.03), 0.02), bois, Vector3(0, 0.045, TAILLE.z * 0.5))
		if not vrai: for x in [-0.56, 0.56]: _p(c, Bloc.box(Vector3(0.07, 0.105, TAILLE.z + 0.045), 0.008), fer, Vector3(x, 0.047, TAILLE.z * 0.5))
		_p(n, Bloc.box(Vector3(TAILLE.x - 0.08, 0.01, TAILLE.z - 0.08), 0.0), lueur, Vector3(0, TAILLE.y + 0.004, 0))
		for e in [[Vector3(-0.28, 0.29, TAILLE.z * 0.5 + 0.016), 0.0], [Vector3(0.28, 0.29, TAILLE.z * 0.5 + 0.016), 0.0], [Vector3(-TAILLE.x * 0.5 - 0.016, 0.29, 0), -PI / 2.0], [Vector3(TAILLE.x * 0.5 + 0.016, 0.29, 0), PI / 2.0]]: _q(n, e[0], Vector3(0, e[1], 0), 0.34)
		_q(c, Vector3(0, 0.097, TAILLE.z * 0.5), Vector3(-PI / 2.0, 0, 0), 0.42)
		var lu := OmniLight3D.new(); lu.light_color = Color(1.0, 0.72, 0.32); lu.omni_range = 4.5; lu.light_energy = 0.8; lu.position = Vector3(0, 0.95, 0.25); lu.distance_fade_enabled = true; lu.distance_fade_begin = 30.0; n.add_child(lu)
		var r := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.32; cy.bottom_radius = 0.22; cy.height = 46.0; cy.radial_segments = 14; cy.cap_top = false; cy.cap_bottom = false
		r.mesh = cy; r.material_override = rayon; r.position = Vector3(0, 23.6, 0); r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(r)
		var po := Node3D.new(); po.position = Vector3(0, 0.95, 0); n.add_child(po)
		var a := AudioStreamPlayer3D.new(); a.bus = "SFX"; a.unit_size = 6.0; a.max_distance = 45.0; a.position.y = 0.8; n.add_child(a)
		L.append({"nom": l[0], "p": Vector2(l[1], l[2]), "yaw": l[3], "n": n, "couv": c, "porte": po, "lum": lu, "son": a, "etat": 0, "t": 0.0, "id": "", "arme": null, "vu": -1, "moi": false})

func _p(n: Node3D, m: Mesh, mat: Material, p: Vector3) -> void:
	var i := MeshInstance3D.new(); i.mesh = m; i.material_override = mat; i.position = p; n.add_child(i)

func _q(n: Node3D, p: Vector3, rot: Vector3, t: float) -> void:
	var l := Label3D.new(); l.text = "?"; l.font = load("res://assets/fonts/BebasNeue.woff2"); l.font_size = 160; l.pixel_size = t / 130.0; l.modulate = Color(1.0, 0.78, 0.30); l.outline_size = 14; l.outline_modulate = Color(0.25, 0.10, 0.0)
	l.position = p; l.rotation = rot; l.visibility_range_end = 40.0; n.add_child(l)

func _montre(b: Dictionary, id: String) -> void:
	if b.arme: b.arme.queue_free(); b.arme = null
	if id == "": return
	var g: Node3D
	if id == "nain":
		g = Cat.inst("ph/garden_gnome") if Cat.has("ph/garden_gnome") else Node3D.new(); g.position.y = -0.12
	else:
		var m: Dictionary = G.weapons.gun_instance(id, false)
		g = m.g; g.rotation.y = PI / 2.0; g.scale = Vector3.ONE * 1.25
	b.arme = Node3D.new(); b.arme.add_child(g); b.porte.add_child(b.arme)

func interact() -> Variant:
	var P = G.player
	for i in L.size():
		var b: Dictionary = L[i]
		if b.p.distance_to(Vector2(P.x, P.z)) > 1.65 or absf(b.n.position.y - P.y) > 1.6: continue
		var k: String = G.shop.key()
		if b.etat == 0:
			if offerte: return {"text": func(): return k + "  Ouvrir la boîte mystère  ·  la première est offerte", "use": ouvrir.bind(i)}
			var n: int = G.troc.total()
			if n < PRIX: return {"text": func(): return "Boîte mystère  ·  il faut %d objets de troc (tu en as %d)" % [PRIX, n], "use": func(): Sfx.play("zmbd_non", -6.0)}
			return {"text": func(): return k + "  Ouvrir la boîte mystère  ·  %d objets de troc" % PRIX, "use": ouvrir.bind(i)}
		if b.etat == 2 and b.id != "nain":
			return {"text": func(): return k + "  Prendre  ·  " + String(G.WEAPONS[b.id].name), "use": prendre.bind(i)}
		return null
	return null

func _payer() -> void:
	if offerte: offerte = false; return
	for x in PRIX:
		var m := ""
		for id in G.troc.biens:
			if G.troc.count(id) > 0 and (m == "" or G.troc.count(id) > G.troc.count(m)): m = id
		if m != "": G.troc.biens[m] -= 1

func tirer() -> String:
	var deja: Array = G.player.guns.map(func(g): return g.id)
	var s := 0
	for id in TIRAGE: if G.WEAPONS.has(id) or id == "nain": s += 0 if id in deja else int(TIRAGE[id])
	var r := randi() % maxi(1, s)
	for id in TIRAGE:
		if not (G.WEAPONS.has(id) or id == "nain") or id in deja: continue
		r -= int(TIRAGE[id])
		if r < 0: return id
	return "m4a1"

func ouvrir(i: int, id := "") -> void:
	var b: Dictionary = L[i]
	if b.etat != 0: return
	if id == "":
		_payer(); id = tirer(); b.moi = true
		if G.reseau: G.reseau.bowling("boite", [i, id])
	else: b.moi = false
	b.etat = 1; b.t = 0.0; b.id = id; b.vu = -1
	b.son.stream = Sfx.pick("boite_musique"); b.son.play()
	G.noise(b.n.position, 14.0, "tir")

func prendre(i: int, moi := true) -> void:
	var b: Dictionary = L[i]
	if b.etat != 2: return
	if moi:
		G.weapons.take_gun(b.id)
		G.say(String(G.WEAPONS[b.id].name).to_upper(), Color("#ffd84a"))
		if G.reseau: G.reseau.bowling("boite", [i, "-"])
	_fermer(b)

func recu(v: Array) -> void:
	var i := int(v[0])
	if i < 0 or i >= L.size(): return
	if v[1] == "-": prendre(i, false)
	else: ouvrir(i, String(v[1]))

func _fermer(b: Dictionary) -> void:
	b.etat = 3; b.t = 0.0; _montre(b, ""); Sfx.play3d("boite_ferme", b.n.position, 0.0)

func tick(dt: float) -> void:
	var P = G.player
	for b in L:
		b.n.visible = b.p.distance_to(Vector2(P.x, P.z)) < 260.0
		var ouv: bool = b.etat in [1, 2]
		b.couv.rotation.x = G.damp(b.couv.rotation.x, -1.9 if ouv else 0.0, 7.0, dt)
		b.lum.light_energy = G.damp(b.lum.light_energy, 3.4 if ouv else 0.8, 5.0, dt)
		if b.etat == 0: continue
		b.t += dt
		if b.etat == 1:
			var k: float = clampf(b.t / DEFILE, 0.0, 1.0)
			b.porte.position.y = lerpf(0.45, 1.05, G.smooth(k)); b.porte.rotation.y += dt * 1.2
			var n := int(22.0 * (1.0 - pow(1.0 - k, 2.2)))
			if n != b.vu:
				b.vu = n
				var ids: Array = TIRAGE.keys().filter(func(id): return G.WEAPONS.has(id))
				_montre(b, b.id if k >= 1.0 else ids[(n * 5 + 3) % ids.size()])
			if k >= 1.0:
				b.etat = 2; b.t = 0.0; _montre(b, b.id)
				if b.id == "nain":
					Sfx.play3d("boite_nain", b.n.position + Vector3.UP, 2.0)
					if b.moi:
						G.say("UN NAIN DE JARDIN  ·  LA BOÎTE TE REND TA MISE", Color("#ff9a6a"))
						for x in PRIX: G.troc.find("bureau")
						if G.voix: G.voix.dire("boite_nain")
				else:
					Sfx.play3d("boite_donne", b.n.position + Vector3.UP, 0.0)
					if b.moi and G.voix: G.voix.dire("boite")
		elif b.etat == 2:
			b.porte.rotation.y += dt * 0.7
			var d: float = 2.6 if b.id == "nain" else OFFRE
			b.porte.position.y = 1.05 + 0.02 * sin(b.t * 2.0) - (0.6 * G.smooth(clampf((b.t - d * 0.55) / (d * 0.45), 0.0, 1.0)) if b.id != "nain" else -minf(1.6, b.t * b.t * 0.35))
			if b.t > d: _fermer(b)
		elif b.t > 1.0: b.etat = 0

func reset() -> void:
	offerte = true
	for b in L: b.etat = 0; _montre(b, "")

func state() -> Dictionary: return {"offerte": offerte}
func restore(d: Dictionary) -> void: offerte = bool(d.get("offerte", true))
