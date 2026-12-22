extends Node3D
## Étape 21 : la fouille. Des meubles et des corps qu'on fouille en maintenant E (ou X sur la manette) 1 à 1,5 s :
## une barre se remplit, on entend fouiller. Ensuite le meuble reste ouvert (porte de casier, tiroir sorti) ou vide.
##
## Les points sont placés à la main, pièce par pièce (SPOTS) : 8 à 12 par quête, là où on chercherait vraiment
## (bureaux, vestiaires, réserves, armurerie, caisses de l'armée, corps de soldats, de médecins, d'un policier, d'un
## ouvrier des égouts). Ceux qui existaient déjà dans le décor (bureaux, armoires, caisses Poly Haven) sont fouillables
## tels quels ; les casiers, trousses murales, classeurs, chevets et la commode sont faits ici (pièces taillées).
##
## Ce qu'on trouve (LOOT, une table par sorte) : souvent rien ; des munitions (plus quand on en manque, loot.hunger),
## un bien à troquer (H2), une bouteille ou une brique (étape 20), des piles pour la lampe, rarement une trousse. Un document viendra
## avec l'étape 22. Repère discret seulement de près (moins de 2,5 m) : un point pâle, pas de rayon de loin.

const NEAR := 1.45                    # distance pour fouiller (depuis l'avant du meuble)
const MARK := 2.5                     # le repère n'apparaît que plus près que ça

