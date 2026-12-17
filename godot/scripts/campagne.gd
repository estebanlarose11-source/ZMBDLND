extends Node3D
## La campagne, quêtes 3 à 5 (demande du propriétaire du 15 décembre 2026) :
##  Q3 · Le vaccin : la maison de la docteure Valcourt, bâtie ici sur le terrain libre de la ville (x 61–75, z 59–70),
##       et la glacière médicale du bureau du fond, où elle a laissé son vaccin.
##  Q4 · Livrer le vaccin : la « zone de recherche », le camp médical de l'armée au nord, contre le grillage : module
##       blanc, sas de dépôt, silhouettes des médecins derrière une vitre dépolie, tentes.
##  Q5 · Le Colosse : au dépôt, le boss sort avec une dernière vague limitée ; les arrivées normales s'arrêtent.
##       Victoire quand il est mort et qu'il ne reste plus un seul zombie.
## Les quêtes 1 et 2 (confinement, purge du réacteur) sont dans quest.gd et act2.gd ; l'ordre est dans radio.gd.

const HOUSE := [61, 59, 75, 70]        # maison : x0, z0, x1, z1 (cases des murs comprises)
const HOUSE_DOOR := [67, 69]           # porte d'entrée : cases x 67 et 68 du mur côté rue (z = 69)
const PART_Z := 64                     # cloison entre le séjour et le bureau du fond
const PART_DOOR := [71, 73]
const WALL_H := 3.0
const COOLER := Vector3(64.6, 0.78, 60.55)
const DEPOT := [13, 141, 22, 148]      # module blanc du camp médical
const HATCH := Vector2(19.5, 140.1)    # trappe du sas de dépôt (face sud du module)
const LAYER_OUT := 1024
const FINAL_N := {"normal": 14, "hard": 22}   # dernière vague (en plus du Colosse)

var vaccine := 0                       # 0 dans la glacière, 1 porté, 2 livré
var house_in := false                  # le joueur est déjà entré dans la maison
var final := 0                         # 0 pas commencé, 1 combat du Colosse, 2 Colosse tombé (extraction.gd)
var final_left := 0                    # zombies de la dernière vague encore à venir
var final_t := 0.0
var boss = null                        # le Colosse (Zombie)
var boss_t := -1.0                     # temps avant qu'il sorte
var win_t := -1.0
var L: Node3D
var M := {}
var cooler_lid: Node3D
var cooler_led: MeshInstance3D
var cooler_light: OmniLight3D
var house_light: OmniLight3D
var hatch_lamp: MeshInstance3D
var shadows: Array = []                # silhouettes derrière la vitre : {mi, x0, ph, sp}


# ------------------------------------------------------------------ la grille (après Act2.stamp_city)
static func stamp() -> void:
	var W := 9.0
	for z in range(HOUSE[1], HOUSE[3]):
		for x in range(HOUSE[0], HOUSE[2]):
			var c := Grid.cell_at(x + 0.5, z + 0.5)
			if c < 0: continue
			var edge := x == HOUSE[0] or x == HOUSE[2] - 1 or z == HOUSE[1] or z == HOUSE[3] - 1
			var part := z == PART_Z and not (x >= PART_DOOR[0] and x < PART_DOOR[1])
			var door := z == HOUSE[3] - 1 and x >= HOUSE_DOOR[0] and x < HOUSE_DOOR[1]
			Grid.solid[c] = W if (edge and not door) or part else 0.0
	for z in range(DEPOT[1], DEPOT[3]):
		for x in range(DEPOT[0], DEPOT[2]):
			var c := Grid.cell_at(x + 0.5, z + 0.5)
			if c >= 0: Grid.solid[c] = W


## Le sol est-il couvert ici (maison, module du camp, tentes) ? Pour nature.gd : pas d'herbe dedans.
static func covers(x: float, z: float) -> bool:
	for r in [HOUSE, DEPOT, [33.8, 135.6, 38.2, 141.6], [40.3, 135.6, 44.7, 141.6]]:
		if x > r[0] - 0.2 and x < r[2] + 0.2 and z > r[1] - 0.2 and z < r[3] + 0.2: return true
	return false


# ------------------------------------------------------------------ construction
func _mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = mat; m.position = pos; m.rotation = rot
	(parent if parent else self).add_child(m)
	return m

