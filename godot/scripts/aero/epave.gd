class_name AeroEpave
extends Node3D
## Une épave en travers de la piste nord : trop lourde pour des bras, le camion des pompiers la pousse (elle glisse et pivote).
var M: AeroMonde
var num := 0
var x := 0.0
var z := 0.0
var ry := 0.0
var L := 4.0                           # demi-longueur
var r := 1.2
var fini := false
var _dep := []
var _bruit := 0.0
const Z := -770.0                      # l'axe de la piste
const HORS := 25.0                     # à cette distance de l'axe, l'avion passe

func _init(m: AeroMonde, i: int, id: String, a: float, b: float, c: float) -> void:
	M = m; num = i; x = a; z = b; ry = c; _dep = [a, b, c]
	var t: Vector3 = M.taille(id).size; L = t.z * 0.5; r = t.x * 0.5
	add_child(M.modele(id)); placer()
func placer() -> void: position = Vector3(x, M.dehors.sol(x, z), z); rotation.y = ry
func remettre() -> void: x = _dep[0]; z = _dep[1]; ry = _dep[2]; fini = false; placer()
## Rangée sur le bas-côté (partie rechargée, ou poussée par l'autre joueur).
func ranger(s: float) -> void: fini = true; if absf(z - Z) < HORS: z = Z + s * (HORS + 2.0); placer()
func reste() -> float: return maxf(0.0, HORS - absf(z - Z))
func _cercles() -> Array:
	var u := Vector2(sin(ry), cos(ry)); var k := maxf(0.0, L - r)
	return [Vector2(x, z) + u * k, Vector2(x, z), Vector2(x, z) - u * k]

func pousser(c: AeroCamion, dt: float) -> bool:
	if Vector2(c.x - x, c.z - z).length() > 14.0: return false
	var f := c.avant(); var pire := 0.0; var n := Vector2.ZERO; var pt := Vector2.ZERO
	for o in c.cercles:
		var a: Vector2 = Vector2(c.x, c.z) + f * o
		for b in _cercles():
			var w: Vector2 = b - a; var p: float = c.rayon + r - w.length()
			if p > pire: pire = p; n = w.normalized(); pt = a + n * c.rayon
	if pire <= 0.0: return false
	if fini:                                                   # rangée : elle ne bouge plus, le camion s'arrête contre elle
		c.x -= n.x * pire; c.z -= n.y * pire; c.v *= 0.3; return true
	var u := f * signf(c.v)                                    # le pare-chocs est plat : elle part surtout dans le sens du camion
	if n.dot(u) > 0.35: var w := (n + u * 1.8).normalized(); pire /= maxf(0.5, n.dot(w)); n = w
	x += n.x * pire; z += n.y * pire
	var bras := pt - Vector2(x, z)
	ry += clampf(-(bras.x * n.y - bras.y * n.x) * pire / (L * L * 0.7), -0.05, 0.05)
	_bruit -= dt
	if _bruit <= 0.0 and absf(c.v) > 0.4:
		_bruit = randf_range(0.7, 1.2); Sfx.play3d("horror_ferraille", Vector3(pt.x, 0.8, pt.y), 0.0, randf_range(0.7, 1.0)); G.noise(Vector3(pt.x, 1, pt.y), 38.0, "cri")
	if randf() < dt * 24.0: G.fx.spark(Vector3(pt.x, 0.08, pt.y), Vector3(randf_range(-2, 2), randf_range(0.5, 2.6), randf_range(-2, 2)), randf_range(0.3, 0.7), 0.02, Color(1.0, 0.8, 0.4), Color(1.0, 0.3, 0.05), 9.0)
	placer(); return true

func repousser(p: Vector2, q := 0.36) -> Vector2:
	for c in _cercles():
		var d: float = p.distance_to(c)
		if d < r + q and d > 0.001: p = c + (p - c) / d * (r + q)
	return p
