extends MultiMeshInstance3D
## La chaîne de la tronçonneuse : les maillons font le tour du guide (repère de l'arme : le guide monte le long de Y).
const BAS := 0.43; const HAUT := 0.762; const R := 0.068; const X := 0.0765; const Z := -0.081
var d := 0.0
func _ready() -> void: _place()
func _process(dt: float) -> void:
	var M = G.melee
	if M == null or M.moteur != 2 or not is_visible_in_tree(): return
	d += dt * (0.5 + 9.0 * M.regime)
	_place()
func _place() -> void:
	var l := HAUT - BAS - R; var tour := 2.0 * l + PI * R
	var n := multimesh.instance_count
	for i in n:
		var s := fposmod(d + tour * i / n, tour)
		var p: Vector2; var a := 0.0                    # (z, y)
		if s < l: p = Vector2(-R, BAS + s)
		elif s < l + PI * R:
			a = (s - l) / R; p = Vector2(-R * cos(a), BAS + l + R * sin(a))
		else: p = Vector2(R, BAS + l - (s - l - PI * R)); a = PI
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, a), Vector3(X, p.y, Z + p.x)))