func _box(sx: float, sy: float, sz: float) -> BoxMesh:
	var b := BoxMesh.new(); b.size = Vector3(sx, sy, sz); return b

## Pavé entre deux coins (x0, y0, z0) – (x1, y1, z1).
func _slab(a: Vector3, b: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	return _mi(_box(absf(b.x - a.x), absf(b.y - a.y), absf(b.z - a.z)), mat, (a + b) / 2.0, Vector3.ZERO, parent)

func _world(m: StandardMaterial3D, k: float) -> StandardMaterial3D:
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * k
	return m

func _plain(col: Color, rough := 0.8, metal := 0.0, e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = rough; m.metallic = metal
	if e > 0.0:
		m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = e
	return m

func _text(t: String, size: int, col: Color, pos: Vector3, ry: float, parent: Node3D = null) -> Label3D:
	var lb: Label3D = L.label(t, size, col)
	lb.position = pos; lb.rotation.y = ry
	(parent if parent else self).add_child(lb)
	return lb

func build() -> void:
	L = G.level
	M.siding = _world(L.pbr("weathered_plank_siding", {"color": "#b9b2a6"}), 0.4)
	# dedans : plâtre sale et sol terne (la lumière du ciel entre partout en « PC léger » : on assombrit les matières)
	M.plaster = _world(L.pbr("PaintedPlaster017", {"color": "#4f4a42"}), 0.5)
	M.floor = _world(L.pbr("dirty_tiles", {"color": "#7a7062"}), 0.5)
	M.roof = _world(L.pbr("grey_roof_01"), 0.35)
	M.roof.cull_mode = BaseMaterial3D.CULL_DISABLED
	M.gable = M.siding.duplicate()
	M.gable.cull_mode = BaseMaterial3D.CULL_DISABLED
	M.white = _world(L.pbr("painted_metal_shutter", {"metal": 1.0, "color": "#e3e6e4"}), 0.5)
	M.canvas = _world(L.pbr("Rubber004", {"color": "#5d6143"}), 0.5)
	M.canvas.cull_mode = BaseMaterial3D.CULL_DISABLED
	M.dark = _plain(Color(0.02, 0.022, 0.025), 0.95)
	M.red = _plain(Color("#b51d17"), 0.5)
	M.steel = L.MAT.metal
	M.cool = _plain(Color("#c9cdcf"), 0.5)
	M.cool_band = _plain(Color("#1f5fa8"), 0.45)
	M.led_b = _plain(Color("#55c8ff"), 0.4, 0.0, 6.0)
	M.led_r = _plain(Color("#ff4030"), 0.4, 0.0, 5.0)
	M.led_g = _plain(Color("#40ff70"), 0.4, 0.0, 5.0)
	_house()
	_camp()
	for mi in find_children("*", "GeometryInstance3D", true, false):
		mi.layers = 1 | LAYER_OUT


# ------------------------------------------------------------------ la maison de la docteure Valcourt
func _house() -> void:
	var g := Node3D.new(); g.name = "Maison"; add_child(g)
	var x0 := 61.0; var x1 := 75.0; var z0 := 59.0; var z1 := 70.0
	var t := 0.5          # épaisseur des murs (au milieu de leur rangée de cases)
	var H := WALL_H
	# murs extérieurs en planches (côté rue : la porte)
	_slab(Vector3(x0 + 0.25, 0, z0 + 0.25), Vector3(x1 - 0.25, H, z0 + 0.75), M.siding, g)
	_slab(Vector3(x0 + 0.25, 0, z0 + 0.25), Vector3(x0 + 0.75, H, z1 - 0.25), M.siding, g)
	_slab(Vector3(x1 - 0.75, 0, z0 + 0.25), Vector3(x1 - 0.25, H, z1 - 0.25), M.siding, g)
	_slab(Vector3(x0 + 0.25, 0, z1 - 0.75), Vector3(HOUSE_DOOR[0], H, z1 - 0.25), M.siding, g)
	_slab(Vector3(HOUSE_DOOR[1], 0, z1 - 0.75), Vector3(x1 - 0.25, H, z1 - 0.25), M.siding, g)
	_slab(Vector3(HOUSE_DOOR[0], 2.25, z1 - 0.75), Vector3(HOUSE_DOOR[1], H, z1 - 0.25), M.siding, g)
	# plâtre à l'intérieur
	var i0 := x0 + 0.76; var i1 := x1 - 0.76; var k0 := z0 + 0.76; var k1 := z1 - 0.76
	_slab(Vector3(i0, 0, k0 - 0.03), Vector3(i1, H, k0), M.plaster, g)
	_slab(Vector3(i0 - 0.03, 0, k0), Vector3(i0, H, k1), M.plaster, g)
	_slab(Vector3(i1, 0, k0), Vector3(i1 + 0.03, H, k1), M.plaster, g)
	_slab(Vector3(i0, 0, k1), Vector3(HOUSE_DOOR[0], H, k1 + 0.03), M.plaster, g)
	_slab(Vector3(HOUSE_DOOR[1], 0, k1), Vector3(i1, H, k1 + 0.03), M.plaster, g)
	# cloison du bureau du fond (passage en x 71–73)
	_slab(Vector3(i0, 0, PART_Z + 0.3), Vector3(PART_DOOR[0], H, PART_Z + 0.7), M.plaster, g)
	_slab(Vector3(PART_DOOR[1], 0, PART_Z + 0.3), Vector3(i1, H, PART_Z + 0.7), M.plaster, g)
	_slab(Vector3(PART_DOOR[0], 2.2, PART_Z + 0.3), Vector3(PART_DOOR[1], H, PART_Z + 0.7), M.plaster, g)
	# sol carrelé, plafond, toit à deux pentes en bardeaux, pignons
	_slab(Vector3(i0, -0.02, k0), Vector3(i1, 0.02, k1), M.floor, g)
	_slab(Vector3(x0 + 0.25, H - 0.06, z0 + 0.25), Vector3(x1 - 0.25, H, z1 - 0.25), M.plaster, g)
	var rise := 1.8
	var half := (z1 - z0) / 2.0 + 0.4
	var ang := atan2(rise, half)
	var ln := sqrt(half * half + rise * rise)
	var zc := (z0 + z1) / 2.0
	for s in [-1.0, 1.0]:
		var r := _mi(_box(x1 - x0 + 1.0, 0.14, ln), M.roof, Vector3((x0 + x1) / 2.0, H + rise / 2.0, zc + s * half / 2.0), Vector3.ZERO, g)
		r.rotation.x = -ang if s < 0 else ang
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [x0 + 0.25, x1 - 0.25]:
		var n := Vector3(-1 if x < 68 else 1, 0, 0)
		for p in [Vector3(x, H, z0 + 0.25), Vector3(x, H + rise * (1.0 - 0.25 / half), zc), Vector3(x, H, z1 - 0.25)]:
			st.set_normal(n); st.add_vertex(p)
	_mi(st.commit(), M.gable, Vector3.ZERO, Vector3.ZERO, g)
	# fenêtres condamnées par des planches
	for w in [[63.6, z1 - 0.24, 0.0], [72.0, z1 - 0.24, 0.0], [66.0, z0 + 0.24, PI], [x1 - 0.24, 62.0, PI / 2], [x0 + 0.24, 66.5, -PI / 2]]:
		_window(g, Vector3(w[0], 1.55, w[1]), w[2])
	# la porte d'entrée enfoncée, à plat sur le sol
	_mi(_box(0.95, 0.05, 2.05), M.siding, Vector3(67.7, 0.05, 67.6), Vector3(0, 0.35, 0.04), g)
	_text("N° 14 · DR VALCOURT", 64, Color("#e8e0c8"), Vector3(70.6, 2.3, z1 - 0.2), 0.0, g)
	# du sang qui mène vers le bureau
	L.floor_decal("blood_drag", 67.9, 66.0, 1.6, 0.4, Color.WHITE, true)
	L.floor_decal("blood_floor_0", 70.6, 64.4, 1.3, 1.1, Color.WHITE, true)
	L.floor_decal("blood_floor_1", 64.0, 66.8, 1.0, 2.0, Color.WHITE, true)
	L.floor_decal("dirt_0", 68.0, 68.2, 2.4, 0.0, Color.WHITE, true)
	# séjour : cartons, chaise renversée, horloge
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(62.6, 0, 66.0), 0.3, true)
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(62.7, 0.5, 66.1), 1.0)
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(63.5, 0, 68.0), 0.8, true)
	var ch := _prop("chaise_bureau", Vector3(0.65, 1.0, 0.65), Vector3(70.4, 0.3, 67.2), 0.6)
	ch.rotation.z = PI / 2
	_prop("wall_clock", Vector3(0.35, 0.35, 0.08), Vector3(66.0, 2.0, 64.21), 0.0)
	_prop("binder_notebook", Vector3(0.3, 0.05, 0.25), Vector3(66.2, 0, 66.4), 2.1)
	_prop("office_notepads", Vector3(0.3, 0.05, 0.3), Vector3(71.5, 0, 65.6), 0.7)
	# bureau du fond : la table, la glacière, l'armoire, l'écran
	_prop("metal_office_desk", Vector3(1.7, 0.78, 0.8), Vector3(64.6, 0, 60.55), 0.0, true)
	_prop("ordinateur", Vector3(0.5, 0.45, 0.25), Vector3(63.9, 0.78, 60.4), 0.0)
	_prop("medical_box", Vector3(0.3, 0.2, 0.25), Vector3(65.25, 0.78, 60.4), -0.3)
	_prop("chaise_bureau", Vector3(0.65, 1.0, 0.65), Vector3(64.8, 0, 61.9), PI + 0.4)
	_prop("armoire_labo", Vector3(1.2, 2.0, 0.5), Vector3(72.4, 0, 60.1), 0.0, true)
	_prop("microscope", Vector3(0.3, 0.4, 0.3), Vector3(69.0, 0, 60.4), 0.0)
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(69.0, 0, 60.4), 0.2, true)
	L.wall_decal("blood_wall_1", 68.0, 60.24, Vector3(0, 0, 1), 1.4, 1.3, 1.1, 0.0, Color.WHITE, true)
	_cooler()
	# une lampe de bureau qui grésille (le courant de la ville revient par moments)
	house_light = OmniLight3D.new()
	house_light.light_color = Color(1.0, 0.78, 0.52)
	house_light.light_energy = 1.1
	house_light.omni_range = 6.0
	house_light.position = Vector3(66.0, 2.4, 61.6)
	house_light.shadow_enabled = false
	g.add_child(house_light)

