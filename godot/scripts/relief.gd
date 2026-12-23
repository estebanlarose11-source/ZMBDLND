class_name Relief
extends RefCounted
## Le relief : le Bois des Pins est sur une colline. En venant de la ville, la route monte une première fois jusqu'aux
## cabanes (2,6 m), puis une seconde jusqu'au mini-golf et au clubhouse (7,2 m).
## h(x, z) : ce qu'il faut ajouter à toute hauteur écrite « comme si tout était plat ». Partout ailleurs : 0.
## Les murs et les sols des morceaux (assets/quartiers) sont déjà montés par tools/relief.py, avec LA MÊME formule :
## changer ici = changer là-bas et relancer l'outil.

const XE := -76.0                       # le mur à l'est du bois : au-delà, plus de relief
const P1 := [16.5, 1.5, 2.6]            # première montée : z du bas, z du haut, hauteur gagnée
const P2 := [-14.5, -33.0, 4.6]         # seconde montée
const HAUT := 7.2                       # le plateau du mini-golf

## Le chapitre 2 (scripts/aero) donne ici son propre sol (sol, rayon) ; null dans le chapitre 1.
static var monde: Object = null

## Une rampe douce aux deux bouts, droite au milieu.
static func _rampe(t: float) -> float:
	if t <= 0.0: return 0.0
	if t >= 1.0: return 1.0
	const C := 0.24
	if t < C: return t * t / (2.0 * C * (1.0 - C))
	if t > 1.0 - C: return 1.0 - (1.0 - t) * (1.0 - t) / (2.0 * C * (1.0 - C))
	return (t - C * 0.5) / (1.0 - C)

static func h(x: float, z: float) -> float:
	if monde: return monde.sol(x, z)
	if x > XE or z > 16.5: return 0.0
	return P1[2] * _rampe((P1[0] - z) / (P1[0] - P1[1])) + P2[2] * _rampe((P2[0] - z) / (P2[0] - P2[1]))

## Le sol « de base » : la colline, ou l'étage du bowling ; 0 ailleurs (sang, douilles, étincelles, ceux qui sortent de terre).
static func sol(x: float, z: float) -> float:
	if monde: return monde.sol(x, z)
	return Bowling.sol(x, z) if Bowling.dans(x, z) else h(x, z)

## Le même point, posé sur le relief.
static func p(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y + h(x, z), z)

## La pente (la base à donner à un objet posé : une voiture suit la route).
static func pente(x: float, z: float) -> Basis:
	if monde: return Basis()
	var g := (h(x, z + 0.8) - h(x, z - 0.8)) / 1.6
	return Basis(Vector3.RIGHT, -atan(g)) if absf(g) > 0.001 else Basis()

## Où un rayon touche la colline (balles, regards) ; mx sinon.
static func rayon(o: Vector3, d: Vector3, mx: float) -> float:
	if monde: return monde.rayon(o, d, mx)
	var e := o + d * mx
	if (o.x > XE and e.x > XE) or (o.z > 16.5 and e.z > 16.5): return mx
	if minf(o.y, e.y) > HAUT + 0.1: return mx
	var n := clampi(int(mx * Vector2(d.x, d.z).length() / 1.5) + 1, 1, 120)
	var a := 0.0
	for k in n:
		var b := mx * (k + 1) / n
		var q := o + d * b
		if q.y < h(q.x, q.z) - 0.01:
			for i in 7:
				var m := (a + b) * 0.5
				q = o + d * m
				if q.y < h(q.x, q.z): b = m
				else: a = m
			return a
		a = b
	return mx
