extends Node3D
## Acte 2 : le secteur technique et la ville (demande du propriétaire du 14 décembre 2026 : « on sort dehors, on est
## dans la ville, pas dans la neige… des voitures écrasées, cassées… assez bien éclairci, qu'on voie bien »).
##
##  1. La porte SECTEUR TECHNIQUE du sas (badge du chef technicien, seulement avec le courant) mène à la salle des machines.
##  2. Ouvrir les 3 vannes rouges : la grande turbine démarre ; tenir 60 secondes pendant qu'elle monte en pression.
##  3. Le grand portail s'ouvre sur la ville (le modèle du propriétaire) : en plein jour, soleil bas et brume dorée,
##     une vallée de forêts de sapins et de montagnes tout autour (nature.gd), épaves, bidons qui brûlent, fumées,
##     barrages de l'armée. La suite de la campagne (maison du docteur, vaccin, camp médical, le Colosse) est dans
##     campagne.gd.
##
## Grille de la ville : data/ville.json (tools/ville.py). Ambiance du dehors : ciel, soleil, brume, vent (tick()).

const Batiments := preload("res://scripts/batiments.gd")
const ROOM := [19, -3, 37, 16]                # salle des machines
const PORTAL := [25, 16, 31, 17]              # grand portail (face nord du complexe, sur la ville)
const PLAY := [-38, 17, 94, 151]              # partie de la ville où l'on peut aller (le reste est bouclé)
## Étape 14 bis : le barrage de l'armée coupe la ville en deux devant le camp médical (grillage d'un bord à l'autre,
## barrages de rue). Le passage du milieu reste ouvert tant que le souterrain (égouts, métro) n'est pas construit.
const BARRAGE_Z := 116                         # rangée de cases du grillage (le grillage est à z = 116,5)
const BARRAGE_OPEN := false                     # étape 14 bis f : le barrage est fermé, on passe par le souterrain
const BARRAGE_GAP := [26, 30]                  # cases x laissées ouvertes (passage du milieu)
## Rues bloquées (épaves en feu sur l'avenue nord, bus couché dans la rue est) : x0, z0, x1, z1 des cases pleines.
const BLOCKED := [[17, 54, 39, 57], [78, 54, 94, 57]]
const TURB := [22, 4, 35, 9]                  # turbine + volant (obstacle)
const HOLD := 60.0
const S := 20.0
const OXC := 29.0
const OZC := 85.0
## vannes : x, z, direction vers la salle
const VALVES := [[19.3, 2.5, 1.0, 0.0], [28.0, -2.7, 0.0, 1.0], [36.7, 11.0, -1.0, 0.0]]
## rues : axes nord-sud (x) et est-ouest (z), en mètres
const ST_X := [-32.0, 28.0, 88.0]
const ST_Z := [24.0, 84.0, 144.0]
## bouches d'égout : les zombies sortent de là, dehors
const MANHOLES := [[-32, 58], [-32, 118], [28, 112], [58, 84], [88, 46], [88, 120], [0, 144], [60, 144], [-6, 84], [10, 24], [70, 24]]
const LAYER_OUT := 1024                      # ce qui est dehors (éclairé par le soleil)
const SOLEIL_SUR := LAYER_OUT | 4 | 2 | 8192          # ce que le soleil éclaire ; 8192 = la horde (horde.gd)

var turbine := 0                  # 0 arrêtée, 1 monte en pression, 2 tourne
var hold_t := 0.0
var valves: Array = []            # {at: Vector2, n: Vector2, open, anim, wheel, lamp}
var portal: Dictionary
var city_seen := false
var outside := 0.0                # 0 dedans → 1 dehors
var _o_applied := -1.0
var dusk := 0.0                    # étape 14 bis f : le soir tombe pendant le combat final (les projecteurs du camp comptent)
var _dusk_applied := 0.0
var _sky_dusk := -1.0
var _sky_e0 := -1.0
var _sky_out := false
var _spike_t := 0.0
var _lamps_t := -1.0              # allumage des lampadaires (s depuis l'ouverture du portail)
var rng := RandomNumberGenerator.new()

var L: Node3D                     # level
var alarm_cars: Array = []        # étape 20 : les voitures dont l'alarme marche encore (bruit.gd)
var M := {}                       # matériaux
var flywheel: Node3D
var needles: Array = []
var beacons: Array = []
var turb_snd: AudioStreamPlayer3D
var wind_snd: AudioStreamPlayer
var nature: Node3D                # la vallée : terrain, forêts, montagnes (nature.gd)
var feux: Feux                     # les feux de circulation
var hauteurs: Hauteurs             # la ville haute, les immeubles, les grues, le château d'eau
var quartiers: Quartiers           # les quartiers autour du bourg
var horde: Node3D                 # des centaines de zombies derrière le cordon (horde.gd)
var sun: DirectionalLight3D
var sky_in: Sky
var sky_out: Sky
var street_lamps: Array = []      # {light, bulb, on, k}
var fires: Array = []             # {light, base, ph}
var flares: Array = []
var floods: Array = []
var gyros: Array = []             # {light, blue_only} : gyrophares des véhicules de secours (vraies lumières, peu nombreuses)
var steam: Array = []
var city_root: Node3D
var rues: Rues                   # R2 : le sol de la ville (chaussée, trottoirs, bordures)
var maisons: Maisons             # R2 c : les maisons de la ville, refaites
var city_mats: Array = []         # matériaux de la ville (fenêtres qui s'allument avec le courant)
var _win_on := -1.0               # fenêtres allumées dans la ville (0 → 1, une à une)
var _base := {}                   # réglages de l'ambiance du dedans (pour le mélange)


# ------------------------------------------------------------------ 1. données (avant Grid.build)
static func extend_data(D: Dictionary) -> void:
	D.ZONES["technique"] = {"name": "SECTEUR D · SALLE DES MACHINES", "open": false}
	D.ZONES["ville"] = {"name": "DEHORS · LA VILLE", "open": false}
	D.ROOMS.append({"zone": "technique", "r": ROOM, "ceil": 7.5, "lamps": {"sp": 5.5, "red": 0.0, "broken": 0.08, "y": 5.3, "k": 1.7, "dim": false}})
	for d in D.DOORS:
		if d.id == "l1":
			d.erase("locked")
			d["cost"] = 2000
			d["zones"] = ["sas", "technique"]
			d["needs_power"] = true
	D.DOORS.append({"id": "portail", "r": PORTAL, "cost": 0, "locked": true, "portal": true, "hmax": 5.0, "t_open": 6.0,
		"zones": ["technique", "ville"], "label": "GRAND PORTAIL"})
	for o in [{"r": TURB, "h": 3.2, "kind": "turbine"}, {"r": [33, -3, 37, 1], "h": 3.0, "kind": "cage"},
			{"r": [20, 12, 24, 13], "h": 1.05, "kind": "desk"}, {"r": [35, 14, 37, 16], "h": 1.2, "kind": "crates"},
			{"r": [19, -3, 20, -1], "h": 1.0, "kind": "barrel"}]:
		D.OBSTACLES.append(o)
	for s in [[20, -2], [36, 2], [36, 15], [19, 15], [27, -3]]:
		D.SPAWNS.append({"zone": "technique", "x": s[0], "z": s[1]})
	for s in MANHOLES:   # le trou rond et le couvercle poussé sont dessinés ici (pas de grille carrée)
		D.SPAWNS.append({"zone": "ville", "x": s[0], "z": s[1], "nogrille": true})
	D.BOUNDS = {"x0": -198, "z0": minf(D.BOUNDS.z0, -86), "x1": 254, "z1": 316}     # avec les quartiers (quartiers.gd)


# ------------------------------------------------------------------ 2. la ville dans la grille (après Grid.build)
static func stamp_city() -> void:
	var f := FileAccess.open("res://data/ville.json", FileAccess.READ)
	if f == null:
		return
	var V: Dictionary = JSON.parse_string(f.get_as_text())
	var h := Marshalls.base64_to_raw(V.h)
	var nx := int(V.nx)
	var x0 := int(V.x0)
	var z0 := int(V.z0)
	for j in int(V.nz):
		for i in nx:
			var c := Grid.cell_at(x0 + i + 0.5, z0 + j + 0.5)
			if c < 0 or Grid.zone_of[c] != "":
				continue
			var hv := h[j * nx + i] / 10.0
			Grid.zone_of[c] = "ville"
			Grid.ceil[c] = 0.0
			Grid.solid[c] = hv if hv >= 0.3 else 0.0
			# R2 c, d : dans la boîte des rues, l'ancien modèle n'existe plus que sous les maisons rebâties
			var wx := x0 + i + 0.5
			var wz := z0 + j + 0.5
			if Rues.BOX.has_point(Vector2(wx, wz)) and not Maisons.covers(wx, wz, 0.5):
				Grid.solid[c] = 0.0
	Jardins.stamp()
	# le cordon de l'armée tout autour de la partie jouable (grillage et barrages)
	for z in range(PLAY[1], PLAY[3]):
		for x in [PLAY[0], PLAY[2] - 1]:
			_fence_cell(x, z)
	for x in range(PLAY[0], PLAY[2]):
		_fence_cell(x, PLAY[3] - 1)
	for x in range(PLAY[0] + 1, PLAY[2] - 1):
		if BARRAGE_OPEN and x >= BARRAGE_GAP[0] and x < BARRAGE_GAP[1]:
			continue
		_fence_cell(x, BARRAGE_Z)
	for r in BLOCKED:
		for z in range(r[1], r[3]):
			for x in range(r[0], r[2]):
				var c := Grid.cell_at(x + 0.5, z + 0.5)
				if c >= 0 and Grid.zone_of[c] == "ville":
					Grid.solid[c] = maxf(Grid.solid[c], 1.6)
					Grid.mat[c] = Grid.M_METAL       # R3 : barrages (véhicules, barrières)

static func _fence_cell(x: int, z: int) -> void:
	if Quartiers.breche(x + 0.5, z + 0.5): return
	var c := Grid.cell_at(x + 0.5, z + 0.5)
	if c >= 0 and Grid.zone_of[c] == "ville":
		if Grid.fence.size() != Grid.solid.size():
			Grid.fence.resize(Grid.solid.size())
			Grid.fence.fill(0)
		if Grid.solid[c] < 2.2:
			Grid.fence[c] = 1
		Grid.solid[c] = maxf(Grid.solid[c], 2.2)


# ------------------------------------------------------------------ 3. construction (après level.build)
func build() -> void:
	L = G.level
	rng.seed = 1944
	for d in G.D.DOORS:
		if d.id == "portail":
			portal = d
	_materials()
	_machine_room()
	_outside_wall()
	nature = preload("res://scripts/nature.gd").new()
	nature.name = "Nature"
	add_child(nature)
	nature.build(L, int(G.settings.quality))
	nature.visible = false
	# des incendies au loin : sur les collines, au fond de la vallée (contre-jour)
	for f in [[250.0, 900.0, 1.8, 30.0], [-520.0, 560.0, 1.4, 22.0], [760.0, 260.0, 1.2, 18.0]]:
		_smoke_column(Vector3(f[0], nature.h_at(f[0], f[1]) + 4.0, f[1]), f[2], f[3])
	_city()
	rues = Rues.new()
	rues.name = "Rues"
	add_child(rues)
	rues.build(L, int(G.settings.quality))
	for mi in rues.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 1 | LAYER_OUT
	maisons = Maisons.new()
	maisons.name = "Maisons"
	add_child(maisons)
	maisons.build(L, int(G.settings.quality))
	for gi in maisons.find_children("*", "GeometryInstance3D", true, false):
		gi.layers = 1 | LAYER_OUT
	city_mats.append(maisons.glass_mat)
	var jardins := Jardins.new()
	jardins.name = "Jardins"
	add_child(jardins)
	jardins.build(L, int(G.settings.quality))
	for gi in jardins.find_children("*", "GeometryInstance3D", true, false):
		gi.layers = 1 | LAYER_OUT
	_skyline()
	_props()
	_lights()
	# R2 d bis : panneaux, plaques de rue, abribus, poubelles, lierre (après les lampadaires et les épaves)
	var mob := Mobilier.new()
	mob.name = "Mobilier"
	add_child(mob)
	mob.build(L, int(G.settings.quality))
	for gi in mob.find_children("*", "GeometryInstance3D", true, false):
		gi.layers = 1 | LAYER_OUT
	_weather()
	quartiers = Quartiers.new()
	quartiers.name = "Quartiers"
	add_child(quartiers)
	quartiers.build(L, int(G.settings.quality))
	feux = Feux.new(); feux.name = "Feux"; add_child(feux); feux.build()
	hauteurs = Hauteurs.new(); hauteurs.name = "Hauteurs"; add_child(hauteurs); hauteurs.build(quartiers, nature)
	for n in [feux, hauteurs]:
		for gi in n.find_children("*", "GeometryInstance3D", true, false): gi.layers = 1 | LAYER_OUT
	quartiers.visible = false
	if false:                              # l'ancienne foule derrière le cordon : de vrais zombies à la place (quartiers.gd)
		horde = preload("res://scripts/horde.gd").new()
		horde.name = "Horde"
		add_child(horde)
		horde.build(int(G.settings.quality))
		horde.visible = false
	Grid.invalidate_nav()
	if G.hud: G.hud.map_dirty = true
	sky_in = G.main.env.sky
	sky_out = _make_sky()
	turb_snd = AudioStreamPlayer3D.new()
	turb_snd.position = Vector3(28, 2.5, 6.5)
	turb_snd.bus = "SFX"
	turb_snd.max_distance = 60.0
	turb_snd.unit_size = 8.0
	var ts = Sfx.pick("turbine")
	if ts is AudioStreamOggVorbis:
		ts.loop = true
	turb_snd.stream = ts
	add_child(turb_snd)
	wind_snd = AudioStreamPlayer.new()
	wind_snd.bus = "Amb"
	var ws = Sfx.pick("amb_wind")
	if ws is AudioStreamOggVorbis:
		ws.loop = true
	wind_snd.stream = ws
	wind_snd.volume_db = -80.0
	add_child(wind_snd)