func _window(g: Node3D, at: Vector3, ry: float) -> void:
	var w := Node3D.new(); w.position = at; w.rotation.y = ry; g.add_child(w)
	_mi(_box(1.3, 1.15, 0.03), M.dark, Vector3(0, 0, 0.0), Vector3.ZERO, w)
	for f in [[0, 0.62, 1.45, 0.1], [0, -0.62, 1.45, 0.1]]:
		_mi(_box(f[2], f[3], 0.08), M.siding, Vector3(f[0], f[1], 0.03), Vector3.ZERO, w)
	for f in [-0.7, 0.7]:
		_mi(_box(0.1, 1.35, 0.08), M.siding, Vector3(f, 0, 0.03), Vector3.ZERO, w)
	for b in [[0.3, 0.35], [-0.2, -0.3], [0.05, 0.1]]:
		_mi(_box(1.55, 0.16, 0.04), M.siding, Vector3(0, b[0], 0.08), Vector3(0, 0, b[1]), w)

## Un modèle du décor, mis à la taille voulue ; block : il bloque le passage.
func _prop(name: String, size: Vector3, at: Vector3, ry: float, block := false) -> Node3D:
	var n: Node3D = L.fit(name, size.x, size.y, size.z)
	n.position = at; n.rotation.y = ry
	add_child(n)
	if block:
		var hx := size.x / 2.0; var hz := size.z / 2.0
		L.block(at.x - hx + 0.2, at.z - hz + 0.2, at.x + hx - 0.2, at.z + hz - 0.2, size.y + at.y)
	return n

