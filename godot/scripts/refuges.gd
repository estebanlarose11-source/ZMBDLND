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
	# dans les quartiers : on y trouve un coin libre (_coin)
	["mercier", "Lit de camp · maison Mercier", "coin", -180.0, 43.0, 0.0],
	["gare", "Lit de camp · la gare", "coin", 185.0, 145.0, 0.0],
	["poste", "Lit de camp · poste militaire", "coin", 45.0, 246.0, 0.0],
]
## Ce qu'on a fait pour les autres aménage les refuges : 1 = une lampe et un chargeur, 2 = un poste de soins.
const AIDE := [[1, 15], [3, 45]]       # survivants sauvés, ou meubles fouillés
const COFFRE_MAX := 24

var spots: Array = []                  # {id, name, kind, p (Vector3), yaw}
var last := ""                         # dernier refuge où l'on a dormi
var _fade_t := 0.0
var coffre: Array = []                 # le coffre partagé : [[objet, nombre]…], le même dans tous les refuges
var niveau := 0
var _plus: Array = []                  # ce qu'on a ajouté

func build() -> void:
	for e in LIST:
		var p := Vector3(e[3], 0.0, e[4])
		if e[2] == "coin":
			var q = _coin(e[3], e[4])
			if q == null: continue
			p = q
			_bed(p, 0.0)
			spots.append({"id": e[0], "name": e[1], "kind": "lit", "p": p, "yaw": 0.0})
			continue
		match String(e[2]):
			"lit":
				if not _free(p, e[5]): continue
				_bed(p, e[5])
			"radio":
				_radio(p + Vector3(0, 1.2, 0), e[5])
		spots.append({"id": e[0], "name": e[1], "kind": e[2], "p": p, "yaw": e[5]})

## Un coin libre pour un lit dans un bâtiment des quartiers, loin de l'axe des portes.
func _coin(cx: float, cz: float) -> Variant:
	var avant := _joints(cx, cz, Vector3(9999, 0, 9999))
	for dx in [5.0, -5.0, 4.0, -4.0, 3.0, -3.0]:
		for dz in [-2.5, 2.5, -1.5, 1.5, 0.0]:
			var p := Vector3(cx + dx, 0.0, cz + dz)
			if _free(p, 0.0) and not _gene(p) and _joints(cx, cz, p) >= avant: return p
	return null

## Combien de meubles à fouiller joint-on à pied, tout près, avec un lit posé en p ? (il ne doit pas fermer une porte)
func _joints(cx: float, cz: float, p: Vector3) -> int:
	if not Grid._mask_ok: Grid._build_mask()
	var l := []
	for s in Quartiers.data().get("spots", []):
		if absf(s.avant_x - cx) < 14.0 and absf(s.avant_z - cz) < 14.0: l.append(Grid.cell_at(s.avant_x, s.avant_z))
	var q := PackedInt32Array([Grid.cell_at(cx, cz + 14.0) if Grid.walkable(Grid.cell_at(cx, cz + 14.0)) else Grid.cell_at(cx, cz)])
	var vu := {q[0]: true}
	var h := 0
	while h < q.size() and h < 4000:
		var c := q[h]; h += 1
		for k in 8:
			if not Grid._mask[c] & (1 << k): continue
			var n := c + Grid._off[k]
			var x: float = Grid.OX + (n % Grid.NX) + 0.5
			var z: float = Grid.OZ + (n / Grid.NX) + 0.5
			if vu.has(n) or absf(x - cx) > 22.0 or absf(z - cz) > 22.0 or absf(x - p.x) < 0.75 and absf(z - p.z) < 1.35: continue
			vu[n] = true; q.append(n)
	return l.filter(func(c): return [0, 1, -1, Grid.NX, -Grid.NX].any(func(d): return vu.has(c + d))).size()

## Le lit boucherait-il l'accès à un meuble à fouiller ?
func _gene(p: Vector3) -> bool:
	for s in Quartiers.data().get("spots", []):
		if absf(s.avant_x - p.x) < 1.5 and absf(s.avant_z - p.z) < 2.1: return true
	return false