func _mat(col: Color, metal: float, rough: float, emis := Color.BLACK, e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	if e > 0.0:
		m.emission_enabled = true
		m.emission = emis
		m.emission_energy_multiplier = e
	return m

func _materials() -> void:
	M.machine = Mat.of("ville_machine")
	M.red = Mat.of("ville_rouge")
	M.pipe = Mat.of("ville_tuyau")
	M.concrete = Mat.of("ville_beton")   # plus clair : le mur du complexe se voit de la rue
	M.olive = _mat(Color("#4b5236"), 0.1, 0.75)
	M.strap = _mat(Color("#2a2620"), 0.0, 0.9)
	M.gauge = _mat(Color("#e8e2cc"), 0.0, 0.5)
	M.needle = _mat(Color("#c01810"), 0.2, 0.4, Color("#ff2010"), 0.6)
	M.lamp_red = L.tube_mat(Color("#ff2a10"), 6.0)
	M.lamp_green = L.tube_mat(Color("#30ff60"), 5.0)
	M.lamp_off = L.tube_mat(Color(0.08, 0.08, 0.08), 0.0)
	M.sodium = L.tube_mat(Color("#ffb050"), 7.0)
	M.led = L.tube_mat(Color("#e6efff"), 8.0)          # lampadaires LED (blanc froid) : la ville de 2026
	# gyrophares (leur éclat change à chaque image : matériaux à part, pas ceux partagés de tube_mat)
	M.gyro_r = _mat(Color(0.5, 0.06, 0.05), 0.0, 0.3, Color("#ff1a12"), 0.4)
	M.gyro_b = _mat(Color(0.06, 0.1, 0.5), 0.0, 0.3, Color("#1a4dff"), 0.4)
	M.gyro_c = _mat(Color(0.06, 0.1, 0.5), 0.0, 0.3, Color("#2a5cff"), 0.4)
	M.ground = Mat.of("ville_sol")


func _mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	(parent if parent else self).add_child(m)
	return m

func _cyl(r0: float, r1: float, h: float, seg := 24) -> Mesh:
	return Bloc.cyl(r1, h, seg, 0.02, r0)          # R5 b : pièce taillée (scripts/bloc.gd)

func _box(x: float, y: float, z: float) -> Mesh:
	return Bloc.box(Vector3(x, y, z), 0.02)

func _label(text: String, size: int, col: Color, pos: Vector3, ry := 0.0, parent: Node3D = null) -> Label3D:
	var t: Label3D = L.label(text, size, col)
	t.position = pos
	t.rotation.y = ry
	(parent if parent else self).add_child(t)
	return t


# ------------------------------------------------------------------ la salle des machines
func _machine_room() -> void:
	var cx := (TURB[0] + TURB[2]) * 0.5 - 0.6
	var cz := (TURB[1] + TURB[3]) * 0.5
	var g := Node3D.new()
	g.position = Vector3(cx, 0, cz)
	add_child(g)
	# socle en béton
	_mi(_box(12.4, 0.5, 5.6), M.concrete, Vector3(0.6, 0.25, 0), Vector3.ZERO, g)
	# corps de la turbine (axe est-ouest), frettes, carter de la volute
	var body := _mi(_cyl(2.0, 2.0, 7.0, 32), M.machine, Vector3(0, 2.6, 0), Vector3(0, 0, PI / 2), g)
	body.name = "turbine"
	for x in [-3.4, -1.7, 0.0, 1.7, 3.4]:
		_mi(_cyl(2.14, 2.14, 0.22, 32), M.pipe, Vector3(x, 2.6, 0), Vector3(0, 0, PI / 2), g)
	_mi(_cyl(1.5, 2.0, 1.2, 32), M.machine, Vector3(-4.1, 2.6, 0), Vector3(0, 0, PI / 2), g)
	_mi(_cyl(1.0, 1.0, 1.4, 24), M.pipe, Vector3(-5.0, 2.6, 0), Vector3(0, 0, PI / 2), g)
	# pieds
	for x in [-2.6, 2.6]:
		for s in [-1, 1]:
			_mi(_box(0.6, 1.0, 0.5), M.pipe, Vector3(x, 0.95, s * 1.35), Vector3.ZERO, g)
	# conduite de vapeur qui monte au plafond
	_mi(_cyl(0.7, 0.7, 4.0, 24), M.pipe, Vector3(-1.0, 5.4, 0), Vector3.ZERO, g)
	_mi(_cyl(0.85, 0.85, 0.25, 24), M.pipe, Vector3(-1.0, 4.4, 0), Vector3.ZERO, g)
	_mi(_cyl(0.85, 0.85, 0.25, 24), M.pipe, Vector3(-1.0, 7.3, 0), Vector3.ZERO, g)
	# volant d'inertie au bout de l'arbre
	_mi(_cyl(0.28, 0.28, 2.2, 16), M.pipe, Vector3(4.6, 2.6, 0), Vector3(0, 0, PI / 2), g)
	flywheel = Node3D.new()
	flywheel.position = Vector3(5.4, 2.6, 0)
	g.add_child(flywheel)
	var tor := TorusMesh.new()
	tor.inner_radius = 1.85; tor.outer_radius = 2.3; tor.rings = 40; tor.ring_segments = 10
	_mi(tor, M.red, Vector3.ZERO, Vector3(0, 0, PI / 2), flywheel)
	for k in 6:
		var sp := _mi(_box(0.2, 3.9, 0.22), M.pipe, Vector3.ZERO, Vector3(k * PI / 6.0, 0, 0), flywheel)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_mi(_cyl(0.55, 0.55, 0.5, 20), M.pipe, Vector3.ZERO, Vector3(0, 0, PI / 2), flywheel)
	# tableau des manomètres (face au sud, vers l'entrée)
	var pan := Node3D.new()
	pan.position = Vector3(cx - 1.5, 0, cz + 3.6)
	add_child(pan)
	_mi(_box(3.2, 1.5, 0.2), M.pipe, Vector3(0, 1.45, 0), Vector3(-0.12, 0, 0), pan)
	_mi(_box(0.25, 0.4, 0.25), M.pipe, Vector3(-1.2, 0.2, 0), Vector3.ZERO, pan)
	_mi(_box(0.25, 0.4, 0.25), M.pipe, Vector3(1.2, 0.2, 0), Vector3.ZERO, pan)
	_label("PRESSION DE LA TURBINE", 40, Color("#e8e0c8"), Vector3(0, 2.05, 0.12), 0.0, pan)
	for k in 3:
		var gx := -1.0 + k * 1.0
		_mi(_cyl(0.36, 0.36, 0.06, 28), M.pipe, Vector3(gx, 1.35, 0.15), Vector3(PI / 2, 0, 0), pan)
		_mi(_cyl(0.31, 0.31, 0.02, 28), M.gauge, Vector3(gx, 1.35, 0.19), Vector3(PI / 2, 0, 0), pan)
		var nd := Node3D.new()
		nd.position = Vector3(gx, 1.35, 0.21)
		pan.add_child(nd)
		_mi(_box(0.03, 0.27, 0.01), M.needle, Vector3(0, 0.11, 0), Vector3.ZERO, nd)
		# zone rouge du cadran
		_mi(_box(0.08, 0.05, 0.005), M.needle, Vector3(gx + 0.22, 1.5, 0.2), Vector3(0, 0, -0.8), pan)
		needles.append(nd)
	# gyrophares rouges (allumés pendant la montée en pression)
	for p in [Vector3(cx - 3.0, 4.95, cz), Vector3(cx + 3.0, 4.95, cz), Vector3(28, 6.9, 15.4)]:
		var b := Node3D.new()
		b.position = p
		add_child(b)
		var bulb := _mi(_cyl(0.14, 0.17, 0.3, 12), M.lamp_off, Vector3.ZERO, Vector3.ZERO, b)
		var sl := SpotLight3D.new()
		sl.light_color = Color(1.0, 0.12, 0.05)
		sl.light_energy = 0.0
		sl.spot_range = 16.0
		sl.spot_angle = 28.0
		sl.rotation = Vector3(-0.35, 0, 0)
		sl.light_volumetric_fog_energy = 2.0
		sl.visible = false
		b.add_child(sl)
		beacons.append({"g": b, "bulb": bulb, "light": sl})
	# les 3 vannes
	for k in VALVES.size():
		var v: Array = VALVES[k]
		var at := Vector2(v[0], v[1])
		var n := Vector2(v[2], v[3])
		var vg := Node3D.new()
		vg.position = Vector3(at.x, 0, at.y)
		vg.rotation.y = atan2(n.x, n.y)
		add_child(vg)
		# conduite verticale le long du mur, coude, volant
		_mi(_cyl(0.13, 0.13, 7.5, 14), M.pipe, Vector3(0, 3.75, -0.2), Vector3.ZERO, vg)
		_mi(_cyl(0.13, 0.13, 0.7, 14), M.pipe, Vector3(0, 1.3, 0.12), Vector3(PI / 2, 0, 0), vg)
		_mi(_cyl(0.2, 0.2, 0.18, 16), M.pipe, Vector3(0, 1.3, 0.25), Vector3(PI / 2, 0, 0), vg)
		var wheel := Node3D.new()
		wheel.position = Vector3(0, 1.3, 0.5)
		vg.add_child(wheel)
		var wt := TorusMesh.new()
		wt.inner_radius = 0.26; wt.outer_radius = 0.32; wt.rings = 28; wt.ring_segments = 8
		_mi(wt, M.red, Vector3.ZERO, Vector3(PI / 2, 0, 0), wheel)
		for s in 3:
			_mi(_box(0.04, 0.58, 0.04), M.red, Vector3.ZERO, Vector3(0, 0, s * PI / 3.0), wheel)
		_mi(_cyl(0.06, 0.06, 0.12, 10), M.red, Vector3.ZERO, Vector3(PI / 2, 0, 0), wheel)
		var lamp := _mi(_cyl(0.06, 0.06, 0.1, 10), M.lamp_red, Vector3(0.45, 1.85, 0.0), Vector3(PI / 2, 0, 0), vg)
		# lampe de travail grillagée au-dessus de la vanne : on la voit de loin
		_mi(_cyl(0.16, 0.22, 0.2, 14), M.pipe, Vector3(0, 2.75, 0.35), Vector3.ZERO, vg)
		_mi(_cyl(0.11, 0.11, 0.1, 12), M.sodium, Vector3(0, 2.6, 0.35), Vector3.ZERO, vg)
		_mi(_box(0.04, 0.04, 0.6), M.pipe, Vector3(0, 2.86, 0.05), Vector3.ZERO, vg)
		var wl := OmniLight3D.new()
		wl.position = Vector3(0, 2.45, 0.6)
		wl.light_color = Color(1.0, 0.78, 0.52)
		wl.light_energy = 1.6
		wl.omni_range = 5.0
		wl.omni_attenuation = 1.4
		wl.light_volumetric_fog_energy = 0.8
		vg.add_child(wl)
		_label("VANNE %d" % (k + 1), 44, Color("#ffd84a"), Vector3(0, 2.05, 0.02), 0.0, vg)
		valves.append({"at": at + n * 0.9, "n": n, "open": false, "anim": 0.0, "wheel": wheel, "lamp": lamp, "pos": Vector3(at.x, 1.3, at.y) + Vector3(n.x, 0, n.y) * 0.5})
	# projecteurs de chantier sur trépied, tournés vers la turbine : la salle reste lisible avant la purge
	for f in [[Vector3(20.6, 0, 13.2), Vector3(26.0, 2.4, 6.5)], [Vector3(35.6, 0, -1.6), Vector3(31.0, 2.4, 6.5)]]:
		_floodlight(f[0], f[1])
	# monte-charge de secours (coin nord-est) : cage grillagée, plateforme
	var cage := Node3D.new()
	cage.position = Vector3(35, 0, -1)
	add_child(cage)
	_mi(_box(4.0, 0.25, 4.0), M.pipe, Vector3(0, 0.12, 0), Vector3.ZERO, cage)
	for p in [[-1.9, -1.9], [1.9, -1.9], [-1.9, 1.9], [1.9, 1.9]]:
		_mi(_box(0.16, 7.5, 0.16), M.pipe, Vector3(p[0], 3.75, p[1]), Vector3.ZERO, cage)
	for y in [1.1, 2.4, 3.6]:
		for s in [-1, 1]:
			_mi(_box(3.9, 0.06, 0.06), M.pipe, Vector3(0, y, s * 1.9), Vector3.ZERO, cage)
			_mi(_box(0.06, 0.06, 3.9), M.pipe, Vector3(s * 1.9, y, 0), Vector3.ZERO, cage)
	var grid: StandardMaterial3D = L.MAT.grate.duplicate()
	grid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	for s in [-1, 1]:
		var w := _mi(_box(3.8, 3.4, 0.02), L.MAT.grate, Vector3(0, 2.0, s * 1.92), Vector3.ZERO, cage)
		w.transparency = 0.0
	_label("MONTE-CHARGE DE SECOURS", 46, Color("#ffd84a"), Vector3(-1.95, 4.2, 0.0), -PI / 2, cage)
	_label("HORS SERVICE · PLUS DE FORCE", 34, Color("#ff7060"), Vector3(-1.95, 3.85, 0.0), -PI / 2, cage)
	# habillage : compresseur, groupe électrogène, armoires
	for e in [["old_military_compressor", Vector3(21.2, 0, -1.0), 1.6], ["portable_generator", Vector3(32.5, 0, 14.6), 1.3],
			["power_box_01", Vector3(19.25, 1.6, 8.6), 0.9], ["utility_box_01", Vector3(36.75, 1.2, 6.0), 0.9],
			["metal_tool_chest", Vector3(22.5, 0, 14.9), 1.1], ["propane_tank", Vector3(30.5, 0, -2.4), 1.2]]:
		var m: Node3D = L.fit(e[0], e[2], e[2], e[2])
		m.position = e[1]
		if e[1].x > 36.0: m.rotation.y = -PI / 2
		elif e[1].x < 19.5: m.rotation.y = PI / 2
		add_child(m)
	# néons de la salle suspendus à des tiges (le plafond est haut)
	for l in L.LAMPS:
		if l.zone != "technique": continue
		for s in [-0.55, 0.55]:
			var off := Vector3(s, 0, 0) if l.along == "x" else Vector3(0, 0, s)
			var top: float = 7.5
			_mi(_cyl(0.012, 0.012, top - l.pos.y, 6), M.pipe, l.pos + off + Vector3(0, (top - l.pos.y) * 0.5, 0))
	# grosses conduites au plafond, d'un mur à l'autre
	for z in [0.5, 12.5]:
		_mi(_cyl(0.35, 0.35, 18.0, 16), M.pipe, Vector3(28, 6.6, z), Vector3(0, 0, PI / 2))
	_mi(_cyl(0.25, 0.25, 19.0, 14), M.pipe, Vector3(36.2, 6.2, 6.5), Vector3(PI / 2, 0, 0))


# ------------------------------------------------------------------ le mur du complexe, côté ville, et la colline
func _wall_run(x0: float, x1: float, h: float, d: float, y: float, z: float, o: Node3D) -> void:
	var n := maxi(1, ceili((x1 - x0) / 24.0))
	var w := (x1 - x0) / n
	for k in n:
		_mi(_box(w, h, d), M.concrete, Vector3(x0 + w * (k + 0.5), y, z), Vector3.ZERO, o)

func _outside_wall() -> void:
	var o := Node3D.new()
	o.name = "Dehors"
	add_child(o)
	var H := 9.0
	# par morceaux de 24 m au plus : les lumières proches (lampes du portail, feux) éclairent bien leur morceau
	# (en PC léger, chaque objet ne prend que ses 8 lumières les plus proches de son centre)
	for seg in [[-76.6, PORTAL[0] - 0.0], [PORTAL[2] + 0.0, 132.6]]:
		_wall_run(seg[0], seg[1], H, 1.0, H * 0.5, 16.5, o)
	_mi(_box(PORTAL[2] - PORTAL[0], H - 5.0, 1.0), M.concrete, Vector3((PORTAL[0] + PORTAL[2]) * 0.5, 5.0 + (H - 5.0) * 0.5, 16.5), Vector3.ZERO, o)
	# chaperon et contreforts
	_wall_run(-76.6, 132.6, 0.5, 1.6, H + 0.25, 16.7, o)
	var x := -68.0
	while x < 131.0:
		if absf(x - 28.0) > 6.0:
			_mi(_box(1.2, H, 0.7), M.concrete, Vector3(x, H * 0.5, 17.3), Vector3.ZERO, o)
			_solid_cell(int(x) - 1, 17, H)
			_solid_cell(int(x), 17, H)
		x += 12.0
	# cadre du portail : acier, bandes de danger
	for s in [-1, 1]:
		var px: float = 28.0 + s * 3.25
		_mi(_box(0.5, 5.4, 1.3), L.MAT.dark, Vector3(px, 2.7, 16.9), Vector3.ZERO, o)
		_mi(_box(0.12, 4.8, 1.32), L.MAT.stripes, Vector3(28.0 + s * 3.05, 2.4, 16.9), Vector3.ZERO, o)
	_mi(_box(7.0, 0.5, 1.3), L.MAT.dark, Vector3(28, 5.25, 16.9), Vector3.ZERO, o)
	# inscription au-dessus du portail
	_mi(_box(9.0, 1.4, 0.1), L.MAT.dark, Vector3(28, 6.9, 17.06), Vector3.ZERO, o)
	_label("COMPLEXE DE LA COTE 412", 96, Color("#e8e0c8"), Vector3(28, 7.15, 17.13), 0.0, o)
	_label("SECTEUR D · ACCÈS DES VÉHICULES", 56, Color("#ffb020"), Vector3(28, 6.55, 17.13), 0.0, o)
	# la colline au-dessus du complexe et toute la vallée : nature.gd
	# un sol plat sous la ville (au-delà des bords du modèle) ; le terrain de la vallée le rejoint à ses bords
	var gp := PlaneMesh.new()
	gp.size = Vector2(419.0, 383.5)
	var gm := _mi(gp, M.ground, Vector3(30.0, -0.06, 207.75), Vector3.ZERO, o)
	gm.layers = 1 | LAYER_OUT
	for mi in o.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 1 | LAYER_OUT


# ------------------------------------------------------------------ la ville du propriétaire
func _city() -> void:
	var ps: PackedScene = Cat.scene("ville/ville")
	if ps == null:
		return
	var src := ps.instantiate()
	city_root = Node3D.new()
	city_root.name = "Ville"
	city_root.position = Vector3(OXC, 0, OZC)
	city_root.scale = Vector3.ONE * S
	add_child(city_root)
	var sh: Shader = load("res://shaders/city.gdshader")
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		var rel: Transform3D = L._rel(src, mi)
		var mesh: Mesh = mi.mesh
		for s in mesh.get_surface_count():
			var sm: Material = mi.get_surface_override_material(s) if mi.get_surface_override_material(s) else mesh.surface_get_material(s)
			var tex: Texture2D = null
			if sm is BaseMaterial3D:
				tex = sm.albedo_texture
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("albedo_tex", tex)
			mat.set_shader_parameter("noise_tex", L.NOISE)
			mat.set_shader_parameter("win_tex", load("res://assets/ville_fr/fenetres.png"))
			# sol de près : bitume fissuré, béton (qualité MOYENNE et plus)
			var gd_ok := int(G.settings.get("quality", 2)) >= 1 and L.tex("asphalt_02_diff") != null
			for t in [["asph", "asphalt_02"], ["crack", "cracked_concrete"], ["dirty", "dirty_concrete"],
					["siding", "weathered_plank_siding"], ["roof", "grey_roof_01"]]:
				mat.set_shader_parameter(t[0] + "_c", L.tex(t[1] + "_diff"))
				if t[0] != "dirty":
					mat.set_shader_parameter(t[0] + "_n", L.tex(t[1] + "_nor"))
			mat.set_shader_parameter("ground_detail", 1.0 if gd_ok else 0.0)
			city_mats.append(mat)
			# la ville en 16 morceaux (meilleur tri de ce qu'on voit, et peu de lumières par morceau en mode « PC léger »)
			for chunk in _split(mesh, s, rel, 4):
				var c := MeshInstance3D.new()
				c.mesh = chunk
				c.material_override = mat
				c.layers = 1 | LAYER_OUT
				city_root.add_child(c)
	src.queue_free()

## Les tours du quartier d'affaires, au fond de la ville, derrière les pavillons (la ville de 2026) : au-delà de la ville
## du propriétaire, hors de portée. Une boîte par tour (façade ambientCG à l'échelle, vitres brisées), antennes, feux rouges ;
## deux tours brûlent encore (fumée qui monte haut dans le ciel, poussée par le vent).
## [x, z, largeur, profondeur, hauteur, façade, rotation, hauteur de l'incendie (0 = pas de feu)]
const TOWERS := [[-30.0, 292.0, 26.0, 26.0, 72.0, 2, 0.1, 0.0], [6.0, 318.0, 30.0, 24.0, 112.0, 4, 0.0, 74.0], [42.0, 288.0, 24.0, 24.0, 64.0, 1, -0.2, 0.0],
	[74.0, 312.0, 34.0, 28.0, 94.0, 5, 0.05, 0.0], [108.0, 296.0, 22.0, 22.0, 58.0, 2, 0.3, 30.0], [142.0, 322.0, 28.0, 28.0, 82.0, 4, 0.0, 0.0]]
## façade : [texture, baies par tuile, vitre dans sa case (x0, x1, y0, y1)] (mesurées sur les images)
const FACADES := {1: ["Facade021A", 16.0, Vector4(0.23, 0.77, 0.06, 0.94)], 2: ["Facade022A", 12.0, Vector4(0.165, 0.84, 0.17, 0.83)],
	4: ["Facade024A", 8.0, Vector4(0.25, 0.74, 0.235, 0.765)], 5: ["Facade025A", 12.0, Vector4(0.165, 0.84, 0.18, 0.81)]}

func _skyline() -> void:
	var sh: Shader = load("res://shaders/tower.gdshader")
	M.sky_red = _mat(Color(0.5, 0.05, 0.03), 0.0, 0.4, Color("#ff1808"), 12.0)
	var k := 0
	for t in TOWERS:
		var f: Array = FACADES[t[5]]
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("fac", L.tex(f[0] + "_diff"))
		m.set_shader_parameter("grid", Vector2(f[1], 12.0))
		m.set_shader_parameter("win", f[2])
		m.set_shader_parameter("seed", float(k % 3) * 3.7 + t[5])
		m.set_shader_parameter("broken", 0.04 + 0.05 * float(k % 3))
		m.set_shader_parameter("fire", 1.0 if t[7] > 0.0 else 0.0)
		m.set_shader_parameter("fire_y", t[7])
		var g := Node3D.new()
		g.position = Vector3(t[0], 0.0, t[1] + 62.0)          # derrière le secteur militaire
		g.rotation.y = t[6]
		add_child(g)
		var b := _mi(_box(t[2], t[4], t[3]), m, Vector3(0, t[4] * 0.5, 0), Vector3.ZERO, g)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if t[7] > 0.0:
			_smoke_column(Vector3(t[0], t[7] + 2.0, t[1] + 62.0), 1.0, t[2] * 0.5)
		b.layers = 1 | LAYER_OUT
		# couronnement : édicule technique, antenne, feux rouges aux coins
		var cap := _mi(_box(t[2] * 0.5, 4.0, t[3] * 0.45), L.MAT.dark, Vector3(0, t[4] + 2.0, 0), Vector3.ZERO, g)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cap.layers = 1 | LAYER_OUT
		if t[4] > 80.0:
			var ant := _mi(_cyl(0.25, 0.4, 18.0, 8), L.MAT.dark, Vector3(0, t[4] + 13.0, 0), Vector3.ZERO, g)
			ant.layers = 1 | LAYER_OUT
			var top := _mi(SphereMesh.new(), M.sky_red, Vector3(0, t[4] + 22.4, 0), Vector3.ZERO, g)
			top.scale = Vector3.ONE * 1.6
			top.layers = 1 | LAYER_OUT
		for c in [Vector2(-1, -1), Vector2(1, 1)]:
			var lamp := _mi(SphereMesh.new(), M.sky_red, Vector3(c.x * t[2] * 0.47, t[4] + 0.6, c.y * t[3] * 0.47), Vector3.ZERO, g)
			lamp.scale = Vector3.ONE * 1.3
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lamp.layers = 1 | LAYER_OUT
		k += 1

## Coupe une surface en n × n morceaux selon x, z (sommets passés dans le repère de la ville).
func _split(mesh: Mesh, s: int, rel: Transform3D, n: int) -> Array:
	var a: Array = mesh.surface_get_arrays(s)
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if I.is_empty():
		I.resize(V.size())
		for k in V.size(): I[k] = k
	for k in V.size():
		V[k] = rel * V[k]
		if N.size() > 0: N[k] = (rel.basis * N[k]).normalized()
	var lo := Vector2(-8.2, -8.2)
	var span := 17.1
	var parts := []
	for k in n * n:
		parts.append(PackedInt32Array())
	for t in range(0, I.size(), 3):
		var c := (V[I[t]] + V[I[t + 1]] + V[I[t + 2]]) / 3.0
		# les maisons remplacées par les bâtiments où l'on entre (pharmacie, commissariat…) : on garde le sol seulement
		var ty := maxf(V[I[t]].y, maxf(V[I[t + 1]].y, V[I[t + 2]].y))
		if (ty > 0.07 and Batiments.covers(OXC + S * c.x, OZC + S * c.z, 1.2)) or (ty > 0.003 and Batiments.covers(OXC + S * c.x, OZC + S * c.z, -0.3)):
			continue
		# R2 : le sol du modèle (tout ce qui est bas) est remplacé par rues.gd dans sa boîte
		if ty <= 0.0605 and Rues.BOX.has_point(Vector2(OXC + S * c.x, OZC + S * c.z)):
			continue
		# R2 c, d : tout ce qui reste de l'ancien modèle dans la boîte (maisons, murets, clôtures) est refait
		# (maisons.gd, jardins.gd)
		if Rues.BOX.has_point(Vector2(OXC + S * c.x, OZC + S * c.z)) or Quartiers.contient(OXC + S * c.x, OZC + S * c.z):
			continue
		var ci := clampi(int((c.x - lo.x) / span * n), 0, n - 1)
		var cj := clampi(int((c.z - lo.y) / span * n), 0, n - 1)
		var p: PackedInt32Array = parts[cj * n + ci]
		p.append(I[t]); p.append(I[t + 1]); p.append(I[t + 2])
		parts[cj * n + ci] = p
	var out := []
	for p in parts:
		if p.is_empty():
			continue
		# sommets utilisés par ce morceau seulement
		var remap := {}
		var v2 := PackedVector3Array()
		var n2 := PackedVector3Array()
		var u2 := PackedVector2Array()
		var i2 := PackedInt32Array()
		for idx in p:
			if not remap.has(idx):
				remap[idx] = v2.size()
				v2.append(V[idx])
				if N.size() > 0: n2.append(N[idx])
				if U.size() > 0: u2.append(U[idx])
			i2.append(remap[idx])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v2
		if n2.size() > 0: arr[Mesh.ARRAY_NORMAL] = n2
		if u2.size() > 0: arr[Mesh.ARRAY_TEX_UV] = u2
		arr[Mesh.ARRAY_INDEX] = i2
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		# la ville est tassée en hauteur dans le shader : boîte un peu plus haute pour ne pas être coupée trop tôt
		var bb := am.get_aabb()
		am.custom_aabb = AABB(bb.position - Vector3(0, 0.1, 0), bb.size + Vector3(0, 0.2, 0))
		out.append(am)
	return out


# ------------------------------------------------------------------ épaves, barrages, débris
var _glb := {}
func glb(name: String) -> Node3D:
	if not _glb.has(name):
		_glb[name] = Cat.scene("ville/" + name)
		if _glb[name] and VILLE_TEX.has(name):
			L._retex(_glb[name], VILLE_TEX[name], "res://assets/ville_fr/")
	var ps: PackedScene = _glb[name]
	var n: Node3D = ps.instantiate() if ps else Node3D.new()
	if VEH_YAW.has(name):
		# rangé de travers dans sa scène d'origine : on le tourne pour que sa longueur soit sur +Z
		var w := Node3D.new()
		w.add_child(n)
		n.rotation.y = deg_to_rad(VEH_YAW[name])
		return w
	return n

## Véhicules de 2026 (packs Sketchfab de Comrade1280 et Renafox), posés de biais dans leurs scènes : angle qui met leur longueur
## sur +Z (rectangle le plus serré autour des sommets, mesuré une fois).
const VEH_YAW := {"police": -39.9, "ambulance": -70.1, "pompiers": -144.95, "coupe": -107.9, "suv": -104.75, "taxi": -141.95,
	"familiale": -39.35, "police_brulee": -14.1, "police_retournee": -0.9, "citadine": -36.75, "compacte": -147.5,
	"pickup": 0.0, "berline": 1.6, "tout_terrain": -72.1, "monospace": -73.35, "bus": -181.15}
## Inscriptions refaites en français (tools/ville_textures.py) : police « 17 », « SAPEURS-POMPIERS », girouette du bus.
const VILLE_TEX := {"police": [["police_4.webp", "police_4_fr.webp", ""]], "pompiers": [["pompiers_4.webp", "pompiers_4_fr.webp", ""]],
	"bus": [["bus_4.webp", "bus_4_fr.webp", ""]]}
## Rampe de gyrophares de chaque véhicule (repère du modèle à sa taille d'origine) : [centre, largeur, longueur du modèle].
const GYRO := {"police": [Vector3(0, 1.56, 0.30), 1.08, 5.17], "ambulance": [Vector3(0, 2.52, 1.05), 0.9, 6.9],
	"pompiers": [Vector3(0, 2.92, -2.48), 1.12, 8.35]}

## Un modèle posé au sol, centré, mis à la longueur voulue (plus grande dimension horizontale).
func put(name: String, length: float, x: float, z: float, ry := 0.0, tilt := Vector3.ZERO, sink := 0.0) -> Node3D:
	var o: Node3D = glb(name) if Cat.has("ville/" + name) else L.prop(name)
	var bb: AABB = L.aabb_of(o)
	# longueur négative = hauteur voulue (lampadaires)
	var k := length / maxf(0.001, maxf(bb.size.x, bb.size.z)) if length > 0.0 else -length / maxf(0.001, bb.size.y)
	var g := Node3D.new()
	g.add_child(o)
	o.scale = Vector3.ONE * k
	var c := bb.get_center() * k
	o.position = Vector3(-c.x, -bb.position.y * k - sink, -c.z)
	g.position = Vector3(x, Rues.floor_y(x, z), z)       # sur le trottoir : 12 cm plus haut que la chaussée
	g.rotation = Vector3(tilt.x, ry, tilt.z)
	add_child(g)
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 1 | LAYER_OUT
	if BLOCK.has(name):
		_solid(g, BLOCK[name])
	return g

## Ce qui bloque le passage dans la ville (marge retirée de l'emprise, en m) : épaves, barrages, bidons…
## Les papiers, plaques d'égout, pneus et bouches d'incendie ne bloquent pas.
const BLOCK := {"carcasses": 0.3, "covered_car": 0.15, "police": 0.15, "ambulance": 0.15, "pompiers": 0.15, "coupe": 0.15, "suv": 0.15,
	"taxi": 0.15, "familiale": 0.15, "police_brulee": 0.15, "police_retournee": 0.15, "citadine": 0.15, "compacte": 0.15,
	"pickup": 0.15, "berline": 0.15, "tout_terrain": 0.15, "monospace": 0.15, "bus": 0.2, "sacs": 0.3, "treteau": 0.1, "gravats": 0.35, "briques": 0.3,
	"concrete_road_barrier": 0.05, "concrete_road_barrier_02": 0.05, "barrel_stove": 0.0, "metal_trash_can": 0.0,
	"utility_box_02": 0.0, "street_lamp_01": 0.0}

## Marque dans la grille les cases sous un objet posé (rectangle tourné de son emprise) ; un petit objet prend sa case.
func _solid(g: Node3D, shrink: float) -> void:
	var bb: AABB = L.aabb_of(g)
	var h := clampf(bb.size.y, 0.4, 3.0)
	if absf(g.rotation.x) > 0.05 or absf(g.rotation.z) > 0.05:
		_solid_tilted(g, bb, shrink)
		return
	var inv := g.global_transform.affine_inverse()
	var r := maxf(bb.size.x, bb.size.z) * 0.75 + 1.0
	var p0 := g.global_position
	var n := 0
	for z in range(floori(p0.z - r), ceili(p0.z + r)):
		for x in range(floori(p0.x - r), ceili(p0.x + r)):
			var q := inv * Vector3(x + 0.5, 0.0, z + 0.5)
			if q.x < bb.position.x + shrink or q.x > bb.end.x - shrink or q.z < bb.position.z + shrink or q.z > bb.end.z - shrink:
				continue
			n += _solid_cell(x, z, h)
	if n == 0:
		# petit objet (bidon, borne, lampadaire) : un cercle de sa taille, si la case était libre
		var c0 := Grid.cell_at(p0.x, p0.z)
		if c0 >= 0 and Grid.zone_of[c0] == "ville" and Grid.solid[c0] < 0.3:
			Grid.add_post(p0.x, p0.z, minf(bb.size.x, bb.size.z) * 0.5 + 0.04)
			Grid.solid[c0] = maxf(Grid.solid[c0], h)
		else:
			_solid_cell(floori(p0.x), floori(p0.z), h)

## E3 : un objet penché ou couché (bus sur le flanc, voiture retournée) : le plan du sol, ramené dans son repère,
## ne tombait plus dans sa boîte et laissait des bandes bloquées sans rien autour. On remplit sa boîte de points
## (tous les 25 cm), on les ramène dans le monde, et une case est bloquée si assez de points de l'objet y sont, entre
## 0,2 m et 2 m au-dessus du sol.
func _solid_tilted(g: Node3D, bb: AABB, shrink: float) -> void:
	var xf := g.global_transform
	var lo := bb.position + Vector3(shrink, shrink, shrink) + Vector3.ONE * 0.1
	var hi := bb.end - Vector3(shrink, shrink, shrink) - Vector3.ONE * 0.1
	var hits := {}
	var top := {}
	var st := 0.25
	var x := lo.x
	while x <= hi.x:
		var y := lo.y
		while y <= hi.y:
			var z := lo.z
			while z <= hi.z:
				var w := xf * Vector3(x, y, z)
				var fy := Rues.floor_y(w.x, w.z)
				if w.y > fy + 0.2 and w.y < fy + 2.0:
					var key := Vector2i(floori(w.x), floori(w.z))
					hits[key] = hits.get(key, 0) + 1
					top[key] = maxf(top.get(key, 0.0), w.y - fy)
				z += st
			y += st
		x += st
	var n := 0
	for key in hits:
		if hits[key] >= 30:
			n += _solid_cell(key.x, key.y, clampf(top[key] + 0.4, 0.4, 3.0))
	if n == 0:
		_solid_cell(floori(xf.origin.x), floori(xf.origin.z), 1.0)

func _solid_cell(x: int, z: int, h: float) -> int:
	var c := Grid.cell_at(x + 0.5, z + 0.5)
	if c < 0 or Grid.zone_of[c] != "ville":
		return 0
	Grid.solid[c] = maxf(Grid.solid[c], h)
	return 1

func _props() -> void:
	# le convoi qui évacuait la ville (police en tête, ambulance, pompiers), attaqué sur la grande rue qui part du portail ;
	# les gyrophares tournent encore. Carrosseries ternies et poussiéreuses (_soak) : abandonnées depuis des semaines.
	_gyro(_wet(put("police", 5.0, 25.4, 40.0, 0.5, Vector3(0, 0, 0.03))), "police", true)
	_gyro(_wet(put("ambulance", 6.4, 31.0, 61.0, -0.35)), "ambulance", true)
	_soak(put("carcasses", 4.4, 27.0, 86.0, 0.8), 0.55)   # tôles brûlées : sombres
	alarm_cars.append(_wet(put("coupe", 4.3, -29.8, 50.0, 0.12)))
	_wet(put("suv", 4.7, 86.5, 60.0, PI - 0.2))
	_gyro(_wet(put("pompiers", 7.4, 53.5, 86.0, PI / 2 + 0.35)), "pompiers", true)
	put("police_retournee", 5.0, 4.0, 22.5, PI / 2 - 0.2)
	_wet(put("taxi", 4.9, 86.5, 131.0, PI / 2 + 0.3, Vector3(0, 0, 0.04)))   # hors de la zone d'atterrissage (70, 142)
	put("police_brulee", 5.0, -24.0, 146.5, -PI / 2 + 0.15)
	_wet(put("familiale", 4.5, 31.5, 124.0, 0.25))
	# voitures abandonnées au bord des trottoirs, et un bus de ligne en travers de la rue
	for c in [["citadine", 4.0, -28.0, 70.0, 0.05], ["compacte", 3.4, -28.4, 104.0, PI + 0.1], ["pickup", 5.2, 32.5, 108.0, -0.15],
			["berline", 4.4, 68.0, 79.6, PI / 2 + 0.08], ["tout_terrain", 4.0, 84.0, 100.0, PI - 0.1],
			["monospace", 4.6, 10.0, 147.5, -PI / 2 + 0.06], ["bus", 10.0, -12.0, 22.0, PI / 2 + 0.2]]:
		if _free(c[2], c[3], 1.5):
			var car := _wet(put(c[0], c[1], c[2], c[3], c[4]))
			if c[0] in ["berline", "pickup"]: alarm_cars.append(car)   # étape 20 : l'alarme marche encore
	# cordon de l'armée : grillage tout autour, et barrages là où les rues continuent
	_fence()
	_barrage()
	_blocked_streets()
	# les cinq autres rues sont ouvertes : on va dans les quartiers par là
	for b in [[PLAY[0] - 2.5, 144.0, PI / 2], [PLAY[2] + 2.5, 144.0, PI / 2], [-32.0, PLAY[3] + 2.5, 0.0], [88.0, PLAY[3] + 2.5, 0.0]]:
		_roadblock(b[0], b[1], b[2])
	# gravats, briques, papiers sur la chaussée
	for k in 26:
		var sx: float = ST_X[rng.randi() % 3] + rng.randf_range(-4.0, 4.0)
		var sz: float = rng.randf_range(30.0, 145.0)
		if rng.randf() < 0.5:
			var t := sx; sx = rng.randf_range(-30.0, 86.0); sz = ST_Z[rng.randi() % 3] + rng.randf_range(-4.0, 4.0)
		var kind: String = ["gravats", "briques", "papiers", "papiers"][k % 4]
		if not _free(sx, sz, 2.0): continue
		var dn := put(kind, rng.randf_range(1.6, 2.8) if kind != "papiers" else rng.randf_range(1.2, 1.8), sx, sz, rng.randf() * TAU)
		if kind == "papiers": _soak(dn, 0.5)           # papiers salis : pas des feuilles blanches qui brillent
	# fissures et taches sur le bitume
	for k in 40:
		var sx: float = ST_X[k % 3] + rng.randf_range(-4.5, 4.5)
		var sz: float = rng.randf_range(24.0, 146.0)
		if k % 2 == 0:
			sx = rng.randf_range(-34.0, 90.0); sz = ST_Z[k % 3] + rng.randf_range(-4.5, 4.5)
		var nm: String = ["crack_0", "crack_1", "crack_2", "dirt_0", "dirt_1", "soot_0", "blood_floor_0", "floor_patch"][rng.randi() % 8]
		L.floor_decal(nm, sx, sz, rng.randf_range(1.6, 3.5), rng.randf() * TAU, Color(0.8, 0.8, 0.8))
	# poubelles, bouches d'incendie, pneus
	for e in [["metal_trash_can", 20.0, 30.5], ["fire_hydrant", 34.5, 47.0], ["old_tyre", 29.5, 57.0], ["metal_trash_can", -26.5, 78.0],
			["fire_hydrant", 82.5, 91.0], ["trashbag", 33.8, 92.0], ["trashbag", -27.0, 96.0], ["old_tyre", 61.0, 81.0],
			["utility_box_02", 21.5, 77.5], ["covered_car", 50.0, 140.5], ["rusted_wheel_rim_01", 24.0, 66.0]]:
		var sz := 1.0
		match e[0]:
			"covered_car": sz = 4.6
			"utility_box_02": sz = 1.2
			"old_tyre": sz = 0.8
			"trashbag": sz = 0.9
			"metal_trash_can": sz = 0.75
			"fire_hydrant": sz = 0.5
			"rusted_wheel_rim_01": sz = 0.6
		put(e[0], sz, e[1], e[2], rng.randf() * TAU if e[0] != "covered_car" else PI / 2)
	# R2 d : bancs et bacs à fleurs (laissés à l'abandon) devant l'école, la pharmacie et l'hôpital
	for e in [["painted_wooden_bench", 1.2, 46.0, 35.4, 0.0], ["painted_wooden_bench", 1.2, 70.0, 35.6, 0.05],
			["planter_box_02", 1.25, 42.0, 35.6, 0.0], ["planter_box_02", 1.25, 74.0, 35.6, 0.0],
			["planter_box_01", 0.9, 2.5, 74.8, 0.0], ["planter_box_01", 0.9, 15.5, 74.8, 0.0],
			["painted_wooden_bench", 1.2, 52.0, 95.2, PI], ["painted_wooden_bench", 1.2, 66.0, 95.4, PI + 0.1],
			["planter_box_02", 1.25, 48.0, 95.4, 0.0], ["planter_box_02", 1.25, 70.0, 95.3, 0.0]]:
		if _free(e[2], e[3], 1.0):
			put(e[0], e[1], e[2], e[3], e[4])
	# plaques d'égout (les brèches de dehors) : couvercle poussé de côté, trou noir
	for m in MANHOLES:
		var hole := MeshInstance3D.new()
		var cm := _cyl(0.55, 0.55, 0.02, 20)
		hole.mesh = cm
		hole.material_override = L.MAT.hole
		hole.position = Vector3(m[0] + 0.5, 0.005, m[1] + 0.5)
		add_child(hole)
		put("water_manhole_cover", 1.15, m[0] + 1.2, m[1] + 0.9, rng.randf() * TAU, Vector3(0.0, 0, 0.0), 0.0)

## Carrosserie ternie et couverte de poussière (abandonnée depuis des semaines ; renvoie le véhicule).
func _wet(g: Node3D) -> Node3D:
	_soak(g, 0.8)
	return g

## Rampe de gyrophares qui clignote sur un véhicule de secours (deux pavés lumineux par-dessus ceux du modèle) :
## police rouge et bleu, ambulance et pompiers bleus (comme en France). « real » = une vraie lumière qui balaie la rue (3 au plus).
func _gyro(g: Node3D, name: String, real: bool) -> void:
	var d: Array = GYRO[name]
	var k: float = (g.get_child(0) as Node3D).scale.x
	var at: Vector3 = d[0] * k
	var w: float = d[1] * k
	var two := name == "police"
	for s in [-1, 1]:
		var m: Material = (M.gyro_r if s < 0 else M.gyro_b) if two else M.gyro_c
		var b := _mi(_box(w * 0.47, 0.1, 0.22), m, at + Vector3(s * w * 0.255, 0.0, 0.0), Vector3.ZERO, g)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.layers = 1 | LAYER_OUT
	if real:
		var o := OmniLight3D.new()
		o.position = at + Vector3(0, 0.3, 0)
		o.light_color = Color(0.16, 0.32, 1.0)
		o.light_energy = 0.0
		o.omni_range = 12.0
		o.omni_attenuation = 1.3
		o.light_volumetric_fog_energy = 2.2
		o.light_specular = 1.0
		o.shadow_enabled = false
		o.distance_fade_enabled = true
		o.distance_fade_begin = 60.0
		o.distance_fade_length = 12.0
		o.visible = false
		g.add_child(o)
		gyros.append({"light": o, "two": two})

func _free(x: float, z: float, r: float) -> bool:
	for dx in [-r, 0.0, r]:
		for dz in [-r, 0.0, r]:
			var c := Grid.cell_at(x + dx, z + dz)
			if c < 0 or Grid.solid[c] >= 0.3:
				return false
	for m in MANHOLES:
		if Vector2(x - m[0], z - m[1]).length() < 3.0: return false
	return true

func _fence() -> void:
	var ps: PackedScene = null
	var p: String = Cat.path("ph/modular_chainlink_fence")
	if ResourceLoader.exists(p):
		ps = load(p)
	var post := _box(0.1, 2.6, 0.1)
	var wire := Mat.of("complexe_metal")          # R5 b : poteaux en acier galvanisé
	var mesh_tex := _chain_tex()
	var cm := StandardMaterial3D.new()
	cm.albedo_texture = mesh_tex
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	cm.alpha_scissor_threshold = 0.4
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.metallic = 0.7
	cm.roughness = 0.45
	cm.uv1_scale = Vector3(1.0, 1.0, 1.0)
	var lines := [[Vector2(PLAY[0] + 0.5, PLAY[1] + 0.6), Vector2(PLAY[0] + 0.5, PLAY[3] - 0.5)],
		[Vector2(PLAY[2] - 0.5, PLAY[1] + 0.6), Vector2(PLAY[2] - 0.5, PLAY[3] - 0.5)],
		[Vector2(PLAY[0] + 0.5, PLAY[3] - 0.5), Vector2(PLAY[2] - 0.5, PLAY[3] - 0.5)]]
	var bz := BARRAGE_Z + 0.5
	if BARRAGE_OPEN:
		lines.append([Vector2(PLAY[0] + 1.0, bz), Vector2(BARRAGE_GAP[0], bz)])
		lines.append([Vector2(BARRAGE_GAP[1], bz), Vector2(PLAY[2] - 1.0, bz)])
	else:
		lines.append([Vector2(PLAY[0] + 1.0, bz), Vector2(PLAY[2] - 1.0, bz)])
	var posts := MultiMesh.new()
	posts.transform_format = MultiMesh.TRANSFORM_3D
	posts.mesh = post
	var xf := []
	var panels := []
	for ln in lines:
		var a: Vector2 = ln[0]
		var b: Vector2 = ln[1]
		var n := int(ceil(a.distance_to(b) / 3.0))
		for k in n:
			var p0 := a.lerp(b, float(k) / n)
			var p1 := a.lerp(b, float(k + 1) / n)
			var mid := (p0 + p1) * 0.5
			var c := Grid.cell_at(mid.x, mid.y)
			if Quartiers.breche(mid.x, mid.y): continue        # passage ouvert
			if c >= 0 and Grid.solid[c] >= 3.0:
				continue          # une maison : pas de grillage au travers
			xf.append(Transform3D(Basis(), Vector3(p0.x, 1.3, p0.y)))
			panels.append([p0, p1])
	posts.instance_count = xf.size()
	for k in xf.size():
		posts.set_instance_transform(k, xf[k])
	var pm := MultiMeshInstance3D.new()
	pm.multimesh = posts
	pm.material_override = wire
	pm.layers = 1 | LAYER_OUT
	add_child(pm)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wires := SurfaceTool.new()
	wires.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pp in panels:
		var a: Vector2 = pp[0]
		var b: Vector2 = pp[1]
		var len := a.distance_to(b)
		var q := [Vector3(a.x, 0.05, a.y), Vector3(b.x, 0.05, b.y), Vector3(b.x, 2.4, b.y), Vector3(a.x, 2.4, a.y)]
		var uv := [Vector2(0, 2.4), Vector2(len, 2.4), Vector2(len, 0), Vector2(0, 0)]
		var nrm := Vector3(b.y - a.y, 0, a.x - b.x).normalized()
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nrm); st.set_uv(uv[i]); st.add_vertex(q[i])
		# fil barbelé en haut (deux fils tendus)
		for y in [2.5, 2.62]:
			var o := Vector3(0, 0.012, 0)
			var A := Vector3(a.x, y, a.y)
			var B := Vector3(b.x, y, b.y)
			for i in [[A - o, B - o, B + o], [A - o, B + o, A + o]]:
				for v in i:
					wires.set_normal(Vector3.UP); wires.add_vertex(v)
	var fm := MeshInstance3D.new()
	fm.mesh = st.commit()
	fm.material_override = cm
	fm.layers = 1 | LAYER_OUT
	add_child(fm)
	var wm := MeshInstance3D.new()
	wm.mesh = wires.commit()
	var wmat := wire.duplicate()
	wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wm.material_override = wmat
	wm.layers = 1 | LAYER_OUT
	add_child(wm)
	# panneaux de l'armée sur le grillage
	for s in [[PLAY[0] + 0.62, 60.0, PI / 2], [PLAY[2] - 0.62, 110.0, -PI / 2], [10.0, PLAY[3] - 0.62, PI], [60.0, PLAY[3] - 0.62, PI],
			[-34.0, BARRAGE_Z + 0.38, PI], [38.0, BARRAGE_Z + 0.38, PI], [84.0, BARRAGE_Z + 0.38, PI]]:
		var g := Node3D.new()
		g.position = Vector3(s[0], 1.5, s[1])
		g.rotation.y = s[2]
		add_child(g)
		var pl := _mi(_box(1.6, 0.8, 0.03), _mat(Color("#d8d0b0"), 0.2, 0.7), Vector3.ZERO, Vector3.ZERO, g)
		pl.layers = 1 | LAYER_OUT
		_label("ZONE INTERDITE", 42, Color("#b01810"), Vector3(0, 0.12, 0.02), 0.0, g)
		_label("QUARANTAINE · ARMÉE", 30, Color("#202020"), Vector3(0, -0.14, 0.02), 0.0, g)