## La glacière médicale : coque blanche, bande bleue, croix rouge, afficheur « +4 °C », le flacon dedans.
func _cooler() -> void:
	var c := Node3D.new(); c.position = COOLER; c.rotation.y = 0.12; add_child(c)
	_mi(_box(0.56, 0.36, 0.38), M.cool, Vector3(0, 0.18, 0), Vector3.ZERO, c)
	_mi(_box(0.565, 0.07, 0.385), M.cool_band, Vector3(0, 0.25, 0), Vector3.ZERO, c)
	_mi(_box(0.16, 0.04, 0.02), M.red, Vector3(-0.15, 0.14, 0.195), Vector3.ZERO, c)
	_mi(_box(0.04, 0.16, 0.02), M.red, Vector3(-0.15, 0.14, 0.195), Vector3.ZERO, c)
	_mi(_box(0.2, 0.06, 0.04), L.MAT.dark, Vector3(0, 0.33, 0.21), Vector3.ZERO, c)
	cooler_led = _mi(_box(0.12, 0.03, 0.01), M.led_b, Vector3(0.12, 0.14, 0.195), Vector3.ZERO, c)
	_text("VX-26 · +4 °C", 20, Color("#20324a"), Vector3(0.12, 0.08, 0.196), 0.0, c)
	cooler_lid = Node3D.new(); cooler_lid.position = Vector3(0, 0.36, -0.19); c.add_child(cooler_lid)
	_mi(_box(0.58, 0.06, 0.4), M.cool, Vector3(0, 0.03, 0.19), Vector3.ZERO, cooler_lid)
	var vial := _mi(CylinderMesh.new(), M.led_b, Vector3(0, 0.3, 0), Vector3.ZERO, c)
	(vial.mesh as CylinderMesh).top_radius = 0.025; (vial.mesh as CylinderMesh).bottom_radius = 0.025; (vial.mesh as CylinderMesh).height = 0.12
	vial.name = "flacon"
	cooler_light = OmniLight3D.new()
	cooler_light.light_color = Color(0.4, 0.75, 1.0)
	cooler_light.light_energy = 0.9
	cooler_light.omni_range = 2.4
	cooler_light.position = Vector3(0, 0.5, 0.3)
	c.add_child(cooler_light)


