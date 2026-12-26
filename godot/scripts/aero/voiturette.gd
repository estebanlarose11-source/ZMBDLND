class_name AeroVoiturette
extends Node3D
## Une navette électrique de l'aéroport : le premier véhicule que l'on conduit. Deux places devant (conducteur à gauche, passager à
## droite). Avancer / reculer : les touches de marche ; tourner : gauche / droite. Elle bute sur les murs et les marches, renverse les
## morts qu'elle percute, et n'entre pas dans les bâtiments.

# Les réglages (camion.gd change les siens) : vitesse, marche arrière (m/s), distance entre les essieux, rayon et centres des cercles qui butent.
var vmax := 9.4                        # ≈ 34 km/h
var arriere := 3.0
var empat := 1.62
var rayon := 0.68
var cercles := [0.78, -0.78]
var essieu := 0.8
var voie := 0.5
var gabarit := 1.75                    # rayon qui l'entoure (flou de mouvement)
var largeur := 1.25                    # pour descendre à côté
var nom := "la voiturette"
var libre := false                     # pas besoin de la clé des navettes
var autonomie := INF                   # mètres avant que la batterie faiblisse (INF : pleine charge, on n'en voit pas la fin)
var bricole := {}                      # ce que l'atelier y a monté : pare, phares, moteur
const REFUS := ["satellite", "terminal", "jetee", "bas", "hotel", "tour", "avion"]

var M: AeroMonde
var x := 0.0
var z := 0.0
var cap := 0.0                         # même sens que le regard du joueur : avant = (−sin cap, −cos cap)
var v := 0.0
var volant := 0.0
var batterie := 1.0                    # 0 = elle ne démarre pas
var occupee := false
var phares: Array = []
var moteur: AudioStreamPlayer3D
var _dep := []
var _tang := Vector2.ZERO
var bloque_t := 0.0
var parcours := 0.0

func _init(m: AeroMonde, e: Dictionary) -> void:
	M = m
	x = e.x; z = e.z; cap = float(e.ry) + PI / 2.0; batterie = 0.0 if int(e.etat) == 1 else 1.0
	_dep = [x, z, cap, batterie]
	var c := Node3D.new(); c.name = "Caisse"; add_child(c)
	_carrosserie(c)
	poser(9.0)

func _carrosserie(c: Node3D) -> void:
	c.add_child(Cat.inst("aero/voiturette"))
	for s in [-0.42, 0.42]:
		var l := SpotLight3D.new(); l.position = Vector3(-1.22, 0.62, s); l.rotation = Vector3(-0.09, PI / 2.0, 0)
		l.spot_range = 30.0; l.spot_angle = 30.0; l.light_energy = 5.0; l.light_color = Color(1.0, 0.95, 0.82); l.visible = false; l.shadow_enabled = false
		c.add_child(l); phares.append(l)
		var f := MeshInstance3D.new(); f.mesh = Bloc.box(Vector3(0.02, 0.09, 0.16), 0.004); f.position = Vector3(-1.225, 0.6, s)
		var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.9, 0.88, 0.8); mt.emission_enabled = true; mt.emission = Color(1.0, 0.93, 0.78); mt.emission_energy_multiplier = 0.0; f.material_override = mt
		c.add_child(f); l.set_meta("m", mt)
	# le voyant de la batterie : vert = prête, rouge = vide
	var vo := MeshInstance3D.new(); vo.mesh = Bloc.box(Vector3(0.05, 0.03, 0.05), 0.004); vo.position = Vector3(-0.62, 1.02, 0.12)
	var mv := StandardMaterial3D.new(); mv.albedo_color = Color.BLACK; mv.emission_enabled = true; mv.emission = Color(0.1, 1.0, 0.3) if batterie > 0.0 else Color(1.0, 0.1, 0.05); mv.emission_energy_multiplier = 5.0
	vo.material_override = mv; c.add_child(vo)
	moteur = AudioStreamPlayer3D.new(); moteur.bus = "SFX"; moteur.unit_size = 5.0; moteur.max_distance = 60.0; add_child(moteur)
	var s2 = load("res://assets/sfx/voiturette.ogg") if ResourceLoader.exists("res://assets/sfx/voiturette.ogg") else null
	if s2 is AudioStreamOggVorbis: s2.loop = true
	moteur.stream = s2