## sorte → nom affiché, temps de fouille (s), fait ici (« ») ou déjà dans le décor (« decor »), ou corps (type de zombie)
const KINDS := {
	"casier": ["le casier", 1.2, ""], "trousse": ["la trousse murale", 1.0, ""], "classeur": ["le classeur", 1.3, ""],
	"chevet": ["la table de chevet", 1.0, ""], "commode": ["la commode", 1.4, ""],
	"bureau": ["les tiroirs du bureau", 1.2, "decor"], "comptoir": ["le comptoir", 1.2, "decor"],
	"armoire": ["l'armoire", 1.3, "decor"], "caisse": ["la caisse", 1.2, "decor"], "cartons": ["les cartons", 1.3, "decor"],
	"caisse_mil": ["la caisse de l'armée", 1.3, "decor"], "munitions": ["la caisse de munitions", 1.0, "decor"],
	"medic": ["la boîte de soins", 1.0, "decor"], "outils": ["la caisse à outils", 1.1, "decor"],
	"corps_soldat": ["le soldat", 1.5, "soldat"], "corps_medecin": ["le médecin", 1.5, "blouse"],
	"corps_policier": ["le policier", 1.5, "policier"], "corps_ouvrier": ["l'ouvrier", 1.5, "ouvrier"],
	"corps_technicien": ["le technicien", 1.5, "ouvrier"],
}
## Ce qu'on y trouve : poids de [rien, munitions, bien à troquer (H2, troc.gd), objet à lancer, piles, trousse].
const LOOT := {
	"casier": [35, 25, 20, 10, 8, 2], "trousse": [30, 0, 5, 0, 15, 50], "classeur": [45, 3, 32, 5, 13, 2],
	"chevet": [40, 2, 25, 8, 20, 5], "commode": [40, 2, 30, 10, 15, 3], "bureau": [40, 5, 30, 8, 15, 2],
	"comptoir": [35, 3, 40, 7, 13, 2], "armoire": [35, 5, 15, 10, 10, 25], "caisse": [40, 15, 10, 20, 10, 5],
	"cartons": [40, 10, 10, 25, 10, 5], "caisse_mil": [20, 60, 7, 0, 5, 8], "munitions": [15, 75, 5, 0, 0, 5],
	"medic": [25, 0, 15, 0, 10, 50], "outils": [35, 5, 15, 20, 25, 0], "corps_soldat": [15, 55, 15, 5, 0, 10],
	"corps_medecin": [20, 0, 30, 0, 20, 30], "corps_policier": [15, 50, 25, 0, 10, 0], "corps_ouvrier": [25, 0, 25, 20, 30, 0],
	"corps_technicien": [30, 0, 25, 10, 35, 0],
}
## Les points : [id, sorte, x, hauteur du repère, z, orientation (l'avant du meuble regarde par là)]. Murs : faces des
## cases de mur (data/game.json, BUILDINGS de batiments.gd, HOUSE de campagne.gd).
const SPOTS := [
	# quêtes 1 et 2 · le complexe : sas, galeries, labo, salle du plan, salle forte, salle des machines
	["sas_technicien", "corps_technicien", 13.5, 0.3, 8.0, 2.2], ["forte_technicien", "corps_technicien", 41.0, 0.3, -61.0, 0.7],
	["sas_bureau", "bureau", 8.5, 0.85, 4.4, 0.0], ["sas_trousse", "trousse", 4.0, 1.45, 0.07, 0.0],
	["sas_casier", "casier", 17.74, 1.1, 12.3, -PI / 2], ["sas_classeur", "classeur", 17.69, 1.35, 3.5, -PI / 2], ["gal_medic", "medic", 1.4, 0.35, -16.5, 0.0],
	["gal_caisse", "caisse", 0.4, 0.35, -11.5, 0.0], ["gal_soldat", "corps_soldat", 22.0, 0.3, -23.5, 1.2], ["gal_casier", "casier", 33.74, 1.1, -24.0, -PI / 2],
	["labo_armoire", "armoire", 57.9, 1.1, -27.4, 0.0], ["labo_bureau", "bureau", 50.0, 1.05, -33.4, 0.0],
	["labo_medecin", "corps_medecin", 38.5, 0.3, -14.5, 2.6],
	["labo_classeur", "classeur", 35.31, 1.35, -30.5, PI / 2], ["labo_casier", "casier", 57.74, 1.1, -22.0, -PI / 2], ["plan_bureau", "bureau", 53.7, 0.85, -64.2, 0.0],
	["plan_casier", "casier", 61.74, 1.1, -58.5, -PI / 2], ["forte_caisse", "caisse_mil", 39.0, 0.6, -67.4, 0.0],
	["tech_outils", "outils", 22.5, 0.7, 14.9, 0.0], ["tech_soldat", "corps_soldat", 27.0, 0.3, 10.0, 2.4],
	# quête 3 · la maison du docteur Valcourt (séjour au nord, bureau du fond au sud)
	["maison_bureau", "bureau", 63.6, 0.85, 60.6, 0.0], ["maison_armoire", "armoire", 72.5, 1.1, 60.0, 0.0],
	["maison_commode", "commode", 73.77, 0.9, 66.0, -PI / 2], ["maison_trousse", "trousse", 64.5, 1.45, 65.07, 0.0],
	["maison_classeur", "classeur", 73.69, 1.35, 62.3, -PI / 2], ["maison_medecin", "corps_medecin", 68.5, 0.3, 61.8, 0.4],
	["maison_chevet", "chevet", 66.0, 0.6, 65.22, 0.0], ["maison_classeur2", "classeur", 73.69, 1.35, 67.8, -PI / 2],
	# quête 4 · la pharmacie (boutique au nord, réserve au sud)
	["pharma_comptoir", "comptoir", 9.3, 1.05, 65.1, 0.0], ["pharma_reserve", "cartons", 13.5, 0.45, 60.5, 0.0],
	["pharma_casier", "casier", 1.26, 1.1, 60.6, PI / 2], ["pharma_trousse", "trousse", 16.93, 1.45, 64.6, -PI / 2],
	["pharma_classeur", "classeur", 9.5, 1.35, 59.32, 0.0], ["pharma_soldat", "corps_soldat", 6.0, 0.3, 69.0, 0.8],
	["pharma_medecin", "corps_medecin", 8.0, 0.3, 61.3, 1.9], ["pharma_classeur2", "classeur", 16.69, 1.35, 61.0, -PI / 2],
	# quête 5 · l'hôpital (labo, accueil, salle de soins au sud ; bloc, chambres, réserve au nord)
	["hop_armoire", "armoire", 51.1, 1.1, 98.8, 0.0], ["hop_labo", "medic", 47.9, 0.95, 98.2, 0.0],
	["hop_accueil", "comptoir", 54.8, 1.05, 100.6, 0.0], ["hop_casier", "casier", 72.4, 1.1, 102.74, PI],
	["hop_trousse", "trousse", 74.0, 1.45, 102.93, PI], ["hop_chevet", "chevet", 51.6, 0.6, 111.77, PI],
	["hop_medecin", "corps_medecin", 59.0, 0.3, 108.6, 1.9], ["hop_reserve", "casier", 63.26, 1.1, 109.5, PI / 2],
	["hop_soldat", "corps_soldat", 45.0, 0.3, 108.8, 0.3],
	# quête 6 · le commissariat (bureaux à l'ouest, vestiaire, armurerie, accueil)
	["police_bureau1", "bureau", -17.4, 0.85, 59.0, 0.0], ["police_bureau2", "bureau", -16.6, 0.85, 61.7, 0.0],
	["police_casier1", "casier", -7.0, 1.1, 64.74, PI], ["police_casier2", "casier", -5.8, 1.1, 64.74, PI],
	["police_munitions", "munitions", -6.4, 0.35, 68.1, 0.0], ["police_caisse", "caisse_mil", -7.6, 0.6, 69.7, 0.0],
	["police_trousse", "trousse", -18.93, 1.45, 68.5, PI / 2], ["police_policier", "corps_policier", -15.0, 0.3, 69.3, 2.0],
	# quête 7 · les égouts et le métro
	["egout_outils1", "outils", -19.1, 0.35, 0.6, 0.0], ["egout_caisse", "caisse", -21.6, 0.45, 4.4, 0.0],
	["egout_outils2", "outils", -48.6, 0.35, -15.4, 0.0], ["egout_caisse_mil", "caisse_mil", -48.6, 0.7, -31.0, 0.0],
	["egout_ouvrier", "corps_ouvrier", -40.0, 0.3, -40.6, 1.57], ["metro_caisse_mil", "caisse_mil", -67.0, 0.7, -47.0, 0.0],
	["metro_medic", "medic", -36.0, 0.35, -48.0, 0.0], ["metro_caisse", "caisse", -58.0, 0.35, -48.5, 0.0],
	["metro_soldat", "corps_soldat", -52.0, 0.3, -48.3, 3.0],
	# quête 8 · le camp médical de l'armée
	["camp_caisse_mil", "caisse_mil", 24.0, 0.7, 142.5, 0.0], ["camp_munitions", "munitions", 25.2, 0.35, 143.2, 0.0],
	["camp_medic", "medic", 31.5, 0.35, 141.0, 0.0], ["camp_soldat", "corps_soldat", 28.0, 0.3, 145.5, 0.9],
	["camp_soldat2", "corps_soldat", 21.0, 0.3, 147.5, 2.2], ["camp_soldat3", "corps_soldat", 38.5, 0.3, 144.0, -1.1],
	["camp_medecin", "corps_medecin", 31.0, 0.3, 138.0, 0.6], ["camp_soldat4", "corps_soldat", 17.0, 0.3, 148.6, 1.5],
	# à côté (au choix) · l'école, le supermarché, la station
	["ecole_bureauA", "bureau", 43.9, 0.85, 44.0, 0.0], ["ecole_armoireA", "armoire", 46.3, 1.1, 43.2, 0.0],
	["ecole_bureauB", "bureau", 42.1, 0.85, 47.0, 0.0], ["ecole_armoireC", "armoire", 58.2, 1.1, 46.7, 0.0],
	["ecole_casier1", "casier", 48.26, 1.1, 45.5, PI / 2], ["ecole_casier2", "casier", 50.74, 1.1, 50.0, -PI / 2],
	["super_stock", "cartons", 5.0, 0.45, 110.3, 0.0], ["super_casier", "casier", 0.0, 1.1, 111.74, PI],
	["station_trousse", "trousse", -33.5, 1.45, 105.07, 0.0],
]