# ------------------------------------------------------------------ la zone de recherche (camp médical de l'armée)
func _camp() -> void:
	var g := Node3D.new(); g.name = "Camp"; add_child(g)
	var x0 := float(DEPOT[0]); var x1 := float(DEPOT[2]); var z0 := float(DEPOT[1]); var z1 := float(DEPOT[3])
	var H := 3.0
	var zf := z0 + 0.8                     # face de la vitre (le fond de la niche)
	_slab(Vector3(x0, 0, zf), Vector3(x1, H, z1), M.white, g)
	# cadre de façade (profond de 0,8 m) autour de la vitre x 14–17,5, y 1–2,2
	var wx0 := 14.0; var wx1 := 17.5; var wy0 := 1.0; var wy1 := 2.2
	_slab(Vector3(x0, 0, z0), Vector3(wx0, H, zf), M.white, g)
	_slab(Vector3(wx1, 0, z0), Vector3(x1, H, zf), M.white, g)
	_slab(Vector3(wx0, 0, z0), Vector3(wx1, wy0, zf), M.white, g)
	_slab(Vector3(wx0, wy1, z0), Vector3(wx1, H, zf), M.white, g)
	_slab(Vector3(x0 - 0.1, H, z0 - 0.1), Vector3(x1 + 0.1, H + 0.15, z1 + 0.1), L.MAT.dark, g)
	# derrière la vitre : un panneau lumineux, les médecins qui passent, la vitre dépolie
	var back := _mi(_quad(wx1 - wx0, wy1 - wy0), _plain(Color(0.85, 0.95, 1.0), 0.5, 0.0, 2.4), Vector3((wx0 + wx1) / 2.0, (wy0 + wy1) / 2.0, zf - 0.01), Vector3(0, PI, 0), g)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sil_tex := Paint.make(256, 512, _draw_doctor)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = sil_tex
	sm.albedo_color = Color(0.12, 0.16, 0.2, 0.9)
	for k in 3:
		var q := _mi(_quad(0.7, 1.4), sm, Vector3(wx0 + 0.8 + k * 1.1, 1.35, zf - 0.2 - k * 0.12), Vector3(0, PI, 0), g)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadows.append({"mi": q, "x0": wx0 + 0.4, "x1": wx1 - 0.4, "ph": k * 2.1, "sp": 0.18 + k * 0.07})
	var gm := StandardMaterial3D.new()
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.82, 0.88, 0.9, 0.62)
	gm.roughness = 0.25
	gm.emission_enabled = true; gm.emission = Color(0.7, 0.8, 0.85); gm.emission_energy_multiplier = 0.35
	var gl := _mi(_quad(wx1 - wx0, wy1 - wy0), gm, Vector3((wx0 + wx1) / 2.0, (wy0 + wy1) / 2.0, z0 + 0.06), Vector3(0, PI, 0), g)
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# le sas de dépôt : tiroir inox, cadre jaune et noir, lampe
	var hx := HATCH.x
	_slab(Vector3(hx - 0.6, 0.85, z0 - 0.04), Vector3(hx + 0.6, 1.5, z0 + 0.02), L.MAT.stripes, g)
	_slab(Vector3(hx - 0.45, 0.95, z0 - 0.38), Vector3(hx + 0.45, 1.4, z0 - 0.02), M.steel, g)
	_slab(Vector3(hx - 0.15, 1.15, z0 - 0.42), Vector3(hx + 0.15, 1.2, z0 - 0.38), L.MAT.dark, g)
	hatch_lamp = _mi(SphereMesh.new(), M.led_r, Vector3(hx + 0.5, 1.7, z0 - 0.05), Vector3.ZERO, g)
	hatch_lamp.scale = Vector3.ONE * 0.08
	_text("SAS DE DÉPÔT", 44, Color("#1b1d20"), Vector3(hx, 1.95, z0 - 0.02), PI, g)
	_text("ÉCHANTILLONS · VACCINS", 26, Color("#3a3d42"), Vector3(hx, 1.75, z0 - 0.02), PI, g)
	_text("ZONE DE RECHERCHE", 70, Color("#b51d17"), Vector3((x0 + x1) / 2.0, 2.65, z0 - 0.02), PI, g)
	_text("SERVICE DE SANTÉ DES ARMÉES · ACCÈS RESTREINT", 26, Color("#2a2d31"), Vector3((x0 + x1) / 2.0, 2.38, z0 - 0.02), PI, g)
	for b in [[0.7, 0.18], [0.18, 0.7]]:
		_slab(Vector3(20.9 - b[0] / 2.0, 2.0 - b[1] / 2.0 + 0.5, z0 - 0.03), Vector3(20.9 + b[0] / 2.0, 2.0 + b[1] / 2.0 + 0.5, z0), M.red, g)
	# projecteur sur la façade
	var fl := SpotLight3D.new()
	fl.light_color = Color(1.0, 0.95, 0.88); fl.light_energy = 3.0; fl.spot_range = 14.0; fl.spot_angle = 40.0
	fl.position = Vector3(17.5, 4.6, z0 - 5.0); fl.rotation = Vector3(-0.55, PI, 0)
	fl.shadow_enabled = false
	g.add_child(fl)
	# tentes, caisses, barrières, groupe électrogène
	for tx in [36.0, 42.5]:
		var pm := PrismMesh.new(); pm.size = Vector3(4.2, 2.7, 5.6)
		var te := _mi(pm, M.canvas, Vector3(tx, 1.35, 138.6), Vector3.ZERO, g)
		te.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_slab(Vector3(tx - 0.35, 0.9, 135.79), Vector3(tx + 0.35, 1.05, 135.8), M.red, g)
		_slab(Vector3(tx - 0.075, 0.62, 135.79), Vector3(tx + 0.075, 1.33, 135.8), M.red, g)
		L.block(tx - 2.0, 136.0, tx + 2.0, 141.2, 2.6)
	_prop("wooden_military_crate", Vector3(1.0, 0.6, 0.6), Vector3(24.0, 0, 142.5), 0.2, true)
	_prop("wooden_military_crate", Vector3(1.0, 0.6, 0.6), Vector3(24.1, 0.6, 142.5), 0.0)
	_prop("ammo_box", Vector3(0.5, 0.3, 0.3), Vector3(25.2, 0, 143.2), 0.6)
	_prop("portable_generator", Vector3(0.9, 0.7, 0.6), Vector3(23.4, 0, 146.0), 1.4, true)
	_prop("medical_box", Vector3(0.4, 0.3, 0.3), Vector3(31.5, 0, 141.0), 0.3)
	for bx in [3.0, 6.0, 9.0]:
		_prop("concrete_road_barrier", Vector3(2.4, 1.0, 0.7), Vector3(bx, 0, 136.4), 0.0, true)