func remettre() -> void:
	x = _dep[0]; z = _dep[1]; cap = _dep[2]; batterie = _dep[3]; v = 0.0; volant = 0.0; parcours = 0.0; occupee = false; debricoler(); phare(false); moteur.stop(); poser(9.0)

func position_2d() -> Vector2: return Vector2(x, z)
func avant() -> Vector2: return Vector2(-sin(cap), -cos(cap))
func phare(o: bool) -> void:
	for l in phares: l.visible = o; l.get_meta("m").emission_energy_multiplier = 7.0 if o else 0.0
func monter() -> void:
	occupee = true; phare(true); Sfx.play3d("clunk", position + Vector3(0, 0.6, 0), -8.0, 1.4)
	if moteur.stream: moteur.volume_db = -30.0; moteur.play()
func descendre() -> void:
	occupee = false; v = 0.0; phare(false); moteur.stop()

func sol(p: Vector2) -> float: return M.dehors.sol(p.x, p.y)

## Passe-t-elle là ? Ni dans un bâtiment (sauf les hangars et le dépôt), ni par-dessus une marche.
func _permis(p: Vector2, h: float) -> bool:
	if absf(sol(p) - h) > 0.42: return false
	var e: Array = M.dehors.zone_de(p.x, p.y)
	if e.is_empty() or float(e[5]) <= 0.0: return true
	for r in REFUS: if String(e[4]).begins_with(r): return false
	return true

func rouler(dt: float, gaz: float, dir: float) -> void:
	var vm := vmax if batterie > 0.05 else 3.4                             # batterie à plat : elle se traîne, mais elle roule
	var cible := gaz * (vm if gaz > 0.0 else arriere)
	var a := 7.5 if (gaz == 0.0 and absf(v) > 0.1) else (8.0 if signf(cible) != signf(v) and absf(v) > 0.3 else 2.9)
	if gaz == 0.0: a = 2.2
	v = move_toward(v, cible, a * dt)
	volant = G.damp(volant, -dir, 6.0, dt)
	var br := lerpf(0.62, 0.2, clampf(absf(v) / vmax, 0.0, 1.0)) * volant      # moins de braquage quand elle va vite
	cap = wrapf(cap + v / empat * tan(br) * dt, -PI, PI)
	var f := avant()
	var p := Vector2(x, z)
	var np := p + f * v * dt
	var h := sol(p)
	var corr := Vector2.ZERO
	for o in cercles:
		var q = np + f * o
		var c := Grid.collide(q, rayon)
		if c != q: corr += c - q
	np += corr
	if not _permis(np + f * (cercles[0] + 0.22) * (1.0 if v > 0.0 else -1.0), h) or not _permis(np, h): np = p
	var fait := (np - p).dot(f) / maxf(dt, 1e-4)
	if absf(v) > 1.0 and absf(fait) < absf(v) * 0.6:
		if absf(v) > 3.0: Sfx.play3d("clunk", position + Vector3(0, 0.5, 0), -2.0, 0.8); G.noise(position, 14.0, "pas")
		v = fait
	x = np.x; z = np.y; parcours += p.distance_to(np)
	if autonomie < INF: batterie = maxf(0.04, batterie - p.distance_to(np) / autonomie)
	poser(dt)
	bruit_moteur()
	if absf(v) > 3.2: _percuter(f)
	if absf(v) > 4.0 and int(parcours / 6.0) != int((parcours - absf(v) * dt) / 6.0): G.noise(position, 13.0, "pas")

func bruit_moteur() -> void:
	moteur.pitch_scale = 0.7 + absf(v) / vmax * 0.9; moteur.volume_db = lerpf(-20.0, -7.0, clampf(absf(v) / 4.0, 0.0, 1.0))

