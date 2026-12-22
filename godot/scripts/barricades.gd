extends Node3D
## H12 : barricader une porte (G.barricades). Dans les bâtiments des quartiers, chaque porte peut recevoir trois
## planches (maintenir la touche « utiliser » devant l'ouverture). Les morts ne contournent pas : ils cognent dessus,
## une planche après l'autre. On peut les retirer pour ressortir. Chaque porte a ses trois planches, pas plus.

const LARGE := 2.8                      # largeur des ouvertures
const COUPS := 4                        # coups pour casser une planche
const HAUT := [0.0, 0.95, 1.45, 1.95]

var portes: Array = []                  # {id, c (Vector2), n (planches posées), reste (planches en réserve), pv, rect, bois: []}
var _beton: Material

func build() -> void:
	_beton = Mat.of("maison_planches")
	var T := [[14, 12], [18, 14], [16, 12], [16, 12], [12, 10], [16, 12]]
	for s in Quartiers.data().get("sites", []):
		var d: float = T[int(s[3])][1]
		for c in [-1, 1]:
			portes.append({"id": "%d_%d" % [int(s[0]), int(s[1]) + c], "c": Vector2(s[0], s[1] + c * d * 0.5), "n": 0, "reste": 3, "pv": COUPS, "rect": null, "bois": []})

func _planche(p: Dictionary) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = hash(p.id) + p.n
	var m := MeshInstance3D.new()
	var vraies := Modeles.mailles("objet/planche2") if Cat.has("objet/planche2") else []
	if vraies.is_empty(): m.mesh = Bloc.box(Vector3(LARGE + 0.5, 0.2, 0.035), 0.004); m.material_override = _beton
	else:                                      # une vraie planche (Sketchfab), à plat contre l'ouverture
		var v: Array = vraies[(p.n + absi(hash(p.id))) % vraies.size()]
		var bb: AABB = v[1] * (v[0] as Mesh).get_aabb(); var c := bb.get_center()
		var pl := MeshInstance3D.new(); pl.mesh = v[0]; pl.visibility_range_end = 70.0; pl.layers = 1 | 1024
		var e := Basis.from_scale(Vector3((LARGE + 0.5) / bb.size.x, 1.15, 0.7))
		pl.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * e, Vector3.ZERO) * Transform3D(Basis(), -c) * v[1]
		m.add_child(pl)
	m.position = Vector3(p.c.x + rng.randf_range(-0.08, 0.08), [0.7, 1.22, 1.72][p.n], p.c.y + [0.16, -0.16, 0.2][p.n])
	m.rotation.z = rng.randf_range(-0.09, 0.09)
	m.visibility_range_end = 70.0
	m.layers = 1 | 1024
	add_child(m)
	p.bois.append(m)

func _mur(p: Dictionary) -> void:
	if p.rect != null: Grid.debarrer(p.rect); p.rect = null
	if p.n > 0: p.rect = Grid.barrer(p.c.x - LARGE * 0.5, p.c.y - 0.12, p.c.x + LARGE * 0.5, p.c.y + 0.12, HAUT[p.n], Grid.M_BOIS)

func poser(p: Dictionary) -> void:
	if p.n >= 3 or p.reste <= 0: return
	_planche(p)
	p.n += 1; p.reste -= 1; p.pv = COUPS; p.ver = p.get("ver", 0) + 1
	_mur(p)
	Sfx.play3d("clunk", Vector3(p.c.x, 1.2, p.c.y), -2.0)
	G.noise(Vector3(p.c.x, 1.0, p.c.y), 9.0, "pas")
	if p.n == 3: G.radio.say("barri_1")

func retirer(p: Dictionary) -> void:
	if p.n <= 0: return
	p.n -= 1; p.reste += 1; p.pv = COUPS; p.ver = p.get("ver", 0) + 1
	p.bois.pop_back().queue_free()
	_mur(p)
	Sfx.play3d("clunk", Vector3(p.c.x, 1.2, p.c.y), -6.0, 0.8)

func _casse(p: Dictionary) -> void:
	p.n -= 1; p.pv = COUPS; p.ver = p.get("ver", 0) + 1
	p.bois.pop_back().queue_free()
	_mur(p)
	var at := Vector3(p.c.x, 1.3, p.c.y)
	Sfx.play3d("casier", at, 2.0, 0.7)
	for i in 3: G.fx.impact(at + Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4), 0), Vector3(0, 0, 1), Vector3(0, 0, -1), 2)

## À deux : l'autre joueur (ou un mort chez lui) a changé cette porte.
func recu(p: Dictionary, n: int, reste: int, ver: int) -> void:
	var plus: bool = n > p.n
	if n != p.n: Sfx.play3d("clunk" if plus else "casier", Vector3(p.c.x, 1.2, p.c.y), -2.0)
	while p.n < mini(n, 3): _planche(p); p.n += 1
	while p.n > maxi(n, 0): p.n -= 1; p.bois.pop_back().queue_free()
	p.reste = reste; p.pv = COUPS; p.ver = ver
	_mur(p)

## La porte barricadée contre laquelle ce zombie pousse (null sinon).
func devant(zb) -> Variant:
	for p in portes:
		if p.n > 0 and absf(zb.z - p.c.y) < 0.75 and absf(zb.x - p.c.x) < LARGE * 0.5 + 0.2: return p
	return null

## Un coup de zombie.
func coup(p: Dictionary, zb) -> void:
	p.pv -= 3 if zb.type == "brute" or zb.boss else 1
	Sfx.play3d("zhit", Vector3(p.c.x, 1.2, p.c.y), -1.0, 0.8)
	G.fx.impact(Vector3(zb.x, 1.25, p.c.y), Vector3(0, 0, signf(p.c.y - zb.z)), Vector3(0, 0, signf(zb.z - p.c.y)), 2)
	if p.pv <= 0: _casse(p)

func interact() -> Variant:
	var P = G.player
	for p in portes:
		if absf(P.x - p.c.x) > LARGE * 0.5 + 0.3 or absf(P.z - p.c.y) > 1.5 or absf(P.z - p.c.y) < 0.5: continue
		var v: Vector2 = p.c - Vector2(P.x, P.z)
		if Vector2(-sin(P.yaw), -cos(P.yaw)).dot(v.normalized()) < 0.6: continue
		var k: String = G.shop.key()
		if p.n < 3 and p.reste > 0 and not (p.n > 0 and P.pitch < -0.45):
			var regle := "  [color=#a8a090]· regarder en bas pour en retirer une[/color]" if p.n > 0 else ""
			return {"text": func(): return "%s  Barricader la porte · %d/3%s" % [k, p.n, regle], "use": poser.bind(p), "hold": 1.6, "id": "barri%s%d" % [p.id, p.n]}
		if p.n > 0:
			return {"text": func(): return "%s  Retirer une planche · %d/3" % [k, p.n], "use": retirer.bind(p), "hold": 0.8, "id": "debar%s%d" % [p.id, p.n]}
	return null

func reset() -> void:
	for p in portes:
		while p.n > 0:
			p.n -= 1
			p.bois.pop_back().queue_free()
		p.reste = 3; p.pv = COUPS; p.ver = 0
		_mur(p)

func state() -> Dictionary:
	var d := {}
	for p in portes:
		if p.n > 0 or p.reste < 3: d[p.id] = [p.n, p.reste]
	return d

func restore(d) -> void:
	reset()
	if not d is Dictionary: return
	for p in portes:
		if not d.has(p.id): continue
		for i in int(d[p.id][0]): _planche(p); p.n += 1
		p.reste = int(d[p.id][1])
		_mur(p)