func _quad(w: float, h: float) -> QuadMesh:
	var q := QuadMesh.new(); q.size = Vector2(w, h); return q

## Silhouette floue d'un médecin (tête, épaules, blouse) : des taches douces, comme vue à travers une vitre dépolie.
func _draw_doctor(c: CanvasItem) -> void:
	var col := Color(1, 1, 1, 0.9)
	Paint.blot(c, 128, 70, 46, col)
	Paint.blot(c, 128, 70, 38, col)
	for k in 14:
		var y := 150.0 + k * 26.0
		var r := 78.0 - absf(k - 3) * 2.0
		Paint.blot(c, 128, y, r, col)
		Paint.blot(c, 128, y, r * 0.8, col)
	for s in [-1, 1]:
		for k in 8:
			Paint.blot(c, 128 + s * (82 + k * 2), 170 + k * 26, 26, col)


# ------------------------------------------------------------------ états, repères, interactions
func reset() -> void:
	vaccine = 0
	house_in = false
	final = 0
	final_left = 0
	boss = null
	boss_t = -1.0
	win_t = -1.0
	if cooler_lid:
		cooler_lid.rotation.x = 0.0
		cooler_led.material_override = M.led_b
		cooler_light.light_color = Color(0.4, 0.75, 1.0)
		var v = cooler_lid.get_parent().get_node_or_null("flacon")
		if v: v.visible = true
	if hatch_lamp: hatch_lamp.material_override = M.led_r
	if G.director: G.director.final = false

