extends "res://scripts/fouille.gd"
## Ce qu'on fouille à l'aéroport : AeroMonde.butin (valises, comptoirs, boutiques, cabines…). Le même tirage que le chapitre 1.
var M: AeroMonde
const SORTES := {
	"valise": ["cartons", "la valise"], "bar": ["comptoir", "le bar"], "bureau": ["bureau", "le bureau"], "cafe": ["comptoir", "le comptoir du café"],
	"caisse": ["comptoir", "la caisse"], "chambre": ["chevet", "la chambre"], "cuisine": ["armoire", "la cuisine"], "distributeur": ["caisse", "le distributeur"],
	"medic": ["medic", "la caisse de soins"], "munitions": ["munitions", "la caisse de munitions"], "outils": ["outils", "la caisse à outils"],
	"papier": ["bureau", "les dossiers"], "parfum": ["comptoir", "la parfumerie"], "pharma": ["medic", "le rayon pharmacie"],
	"presse": ["comptoir", "le kiosque"], "stock": ["cartons", "la réserve"],
}
func build() -> void:
	if _built: return
	_built = true
	var i := 0
	for e in M.butin:
		var s: Array = SORTES.get(e.k, ["cartons", "les affaires"])
		var p := Vector3(e.x, e.y + float(e.h), e.z)
		var sp := {"id": "aero_%d" % i, "kind": s[0], "p": p, "yaw": 0.0, "done": false, "node": null, "open": null, "open_alt": null, "open_k": 0.0,
			"mark": _marker(p + Vector3(0, 0.12, 0)), "nom": s[1], "cadenas": false, "niv": e.n, "front": Vector2(e.x, e.z), "sorte": e.k}
		sp.mark.visibility_range_end = 6.0
		spots.append(sp); i += 1
	print("FOUILLE aéroport : %d endroits" % spots.size())
func _spot_for_me() -> Variant:
	var P = G.player
	var me := Vector2(P.x, P.z)
	var vue := Vector2(-sin(P.yaw), -cos(P.yaw))
	var best = null; var bs := 1e9
	for sp in spots:
		if sp.done or sp.niv != AeroNiveau.actuel: continue
		var to := Vector2(sp.p.x, sp.p.z) - me
		var d := to.length()
		if d > 1.9: continue
		var face := vue.dot(to / d) if d > 0.05 else 1.0
		if face < 0.1: continue
		var sc := d - face * 0.6
		if sc < bs: bs = sc; best = sp
	return best
