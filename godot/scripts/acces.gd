extends Node
## Refonte H1 (19 décembre 2026) : on n'achète plus les portes (G.acces). Chaque porte du complexe s'ouvre comme une
## vraie porte :
##   badge : lecteur de badge ; le badge est sur un corps qu'on fouille (fouille.gd : SPOT_ITEMS ci-dessous) ;
##   code  : digicode ; le code (tiré au hasard à chaque partie) est écrit sur un document (documents.json, {code_…}) ;
##   pied  : porte bloquée forcée au pied-de-biche, en maintenant la touche : ça fait du bruit, ils entendent ;
##   pince : chaîne ou cadenas coupé à la pince coupante.
## L'ouverture elle-même reste celle de shop.gd (open_door : cases de la grille, zones, carte, apparitions).
## Ce qu'on porte et les codes sont dans la sauvegarde (state / restore).

const ITEMS := {
	"badge_service": ["LE BADGE DE SERVICE", "le badge de service"],
	"badge_tech": ["LE BADGE DU CHEF TECHNICIEN", "le badge du chef technicien"],
	"pied_de_biche": ["LE PIED-DE-BICHE", "un pied-de-biche"],
	"pince": ["LA PINCE COUPANTE", "une pince coupante"],
}
## porte → comment elle s'ouvre
const DOORS := {
	"d1": {"how": "badge", "item": "badge_service"},
	"d2": {"how": "code", "code": "labo"},
	"p1": {"how": "pied"}, "p2": {"how": "pied"}, "p3": {"how": "pied"}, "p4": {"how": "pied"},
	"l1": {"how": "badge", "item": "badge_tech"},
}
## code → document qui le donne
const CODE_DOCS := {"labo": "d21"}
## point de fouille → objet qu'on y trouve à coup sûr
const SPOT_ITEMS := {"sas_technicien": "badge_service", "gal_caisse": "pied_de_biche",
	"forte_technicien": "badge_tech", "tech_outils": "pince"}
const FORCE_S := 2.6                   # secondes au pied-de-biche
const CUT_S := 1.8                     # secondes à la pince

var items := {}                        # id → true
var codes := {}                        # code → « 4071 »
var readers: Array = []                # {door, led (MeshInstance3D)}
var _mat_on: Material
var _mat_off: Material

## Ce que dit le panneau de la porte (level.gd), à la place du prix.
static func sign(d: Dictionary) -> String:
	var a = DOORS.get(d.id)
	if a == null: return "ACCÈS LIBRE"
	match a.how:
		"badge": return "BADGE NIVEAU %d" % (1 if a.item == "badge_service" else 2)
		"code": return "DIGICODE"
		"pied": return "PORTE BLOQUÉE"
		"pince": return "CHAÎNE ET CADENAS"
	return ""

func has(id: String) -> bool:
	return items.get(id, false)

func give(id: String) -> void:
	items[id] = true
	Sfx.play("pickup", -6.0)
	G.say(ITEMS[id][0], Color("#e8d8a8"))

func code(id: String) -> String:
	return codes.get(id, "0000")

func knows(id: String) -> bool:
	return G.docs != null and G.docs.found.has(CODE_DOCS[id])

## Le texte d'un document avec les codes de cette partie (documents.gd).
func fill(t: String) -> String:
	for k in codes: t = t.replace("{code_%s}" % k, codes[k])
	return t

## Ce qu'on trouve à coup sûr dans un point de fouille (fouille.gd), ou "".
func from_spot(id: String) -> String:
	var it: String = SPOT_ITEMS.get(id, "")
	return "" if it == "" or has(it) else it

## Où est l'objet (pour l'objectif et le plan des interphones).
func spot_at(id: String) -> Vector2:
	for sp in G.fouille.spots:
		if sp.id == id: return sp.front
	return Vector2(G.player.x, G.player.z)

func reset() -> void:
	items = {}
	codes = {}
	for k in CODE_DOCS: codes[k] = "%d%d%d%d" % [randi_range(1, 9), randi_range(0, 9), randi_range(0, 9), randi_range(0, 9)]
	for r in readers: r.led.material_override = _mat_off

func state() -> Dictionary:
	return {"items": items.keys(), "codes": codes.duplicate()}

func restore(s) -> void:
	if typeof(s) != TYPE_DICTIONARY: return
	items = {}
	for k in s.get("items", []): items[String(k)] = true
	for k in s.get("codes", {}): codes[String(k)] = String(s.codes[k])
	for r in readers:
		if r.door.open: r.led.material_override = _mat_on