func house_at() -> Variant:
	if Grid.zone_at(G.player.x, G.player.z) != "ville": return G.act2.portal_at()
	return Vector2(67.5 + 0.5, 71.0) if not inside() else Vector2(COOLER.x, COOLER.z)

func cooler_at() -> Variant:
	return Vector2(COOLER.x, COOLER.z) if inside() or house_in else house_at()

func depot_at() -> Variant:
	if Grid.zone_at(G.player.x, G.player.z) != "ville": return G.act2.portal_at()
	if inside(): return Vector2(68.0, 71.0)
	return HATCH

func boss_at() -> Variant:
	if boss and is_instance_valid(boss) and not boss.dead: return Vector2(boss.x, boss.z)
	return null

func inside() -> bool:
	var P = G.player
	return P.x > HOUSE[0] + 0.7 and P.x < HOUSE[2] - 0.7 and P.z > HOUSE[1] + 0.7 and P.z < HOUSE[3] - 0.7

func boss_alive() -> bool:
	return boss != null and is_instance_valid(boss) and not boss.dead

func interact() -> Variant:
	var P = G.player
	var me := Vector2(P.x, P.z)
	var k = G.shop.key()
	if vaccine == 0 and me.distance_to(Vector2(COOLER.x, COOLER.z)) < 1.7:
		return {"text": func(): return k + "  Prendre le vaccin dans la glacière", "use": take_vaccine}
	if vaccine == 1 and me.distance_to(HATCH) < 1.9:
		if G.quetes and not G.quetes.fini():
			return {"text": func(): return "Sas de dépôt · la première dose ne suffit pas : il faut le vaccin fini", "use": func(): Sfx.play("deny", -4.0)}
		return {"text": func(): return k + "  Déposer le vaccin dans le sas", "use": deliver}
	return null

func take_vaccine() -> void:
	if vaccine != 0: return
	vaccine = 1
	cooler_lid.rotation.x = -1.7
	var v = cooler_lid.get_parent().get_node_or_null("flacon")
	if v: v.visible = false
	cooler_led.material_override = M.led_r
	cooler_light.light_color = Color(1.0, 0.35, 0.25)
	Sfx.play("pickup", -2.0)
	G.player.rumble(0.3, 0.2, 0.15)
	G.say("PREMIÈRE DOSE DU VACCIN · IL MANQUE LE STABILISANT", Color("#6fd0ff"))
	G.director.spike(1.5, "vaccin")

## Le vaccin est livré : la dernière bataille commence (le Colosse et une dernière vague, plus d'autres arrivées).
func deliver() -> void:
	if vaccine != 1: return
	vaccine = 2
	final = 1
	final_left = FINAL_N.get(G.diff, 14)
	final_t = 3.0
	boss_t = 7.0
	G.director.final = true
	hatch_lamp.material_override = M.led_g
	Sfx.play("pickup", -2.0)
	G.say("VACCIN LIVRÉ", Color("#8cff5c"))
	G.radio.say("depot_ok")

func give_vaccine() -> void:
	if vaccine == 0: take_vaccine()