func _percuter(f: Vector2) -> void:
	for zb in G.zombies:
		if zb.dead or not zb.active: continue
		var w := Vector2(zb.x - x, zb.z - z)
		var av := w.dot(f) * signf(v)
		if av < 0.2 or av > 1.9 or absf(w.cross(f)) > 0.95 or absf(zb.gy() - position.y) > 1.5: continue
		var pt := Vector3(zb.x, position.y + 0.9, zb.z)
		Sfx.play3d("zhit", pt, 2.0, 0.8)
		G.weapons.damage_zombie(zb, (170.0 if bricole.has("pare") else 60.0) * absf(v), false, "voiturette", pt)
		if not zb.dead:
			zb.stag_dir = f * signf(v); zb.stag_dur = 1.2; zb.stag_t = 1.2
		v *= 0.94 if bricole.has("pare") else 0.72

## Les quatre roues suivent le sol.
func poser(dt: float) -> void:
	var f := avant(); var c := Vector2(-f.y, f.x)
	var p := Vector2(x, z)
	var hav := (sol(p + f * essieu + c * voie) + sol(p + f * essieu - c * voie)) * 0.5
	var har := (sol(p - f * essieu + c * voie) + sol(p - f * essieu - c * voie)) * 0.5
	var hd := (sol(p + f * essieu + c * voie) + sol(p - f * essieu + c * voie)) * 0.5
	var hg := (sol(p + f * essieu - c * voie) + sol(p - f * essieu - c * voie)) * 0.5
	var k := 1.0 - exp(-14.0 * dt)
	position = Vector3(x, lerpf(position.y, (hav + har) * 0.5, k), z)
	_tang = _tang.lerp(Vector2(atan2(hav - har, essieu * 2.0), atan2(hd - hg, voie * 2.0)), k)
	rotation = Vector3(0, cap - PI / 2.0, 0)
	get_child(0).rotation = Vector3(_tang.y, 0, -_tang.x)

## Une place assise dans le monde : 0 = conducteur (à gauche), 1 = passager, 2 = à l'arrière, dos à la route (Élise, quand on est deux).
func siege(i: int) -> Transform3D:
	if i == 2: return (global_transform * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0.62, 0.3, 0.0))).orthonormalized()
	var t := global_transform * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(0.16, 0.32, 0.33 if i == 0 else -0.33))
	return t.orthonormalized()

## Conduit-on depuis le siège, ou vu de derrière ? (touche du couteau : changer de vue)
func dedans() -> bool: return int(G.settings.get("vue_voit", 1)) == 0
func recul() -> float: return 4.3
func pivot() -> Vector3: return Vector3(0, 1.45, 0)
var _loin := 0.0
var _pv := Vector3.INF
## Vu de derrière : on tourne librement autour avec la souris ou le stick droit ; un mur derrière la rapproche, le sol la relève.
func camera(cam: Camera3D, dt := 0.0) -> void:
	var P = G.player; var b := Basis(Vector3.UP, P.yaw) * Basis(Vector3.RIGHT, clampf(P.pitch - 0.12, -1.25, 0.3))
	var o := position + pivot()
	# elle prend un peu de retard dans l'élan et au freinage : on sent la vitesse
	if dt <= 0.0 or _pv == Vector3.INF or _pv.distance_to(o) > 4.0: _pv = o
	else: _pv = _pv.lerp(o, 1.0 - exp(-16.0 * dt));
	var d := b * Vector3(0, 0, 1)
	var vk := clampf(absf(v) / vmax, 0.0, 1.0)
	var l: float = clampf(Grid.ray_t(o, d, recul() * 1.35) - 0.35, 1.2, recul() * (1.0 + 0.18 * vk))
	_loin = l if dt <= 0.0 or l < _loin or _loin <= 0.0 else G.damp(_loin, l, 3.0, dt)      # vite devant un mur, doucement en s'éloignant
	var c := _pv + d * _loin
	c.y = maxf(c.y, Rues.floor_y(c.x, c.z) + 0.35)
	cam.global_transform = Transform3D(b, c)
	cam.fov = float(G.settings.fov) * (1.0 + 0.09 * vk * vk)

## Un endroit libre à côté pour descendre.
func a_cote() -> Vector2:
	var f := avant(); var c := Vector2(-f.y, f.x)
	for s in [-largeur, largeur]:
		var q = Vector2(x, z) + c * s
		if Grid.collide(q, 0.36).distance_to(q) < 0.02 and absf(sol(q) - position.y) < 0.6: return q
	var q: Vector2 = Vector2(x, z) - f * (cercles[0] + 1.12)
	return Grid.collide(q, 0.36)