# ------------------------------------------------------------------ lecteurs de badge et digicodes, de chaque côté
func build() -> void:
	_mat_on = G.level.tube_mat(Color("#30ff60"), 0.9)
	_mat_off = G.level.tube_mat(Color("#ff2a10"), 0.9)
	var body := Mat.detail(Color(0.09, 0.09, 0.1), 0.2, 0.45, 30.0)
	var face := Mat.detail(Color(0.6, 0.6, 0.6), 0.9, 0.3, 30.0)
	for d in G.D.DOORS:
		var a = DOORS.get(d.id)
		if a == null or not (a.how in ["badge", "code"]): continue
		var r: Array = d.r
		var along_x: bool = (r[2] - r[0]) >= (r[3] - r[1])
		for s in [-1, 1]:
			var g := Node3D.new()
			# sur le mur, à côté de l'ouverture (côté x ou z le plus grand), face au couloir
			if along_x:
				g.position = Vector3(r[2] + 0.25, 1.3, (r[3] + 0.02) if s > 0 else (r[1] - 0.02))
				g.rotation.y = 0.0 if s > 0 else PI
			else:
				g.position = Vector3((r[2] + 0.02) if s > 0 else (r[0] - 0.02), 1.3, r[3] + 0.25)
				g.rotation.y = PI / 2 if s > 0 else -PI / 2
			G.level.add_child(g)
			var h := 0.15 if a.how == "code" else 0.12
			var vrai: Node3D = Modeles.pose(g, "objet/lecteur", Vector3(0, -h / 2.0, 0.018), 0.0, 1.1) if a.how == "code" and Cat.has("objet/lecteur") else null
			if vrai == null:
				var m := MeshInstance3D.new(); m.mesh = Bloc.box(Vector3(0.09, h, 0.03), 0.004); m.material_override = body
				m.position.z = 0.015; g.add_child(m)
			if vrai: pass                        # le vrai digicode (Sketchfab)
			elif a.how == "code":                  # 12 touches
				for i in 12:
					var kk := MeshInstance3D.new(); kk.mesh = Bloc.box(Vector3(0.018, 0.014, 0.006), 0.002)
					kk.material_override = face
					kk.position = Vector3(-0.024 + (i % 3) * 0.024, -0.05 + (i / 3) * 0.022, 0.032)
					g.add_child(kk)
			else:                                # la plaque du lecteur
				var pl := MeshInstance3D.new(); pl.mesh = Bloc.box(Vector3(0.06, 0.06, 0.004), 0.002); pl.material_override = face
				pl.position = Vector3(0, -0.015, 0.031); g.add_child(pl)
			var led := MeshInstance3D.new(); led.mesh = Bloc.box(Vector3(0.012, 0.012, 0.006), 0.002)
			led.material_override = _mat_off
			led.position = Vector3(0, h / 2 - 0.018, 0.032) if vrai == null else Vector3(0, h / 2 + 0.012, 0.03); g.add_child(led)
			readers.append({"door": d, "led": led})

func _lit(d: Dictionary) -> void:
	for r in readers:
		if r.door == d: r.led.material_override = _mat_on

# ------------------------------------------------------------------ devant une porte (shop.near_interact)
func door_it(d: Dictionary) -> Variant:
	var a: Dictionary = DOORS[d.id]
	var k: String = G.shop.key()
	var hold := "[b]Maintenir %s[/b]" % ("X" if G.inp.dev == "pad" else G.key_name("utiliser"))
	var NO: String = G.shop.NO
	match a.how:
		"badge":
			if has(a.item):
				return {"text": func(): return k + "  Passer " + ITEMS[a.item][1] + " · " + d.label, "use": _badge.bind(d)}
			return {"text": func(): return NO + "Lecteur de badge[/color] · " + d.label + " · il faut " + ITEMS[a.item][1], "use": _deny}
		"code":
			if knows(a.code):
				return {"text": func(): return k + "  Taper le code " + code(a.code) + " · " + d.label, "use": _code.bind(d)}
			return {"text": func(): return NO + "Digicode[/color] · " + d.label + " · il faut le code", "use": _deny}
		"pied":
			if has("pied_de_biche"):
				return {"text": func(): return hold + "  Forcer la porte au pied-de-biche · " + d.label, "use": _forced.bind(d),
					"hold": FORCE_S, "id": "force_" + d.id, "start": _force_start.bind(d)}
			return {"text": func(): return NO + "Porte bloquée[/color] · " + d.label + " · il faut un pied-de-biche", "use": _deny}
		"pince":
			if has("pince"):
				return {"text": func(): return hold + "  Couper la chaîne · " + d.label, "use": _forced.bind(d),
					"hold": CUT_S, "id": "pince_" + d.id, "start": _force_start.bind(d)}
			return {"text": func(): return NO + "Chaîne et cadenas[/color] · " + d.label + " · il faut une pince coupante", "use": _deny}
	return null

func _deny() -> void:
	if G.voix: G.voix.dire("door")
	Sfx.play("deny", -6.0)

func _at(d: Dictionary) -> Vector3:
	return Vector3(d.mesh.center.x, 1.3, d.mesh.center.y)

func _badge(d: Dictionary) -> void:
	Sfx.play3d("tick", _at(d), -4.0)
	_lit(d)
	G.shop.open_door(d)

func _code(d: Dictionary) -> void:
	Sfx.play3d("ui_move", _at(d), -6.0)
	_lit(d)
	G.shop.open_door(d)

func _force_start(d: Dictionary) -> void:
	Sfx.play3d("horror_metal", _at(d), -6.0)
	G.noise(_at(d), 9.0, "pas")

## Forcée : un grand bruit de métal (ceux qui sont à 24 m de marche viennent voir).
func _forced(d: Dictionary) -> void:
	Sfx.play3d("clunk", _at(d), 2.0)
	G.noise(_at(d), 24.0, "porte")
	G.shop.open_door(d)
	G.say("PORTE FORCÉE · ÇA A FAIT DU BRUIT", Color("#e8d8a8"))