func _niveau() -> int:
	var s: int = G.equipe.sauves().size() if G.equipe else 0
	var f: int = G.fouille.done.size() if G.fouille else 0
	var n := 0
	for a in AIDE:
		if s >= a[0] or f >= a[1]: n += 1
	return n

func equiper() -> void:
	for n in _plus: n.queue_free()
	_plus.clear()
	niveau = _niveau()
	if niveau < 1: return
	for r in spots:
		var base: float = 1.2 if r.kind == "radio" else 0.0
		var cote := Vector3(cos(r.yaw), 0, -sin(r.yaw)) * (0.62 if r.kind != "radio" else 0.5)
		var g := Node3D.new()
		g.position = r.p + cote + Vector3(0, base, 0)
		add_child(g); _plus.append(g)
		var caisse := MeshInstance3D.new()             # la caisse qui sert de table
		if base == 0.0:
			caisse.mesh = Bloc.box(Vector3(0.42, 0.45, 0.42), 0.012)
			caisse.material_override = Mat.of("maison_planches")
			caisse.position.y = 0.225
			g.add_child(caisse)
		var y := 0.45 if base == 0.0 else 0.0
		var bat := MeshInstance3D.new()                # la batterie et sa lampe
		bat.mesh = Bloc.box(Vector3(0.2, 0.14, 0.14), 0.01)
		bat.material_override = Mat.detail(Color(0.05, 0.3, 0.2), 0.2, 0.5, 20.0)
		bat.position = Vector3(-0.08, y + 0.07, 0.0)
		g.add_child(bat)
		var lu := OmniLight3D.new()
		lu.position = Vector3(-0.08, y + 0.35, 0.0)
		lu.light_color = Color(0.85, 1.0, 0.88); lu.light_energy = 0.7; lu.omni_range = 3.5
		lu.distance_fade_enabled = true; lu.distance_fade_begin = 22.0; lu.distance_fade_length = 6.0
		g.add_child(lu)
		if niveau >= 2:
			var tr := MeshInstance3D.new()             # la trousse du poste de soins
			tr.mesh = Bloc.box(Vector3(0.16, 0.1, 0.24), 0.012)
			tr.material_override = Mat.detail(Color(0.75, 0.74, 0.7), 0.0, 0.5, 20.0)
			tr.position = Vector3(0.11, y + 0.05, 0.0)
			g.add_child(tr)

# ------------------------------------------------------------------ le coffre partagé
func coffre_cases() -> int: return coffre.size()

func deposer(id: String) -> bool:
	if coffre.size() >= COFFRE_MAX: return false
	var n: int = G.sac.take_out(id)
	if n <= 0: return false
	coffre.append([id, n])
	Sfx.play("pickup", -8.0)
	return true

func reprendre(i: int) -> bool:
	if i < 0 or i >= coffre.size(): return false
	var e: Array = coffre[i]
	var id := String(e[0])
	if id.begins_with("mun_"):
		var k: int = G.weapons.add_loose(id.substr(4), int(e[1]))
		if k <= 0: return false
		if k < int(e[1]): e[1] = int(e[1]) - k
		else: coffre.remove_at(i)
	else:
		if not G.sac.room(id): return false
		G.sac.put_in(id)
		coffre.remove_at(i)
	Sfx.play("pickup", -8.0)
	return true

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
		if G.player.pitch < -0.75:          # regarder à ses pieds : le coffre sous le lit
			return {"text": func(): return k + "  Ouvrir le coffre [color=#a8a090]· %d/%d · le même dans tous les refuges[/color]" % [coffre.size(), COFFRE_MAX], "use": func(): G.main.open_troc("coffre")}
		return {"text": func(): return k + "  " + verb + " [color=#a8a090]· " + r.name + " · regarder en bas : le coffre[/color]", "use": rest.bind(r)}
	return null

func rest(r: Dictionary) -> bool:
	if danger() or G.demo: return false
	last = r.id
	var P = G.player
	P.stamina = 1.0; P.winded = false
	equiper()
	if niveau >= 1: P.battery = 100.0
	if niveau >= 2: P.hp = maxf(P.hp, P.hp_max * 0.75)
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
	coffre.clear()
	equiper()
