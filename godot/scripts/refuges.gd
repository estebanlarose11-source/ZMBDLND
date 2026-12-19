extends Node3D
## Refonte H7 (19 décembre 2026) : on ne sauvegarde plus qu'aux refuges (G.refuges), plus jamais tout seul ni depuis
## la pause. Un refuge, c'est un endroit où l'on peut souffler : un lit de camp dans la salle forte (sa lourde porte),
## un lit de camp chez Valcourt, un lit de la salle de soins de l'hôpital, la radio du camp médical. On ne dort pas
## avec des zombies autour (DANGER m). Dormir : l'écran s'éteint un instant, la partie est écrite (sauvegarde.gd),
## le souffle revient. À la mort : reprendre au dernier refuge (écran de fin).

const DANGER := 14.0
## id, nom, sorte (lit, radio, lit_kit = lit déjà dans le décor), x, z, orientation
const LIST := [
	["forte", "Lit de camp · salle forte", "lit", 35.5, -63.0, 0.0],
	["maison", "Lit de camp · maison de Valcourt", "lit", 70.0, 67.4, PI / 2],
	["hopital", "Lit de la salle de soins", "lit_kit", 69.4, 99.0, 0.0],
	["camp", "Radio du camp médical", "radio", 24.0, 142.5, 0.2],
]

var spots: Array = []                  # {id, name, kind, p (Vector3), yaw}
var last := ""                         # dernier refuge où l'on a dormi
var _fade_t := 0.0

func build() -> void:
	for e in LIST:
		var p := Vector3(e[3], 0.0, e[4])
		match String(e[2]):
			"lit":
				if not _free(p, e[5]): continue
				_bed(p, e[5])
			"radio":
				_radio(p + Vector3(0, 1.2, 0), e[5])
		spots.append({"id": e[0], "name": e[1], "kind": e[2], "p": p, "yaw": e[5]})

## Le lit tient-il là (1 × 2 m de sol libre) ?
func _free(p: Vector3, yaw: float) -> bool:
	var along := Vector2(sin(yaw), cos(yaw))
	for t in [-0.9, 0.0, 0.9]:
		for s in [-0.35, 0.35]:
			var q: Vector2 = Vector2(p.x, p.z) + along * t + Vector2(along.y, -along.x) * s
			if not Grid.walkable(Grid.cell_at(q.x, q.y)): return false
	return true

func _bed(p: Vector3, yaw: float) -> void:
	var g := Node3D.new()
	g.position = p; g.rotation.y = yaw
	add_child(g)
	if Cat.has("camp/lit_camp"):
		var lc: Node3D = Cat.inst("camp/lit_camp")
		g.add_child(lc)
	else:
		var m := MeshInstance3D.new()
		m.mesh = Bloc.box(Vector3(0.7, 0.45, 1.9), 0.02)
		m.material_override = Mat.detail(Color(0.24, 0.28, 0.2), 0.0, 0.9, 10.0)
		m.position.y = 0.225
		g.add_child(m)
	# sac de couchage roulé dessus
	var sb := MeshInstance3D.new()
	sb.mesh = Bloc.box(Vector3(0.62, 0.1, 1.5), 0.04)
	sb.material_override = Mat.detail(Color("#3e4d2c"), 0.0, 0.95, 10.0)
	sb.position = Vector3(0, 0.57, 0.15)
	g.add_child(sb)
	var along := Vector3(sin(yaw), 0, cos(yaw))
	var a := p - along * 1.0; var b := p + along * 1.0
	G.level.block(minf(a.x, b.x) - 0.3, minf(a.z, b.z) - 0.3, maxf(a.x, b.x) + 0.3, maxf(a.z, b.z) + 0.3, 0.56)

func _radio(p: Vector3, yaw: float) -> void:
	var g := Node3D.new()
	g.position = p; g.rotation.y = yaw
	add_child(g)
	var body := MeshInstance3D.new()
	body.mesh = Bloc.box(Vector3(0.42, 0.24, 0.26), 0.015)
	body.material_override = Mat.detail(Color("#3b4232"), 0.2, 0.7, 20.0)
	body.position.y = 0.12
	g.add_child(body)
	var face := MeshInstance3D.new()
	face.mesh = Bloc.box(Vector3(0.36, 0.16, 0.01), 0.002)
	face.material_override = Mat.detail(Color("#1b1d19"), 0.3, 0.5, 20.0)
	face.position = Vector3(0, 0.13, 0.131)
	g.add_child(face)
	var led := MeshInstance3D.new()
	led.mesh = Bloc.box(Vector3(0.025, 0.025, 0.01), 0.002)
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.3, 1.0, 0.4); lm.emission_enabled = true; lm.emission = Color(0.3, 1.0, 0.4); lm.emission_energy_multiplier = 2.0
	led.material_override = lm
	led.position = Vector3(0.14, 0.18, 0.137)
	g.add_child(led)
	var ant := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.005; cm.bottom_radius = 0.008; cm.height = 0.7
	ant.mesh = cm
	ant.material_override = Mat.detail(Color(0.1, 0.1, 0.1), 0.6, 0.5, 20.0)
	ant.position = Vector3(-0.16, 0.6, -0.08); ant.rotation.z = 0.12
	g.add_child(ant)

func near(r: Dictionary) -> bool:
	var P = G.player
	return Vector2(P.x - r.p.x, P.z - r.p.z).length() < (1.7 if r.kind != "radio" else 1.5)

## Un zombie vivant trop près ?
func danger() -> bool:
	var P = G.player
	for zb in G.zombies:
		if not is_instance_valid(zb) or ("dead" in zb and zb.dead): continue
		if Vector2(zb.x - P.x, zb.z - P.z).length() < DANGER: return true
	return false

func interact() -> Variant:
	for r in spots:
		if not near(r): continue
		var k: String = G.shop.key()
		var verb := "Dormir · sauvegarder" if r.kind != "radio" else "Appeler le camp · sauvegarder"
		if G.demo:
			return {"text": func(): return G.shop.NO + "Refuge[/color] · " + r.name + " · pas de sauvegarde en démo", "use": func(): Sfx.play("deny", -6.0)}
		if danger():
			return {"text": func(): return G.shop.NO + "Trop dangereux[/color] · des zombies rôdent", "use": func(): Sfx.play("deny", -6.0)}
		return {"text": func(): return k + "  " + verb + " [color=#a8a090]· " + r.name + "[/color]", "use": rest.bind(r)}
	return null

func rest(r: Dictionary) -> bool:
	if danger() or G.demo: return false
	last = r.id
	var P = G.player
	P.stamina = 1.0; P.winded = false
	var ok: bool = G.sauve.write("refuge " + String(r.id))
	_fade_t = 1.6
	if G.hud and G.hud.has_method("flash_black"): G.hud.flash_black(1.6)
	Sfx.play("pickup", -8.0, 0.6)
	G.say(("PARTIE SAUVEGARDÉE · " if ok else "SAUVEGARDE IMPOSSIBLE · ") + String(r.name).to_upper(), Color("#b8d8a8") if ok else Color("#ff7060"))
	return ok

func at(id: String) -> Variant:
	for r in spots:
		if r.id == id: return r
	return null

func reset() -> void:
	last = ""