## Garée, elle ne se traverse pas à pied.
func repousser(p: Vector2, r := 0.36) -> Vector2:
	var f := avant()
	for o in (cercles + [0.0]):
		var c = Vector2(x, z) + f * o
		var d := p.distance_to(c)
		if d < rayon + r and d > 0.001: p = c + (p - c) / d * (rayon + r)
	return p

# ------------------------------------------------------------------ l'atelier (mission « La navette de Julien »)
## Monte une pièce : le pare-buffle écarte les morts, les gros phares portent loin, le moteur la fait filer.
func monter_piece(k: String) -> void:
	if bricole.has(k): return
	bricole[k] = true
	var c := get_child(0); var g := Node3D.new(); g.name = "Piece_" + k; c.add_child(g)
	var acier := Mat.detail(Color(0.1, 0.1, 0.11), 0.75, 0.38, 14.0)
	match k:
		"pare":
			for q in [[Vector3(-1.42, 0.3, -0.52), Vector3(-1.42, 0.3, 0.52)], [Vector3(-1.46, 0.62, -0.5), Vector3(-1.46, 0.62, 0.5)], [Vector3(-1.4, 0.92, -0.4), Vector3(-1.4, 0.92, 0.4)],
					[Vector3(-1.42, 0.22, -0.4), Vector3(-1.4, 0.95, -0.4)], [Vector3(-1.42, 0.22, 0.4), Vector3(-1.4, 0.95, 0.4)], [Vector3(-1.44, 0.24, 0.0), Vector3(-1.42, 0.94, 0.0)],
					[Vector3(-1.42, 0.36, -0.4), Vector3(-1.0, 0.36, -0.4)], [Vector3(-1.42, 0.36, 0.4), Vector3(-1.0, 0.36, 0.4)]]: g.add_child(_tube(q[0], q[1], 0.026, acier))
		"phares":
			g.add_child(_tube(Vector3(-0.72, 1.92, -0.5), Vector3(-0.72, 1.92, 0.5), 0.018, acier))
			var ve := StandardMaterial3D.new(); ve.albedo_color = Color(0.95, 0.94, 0.88); ve.emission_enabled = true; ve.emission = Color(1.0, 0.95, 0.82); ve.emission_energy_multiplier = 1.2; ve.roughness = 0.15
			for z0 in [-0.36, -0.12, 0.12, 0.36]:
				var b := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.085; cy.bottom_radius = 0.07; cy.height = 0.09; cy.radial_segments = 24; b.mesh = cy; b.material_override = acier; b.rotation.z = PI / 2; b.position = Vector3(-0.76, 2.0, z0); g.add_child(b)
				var f := MeshInstance3D.new(); var c2 := CylinderMesh.new(); c2.top_radius = 0.076; c2.bottom_radius = 0.076; c2.height = 0.012; c2.radial_segments = 24; f.mesh = c2; f.material_override = ve; f.rotation.z = PI / 2; f.position = Vector3(-0.808, 2.0, z0); g.add_child(f)
			for l in phares: l.spot_range = 62.0; l.light_energy = 11.0; l.spot_angle = 36.0
		"moteur": vmax = 13.0; empat = 1.7
func debricoler() -> void:
	for k in bricole:
		var g = get_child(0).get_node_or_null("Piece_" + str(k))
		if g: g.free()
	if not bricole.is_empty(): vmax = 9.4; empat = 1.62
	for l in phares: if bricole.has("phares"): l.spot_range = 30.0; l.light_energy = 5.0; l.spot_angle = 30.0
	bricole.clear()
static func _tube(a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var c := CapsuleMesh.new(); c.radius = r; c.height = a.distance_to(b) + r * 2.0; c.radial_segments = 16; c.rings = 4; mi.mesh = c; mi.material_override = m
	var u := (b - a).normalized(); var w := u.cross(Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.FORWARD).normalized()
	mi.transform = Transform3D(Basis(w, u, w.cross(u)), (a + b) * 0.5); return mi