## Texture de grillage (losanges de fil), transparente entre les fils.
func _chain_tex() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in n:
		for x in n:
			var u := float(x) / n * 4.0
			var v := float(y) / n * 4.0
			var d1 := absf(fposmod(u + v, 1.0) - 0.5)
			var d2 := absf(fposmod(u - v, 1.0) - 0.5)
			var w := minf(0.5 - d1, 0.5 - d2)
			if w < 0.06:
				var k := 0.55 + 0.45 * (1.0 - w / 0.06)
				img.set_pixel(x, y, Color(0.55 * k, 0.57 * k, 0.58 * k, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## Étape 14 bis : devant le grillage du barrage, dans les 3 rues qui montent vers le camp, des blocs de béton et des
## sacs de sable (côté joueur), et derrière, côté camp, les véhicules de l'armée. Le passage du milieu reste libre tant
## que BARRAGE_OPEN (fermé depuis le morceau f : on passe sous le barrage par les égouts et le métro).
func _barrage() -> void:
	var z := BARRAGE_Z - 1.8
	for b in [[-31.0, ""], [28.0, "police"], [87.0, "carcasses"]]:
		var x: float = b[0]
		var mid: bool = absf(x - 28.0) < 1.0
		for k in 4:
			if mid and BARRAGE_OPEN and (k == 1 or k == 2):
				continue
			put("concrete_road_barrier", 2.4, x + (k - 1.5) * 2.7, z + rng.randf_range(-0.15, 0.15), rng.randf_range(-0.1, 0.1))
		var sx := 4.6 if mid and BARRAGE_OPEN else 3.0
		put("sacs", 4.2, x - sx, z + 1.15, PI)
		put("sacs", 4.2, x + sx, z + 1.15, PI)
		var tx := (sx + 1.2) * (1.0 if rng.randf() < 0.5 else -1.0) if mid and BARRAGE_OPEN else rng.randf_range(-3.0, 3.0)
		put("treteau", 1.7, x + tx, z - 1.6, rng.randf_range(-0.3, 0.3))
		if b[1] != "":
			var w := put(b[1], 5.0 if b[1] == "police" else 4.4, x - 6.0, BARRAGE_Z + 4.5, PI / 2 + rng.randf_range(-0.3, 0.3))
			if b[1] == "police": _gyro(_wet(w), "police", false)
			else: _soak(w, 0.55)

## Étape 14 bis : les rues bloquées qui obligent à faire un détour (BLOCKED : la grille est déjà pleine dessous).
func _blocked_streets() -> void:
	# l'avenue nord : un carambolage qui brûle encore (carcasses, voiture de police brûlée, gravats)
	# (« carcasses » : deux épaves côte à côte, 4,4 m de long comme de vraies voitures)
	_soak(put("carcasses", 4.4, 24.4, 55.2, 0.12), 0.55)
	_soak(put("carcasses", 4.4, 29.9, 55.9, 1.35), 0.55)
	_soak(put("familiale", 4.5, 33.4, 53.4, 0.5), 0.8)
	_soak(put("police_brulee", 5.0, 19.6, 55.6, PI / 2 - 0.35), 0.6)
	_soak(put("carcasses", 4.4, 35.9, 56.6, -0.25), 0.55)
	for g in [[22.8, 54.2, 2.6], [31.8, 56.6, 2.4], [37.8, 54.6, 1.8], [17.8, 54.3, 1.6]]:
		put("gravats", g[2], g[0], g[1], rng.randf() * TAU)
	# la rue est : un bus de ligne couché sur le flanc, en travers, et une voiture encastrée dessous
	var bus := put("bus", 10.0, 85.0, 55.5, PI / 2 + 0.12, Vector3(0, 0, -PI / 2))   # roulé sur son grand axe (z du modèle)
	var bb: AABB = bus.transform * L.aabb_of(bus)      # boîte dans le monde (aabb_of la donne dans le repère du bus)
	bus.position += Vector3(85.0 - bb.get_center().x, -bb.position.y, 55.5 - bb.get_center().z)
	_wet(bus)
	_soak(put("compacte", 3.4, 91.6, 56.0, PI / 2 + 0.5, Vector3(0, 0, 0.12)), 0.7)
	put("gravats", 2.2, 79.6, 55.0, rng.randf() * TAU)
	put("briques", 1.8, 80.8, 57.0, rng.randf() * TAU)

## Barrage de l'armée en travers d'une rue : sacs de sable, blocs de béton, tréteaux, épave.
func _roadblock(x: float, z: float, ry: float) -> void:
	var g := Node3D.new()
	g.position = Vector3(x, 0, z)
	g.rotation.y = ry
	add_child(g)
	var side := Vector3(cos(ry), 0, -sin(ry))
	for k in 4:
		var off := (k - 1.5) * 2.7
		put("concrete_road_barrier", 2.4, x + side.x * off, z + side.z * off, ry + rng.randf_range(-0.12, 0.12))
	put("sacs", 4.2, x - sin(ry) * 1.6 + side.x * 3.0, z - cos(ry) * 1.6 + side.z * 3.0, ry + PI)
	put("sacs", 4.2, x - sin(ry) * 1.6 - side.x * 3.0, z - cos(ry) * 1.6 - side.z * 3.0, ry + PI)
	put("treteau", 1.7, x + sin(ry) * 1.6 + side.x * rng.randf_range(-2.0, 2.0), z + cos(ry) * 1.6 + side.z * rng.randf_range(-2.0, 2.0), ry + rng.randf_range(-0.3, 0.3))
	if rng.randf() < 0.5:
		var v: String = ["police", "police_brulee", "carcasses"][rng.randi() % 3]
		var w := put(v, 4.4 if v == "carcasses" else 5.0, x - sin(ry) * 6.0, z - cos(ry) * 6.0, ry + PI / 2 + rng.randf_range(-0.4, 0.4))
		if v == "police":
			_gyro(_wet(w), v, false)        # rampe qui clignote, sans vraie lumière (PC léger)


# ------------------------------------------------------------------ lumières du dehors : lampadaires, feux, fusées, projecteurs
func _lights() -> void:
	# lampadaires le long des rues (LED blanches, quelques vieux au sodium)
	var spots := []
	for sx in ST_X:
		var z := 34.0
		while z < 146.0:
			spots.append([sx + 6.2, z, -PI / 2])
			spots.append([sx - 6.2, z + 15.0, PI / 2])
			z += 30.0
	for sz in ST_Z:
		var x := -22.0
		while x < 84.0:
			if absf(x - 28.0) > 10.0:
				spots.append([x, sz + 6.2, PI])
			x += 32.0
	var k := 0
	for s in spots:
		var c := Grid.cell_at(s[0], s[1])
		if c < 0 or Grid.solid[c] >= 0.3 or s[0] < PLAY[0] + 1 or s[0] > PLAY[2] - 1 or s[1] > PLAY[3] - 1:
			continue
		var lamp := put("street_lamp_01", -rng.randf_range(4.3, 4.8), s[0], s[1], s[2] + (0.0 if k % 2 == 0 else PI))
		var bb: AABB = L.aabb_of(lamp)
		var h: float = bb.size.y if bb.size.y > 1.0 else 6.0
		var head := lamp.global_position + Vector3(0, h * 0.97, 0) + Vector3(-sin(s[2]), 0, -cos(s[2])) * 0.0
		var broken := k % 5 == 3
		var led := k % 3 != 1                  # la ville est passée aux LED ; il reste quelques vieux lampadaires orange
		var Lt := OmniLight3D.new()
		Lt.position = head - Vector3(0, 0.4, 0)
		Lt.light_color = Color(0.86, 0.92, 1.0) if led else Color(1.0, 0.68, 0.36)
		Lt.light_energy = 0.0
		Lt.omni_range = 17.0
		Lt.omni_attenuation = 1.3
		Lt.light_volumetric_fog_energy = 1.6
		Lt.light_specular = 0.8
		Lt.distance_fade_enabled = true
		Lt.distance_fade_begin = 70.0
		Lt.distance_fade_length = 15.0
		Lt.visible = false
		add_child(Lt)
		var bulb := _mi(SphereMesh.new(), M.lamp_off, head - Vector3(0, 0.15, 0))
		bulb.scale = Vector3.ONE * 0.28
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		street_lamps.append({"light": Lt, "bulb": bulb, "broken": broken, "flick": k % 7 == 2, "on": 0.0, "delay": rng.randf_range(0.0, 2.5),
			"mat": M.led if led else M.sodium})
		k += 1
	# bidons qui brûlent et épaves en feu
	var fire_sh: Shader = load("res://shaders/fire.gdshader")
	var smoke_tex := _soft_tex()
	for f in [[20.5, 31.0, true], [36.5, 70.0, true], [-25.0, 88.0, true], [68.0, 89.5, true], [4.0, 139.0, true], [83.0, 138.5, true],
			[29.0, 87.0, false], [34.0, 58.0, false], [-20.0, 26.0, true], [50.0, 27.5, true],
			[25.0, 55.6, false], [33.5, 55.0, false]]:
		var pos := Vector3(f[0], 0, f[1])
		var top := 0.95
		if f[2]:
			var b := put("barrel_stove", 0.75, f[0], f[1], rng.randf() * TAU)
			var bb: AABB = L.aabb_of(b)
			top = clampf(bb.size.y, 0.6, 1.3)
		else:
			top = 0.6
		var q := QuadMesh.new()
		q.size = Vector2(0.9 if f[2] else 1.8, 1.5 if f[2] else 2.4)
		q.center_offset = Vector3(0, q.size.y * 0.5, 0)
		var fm := ShaderMaterial.new()
		fm.shader = fire_sh
		fm.set_shader_parameter("noise_tex", L.NOISE)
		fm.set_shader_parameter("seed", rng.randf() * 10.0)
		for i in 2:
			var fl := _mi(q, fm, pos + Vector3(rng.randf_range(-0.12, 0.12), top - 0.1, rng.randf_range(-0.12, 0.12)))
			fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fl.scale = Vector3.ONE * (1.0 if i == 0 else 0.7)
		var Lt := OmniLight3D.new()
		Lt.position = pos + Vector3(0, top + 0.6, 0)
		Lt.light_color = Color(1.0, 0.45, 0.15)
		Lt.omni_range = 11.0 if f[2] else 14.0
		Lt.omni_attenuation = 1.5
		Lt.light_energy = 2.2
		Lt.light_volumetric_fog_energy = 1.2
		Lt.shadow_enabled = false
		Lt.distance_fade_enabled = true
		Lt.distance_fade_begin = 60.0
		Lt.distance_fade_length = 12.0
		add_child(Lt)
		var sm := _smoke(smoke_tex, f[2])
		sm.position = pos + Vector3(0, top + 0.9, 0)
		add_child(sm)
		var snd := AudioStreamPlayer3D.new()
		snd.stream = _loop_stream("fire")
		snd.bus = "SFX"
		snd.max_distance = 18.0
		snd.unit_size = 2.5
		snd.volume_db = -8.0
		snd.position = pos + Vector3(0, 1, 0)
		snd.autoplay = false
		add_child(snd)
		fires.append({"light": Lt, "base": Lt.light_energy, "ph": rng.randf() * 10.0, "snd": snd, "smoke": sm})
	# fusées de détresse rouges sur la chaussée, près du convoi (rouge vif dans la brume)
	for f in [[26.5, 47.5], [33.5, 54.0], [23.0, 79.0]]:
		var p := Vector3(f[0], 0.08, f[1])
		var stick := _mi(_cyl(0.03, 0.03, 0.3, 8), M.lamp_red, p, Vector3(PI / 2, rng.randf() * TAU, 0))
		stick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var Lt := OmniLight3D.new()
		Lt.position = p + Vector3(0, 0.3, 0)
		Lt.light_color = Color(1.0, 0.1, 0.06)
		Lt.light_energy = 2.4
		Lt.omni_range = 7.0
		Lt.light_volumetric_fog_energy = 2.5
		add_child(Lt)
		var sm := _smoke(smoke_tex, true, Color(0.55, 0.2, 0.2, 0.35))
		sm.position = p + Vector3(0, 0.2, 0)
		add_child(sm)
		flares.append({"light": Lt, "ph": rng.randf() * 10.0})
	# projecteurs au-dessus du portail : éclairent la rue (allumés avec la turbine)
	for s in [-1, 1]:
		var fl := put("flood_lights", 1.0, 28.0 + s * 5.5, 17.3, PI)
		fl.position.y = 8.2
		var sp := SpotLight3D.new()
		sp.position = Vector3(28.0 + s * 5.5, 8.4, 17.8)
		sp.rotation = Vector3(-0.42, PI + s * 0.18, 0)
		sp.light_color = Color(0.9, 0.95, 1.0)
		sp.light_energy = 0.0
		sp.spot_range = 55.0
		sp.spot_angle = 34.0
		sp.spot_attenuation = 0.8
		sp.light_volumetric_fog_energy = 1.4
		sp.visible = false
		add_child(sp)
		floods.append(sp)
	# deux lampes de chantier éclairent le mur et le portail depuis la rue (on voit d'où l'on vient)
	for s in [-1, 1]:
		var bulb := _mi(_box(0.5, 0.22, 0.3), M.sodium, Vector3(28.0 + s * 4.4, 6.3, 17.95), Vector3(0.3, 0, 0), self)
		bulb.layers = 1 | LAYER_OUT
		var wl := OmniLight3D.new()
		wl.position = Vector3(28.0 + s * 4.4, 6.0, 18.6)
		wl.light_color = Color(1.0, 0.8, 0.55)
		wl.light_energy = 1.8
		wl.omni_range = 12.0
		wl.omni_attenuation = 0.9
		wl.light_volumetric_fog_energy = 0.6
		add_child(wl)

func _loop_stream(n: String) -> AudioStream:
	var s = Sfx.pick(n)
	if s is AudioStreamOggVorbis:
		s.loop = true
	return s

## Petite tache ronde et douce (fumée, vapeur).
func _soft_tex() -> GradientTexture2D:
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	return gt

func _smoke(tex: Texture2D, small: bool, col := Color(0.16, 0.16, 0.17, 0.55)) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = m
	p.mesh = q
	p.amount = 10 if small else 16
	p.lifetime = 4.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25
	p.direction = Vector3(0, 1, 0)
	p.spread = 12.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.1
	p.gravity = Vector3(0.25, 0.35, 0.1)
	p.scale_amount_min = 0.6 if small else 1.0
	p.scale_amount_max = 1.2 if small else 2.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5)); sc.add_point(Vector2(1, 3.0))
	p.scale_amount_curve = sc
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0.0))
	gr.add_point(0.15, Color(1, 1, 1, 1.0))
	gr.set_color(gr.get_point_count() - 1, Color(1, 1, 1, 0.0))
	p.color_ramp = gr
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## Grande colonne de fumée au loin (tour qui brûle, incendie dans la forêt) : de gros nuages éclairés par le soleil,
## poussés par le vent vers l'est, qui montent à 200 m et plus. k = taille.
var _col_mat: StandardMaterial3D
func _smoke_column(pos: Vector3, k: float, r0: float) -> void:
	if _col_mat == null:
		_col_mat = StandardMaterial3D.new()
		_col_mat.albedo_texture = _puff_tex()
		_col_mat.albedo_color = Color(0.32, 0.3, 0.29, 0.85)
		_col_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_col_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_col_mat.vertex_color_use_as_albedo = true
		_col_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_col_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_col_mat.disable_receive_shadows = true
		_col_mat.proximity_fade_enabled = false
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.material = _col_mat
	p.mesh = q
	p.amount = int(48 * k)
	p.lifetime = 46.0
	p.preprocess = 46.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = r0
	p.direction = Vector3(0, 1, 0)
	p.spread = 8.0
	p.initial_velocity_min = 5.0 * k
	p.initial_velocity_max = 7.5 * k
	p.gravity = Vector3(1.1, -0.05, -0.25) * k
	p.damping_min = 0.04
	p.damping_max = 0.08
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -4.0
	p.angular_velocity_max = 4.0
	p.scale_amount_min = 12.0 * k
	p.scale_amount_max = 20.0 * k
	var sc := Curve.new()
	sc.max_value = 6.0
	sc.add_point(Vector2(0, 0.6)); sc.add_point(Vector2(0.4, 2.6)); sc.add_point(Vector2(1, 5.5))
	p.scale_amount_curve = sc
	var gr := Gradient.new()
	gr.set_color(0, Color(0.45, 0.3, 0.22, 0.0))
	gr.add_point(0.04, Color(0.42, 0.38, 0.36, 1.0))
	gr.add_point(0.5, Color(0.8, 0.78, 0.76, 0.75))
	gr.set_color(gr.get_point_count() - 1, Color(1.0, 0.98, 0.96, 0.0))
	p.color_ramp = gr
	p.local_coords = false
	p.position = pos
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.layers = 1 | LAYER_OUT
	add_child(p)