var spots: Array = []                 # {"id", "kind", "p" (Vector3 repère), "front" (Vector2 où l'on se tient), "done", "node", "open" (Node3D qui bouge), "mark"}
var done: Array = []                  # ids déjà fouillés (sauvegardés)
var _fix: Array = []                  # corps à recaler les premières images
var _fix_n := 15
var _mats := {}
var _built := false
var last_got: Array = []               # pour l'essai

func build() -> void:
	if _built: return
	_built = true
	_mats.acier = Mat.detail(Color(0.34, 0.40, 0.44), 0.55, 0.5, 20.0)        # tôle peinte des casiers
	_mats.gris = Mat.detail(Color(0.46, 0.47, 0.46), 0.6, 0.42, 20.0)         # classeur
	_mats.sombre = Mat.detail(Color(0.07, 0.07, 0.08), 0.4, 0.6, 20.0)
	_mats.email = Mat.detail(Color(0.86, 0.86, 0.83), 0.15, 0.3, 24.0)        # émail blanc de la trousse
	_mats.croix = Mat.detail(Color(0.08, 0.52, 0.24), 0.0, 0.45, 24.0)
	_mats.bois = Mat.detail(Color(0.40, 0.27, 0.17), 0.0, 0.62, 14.0)
	_mats.chrome = Mat.detail(Color(0.75, 0.75, 0.74), 1.0, 0.25, 30.0)
	_mats.carton = Mat.detail(Color(0.62, 0.48, 0.30), 0.0, 0.9, 18.0)
	_mats.bande = Mat.detail(Color(0.92, 0.9, 0.86), 0.0, 0.8, 30.0)
	var tous := SPOTS.duplicate()
	for s in Quartiers.data().get("spots", []):      # les quartiers : 180 meubles déjà posés dans le décor
		tous.append([s.id, s.sorte, s.x, s.h, s.z, s.yaw, s])
	tous.append_array(Club.SPOTS)
	tous.append_array(Bowling.SPOTS)
	for e in tous:
		var sp := {"id": e[0], "kind": e[1], "p": Relief.p(e[2], e[3], e[4]), "yaw": float(e[5]), "done": false,
			"node": null, "open": null, "open_alt": null, "open_k": 0.0, "mark": null}
		var kd: Array = KINDS[e[1]]
		var fw := Vector2(sin(sp.yaw), cos(sp.yaw))
		if e.size() > 6:
			sp.nom = e[6].nom; sp.cadenas = e[6].get("cadenas", false)
			sp.front = Vector2(e[6].avant_x, e[6].avant_z)
			sp.mark = _marker(sp.p + Vector3(fw.x * 0.3, 0.06, fw.y * 0.3))
			spots.append(sp)
			continue
		if kd[2] == "":
			sp.node = _make(sp)
			var fd := 0.75                       # on se tient devant, dans la case libre d'à côté (pas dans celle du meuble)
			var own := Grid.cell_at(e[2], e[4])
			while fd < 1.3:
				var fc := Grid.cell_at(e[2] + fw.x * fd, e[4] + fw.y * fd)
				if (fc != own or e[1] == "trousse") and Grid.walkable(fc): break
				fd += 0.1
			sp.front = Vector2(e[2], e[4]) + fw * fd
			if e[1] != "trousse":                # un meuble posé au sol bloque sa case (la trousse est au mur)
				var c := Grid.cell_at(e[2], e[4])
				Grid.solid[c] = maxf(Grid.solid[c], {"casier": 1.85, "classeur": 1.32, "commode": 0.85, "chevet": 0.55}[e[1]])
		elif kd[2] == "decor":
			sp.front = _free_near(Vector2(e[2], e[4]))
		else:
			var at := _free_near(Vector2(e[2], e[4]), true)
			sp.p = Vector3(at.x, e[3], at.y)
			sp.node = Zombie.corpse(self, kd[2], Vector3(at.x, 0.0, at.y), sp.yaw)
			_fix.append(sp.node)
			sp.front = at
		var off := {"casier": 0.3, "trousse": 0.1, "classeur": 0.36, "commode": 0.28, "chevet": 0.25}.get(e[1], 0.0) as float
		sp.mark = _marker(sp.p + Vector3(fw.x * off, 0.12 if off == 0.0 else 0.0, fw.y * off))
		spots.append(sp)
	Grid.invalidate_nav()