func _spawn_far(px: float, pz: float, dmin: float, dmax: float) -> Variant:
	var best = null
	var pool := []
	for s in G.D.SPAWNS:
		if s.zone != "ville": continue
		var d := Vector2(s.x + 0.5 - px, s.z + 0.5 - pz).length()
		# le barrage est fermé : seulement les brèches d'où l'on peut rejoindre le joueur à pied
		if d >= dmin and d <= dmax and Grid.walk_dist(s.x + 0.5, s.z + 0.5) >= 0.0: pool.append(s)
	if pool.size() > 0: best = pool.pick_random()
	return best

func tick(dt: float, t: float) -> void:
	var P = G.player
	if not house_in and inside():
		house_in = true
		# deux habitants de la maison attendaient dans le bureau du fond
		if not G.t_on("noz"):
			for s in [[69.5, 61.6], [72.6, 62.4]]:
				var zb: Zombie = G.director.spawn(s[0], s[1], G.director.zombie_stats(G.director.curves(G.director.level, G.md()), G.md()))
				zb.t = 2.0
				zb.state = "chase"
	# la lampe du bureau grésille
	if house_light:
		var k := 0.8 + 0.2 * sin(t * 41.0)
		if sin(t * 1.7) + sin(t * 2.9) > 1.4: k = 0.08
		house_light.light_energy = 1.1 * k
	# les médecins passent derrière la vitre
	for sh in shadows:
		var u: float = 0.5 + 0.5 * sin(t * sh.sp + sh.ph)
		sh.mi.position.x = lerpf(sh.x0, sh.x1, u)
	if final != 1: return
	# le Colosse sort au bout de quelques secondes, la dernière vague arrive par les égouts
	if boss_t > 0.0:
		boss_t -= dt
		if boss_t <= 0.0:
			_spawn_boss(P.x, P.z)
	final_t -= dt
	if final_left > 0 and final_t <= 0.0 and G.director.alive_count() < 10 and not G.t_on("noz"):
		var s = _spawn_far(P.x, P.z, 14.0, 50.0)
		if s:
			var m := G.md()
			G.director.spawn(s.x + 0.5, s.z + 0.5, G.director.zombie_stats(G.director.curves(maxf(G.director.level, 6.0), m), m))
			final_left -= 1
		final_t = randf_range(1.2, 2.4)
	elif G.t_on("noz"):
		final_left = 0
	# victoire : le Colosse est mort et il n'en reste plus un seul
	if boss != null and not boss_alive() and boss_t <= 0.0 and final_left == 0 and G.director.alive_count() == 0:
		# étape 13 : pas encore fini, il faut rejoindre la zone d'atterrissage et tenir jusqu'à l'hélicoptère
		final = 2
		G.say("LE COLOSSE EST TOMBÉ", Color("#8cff5c"))
		if G.extraction: G.extraction.begin()

func _spawn_boss(px: float, pz: float) -> void:
	var s = _spawn_far(px, pz, 16.0, 45.0)
	if s == null: s = _spawn_far(px, pz, 6.0, 90.0)
	# en dernier recours : il remonte par la bouche de métro (derrière le barrage, comme le camp)
	var at := Vector2(s.x + 0.5, s.z + 0.5) if s else Vector2(38.5, 121.5)
	boss = G.director.spawn(at.x, at.y, {"kind": "walk", "speed": 1.25, "hp": 30000.0, "level": G.director.level, "type": "brute", "boss": true})
	G.director.spike(3.0, "colosse")
	G.player.rumble(0.6, 0.5, 0.6)
	G.say("LE COLOSSE", Color("#ff4a3a"))

## Phase enragée du Colosse (moitié de sa vie) : 5 zombies (8 en Compliqué) arrivent en courant.
func boss_rage(b) -> void:
	G.say("LE COLOSSE EST ENRAGÉ", Color("#ff4a3a"))
	var n := 5 if G.diff == "normal" else 8
	for i in n:
		var s = _spawn_far(G.player.x, G.player.z, 12.0, 30.0)
		if s == null: continue
		var m := G.md()
		var st: Dictionary = G.director.zombie_stats(G.director.curves(maxf(G.director.level, 6.0), m), m)
		st.kind = "run"
		G.director.spawn(s.x + 0.5, s.z + 0.5, st)

## Après la victoire, quelques secondes pour savourer, puis l'écran de fin.
func after_win(dt: float) -> bool:
	if final != 3: return false            # plus utilisé : la fin passe par extraction.gd (étape 13)
	win_t += dt
	return win_t > 9.0