## Bouffée de fumée irrégulière (bords effilochés), pour les grandes colonnes.
func _puff_tex() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var fn := FastNoiseLite.new()
	fn.seed = 7
	fn.frequency = 0.045
	fn.fractal_octaves = 4
	for j in n:
		for i in n:
			var d := Vector2(i - n * 0.5 + 0.5, j - n * 0.5 + 0.5).length() / (n * 0.5)
			var v := 0.5 + 0.5 * fn.get_noise_2d(i, j)
			var a := clampf((1.0 - d) * 1.6 - 0.2 + (v - 0.5) * 1.1, 0.0, 1.0)
			var sh := 0.78 + 0.22 * v
			img.set_pixel(i, j, Color(sh, sh, sh, a * a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ------------------------------------------------------------------ soleil et ciel
## Fin d'après-midi d'automne, ciel couvert (R2, 17 décembre 2026) : le soleil voilé est à 38° derrière les nuages,
## devant à gauche quand on sort du complexe (même direction vue d'en haut qu'avant : nature.SUN_XZ). Ombres douces.
const SUN_DIR := Vector3(0.3197, 0.6157, 0.7201)
## la photo du ciel tournée pour que la trouée du soleil soit dans cette direction (trouée : u = 0,5956 de la photo)
const SKY_ROT := -0.3378

func _weather() -> void:
	sun = DirectionalLight3D.new()
	sun.basis = Basis.looking_at(-SUN_DIR, Vector3.UP)
	sun.light_color = Color(1.0, 0.93, 0.84)
	sun.light_energy = 0.0
	sun.light_cull_mask = SOLEIL_SUR
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY      # sinon chaque changement de force du soleil refait tous les reflets du ciel
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 160.0
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.45
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.light_angular_distance = 4.0          # soleil voilé : ombres floues
	sun.light_volumetric_fog_energy = 0.35
	sun.visible = false
	add_child(sun)

func _make_sky() -> Sky:
	var hdr := Cat.path("hdri/kloppenheim_07_puresky")
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky_out.gdshader")
	if ResourceLoader.exists(hdr):
		sm.set_shader_parameter("pano", load(hdr))
	sm.set_shader_parameter("rot", SKY_ROT)
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	sm.set_shader_parameter("energy", 2.2 if not gl else 1.85)
	sm.set_shader_parameter("tint", Vector3(0.97, 0.98, 1.0))
	# ciel couvert : pas de disque de soleil, un halo faible dans la trouée, brume grise à l'horizon
	sm.set_shader_parameter("soleil", SUN_DIR.normalized())
	sm.set_shader_parameter("mie_k", 0.3)
	sm.set_shader_parameter("haze", Color(0.8, 0.78, 0.74))
	sm.set_shader_parameter("haze_mix", 0.35)
	sm.set_shader_parameter("sat", 0.8)
	sm.set_shader_parameter("below", Color(0.3, 0.3, 0.29))
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	return sky


# ------------------------------------------------------------------ partie : remise à zéro, ce qu'on peut utiliser
func reset() -> void:
	turbine = 0
	hold_t = 0.0
	city_seen = false
	_spike_t = 0.0
	_lamps_t = -1.0
	for v in valves:
		v.open = false
		v.anim = 0.0
		v.wheel.rotation.z = 0.0
		v.lamp.material_override = M.lamp_red
	for l in street_lamps:
		l.on = 0.0
		l.light.visible = false
		l.bulb.material_override = M.lamp_off
	for f in floods:
		f.visible = false
		f.light_energy = 0.0
	_windows(0.0)
	for b in beacons:
		b.light.visible = false
		b.bulb.material_override = M.lamp_off
	if turb_snd: turb_snd.stop()
	for f in fires:
		f.snd.stop()
	_o_applied = -1.0

## Fenêtres de la ville : elles s'allument une à une avec le courant (0 → 1).
func _windows(v: float) -> void:
	if absf(v - _win_on) < 0.005:
		return
	_win_on = v
	for cm in city_mats:
		cm.set_shader_parameter("lights_on", v)
	if G.batiments and G.batiments.glass_up:
		G.batiments.glass_up.set_shader_parameter("lights_on", v)

func valves_open() -> int:
	var n := 0
	for v in valves:
		if v.open: n += 1
	return n

func turbine_left() -> float:
	return maxf(0.0, HOLD - hold_t)

## Projecteur de chantier : trépied, caisson, vitre allumée et une lumière sans ombre (légère pour le PC sans carte).
func _floodlight(at: Vector3, target: Vector3) -> void:
	var g := Node3D.new()
	g.position = at
	add_child(g)
	for k in 3:
		var a := k * TAU / 3.0
		_mi(_cyl(0.025, 0.025, 1.75, 6), M.pipe, Vector3(sin(a) * 0.32, 0.82, cos(a) * 0.32), Vector3(cos(a) * 0.38, 0, -sin(a) * 0.38), g)
	_mi(_cyl(0.03, 0.03, 0.5, 6), M.pipe, Vector3(0, 1.85, 0), Vector3.ZERO, g)
	var head := Node3D.new()
	head.position = Vector3(0, 2.15, 0)
	g.add_child(head)
	head.look_at(target, Vector3.UP)
	_mi(_box(0.46, 0.34, 0.2), M.pipe, Vector3(0, 0, 0.02), Vector3.ZERO, head)
	_mi(_box(0.4, 0.28, 0.02), M.sodium, Vector3(0, 0, -0.09), Vector3.ZERO, head)
	var sl := SpotLight3D.new()
	sl.position = Vector3(0, 0, -0.15)
	sl.light_color = Color(1.0, 0.86, 0.66)
	sl.light_energy = 4.0
	sl.spot_range = 17.0
	sl.spot_angle = 38.0
	sl.spot_attenuation = 0.8
	sl.light_volumetric_fog_energy = 0.6
	sl.shadow_enabled = false
	head.add_child(sl)

## Repères pour la radio et la mini-carte
func near_valve() -> Variant:
	return _nearest(valves.filter(func(v): return not v.open).map(func(v): return v.at))

func turbine_at() -> Variant:
	return Vector2(26.5, 10.5)

func portal_at() -> Variant:
	return Vector2(28.0, 18.5 if Grid.zone_at(G.player.x, G.player.z) != "ville" else 15.0)

func _nearest(pts: Array) -> Variant:
	var best = null
	var bd := 1e9
	for p in pts:
		var d: float = Vector2(G.player.x, G.player.z).distance_to(p)
		if d < bd:
			bd = d; best = p
	return best

func interact() -> Variant:
	var P = G.player
	var me := Vector2(P.x, P.z)
	var k = G.shop.key()
	for v in valves:
		if v.open or me.distance_to(v.at) > 1.7: continue
		return {"text": func(): return k + "  Ouvrir la vanne rouge · %d/3" % (valves_open() + 1), "use": _open_valve.bind(v)}
	return null

func _open_valve(v: Dictionary) -> void:
	if v.open: return
	v.open = true
	v.anim = 0.001
	Sfx.play3d("valve", v.pos, 0.0)
	for i in 6:
		G.fx.smoke(v.pos + Vector3(0, 0.3, 0), Vector3(v.n.x * randf_range(0.6, 1.6), randf_range(0.6, 1.4), v.n.y * randf_range(0.6, 1.6)), randf_range(1.0, 1.8), 0.15, 0.9, Color(0.86, 0.88, 0.9, 0.45))
	G.player.rumble(0.3, 0.2, 0.2)
	if valves_open() == 3:
		_turbine_start()
	else:
		G.say("VANNE · %d/3" % valves_open(), Color("#ffd84a"))

func _turbine_start() -> void:
	turbine = 1
	hold_t = 0.0
	_spike_t = 10.0
	G.say("LA TURBINE DÉMARRE · TENEZ 60 SECONDES", Color("#ff6450"))
	G.director.spike(2.5, "turbine")
	if turb_snd and turb_snd.stream:
		turb_snd.pitch_scale = 0.5
		turb_snd.volume_db = -14.0
		turb_snd.play()
	for b in beacons:
		b.light.visible = true
		b.light.light_energy = 3.0
		b.bulb.material_override = M.lamp_red

func _turbine_done() -> void:
	turbine = 2
	G.say("PRESSION OK · LE GRAND PORTAIL S'OUVRE", Color("#8cff5c"))
	Sfx.play3d("gate", Vector3(28, 2.5, 16.5), 4.0)
	G.shop.open_door(portal)
	_lamps_t = 0.0
	for b in beacons:
		b.light.visible = false
		b.bulb.material_override = M.lamp_green

## Démo : tout de suite (vannes ouvertes, turbine lancée, portail ouvert).
func done_now() -> void:
	for v in valves:
		v.open = true; v.anim = 1.0
		v.lamp.material_override = M.lamp_green
	if turbine < 2:
		turbine = 1
		if turb_snd and turb_snd.stream: turb_snd.play()
		_turbine_done()
		portal.anim = 0.99
		_lamps_t = 30.0

## Ternit et couvre de poussière un modèle (copie de ses matériaux).
func _soak(n: Node3D, k: float) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m = mi.get_active_material(s)
			if m is BaseMaterial3D:
				var c: BaseMaterial3D = m.duplicate()
				# ternie, et une pellicule de poussière ocre (les vitres et la peinture ne brillent plus comme du neuf)
				var a := c.albedo_color.a
				c.albedo_color = (c.albedo_color * k).lerp(Color(0.5, 0.45, 0.37), 0.12)
				c.albedo_color.a = a
				c.roughness = clampf(c.roughness + 0.18, 0.45, 0.95)
				mi.set_surface_override_material(s, c)

# ------------------------------------------------------------------ chaque image
func tick(dt: float, t: float) -> void:
	var P = G.player
	var zone := Grid.zone_at(P.x, P.z)
	# vannes : le volant tourne deux tours, la lampe passe au vert
	for v in valves:
		if v.anim > 0.0 and v.anim < 1.0:
			v.anim = minf(1.0, v.anim + dt / 1.4)
			v.wheel.rotation.z = -G.smooth(v.anim) * TAU * 2.0
			if v.anim >= 1.0:
				v.lamp.material_override = M.lamp_green
	# turbine : montée en pression, pics de menace, aiguilles, gyrophares
	var p := 0.0
	if turbine == 1:
		hold_t += dt
		p = clampf(hold_t / HOLD, 0.0, 1.0)
		_spike_t -= dt
		if _spike_t <= 0.0:
			_spike_t = 12.0
			G.director.spike(1.0, "pression")
		if turb_snd:
			turb_snd.pitch_scale = lerpf(0.5, 1.0, p)
			turb_snd.volume_db = lerpf(-14.0, -3.0, p)
		for b in beacons:
			b.g.rotation.y += dt * 5.0
		if hold_t >= HOLD:
			_turbine_done()
	elif turbine == 2:
		p = 1.0
		if turb_snd and not turb_snd.playing and turb_snd.stream:
			turb_snd.play()
		if turb_snd:
			turb_snd.pitch_scale = 1.0
			turb_snd.volume_db = -5.0
	if flywheel:
		var spin := 0.0 if turbine == 0 else (lerpf(0.4, 6.0, p * p) if turbine == 1 else 6.0)
		flywheel.rotation.x += spin * dt
	for k in needles.size():
		var jit := sin(t * (9.0 + k * 3.0)) * 0.04 * p
		needles[k].rotation.z = lerpf(2.1, -1.0 - k * 0.12, p) + jit
	# l'histoire : dehors pour la première fois
	if zone == "ville" and turbine == 2:
		city_seen = true
	# lampadaires et projecteurs qui s'allument quand le portail s'ouvre
	if _lamps_t >= 0.0:
		_lamps_t += dt
		for l in street_lamps:
			if l.broken: continue
			var k2 := clampf((_lamps_t - 1.0 - l.delay) / 1.2, 0.0, 1.0)
			var on := k2
			if k2 > 0.0 and k2 < 1.0 and sin(t * 37.0 + l.delay * 10.0) > 0.2: on = 0.0
			if l.flick and sin(t * 11.0 + l.delay * 7.0) + sin(t * 2.3 + l.delay) > 1.2: on *= 0.15
			if absf(on - l.on) > 0.01:
				l.on = on
				l.light.visible = on > 0.02
				l.light.light_energy = 2.6 * on
				l.bulb.material_override = l.mat if on > 0.3 else M.lamp_off
		_windows(clampf((_lamps_t - 1.5) / 3.0, 0.0, 1.0))
		for f in floods:
			var on2 := clampf((_lamps_t - 0.4) / 0.8, 0.0, 1.0)
			f.visible = on2 > 0.0
			f.light_energy = 2.2 * on2
	# feux : flamme qui vacille
	var near_out := outside > 0.01 or (turbine == 2)
	for f in fires:
		if near_out:
			var fl: float = 0.75 + 0.2 * sin(t * 13.0 + f.ph) + 0.12 * sin(t * 27.0 + f.ph * 2.0) + 0.08 * sin(t * 51.0 + f.ph)
			f.light.light_energy = f.base * fl
			if not f.snd.playing: f.snd.play()
		elif f.snd.playing:
			f.snd.stop()
		f.light.visible = near_out
		f.smoke.emitting = near_out
	for f in flares:
		f.light.light_energy = 2.0 + 0.8 * sin(t * 23.0 + f.ph) + 0.4 * sin(t * 61.0 + f.ph)
		f.light.visible = near_out
	# gyrophares : police rouge puis bleu en double éclat, ambulance et pompiers bleus ; feux rouges des tours (lents)
	if near_out:
		feux.tick(dt); hauteurs.tick(dt)
		M.sky_red.emission_energy_multiplier = 14.0 if fposmod(t * 0.55, 1.0) < 0.5 else 1.0
		var ph := fposmod(t * 1.7, 1.0)
		var red := ph < 0.5 and fposmod(ph, 0.25) < 0.13
		var blue := ph >= 0.5 and fposmod(ph, 0.25) < 0.13
		var b2 := fposmod(t * 2.6 + 0.37, 1.0) < 0.22
		M.gyro_r.emission_energy_multiplier = 9.0 if red else 0.35
		M.gyro_b.emission_energy_multiplier = 10.0 if blue else 0.35
		M.gyro_c.emission_energy_multiplier = 10.0 if b2 else 0.35
		for gy in gyros:
			var on: bool = (red or blue) if gy.two else b2
			gy.light.visible = on
			if on:
				gy.light.light_color = Color(1.0, 0.12, 0.08) if (gy.two and red) else Color(0.16, 0.32, 1.0)
				gy.light.light_energy = 3.2
	else:
		for gy in gyros:
			gy.light.visible = false
	_ambience(dt, P, zone)
	if horde and horde.visible:
		horde.tick(dt)


## Mélange dedans / dehors : ciel, lumière ambiante, brume, soleil, vent, exposition.
func _ambience(dt: float, P, zone: String) -> void:
	var want := 0.0
	if zone == "ville":
		want = 1.0
		# dans la maison du docteur : plus sombre (lumière du ciel et exposition à moitié)
		if G.campagne and G.campagne.inside(): want = 0.45
		elif G.batiments and G.batiments.inside(): want = 0.4
	elif zone == "technique" and portal.get("open", false):
		want = clampf((P.z - 8.0) / 8.0, 0.0, 1.0) * 0.55
	elif zone == "" and portal.get("open", false) and P.z > 15.5 and absf(P.x - 28.0) < 3.5:
		want = 0.7
	outside = G.damp(outside, want, 3.0, dt) if absf(outside - want) > 0.002 else want
	var o := outside
	var e: Environment = G.main.env
	var q := int(G.settings.quality)
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if wind_snd and wind_snd.stream:
		var wv := -80.0 if o < 0.02 or G.mode == "title" else lerpf(-32.0, -13.0, o)
		wind_snd.volume_db = wv
		if wv > -79.0 and not wind_snd.playing: wind_snd.play()
		elif wv <= -79.0 and wind_snd.playing: wind_snd.stop()
	# le soir tombe en 40 s quand le vaccin est livré (combat du Colosse, puis l'hélicoptère)
	var dusk_want := 1.0 if G.campagne and G.campagne.final >= 1 else 0.0
	dusk = move_toward(dusk, dusk_want, dt / 40.0) if G.mode == "play" else dusk_want
	if absf(o - _o_applied) < 0.01 and not (o == 0.0 and _o_applied != 0.0) and absf(dusk - _dusk_applied) < 0.01:
		return
	_dusk_applied = dusk
	if _base.is_empty() or _o_applied < 0.0:
		_base = {"amb_c": e.ambient_light_color, "amb_e": e.ambient_light_energy, "exp": e.tonemap_exposure,
			"vf": e.volumetric_fog_density, "vf_alb": e.volumetric_fog_albedo, "glow": e.glow_intensity,
			"vf_len": e.volumetric_fog_length, "vf_ani": e.volumetric_fog_anisotropy, "vf_amb": e.volumetric_fog_ambient_inject}
	_o_applied = o
	G.fx.outdoor(o)
	var out := o > 0.02
	if out != _sky_out:
		_sky_out = out
		e.sky = sky_out if out else sky_in
		G.camera.far = 3200.0 if out else 200.0     # dehors : les montagnes au fond de la vallée
		e.background_mode = Environment.BG_SKY if out else Environment.BG_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if out else Environment.AMBIENT_SOURCE_COLOR
		e.reflected_light_source = Environment.REFLECTION_SOURCE_BG
		e.fog_enabled = true                         # toujours : l'allumer ou l'éteindre fait refaire toutes les matières (un gel à chaque passage)
		sun.visible = true                           # pareil pour le soleil : dedans, il est toujours là, mais éteint et ne touchant rien
		nature.visible = out
		quartiers.visible = out
		if horde:
			if out and not horde.visible: horde.shield_lights(get_tree().root)
			horde.visible = out
		e.volumetric_fog_length = 140.0 if out else _base.vf_len
		e.volumetric_fog_anisotropy = 0.55 if out else _base.vf_ani
		e.volumetric_fog_ambient_inject = 0.1 if out else _base.vf_amb
	if out:
		# ciel couvert de fin d'après-midi : la lumière vient surtout du ciel (gris bleuté, douce), le soleil voilé ne
		# fait que des ombres légères ; brume grise qui commence près et mange le fond de la vallée
		e.ambient_light_sky_contribution = 0.8
		e.ambient_light_color = Color(0.55, 0.56, 0.57)
		e.ambient_light_energy = lerpf(0.3, 1.15, o)
		e.fog_mode = Environment.FOG_MODE_DEPTH
		e.fog_light_color = Color(0.6, 0.63, 0.67)
		e.fog_light_energy = 1.0
		e.fog_depth_begin = 14.0
		e.fog_depth_end = 1500.0
		e.fog_depth_curve = 0.5
		e.fog_density = 0.95 * o
		e.fog_aerial_perspective = 0.6
		e.fog_sky_affect = 0.0
		e.fog_sun_scatter = 0.05
		sun.light_energy = 1.0 * o * (1.0 - 0.6 * dusk); sun.light_cull_mask = SOLEIL_SUR
		sun.light_color = Color(1.0, 0.93, 0.84).lerp(Color(1.0, 0.55, 0.32), dusk)
		e.ambient_light_energy *= 1.0 - 0.6 * dusk
		e.fog_light_color = e.fog_light_color.lerp(Color(0.2, 0.22, 0.3), dusk)
		var sm := sky_out.sky_material as ShaderMaterial
		if _sky_e0 < 0.0: _sky_e0 = float(sm.get_shader_parameter("energy"))
		if absf(dusk - _sky_dusk) > 0.02 or dusk == 0.0 and _sky_dusk != 0.0:      # y toucher fait refaire tous les reflets du ciel : seulement si le jour baisse
			_sky_dusk = dusk
			sm.set_shader_parameter("energy", _sky_e0 * (1.0 - 0.6 * dusk))
			sm.set_shader_parameter("soleil_c", sun.light_color)
			sm.set_shader_parameter("tint", Vector3(0.97, 0.98, 1.0).lerp(Vector3(1.0, 0.62, 0.48), dusk))
		sun.shadow_enabled = q >= 1 or not gl
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 2 and not gl else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 160.0 if q >= 2 else 90.0
		e.tonemap_exposure = lerpf(_base.exp, _base.exp * (0.7 if not gl else 0.64), o)
	else:
		e.ambient_light_color = _base.amb_c
		e.ambient_light_energy = _base.amb_e
		e.tonemap_exposure = _base.exp
		e.fog_enabled = true
		sun.light_energy = 0.0; sun.shadow_enabled = false; sun.visible = not gl or q == 0; sun.light_cull_mask = SOLEIL_SUR if gl else 0
		e.fog_sun_scatter = 0.05
		if not (gl or q == 0): e.fog_mode = Environment.FOG_MODE_DEPTH; e.fog_density = 0.0; e.fog_aerial_perspective = 0.0; e.fog_sky_affect = 0.0
		else:
			# « PC léger » et BASSE, sans brouillard en volume : un brouillard de profondeur sombre. Le fond des couloirs
			# se perd dans le noir, mais ce qui est proche reste net et lisible (il commence à 11 m).
			e.fog_mode = Environment.FOG_MODE_DEPTH
			e.fog_light_color = Color(0.09, 0.1, 0.11)
			e.fog_light_energy = 1.0
			e.fog_depth_begin = 11.0
			e.fog_depth_end = 48.0
			e.fog_depth_curve = 1.6
			e.fog_density = 0.55
			e.fog_aerial_perspective = 0.0
			e.fog_sky_affect = 0.0
	e.volumetric_fog_density = lerpf(_base.vf, 0.0055, o)
	e.volumetric_fog_albedo = _base.vf_alb.lerp(Color(0.84, 0.85, 0.87), o)

## Les réglages de l'ambiance du dedans ont changé (qualité, luminosité) : on les reprend.
func settings_changed() -> void:
	var e: Environment = G.main.env
	if _sky_out and _base.has("vf_len"):
		e.volumetric_fog_length = _base.vf_len
		e.volumetric_fog_anisotropy = _base.vf_ani
		e.volumetric_fog_ambient_inject = _base.vf_amb
	_base = {}
	_o_applied = -1.0
	_sky_out = false
	if nature: nature.visible = false
	e.sky = sky_in
	e.background_mode = Environment.BG_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	if sun: sun.visible = false