## La case libre la plus proche (on fouille depuis là) ; corps : il faut une vraie place au sol.
func _free_near(c: Vector2, body := false) -> Vector2:
	for r in range(0, 7):
		for k in (1 if r == 0 else 12):
			var q := c + Vector2.from_angle(k * TAU / 12.0) * r * 0.35
			var ok := Grid.walkable(Grid.cell_at(q.x, q.y))
			if ok and body:
				for o in [Vector2(0.6, 0), Vector2(-0.6, 0), Vector2(0, 0.6), Vector2(0, -0.6)]:
					if not Grid.walkable(Grid.cell_at(q.x + o.x, q.y + o.y)): ok = false
			if ok: return q
	return c

func _marker(p: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = "•"
	l.font_size = 64
	l.pixel_size = 0.0016
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color(1.0, 0.95, 0.82, 0.0)
	l.outline_size = 0
	l.position = p
	l.shaded = false
	add_child(l)
	return l

# ------------------------------------------------------------------ les meubles faits ici
func _bx(parent: Node3D, s: Vector3, p: Vector3, mat: Material, bev := 0.004) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Bloc.box(s, bev)
	m.material_override = mat
	m.position = p
	parent.add_child(m)
	return m

func _make(sp: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(sp.p.x, Rues.floor_y(sp.p.x, sp.p.z), sp.p.z)
	root.rotation.y = sp.yaw
	add_child(root)
	match sp.kind:
		"casier": _casier(root, sp)
		"trousse": _trousse(root, sp)
		"classeur": _classeur(root, sp)
		"chevet": _tiroirs(root, sp, Vector3(0.45, 0.55, 0.4), 1, _mats.bois)
		"commode": _tiroirs(root, sp, Vector3(1.0, 0.85, 0.45), 3, _mats.bois)
	for m in root.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return root

## Casier de vestiaire en tôle (0,6 × 1,85 × 0,5 m), porte à persiennes et poignée ; dedans, une étagère et une patère.
func _casier(r: Node3D, sp: Dictionary) -> void:
	if Cat.has("bureau/vestiaire"):
		# le vrai casier de vestiaire (Sketchfab) : on garde un des deux casiers du modèle, sa porte (pièce à part) tourne
		var m := Cat.inst("bureau/vestiaire"); m.position = Vector3(0.47, 0, 0.23); r.add_child(m)
		var door: Node3D = null
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name)
			if nm.begins_with("01"): (mi as Node3D).visible = false
			elif nm.begins_with("02_2"): door = mi
		var hg := Node3D.new(); hg.position = Vector3(-0.25, 0, 0.25); r.add_child(hg)
		if door:
			var rel := Transform3D()
			var n: Node = door
			while n != m:
				rel = (n as Node3D).transform * rel
				n = n.get_parent()
			door.get_parent().remove_child(door)
			hg.add_child(door)
			door.transform = hg.transform.affine_inverse() * m.transform * rel
			sp.open = hg; sp.open_to = -1.85; sp.open_axis = "y"
		return
	var W := 0.6; var H := 1.85; var D := 0.5
	var A: Material = _mats.acier
	_bx(r, Vector3(W, H, 0.015), Vector3(0, H / 2, -D / 2 + 0.008), A, 0.0)
	for sx in [-1.0, 1.0]: _bx(r, Vector3(0.015, H, D), Vector3(sx * (W / 2 - 0.008), H / 2, 0), A, 0.0)
	_bx(r, Vector3(W, 0.015, D), Vector3(0, H - 0.008, 0), A, 0.0)
	_bx(r, Vector3(W, 0.08, D), Vector3(0, 0.04, 0), _mats.sombre, 0.0)         # socle
	_bx(r, Vector3(W - 0.03, 0.012, D - 0.03), Vector3(0, 1.52, 0), A, 0.0)      # étagère
	_bx(r, Vector3(0.012, 0.012, 0.08), Vector3(0, 1.4, -D / 2 + 0.05), _mats.chrome, 0.0)   # patère
	var hinge := Node3D.new()
	hinge.position = Vector3(-W / 2 + 0.005, 0, D / 2)
	r.add_child(hinge)
	_bx(hinge, Vector3(W - 0.012, H - 0.1, 0.018), Vector3(W / 2 - 0.004, H / 2 + 0.035, 0.009), A, 0.003)
	for k in 6: _bx(hinge, Vector3(W * 0.55, 0.01, 0.01), Vector3(W / 2, 1.56 + k * 0.035, 0.02), _mats.sombre, 0.0)
	for k in 6: _bx(hinge, Vector3(W * 0.55, 0.01, 0.01), Vector3(W / 2, 0.22 + k * 0.035, 0.02), _mats.sombre, 0.0)
	_bx(hinge, Vector3(0.022, 0.13, 0.03), Vector3(W - 0.08, 1.02, 0.03), _mats.chrome, 0.004)
	_bx(hinge, Vector3(0.1, 0.045, 0.004), Vector3(W / 2, 1.42, 0.02), _mats.bande, 0.0)   # porte-étiquette (vide)
	sp.open = hinge; sp.open_to = -1.85; sp.open_axis = "y"

## Trousse de secours murale (0,34 × 0,4 × 0,12 m), émail blanc, croix verte ; dedans, des bandes.
func _trousse(r: Node3D, sp: Dictionary) -> void:
	if Cat.has("bureau/trousse_murale"):
		# la vraie trousse de secours murale (Sketchfab), fixée à 1,22 m, dos contre le mur
		var m := Cat.inst("bureau/trousse_murale"); m.position = Vector3(0, 1.22, 0.05); r.add_child(m)
		return
	var W := 0.34; var H := 0.4; var D := 0.12
	var y0 := 1.22
	var E: Material = _mats.email
	_bx(r, Vector3(W, H, 0.01), Vector3(0, y0 + H / 2, -D / 2 + 0.005), E, 0.0)
	for sx in [-1.0, 1.0]: _bx(r, Vector3(0.01, H, D), Vector3(sx * (W / 2 - 0.005), y0 + H / 2, 0), E, 0.0)
	for sy in [0.0, 1.0]: _bx(r, Vector3(W, 0.01, D), Vector3(0, y0 + 0.005 + sy * (H - 0.01), 0), E, 0.0)
	_bx(r, Vector3(W - 0.03, 0.008, D - 0.02), Vector3(0, y0 + H * 0.5, 0), E, 0.0)
	for k in 3: _bx(r, Vector3(0.06, 0.06, 0.06), Vector3(-0.1 + k * 0.09, y0 + 0.04, -0.01), _mats.bande, 0.01)
	var hinge := Node3D.new()
	hinge.position = Vector3(-W / 2 + 0.003, 0, D / 2)
	r.add_child(hinge)
	_bx(hinge, Vector3(W - 0.006, H - 0.006, 0.012), Vector3(W / 2, y0 + H / 2, 0.006), E, 0.003)
	_bx(hinge, Vector3(0.13, 0.04, 0.004), Vector3(W / 2, y0 + H / 2, 0.014), _mats.croix, 0.0)
	_bx(hinge, Vector3(0.04, 0.13, 0.004), Vector3(W / 2, y0 + H / 2, 0.014), _mats.croix, 0.0)
	_bx(hinge, Vector3(0.012, 0.05, 0.015), Vector3(W - 0.03, y0 + H / 2, 0.018), _mats.chrome, 0.003)
	sp.open = hinge; sp.open_to = -1.7; sp.open_axis = "y"

## Classeur de bureau en métal, 4 tiroirs (0,47 × 1,32 × 0,62 m) ; le tiroir du haut sort quand on l'a fouillé.
func _classeur(r: Node3D, sp: Dictionary) -> void:
	if Cat.has("bureau/armoire_tiroirs") and Cat.has("bureau/armoire_ouverte"):
		# le vrai classeur à tiroirs (Sketchfab) : fermé, puis la version au tiroir sorti une fois fouillé (dos alignés)
		var a := Cat.inst("bureau/armoire_tiroirs"); a.position = Vector3(0, 0, -0.09); r.add_child(a)
		var b := Cat.inst("bureau/armoire_ouverte"); b.position = Vector3(0, 0, 0.0); b.visible = false; r.add_child(b)
		sp.open = a; sp.open_alt = b; sp.open_to = 1.0; sp.open_axis = "swap"
		return
	var W := 0.47; var H := 1.32; var D := 0.62
	_bx(r, Vector3(W, H, D - 0.02), Vector3(0, H / 2, -0.01), _mats.gris, 0.008)
	for k in 3:
		var y := 0.04 + k * 0.32 + 0.15
		_bx(r, Vector3(W - 0.03, 0.29, 0.02), Vector3(0, y, D / 2 - 0.01), _mats.gris, 0.004)
		_bx(r, Vector3(0.14, 0.022, 0.03), Vector3(0, y + 0.06, D / 2 + 0.012), _mats.chrome, 0.004)
		_bx(r, Vector3(0.08, 0.035, 0.004), Vector3(0, y + 0.1, D / 2 + 0.002), _mats.bande, 0.0)
	var dr := Node3D.new()
	r.add_child(dr)
	var y := 0.04 + 3 * 0.32 + 0.15
	_bx(dr, Vector3(W - 0.03, 0.29, 0.02), Vector3(0, y, D / 2 - 0.01), _mats.gris, 0.004)
	_bx(dr, Vector3(0.14, 0.022, 0.03), Vector3(0, y + 0.06, D / 2 + 0.012), _mats.chrome, 0.004)
	_bx(dr, Vector3(0.08, 0.035, 0.004), Vector3(0, y + 0.1, D / 2 + 0.002), _mats.bande, 0.0)
	_bac(dr, Vector3(W - 0.05, 0.25, D - 0.06), Vector3(0, y - 0.02, -0.02), _mats.gris)
	for k in 6: _bx(dr, Vector3(W - 0.1, 0.2 + 0.02 * (k % 2), 0.008), Vector3(0, y - 0.03, -0.24 + k * 0.075), _mats.carton, 0.0)   # dossiers suspendus
	sp.open = dr; sp.open_to = 0.36; sp.open_axis = "z"

## Le bac d'un tiroir (ouvert par le haut) : fond, deux côtés, dos ; la façade est faite à part.
func _bac(parent: Node3D, s: Vector3, c: Vector3, mat: Material) -> void:
	var t := 0.012
	_bx(parent, Vector3(s.x, t, s.z), c + Vector3(0, -s.y / 2 + t / 2, 0), mat, 0.0)
	for sx in [-1.0, 1.0]: _bx(parent, Vector3(t, s.y, s.z), c + Vector3(sx * (s.x / 2 - t / 2), 0, 0), mat, 0.0)
	_bx(parent, Vector3(s.x, s.y, t), c + Vector3(0, 0, -s.z / 2 + t / 2), mat, 0.0)

## Chevet ou commode en bois : n tiroirs ; celui du haut sort quand on l'a fouillé.
func _tiroirs(r: Node3D, sp: Dictionary, s: Vector3, n: int, mat: Material) -> void:
	_bx(r, Vector3(s.x, s.y - 0.06, s.z - 0.02), Vector3(0, s.y / 2 + 0.03, -0.01), mat, 0.01)
	for sx in [-1.0, 1.0]: _bx(r, Vector3(0.04, 0.06, 0.04), Vector3(sx * (s.x / 2 - 0.04), 0.03, s.z / 2 - 0.05), mat, 0.004)
	var h := (s.y - 0.1) / n
	for k in n - 1:
		var y := 0.06 + h * (k + 0.5)
		_bx(r, Vector3(s.x - 0.04, h - 0.02, 0.02), Vector3(0, y, s.z / 2 - 0.01), mat, 0.004)
		_bx(r, Vector3(0.1, 0.018, 0.025), Vector3(0, y, s.z / 2 + 0.01), _mats.chrome, 0.004)
	var dr := Node3D.new()
	r.add_child(dr)
	var y := 0.06 + h * (n - 0.5)
	_bx(dr, Vector3(s.x - 0.04, h - 0.02, 0.02), Vector3(0, y, s.z / 2 - 0.01), mat, 0.004)
	_bx(dr, Vector3(0.1, 0.018, 0.025), Vector3(0, y, s.z / 2 + 0.01), _mats.chrome, 0.004)
	_bac(dr, Vector3(s.x - 0.08, h - 0.05, s.z - 0.06), Vector3(0, y - 0.01, -0.02), mat)
	sp.open = dr; sp.open_to = minf(0.3, s.z * 0.55); sp.open_axis = "z"

# ------------------------------------------------------------------ fouiller
func _spot_for_me() -> Variant:
	var P = G.player
	var me := Vector2(P.x, P.z)
	var look := Vector2(-sin(P.yaw), -cos(P.yaw))
	var best = null
	var bs := 1e9
	for sp in spots:
		if sp.done: continue
		var d: float = me.distance_to(sp.front)
		if d > NEAR: continue
		var to := Vector2(sp.p.x, sp.p.z) - me
		var face := look.dot(to.normalized()) if to.length() > 0.05 else 1.0
		if face < -0.2: continue
		var score := d - face * 0.6
		if score < bs: bs = score; best = sp
	return best

func interact() -> Variant:
	if spots.is_empty(): return null
	var sp = _spot_for_me()
	if sp == null: return null
	var kd: Array = KINDS[sp.kind]
	var k := ("Maintenir X" if G.inp.dev == "pad" else "Maintenir " + G.key_name("utiliser"))
	if sp.get("cadenas", false) and not G.acces.has("pince"):
		return {"text": func(): return "[color=#ff8070]Cadenas[/color] · %s · il faut une pince coupante" % sp.nom, "use": func(): Sfx.play("tick", -8.0)}
	if sp.get("cadenas", false): kd = [String(sp.nom) + " (couper le cadenas)", 2.4, ""]
	elif sp.has("nom"): kd = [sp.nom, kd[1], ""]
	return {"text": func(): return "[b]%s[/b]  Fouiller %s" % [k, kd[0]], "use": search.bind(sp), "hold": float(kd[1]),
		"id": sp.id, "start": _start.bind(sp)}

func _start(sp: Dictionary) -> void:
	Sfx.play3d("fouille", sp.p, -4.0)

## La fouille est finie : on ouvre, on trouve (ou pas).
func search(sp: Dictionary) -> void:
	if sp.done: return
	sp.done = true
	done.append(sp.id)
	if sp.mark: sp.mark.visible = false
	if sp.open != null: Sfx.play3d("casier", sp.p, -6.0)
	G.noise(sp.p, 2.5, "pas")                    # on fait un peu de bruit en fouillant
	var item: String = G.acces.from_spot(String(sp.id)) if G.acces else ""
	if item != "":                               # H1 : le badge, l'outil qu'on vient chercher (acces.gd)
		last_got = [item]
		G.acces.give(item)
		return
	if G.melee: G.melee.on_search(String(sp.id))
	if G.caches: G.caches.on_search(String(sp.id))   # H3 : l'arme de la cache apparaît dessus
	var got := roll(sp.kind)
	if sp.get("cadenas", false): got = ["zd", "zd", "zd", "munitions", "trousse"]     # un coffre : ça valait la peine
	last_got = got
	var paper = G.docs.from_spot(String(sp.id)) if G.docs else null
	if paper != null:                            # étape 22 : un document rangé là
		G.docs.read(paper)
		return
	if G.voix:
		if String(sp.kind).begins_with("corps"): G.voix.dire("body")
		elif "munitions" in got or "trousse" in got: G.voix.dire("find")
		elif not got.is_empty(): G.voix.dire("loot")
	if got.is_empty():
		G.say("RIEN", Color(0.72, 0.7, 0.66))
		return
	# chaque prise a son message (loot._take) : on les rassemble en une ligne
	var txt: PackedStringArray = []
	var grab := func(t: String, _c: Color): txt.append(t)
	G.message.connect(grab)
	for g in got:
		match g:
			"munitions": G.loot._take("ammo")
			"trousse":                           # H6 : trousse, bandage, attelle ou dose d'inhibiteur
				var m: String = G.bless.roll_med(sp.kind)
				if m == "trousse": G.loot._take("med")
				elif G.bless.give(m): txt.append(String(G.bless.ITEMS[m]).to_upper())
			"piles": G.loot._take("pile")
			"zd":                                # H2 : plus de Z-Dollars, un bien qui se troque
				var b: String = G.troc.find(sp.kind)
				if b == "":
					txt.append("SAC PLEIN (%s)" % ("SELECT" if G.inp.dev == "pad" else G.key_name("inventaire")))
				else:
					Sfx.play("pickup", -8.0)
					txt.append(("UN " if b in ["cafe", "cigarettes"] else "UNE ") + G.troc.name_of(b).to_upper() + " (TROC)")
			"jet":
				var j: String = "brique" if sp.kind in ["outils", "corps_ouvrier", "caisse"] or String(sp.id).begins_with("egout") else "bouteille"
				if G.bruit.give(j):
					Sfx.play("pickup", -8.0)
					txt.append(("UNE BRIQUE" if j == "brique" else "UNE BOUTEILLE") + " (%s POUR LANCER)" % ("LB" if G.inp.dev == "pad" else G.key_name("lancer")))
	G.message.disconnect(grab)
	G.loot.full_t = 0.0
	G.say(" · ".join(txt) if not txt.is_empty() else "RIEN", Color("#e8d8a8"))

## Ce qu'on trouve : un tirage dans la table de la sorte (les munitions pèsent plus quand on en manque) ; parfois un
## 2e objet.
func roll(kind: String) -> Array:
	var w: Array = LOOT[kind].duplicate()
	var h: float = G.loot.hunger()
	w[1] = float(w[1]) * (0.35 + 1.5 * h) * G.reg("munitions", "fouille")
	if G.player.battery > 85.0: w[4] = float(w[4]) * 0.3
	if not G.sac.room("brique"): w[3] = 0.0
	var out: Array = []
	var names := ["", "munitions", "zd", "jet", "piles", "trousse"]
	for n in 2:
		var tot := 0.0
		for v in w: tot += float(v)
		var r := randf() * tot
		var pick := 0
		for i in w.size():
			r -= float(w[i])
			if r <= 0.0: pick = i; break
		if pick == 0: break
		out.append(names[pick])
		w[pick] = 0.0
		w[0] = float(w[0]) * 4.0 + 40.0          # un 2e objet : rare
	return out

var _pres: Array = []
var _pres_t := 0.0
func tick(dt: float) -> void:
	if spots.is_empty(): return
	if _fix_n > 0:                               # les corps : bassin recalé sur sa place les premières images
		_fix_n -= 1
		for b in _fix:
			if is_instance_valid(b): Zombie.fix_corpse(b)
	var P = G.player
	var me := Vector3(P.x, P.y, P.z)
	# seulement les meubles proches (liste refaite quatre fois par seconde), pas toute la ville à chaque image
	_pres_t -= dt
	if _pres_t <= 0.0:
		_pres_t = 0.25
		_pres.clear()
		for sp in spots:
			if absf(sp.p.x - P.x) < MARK + 4.0 and absf(sp.p.z - P.z) < MARK + 4.0 or (sp.done and sp.open != null and sp.open_k < 1.0): _pres.append(sp)
			elif sp.mark and sp.mark.visible and not sp.done: sp.mark.modulate.a = 0.0; sp.mark.visible = false
	for sp in _pres:
		# porte ou tiroir qui s'ouvre
		if sp.done and sp.open != null and sp.open_k < 1.0:
			sp.open_k = minf(1.0, sp.open_k + dt * 2.2)
			var e := 1.0 - pow(1.0 - sp.open_k, 3.0)
			if sp.open_axis == "y": sp.open.rotation.y = sp.open_to * e
			elif sp.open_axis == "swap": sp.open.visible = e < 0.3; sp.open_alt.visible = e >= 0.3
			else: sp.open.position.z = sp.open_to * e
		# le repère : un point pâle, seulement de près
		if sp.mark and not sp.done:
			var d: float = me.distance_to(Vector3(sp.p.x, P.y, sp.p.z))
			var a := clampf((MARK - d) / 1.0, 0.0, 1.0) * 0.55
			sp.mark.modulate.a = a
			sp.mark.visible = a > 0.01

func reset() -> void:
	_pres_t = 0.0
	done.clear()
	for sp in spots: _set_done(sp, false)

func restore(ids: Array) -> void:
	_pres_t = 0.0
	done.clear()
	for sp in spots:
		_set_done(sp, String(sp.id) in ids)
		if sp.done: done.append(sp.id)

func _set_done(sp: Dictionary, v: bool) -> void:
	sp.done = v
	sp.open_k = 1.0 if v else 0.0
	if sp.open != null:
		if sp.open_axis == "y": sp.open.rotation.y = sp.open_to if v else 0.0
		elif sp.open_axis == "swap": sp.open.visible = not v; sp.open_alt.visible = v
		else: sp.open.position.z = sp.open_to if v else 0.0
	if sp.mark: sp.mark.visible = not v and sp.mark.modulate.a > 0.01
