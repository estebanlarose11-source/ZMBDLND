extends Node3D
## La vraie fin (étape 13, demande du propriétaire du 16 décembre 2026) : après le Colosse, l'extraction.
##  1. Roussel fait tirer une fusée verte sur le terrain vague à l'est du camp, derrière le barrage : la zone d'atterrissage (LZ).
##  2. Le joueur la rejoint ; l'hélicoptère arrive et tourne au-dessus. Il faut TENIR LA ZONE (90 s, 120 s en
##     Compliqué) : le temps n'avance que dans le cercle vert. Le bruit du rotor attire les morts, de plus en plus.
##  3. L'hélicoptère se pose : « Monter dans l'hélicoptère » à la porte de côté.
##  4. Scène finale vue de la cabine (il décolle, la ville sous les pieds), écran noir, épilogue, générique
##     (data/generique.txt, tiré de CREDITS.md par tools/generique.py), puis l'écran de victoire.
## L'hélicoptère est fait ici, en formes simples (cellule, verrière, poutre de queue, rotors, patins, phare).

const LZ := Vector2(70.0, 142.0)       # centre de la zone d'atterrissage : le terrain vague à l'est du camp, derrière le barrage (8 m sans obstacle)
const LZ_R := 8.0
const HOLD := {"normal": 90.0, "hard": 120.0}
const ROTOR_R := 5.8
const EPILOGUE := [
	"Au matin, l'Opération Cendres effaçait Bellevigne des cartes.",
	"Officiellement, il n'y avait plus personne à sauver.",
	"%s ont quitté la ville cette nuit-là, avec le vaccin et les preuves.",
	"Sans le savoir, ils emportaient aussi le virus.",
	"FIN DU CHAPITRE 1",
]
const NOMBRES := ["", "Un survivant", "Deux survivants", "Trois survivants", "Quatre survivants", "Cinq survivants", "Six survivants", "Sept survivants"]

var st := 0                            # 0 rien, 1 rejoindre la zone, 2 tenir, 3 posé (monter), 4 à bord (fin)
var hold := 0.0                        # temps tenu dans la zone
var hold_max := 90.0
var spawn_t := 0.0
var out_t := 0.0                       # temps passé hors de la zone pendant qu'il faut la tenir
var out_cd := 0.0
var wave_said := false
var t := 0.0
# l'hélicoptère
var heli: Node3D
var body: Node3D
var cabine: Cabine                     # l'intérieur, pour la scène finale
var rotor: Node3D
var rotor_t: Node3D
var spot: SpotLight3D
var beacon: OmniLight3D
var snd: AudioStreamPlayer3D
var hpos := Vector3.ZERO
var hvel := Vector3.ZERO
var hyaw := 0.0
var phase := ""                        # approche, orbite, stationnaire, descente, pose, depart
var orb := 0.0
var desc_t := 0.0
var dust_t := 0.0
# la zone
var zone: Node3D
var ring: MeshInstance3D
var flare_l: OmniLight3D
var smoke_t := 0.0
# l'écran de fin
var ui: CanvasLayer
var bar_box: Control
var bar_l: Label
var bar_fill: ColorRect
var black: ColorRect
var epi_l: Label
var cred: VBoxContainer
var fin_t := 0.0
var fin_part := 0                      # 0 cabine, 1 épilogue, 2 générique
var part_t := 0.0
var cam_yaw := 0.0
var heli_vrai := false
var door_dark: MeshInstance3D           # l'intérieur sombre vu de dehors : caché quand on est à bord

const RING_SH := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float t = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float edge = smoothstep(0.90, 0.955, r) * (1.0 - smoothstep(0.975, 1.0, r));
	float dash = step(0.5, fract(atan(p.y, p.x) * 6.0 / 3.14159 + t * 0.15));
	float inner = smoothstep(0.2, 0.95, r) * (1.0 - step(0.955, r)) * 0.06;
	float a = edge * (0.55 + 0.45 * dash) + inner;
	ALBEDO = vec3(0.25, 1.0, 0.35) * (0.7 + 0.3 * sin(t * 3.0));
	ALPHA = clamp(a, 0.0, 1.0);
}
"""


func reset() -> void:
	st = 0; hold = 0.0; spawn_t = 0.0; out_t = 0.0; out_cd = 0.0; wave_said = false
	phase = ""; fin_t = 0.0; fin_part = 0; part_t = 0.0
	if heli: heli.queue_free(); heli = null
	if cabine: cabine.queue_free(); cabine = null
	if zone: zone.queue_free(); zone = null
	if ui: ui.queue_free(); ui = null
	if G.weapons and G.weapons.vm_root: G.weapons.vm_root.visible = true
	if G.player and G.player.torch: G.player.torch.visible = true


## Le Colosse et la dernière vague sont tombés : la fusée verte est tirée, il faut rejoindre la zone.
func begin() -> void:
	if st != 0: return
	st = 1
	hold = 0.0
	hold_max = HOLD.get(G.diff, 90.0)
	spawn_t = 6.0
	_build_zone()
	_build_ui()
	Sfx.play3d("fusee", Vector3(LZ.x, 0.5, LZ.y), 6.0)
	G.say("FUSÉE VERTE · ZONE D'ATTERRISSAGE", Color("#8cff5c"))


func tenir() -> void:
	st = 2
	_heli_build()
	G.say("TENEZ LA ZONE", Color("#8cff5c"))

func lz_at() -> Variant:
	return LZ if st >= 1 and st <= 2 else null

func door_at() -> Variant:
	if st != 3 or heli == null: return null
	var d := _door()
	return Vector2(d.x, d.z)

func in_zone() -> bool:
	return Vector2(G.player.x, G.player.z).distance_to(LZ) < LZ_R

func hold_left() -> float:
	return maxf(0.0, hold_max - hold)

func hold_obj() -> String:
	var l := ceili(hold_left())
	if not in_zone(): return "Revenir dans la zone d'atterrissage !"
	return "Tenir la zone d'atterrissage · hélicoptère dans %d:%02d" % [l / 60, l % 60]


# ------------------------------------------------------------------ pendant la partie
func tick(dt: float) -> void:
	if st == 0 or st == 4: return
	t += dt
	var P = G.player
	if ring:
		ring.material_override.set_shader_parameter("t", t)
		ring.visible = st <= 2
	_flare(dt)
	if st == 1:
		_waves(dt, 0.0)
		if in_zone(): tenir()
	elif st == 2:
		var inside := in_zone()
		if inside:
			hold += dt
			out_t = 0.0
		else:
			out_t += dt
		out_cd -= dt
		if out_t > 5.0 and out_cd <= 0.0:
			G.radio.say("lz_dehors")
			out_cd = 25.0
		if not wave_said and hold > hold_max * 0.5:
			wave_said = true
			G.radio.say("lz_vague")
			G.say("ILS ARRIVENT DE PARTOUT", Color("#ff5a40"))
			for i in (6 if G.diff == "normal" else 9):
				_spawn_one(true)
		_waves(dt, hold / hold_max)
		if hold >= hold_max and phase == "stationnaire":
			phase = "descente"; desc_t = 0.0
	elif st == 3:
		_waves(dt, 1.0)
	_bar_tick()
	if heli: _heli_tick(dt)


## Les morts arrivent vers la zone : de plus en plus serrés, de plus en plus de coureurs.
func _waves(dt: float, k: float) -> void:
	if G.t_on("noz"): return
	spawn_t -= dt
	var hard := G.diff != "normal"
	var cap := int(lerpf(6.0, 15.0, k)) + (4 if hard else 0)
	if st == 1: cap = 5
	if spawn_t > 0.0 or G.director.alive_count() >= cap: return
	_spawn_one(randf() < lerpf(0.15, 0.6, k))
	spawn_t = lerpf(2.6, 0.9, k) * (0.75 if hard else 1.0) * (1.8 if st == 1 else 1.0)

func _spawn_one(run: bool) -> void:
	var P = G.player
	var s = G.campagne._spawn_far(P.x, P.z, 18.0, 46.0)
	if s == null: return
	var m := G.md()
	var lv := maxf(G.director.level, 6.0)
	var stt: Dictionary = G.director.zombie_stats(G.director.curves(lv, m), m)
	if run: stt.kind = "run"
	if G.speciaux: G.speciaux.roll(stt, lv)
	var zb = G.director.spawn(s.x + 0.5, s.z + 0.5, stt)
	if zb: zb.t = 1.5


## La zone : cercle vert au sol, fusée posée au centre, colonne de fumée verte.
func _build_zone() -> void:
	zone = Node3D.new()
	add_child(zone)
	zone.position = Vector3(LZ.x, 0.0, LZ.y)
	ring = MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(LZ_R * 2.0, LZ_R * 2.0)
	ring.mesh = pm
	var sm := ShaderMaterial.new(); var sh := Shader.new(); sh.code = RING_SH; sm.shader = sh
	ring.material_override = sm
	ring.position.y = 0.04
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zone.add_child(ring)
	# la fusée : un tube au sol, le bout qui brûle
	var tube := MeshInstance3D.new()
	var cm := Bloc.cyl(0.03, 0.3, 14, 0.004, 0.03)
	tube.mesh = cm
	var tm := StandardMaterial3D.new(); tm.albedo_color = Color(0.7, 0.12, 0.08)
	tube.material_override = tm
	tube.rotation.z = 1.35
	tube.position = Vector3(0.6, 0.04, 0.3)
	zone.add_child(tube)
	if Cat.has("objet/fusee2"):
		tube.visible = false
		var fu := Modeles.pose(zone, "objet/fusee2", Vector3(0.6, 0.03, 0.3), PI / 2.0, 1.45); fu.rotation.x = -0.02
	var tip := MeshInstance3D.new()
	var sp := SphereMesh.new(); sp.radius = 0.05; sp.height = 0.1
	tip.mesh = sp
	var em := StandardMaterial3D.new(); em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.albedo_color = Color(0.7, 1.0, 0.7)
	tip.material_override = em
	tip.position = Vector3(0.75, 0.06, 0.3)
	zone.add_child(tip)
	flare_l = OmniLight3D.new()
	flare_l.light_color = Color(0.35, 1.0, 0.4)
	flare_l.omni_range = 11.0
	flare_l.light_energy = 2.4
	flare_l.position = Vector3(0.8, 0.5, 0.3)
	zone.add_child(flare_l)

func _flare(dt: float) -> void:
	if zone == null: return
	var on := st <= 3
	flare_l.visible = on
	if not on: return
	flare_l.light_energy = 2.2 + 0.6 * sin(t * 23.0) * sin(t * 7.0)
	smoke_t -= dt
	if smoke_t <= 0.0:
		smoke_t = 0.09 if int(G.settings.quality) > 0 else 0.2
		var c := zone.global_position + Vector3(0.8, 0.2, 0.3)
		var w := Vector3(0.35, 1.4 + randf() * 0.6, 0.15)
		if heli and hpos.y < 22.0:        # le souffle du rotor couche la fumée
			var away := Vector3(c.x - hpos.x, 0.0, c.z - hpos.z)
			if away.length() > 0.1: w += away.normalized() * 2.5
		G.fx.smoke(c, w, randf_range(4.5, 6.5), 0.8, 4.2, Color(0.4, 1.0, 0.45, 0.8), -0.05, 0.4)


# ------------------------------------------------------------------ l'hélicoptère
func _mat(c: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	return Mat.detail(c, metal, rough, 2.0)          # R5 b : vraie surface (relief, rugosité)

func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.material_override = mat
	mi.position = pos; mi.rotation = rot; mi.scale = scl
	parent.add_child(mi)
	return mi

func _box(x: float, y: float, z: float) -> Mesh:
	var b := Bloc.box(Vector3(x, y, z)); return b

func _cyl(r0: float, r1: float, h: float, seg := 16) -> Mesh:
	var c := Bloc.cyl(r1, h, seg, 0.004, r0)
	return c

## Hélicoptère sanitaire de l'armée (dessin propre au jeu), le nez vers +Z, environ 13 m de long.
func _heli_build() -> void:
	heli = Node3D.new()
	add_child(heli)
	body = Node3D.new()
	heli.add_child(body)
	var vrai := Cat.has("camp/helico") and _heli_vrai()
	if not vrai: _heli_cellule()
	# feux : rouge et vert de position, gyrophare rouge sur le dos
	var lr := _mat(Color(1, 0.1, 0.05)); lr.emission_enabled = true; lr.emission = Color(1, 0.1, 0.05); lr.emission_energy_multiplier = 3.0
	var lg := _mat(Color(0.1, 1, 0.2)); lg.emission_enabled = true; lg.emission = Color(0.1, 1, 0.2); lg.emission_energy_multiplier = 3.0
	var sm := SphereMesh.new(); sm.radius = 0.08; sm.height = 0.16
	if not vrai:
		_part(body, sm, lr, Vector3(-1.2, 2.15, -8.0))
		_part(body, sm, lg, Vector3(1.2, 2.15, -8.0))
		_part(body, sm, lr, Vector3(0, 3.35, -1.6))
	else:
		for e in [[lr, Vector3(-2.6, 1.95, -8.2)], [lg, Vector3(2.6, 1.95, -8.2)], [lr, Vector3(0, 2.62, -3.4)]]: _part(body, sm, e[0], e[1], Vector3.ZERO, Vector3.ONE * 0.3)
	beacon = OmniLight3D.new()
	beacon.light_color = Color(1, 0.15, 0.1); beacon.omni_range = 7.0; beacon.light_energy = 0.0
	beacon.position = Vector3(0, 3.5, -1.6)
	body.add_child(beacon)
	# phare sous le nez
	spot = SpotLight3D.new()
	spot.position = Vector3(0, 0.75, 2.9)
	spot.spot_range = 70.0; spot.spot_angle = 13.0; spot.light_energy = 5.0
	spot.light_color = Color(1.0, 0.97, 0.9)
	spot.shadow_enabled = false
	body.add_child(spot)
	if not vrai: _heli_rotors()
	for m in heli.find_children("*", "MeshInstance3D", true, false):
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# le bruit : en boucle, entendu de loin
	snd = AudioStreamPlayer3D.new()
	snd.bus = "SFX"
	var s = Sfx.pick("helico")
	if s is AudioStreamOggVorbis: s.loop = true
	snd.stream = s
	snd.unit_size = 22.0
	snd.max_distance = 450.0
	snd.volume_db = 3.0
	snd.attenuation_filter_cutoff_hz = 9000.0
	snd.position = Vector3(0, 3.0, 0)
	body.add_child(snd)
	snd.play()
	# il arrive du sud-ouest, haut et vite
	hpos = Vector3(LZ.x - 150.0, 60.0, LZ.y - 120.0)
	hvel = Vector3.ZERO
	hyaw = atan2(LZ.x - hpos.x, LZ.y - hpos.z)
	orb = atan2(hpos.z - LZ.y, hpos.x - LZ.x)
	phase = "approche"
	heli.position = hpos

## Un vrai hélicoptère de transport (Sketchfab, sans inscription) : la porte de droite coulissée, les rotors qui tournent.
func _heli_vrai() -> bool:
	for k in ["rotor", "queue", "porte"]:
		if not Cat.has("camp/helico_" + k): return false
	var bp := Modeles.boite("camp/helico_porte"); var bm := Modeles.boite("camp/helico_rotor"); var bq := Modeles.boite("camp/helico_queue")
	var d := Vector3(0, 0, 0.3 - bp.get_center().z)                       # la porte en face du point d'embarquement
	var ax := bm.get_center() + d; var aq := bq.get_center() + d
	rotor = Node3D.new(); rotor.position = ax; body.add_child(rotor)
	rotor_t = Node3D.new(); rotor_t.position = aq; body.add_child(rotor_t)
	for e in [["camp/helico", body, d], ["camp/helico_porte", body, d + Vector3(0.14, 0.0, -bp.size.z * 1.02)],
			["camp/helico_rotor", rotor, d - ax], ["camp/helico_queue", rotor_t, d - aq]]:
		for m in Modeles.mailles(e[0]):
			var mi := MeshInstance3D.new(); mi.mesh = m[0]; mi.transform = Transform3D(Basis(), e[2]) * m[1]; e[1].add_child(mi)
	var disc := MeshInstance3D.new(); disc.mesh = Bloc.cyl(bm.size.x * 0.5, 0.02, 40, 0.004, bm.size.x * 0.5)
	var dm := StandardMaterial3D.new(); dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; dm.albedo_color = Color(0.2, 0.2, 0.2, 0.07)
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc.material_override = dm; disc.position = ax + Vector3(0, 0.1, 0); disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; body.add_child(disc)
	heli_vrai = true
	return true

## La cellule et les rotors construits par le jeu, si le modèle manque.
func _heli_cellule() -> void:
	var olive := _mat(Color(0.15, 0.165, 0.12), 0.55, 0.15)
	var dark := _mat(Color(0.08, 0.09, 0.08), 0.7)
	var under := _mat(Color(0.11, 0.12, 0.09), 0.6, 0.1)
	for m in [olive, dark, under]: m.disable_receive_shadows = true      # pas de rayures d'ombre sur la cellule
	var glass := _mat(Color(0.05, 0.08, 0.1), 0.08, 0.5)
	glass.metallic_specular = 1.0
	var steel := _mat(Color(0.35, 0.36, 0.36), 0.4, 0.7)
	# cellule : une capsule couchée, un peu aplatie, et le ventre
	var cap := CapsuleMesh.new(); cap.radius = 1.2; cap.height = 6.4; cap.radial_segments = 24; cap.rings = 8
	_part(body, cap, olive, Vector3(0, 1.75, 0.2), Vector3(PI / 2, 0, 0), Vector3(1.0, 1.0, 0.92))
	_part(body, _box(2.1, 0.5, 4.4), under, Vector3(0, 0.85, 0.1))
	# capot moteur et entrées d'air
	_part(body, _box(1.5, 0.62, 3.0), olive, Vector3(0, 3.0, -0.4))
	for sx in [-1.0, 1.0]:
		_part(body, _cyl(0.22, 0.22, 0.5), dark, Vector3(sx * 0.62, 3.05, 1.0), Vector3(PI / 2, 0, 0))
		_part(body, _cyl(0.18, 0.24, 0.6), dark, Vector3(sx * 0.55, 3.0, -1.95), Vector3(PI / 2, 0, 0))   # tuyères
	# verrière
	var sph := SphereMesh.new(); sph.radius = 1.0; sph.height = 2.0; sph.radial_segments = 24; sph.rings = 12
	_part(body, sph, glass, Vector3(0, 1.95, 2.75), Vector3.ZERO, Vector3(1.08, 0.82, 1.0))
	_part(body, _box(0.06, 0.9, 0.06), dark, Vector3(0, 2.2, 3.55), Vector3(0.5, 0, 0))                   # montant
	# porte de côté ouverte (côté droit) : l'intérieur sombre, le banc
	door_dark = _part(body, _box(0.08, 1.45, 1.9), dark, Vector3(1.2, 1.75, 0.3))
	_part(body, _box(0.06, 1.5, 1.95), olive, Vector3(1.3, 1.78, -1.6))        # porte coulissée vers l'arrière
	for zz in [-0.75, 1.35]:
		_part(body, _box(0.1, 1.55, 0.1), dark, Vector3(1.24, 1.75, zz))        # montants de la porte
	_part(body, _box(0.8, 0.12, 1.7), _mat(Color(0.2, 0.2, 0.18)), Vector3(0.6, 1.15, 0.3))
	# poutre de queue, dérive, stabilisateur
	_part(body, _cyl(0.22, 0.55, 6.6, 12), olive, Vector3(0, 2.15, -5.8), Vector3(-PI / 2, 0, 0))
	_part(body, _box(0.14, 1.9, 1.25), olive, Vector3(0, 2.95, -8.9), Vector3(-0.35, 0, 0))
	_part(body, _box(2.4, 0.08, 0.65), olive, Vector3(0, 2.15, -8.0))
	# patins
	for sx in [-1.0, 1.0]:
		_part(body, _cyl(0.06, 0.06, 4.6, 8), steel, Vector3(sx * 1.15, 0.08, 0.3), Vector3(PI / 2, 0, 0))
		for sz in [-0.9, 1.4]:
			_part(body, _cyl(0.05, 0.05, 0.85, 8), steel, Vector3(sx * 1.05, 0.45, sz), Vector3(0, 0, sx * -0.3))

func _heli_rotors() -> void:
	var dark := _mat(Color(0.08, 0.09, 0.08), 0.7); var steel := _mat(Color(0.35, 0.36, 0.36), 0.4, 0.7)
	# mât et rotor principal (4 pales) + disque flou ; rotor de queue (2 pales)
	_part(body, _cyl(0.14, 0.18, 0.55, 10), steel, Vector3(0, 3.55, -0.4))
	rotor = Node3D.new(); rotor.position = Vector3(0, 3.85, -0.4)
	body.add_child(rotor)
	_part(rotor, _cyl(0.32, 0.32, 0.18, 12), dark, Vector3.ZERO)
	for i in 4:
		var a := i * PI / 2.0
		var bl := Node3D.new(); bl.rotation.y = a
		rotor.add_child(bl)
		_part(bl, _box(0.34, 0.05, ROTOR_R), dark, Vector3(0, 0, ROTOR_R / 2.0 + 0.2), Vector3(0, 0, 0.06))
	var disc := Bloc.cyl(ROTOR_R + 0.2, 0.02, 40, 0.004, ROTOR_R + 0.2)
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; dm.albedo_color = Color(0.2, 0.2, 0.2, 0.07)
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dmi := _part(body, disc, dm, Vector3(0, 3.86, -0.4))
	dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rotor_t = Node3D.new(); rotor_t.position = Vector3(0.22, 3.05, -9.05)
	body.add_child(rotor_t)
	for i in 2:
		_part(rotor_t, _box(0.05, 1.7, 0.16), dark, Vector3.ZERO, Vector3(i * PI / 2.0, 0, 0))

## Point de la porte (côté droit, au sol), dans le monde.
func _door() -> Vector3:
	return heli.global_transform * Vector3(2.4, 0.0, 0.3)

func _heli_tick(dt: float) -> void:
	var lz3 := Vector3(LZ.x, 0.0, LZ.y)
	var tgt := hpos
	var want_yaw := hyaw
	var vmax := 22.0
	match phase:
		"approche":
			tgt = lz3 + Vector3(cos(orb) * 24.0, 28.0, sin(orb) * 24.0)
			if hpos.distance_to(tgt) < 12.0: phase = "orbite"
		"orbite":
			orb += dt * 0.28
			tgt = lz3 + Vector3(cos(orb) * 24.0, 28.0, sin(orb) * 24.0)
			vmax = 9.0
			if st == 2 and hold_left() < 16.0: phase = "stationnaire"
		"stationnaire":
			tgt = lz3 + Vector3(0, 14.0, 0)
			want_yaw = 0.0
			vmax = 7.0
		"descente":
			desc_t += dt
			var k := clampf(desc_t / 7.0, 0.0, 1.0)
			tgt = lz3 + Vector3(0, lerpf(14.0, 0.0, G.smooth(k)), 0)
			want_yaw = 0.0
			vmax = 6.0
			if k >= 1.0 and hpos.y < 0.05:
				phase = "pose"
				st = 3
				G.say("MONTEZ À BORD", Color("#8cff5c"))
		"pose":
			tgt = lz3
			want_yaw = 0.0
		"depart":
			# il monte, puis part vers le nord (le camp, puis la base), en virant doucement
			var up := clampf(fin_t / 9.0, 0.0, 1.0)
			tgt = lz3 + Vector3(-6.0 * up, 4.0 + 46.0 * G.smooth(up), 30.0 * up * up)
			want_yaw = -0.55 * G.smooth(clampf((fin_t - 2.0) / 7.0, 0.0, 1.0))
			vmax = 9.0
	var d := tgt - hpos
	var want_v := d.limit_length(vmax) if d.length() > 0.02 else Vector3.ZERO
	if phase == "descente" or phase == "pose":
		hpos = hpos.lerp(tgt, minf(1.0, dt * 2.5))
		hvel = Vector3.ZERO
	else:
		hvel = hvel.lerp(want_v, minf(1.0, dt * 0.9))
		hpos += hvel * dt
	var flat := Vector2(hvel.x, hvel.z)
	if flat.length() > 3.0 and phase != "depart":
		want_yaw = atan2(hvel.x, hvel.z)
	hyaw = lerp_angle(hyaw, want_yaw, minf(1.0, dt * 1.2))
	heli.position = hpos
	heli.rotation.y = hyaw
	# il penche dans le sens où il va (nez en bas en avançant, sur le côté en virage)
	var fwd := Vector3(sin(hyaw), 0, cos(hyaw))
	var rt := Vector3(cos(hyaw), 0, -sin(hyaw))
	body.rotation.x = lerpf(body.rotation.x, clampf(hvel.dot(fwd) * 0.018, -0.25, 0.25), minf(1.0, dt * 2.0))
	body.rotation.z = lerpf(body.rotation.z, clampf(-hvel.dot(rt) * 0.03, -0.3, 0.3), minf(1.0, dt * 2.0))
	if phase == "pose":
		body.rotation = Vector3.ZERO
	rotor.rotation.y += dt * (26.0 if phase != "pose" else 22.0)
	rotor_t.rotation.x += dt * 60.0
	beacon.light_energy = 1.6 if fmod(t, 1.1) < 0.12 else 0.0
	# le phare suit le joueur
	if phase == "orbite" or phase == "stationnaire" or phase == "approche":
		var pp := Vector3(G.player.x, 1.0, G.player.z)
		if spot.global_position.distance_to(pp) > 1.0:
			spot.look_at(pp, Vector3.UP)
	spot.visible = phase != "pose" and phase != "depart"
	# le souffle : poussière au sol, la caméra tremble un peu
	if hpos.y < 16.0:
		dust_t -= dt
		if dust_t <= 0.0:
			dust_t = 0.05 if int(G.settings.quality) > 0 else 0.12
			var a := randf() * TAU
			var r := randf_range(2.5, 7.0)
			G.fx.dust(Vector3(hpos.x + cos(a) * r, 0.15, hpos.z + sin(a) * r), 4)
		var dp := Vector2(G.player.x - hpos.x, G.player.z - hpos.z).length()
		if dp < 12.0 and G.mode == "play":
			G.player.shake = maxf(G.player.shake, 0.06 * (1.0 - hpos.y / 16.0))
	# posé : on ne traverse pas la cellule, le rotor écarte les zombies
	if phase == "pose" or phase == "descente":
		_push_out(G.player, 0.36)
		for zb in G.zombies:
			if not zb.dead: _push_out(zb, 0.3)

## Écarte de la cellule (rectangle de 3 m × 12 m, dans le repère de l'hélicoptère).
func _push_out(o, r: float) -> void:
	var inv := heli.global_transform.affine_inverse()
	var l := inv * Vector3(o.x, 0.0, o.z)
	var hx := 1.5 + r
	if absf(l.x) < hx and l.z > -9.5 and l.z < 4.0:
		l.x = hx if l.x >= 0.0 else -hx
		var w := heli.global_transform * l
		o.x = w.x; o.z = w.z


# ------------------------------------------------------------------ monter à bord
func interact() -> Variant:
	if st != 3 or heli == null or phase != "pose": return null
	var d := _door()
	if Vector2(G.player.x - d.x, G.player.z - d.z).length() > 3.2: return null
	var k = G.shop.key()
	if G.reseau.ami_la() and (G.reseau.ami.terre or not G.reseau.pres_ami(d.x, d.z, 9.0)):
		return {"text": func(): return "Hélicoptère · pas sans %s" % G.reseau.ami.nom + (" : va le relever" if G.reseau.ami.terre else ""), "use": func(): Sfx.play("deny", -6.0)}
	return {"text": func(): return k + "  Monter dans l'hélicoptère", "use": board}

func board() -> void:
	if st != 3: return
	st = 4
	G.win = true
	if G.sauve and not G.reseau.invite: G.sauve.erase()
	G.mode = "fin"
	fin_t = 0.0; fin_part = 0; part_t = 0.0
	phase = "depart"
	cam_yaw = 0.0
	if door_dark: door_dark.visible = false
	G.hud.visible = false
	G.weapons.vm_root.visible = false
	G.player.torch.visible = false
	bar_box.visible = false
	G.radio.say("a_bord", true)
	Sfx.play("pickup", -4.0)

## Passer : la cabine → l'épilogue → le générique → l'écran de fin.
func skip() -> void:
	if st != 4: return
	if fin_part == 0: _cabine()
	elif fin_part == 1: _to_part(2)
	else: _finish()

## Dans la cabine : la dernière scène (cine.gd « final »), puis l'épilogue.
func _cabine() -> void:
	if cabine: return
	fin_part = 1; part_t = 0.0
	heli.visible = false
	cabine = Cabine.new()
	add_child(cabine)
	cabine.position = Vector3(20.0, 62.0, 20.0)          # au-dessus de la ville, le nez au sud-ouest
	cabine.rotation.y = -0.5
	black.modulate.a = 0.0
	G.cine.jouer("final", _apres_cabine)

func _apres_cabine() -> void:
	if cabine: cabine.queue_free(); cabine = null
	_to_part(1)

func _to_part(p: int) -> void:
	fin_part = p; part_t = 0.0
	black.modulate.a = 1.0
	epi_l.visible = p == 1
	cred.visible = p == 2
	if p == 2:
		cred.position.y = get_viewport().get_visible_rect().size.y + 20.0
	if p >= 1:
		if snd: snd.stop()
		Sfx.music("title")

func _finish() -> void:
	st = 5
	ui.visible = false
	G.hud.visible = true
	# derrière l'écran de victoire : la ville vue de haut, la fumée verte qui retombe
	var lz3 := Vector3(LZ.x, 0.0, LZ.y)
	G.camera.global_position = lz3 + Vector3(-38.0, 42.0, -30.0)
	G.camera.look_at(lz3 + Vector3(0, 0, 12.0), Vector3.UP)
	if heli: heli.visible = false
	G.mode = "over"
	G.hud.show_over()
	G.main._capture(false)

## La scène finale (mode « fin ») : appelée par main.gd à la place de la partie.
func outro(dt: float) -> void:
	fin_t += dt
	part_t += dt
	t += dt
	for i in range(G.zombies.size() - 1, -1, -1):
		var zb = G.zombies[i]
		if not is_instance_valid(zb): G.zombies.remove_at(i)
		elif zb.gone:                          # tombé pendant la scène : on l'oublie (sinon le jeu plantait)
			zb.queue_free()
			G.zombies.remove_at(i)
		else: zb.tick(dt, false)
	G.fx.tick(dt)
	if fin_part == 0:
		_heli_tick(dt)
		# la caméra : assis sur le banc, on regarde par la porte ouverte, la ville descend
		var cam: Camera3D = G.camera
		var bt := body.global_transform
		var look_yaw := -PI / 2.0 - 0.45 + 0.3 * sin(fin_t * 0.21)  # par la porte (côté droit), vers l'avant, la tête qui tourne
		var pitch := -0.15 - 0.3 * clampf(fin_t / 7.0, 0.0, 1.0)
		var b := Basis(Vector3.UP, look_yaw) * Basis(Vector3.RIGHT, pitch)
		cam.global_transform = Transform3D(bt.basis * b, bt * Vector3(0.72, 1.58 if heli_vrai else 2.0, 0.3))
		cam.fov = 72.0
		# fondu au noir
		black.modulate.a = clampf((fin_t - 9.5) / 2.0, 0.0, 1.0)
		if snd: snd.volume_db = 3.0 - clampf((fin_t - 9.0) / 3.0, 0.0, 1.0) * 30.0
		if fin_t > 12.0: _cabine()
	elif fin_part == 1:
		# l'épilogue : une phrase à la fois, 4,5 s chacune
		var i := int(part_t / 4.5)
		if i >= EPILOGUE.size():
			_to_part(2)
			return
		var u := fmod(part_t, 4.5)
		epi_l.text = EPILOGUE[i] % NOMBRES[clampi(G.equipe.passagers(), 1, 7)] if EPILOGUE[i].contains("%s") else EPILOGUE[i]
		epi_l.modulate.a = clampf(u / 0.8, 0.0, 1.0) * clampf((4.5 - u) / 0.8, 0.0, 1.0)
	else:
		cred.position.y -= dt * 62.0
		if cred.position.y + cred.size.y < -20.0:
			_finish()


# ------------------------------------------------------------------ interface : barre du temps, noir, épilogue, générique
func _build_ui() -> void:
	if ui: return
	ui = CanvasLayer.new()
	ui.layer = 20
	add_child(ui)
	var font: Font = G.hud._font("inter_b") if G.hud else null
	# barre « HÉLICOPTÈRE » en haut, au milieu
	bar_box = Control.new()
	bar_box.anchor_left = 0.5; bar_box.anchor_right = 0.5
	bar_box.offset_left = -210; bar_box.offset_right = 210; bar_box.offset_top = 150; bar_box.offset_bottom = 200
	bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bar_box)
	bar_l = Label.new()
	bar_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar_l.size = Vector2(420, 26)
	var ls := LabelSettings.new(); ls.font_size = 19; ls.font_color = Color("#bfffb0"); ls.outline_size = 4; ls.outline_color = Color(0, 0, 0, 0.8)
	if font: ls.font = font
	bar_l.label_settings = ls
	bar_box.add_child(bar_l)
	var bg := ColorRect.new(); bg.color = Color(0, 0, 0, 0.55); bg.position = Vector2(0, 30); bg.size = Vector2(420, 8)
	bar_box.add_child(bg)
	bar_fill = ColorRect.new(); bar_fill.color = Color("#6fe36a"); bar_fill.position = Vector2(0, 30); bar_fill.size = Vector2(0, 8)
	bar_box.add_child(bar_fill)
	bar_box.visible = false
	# noir, épilogue, générique
	black = ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.modulate.a = 0.0
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(black)
	epi_l = Label.new()
	epi_l.set_anchors_preset(Control.PRESET_FULL_RECT)
	epi_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	epi_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	epi_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var es := LabelSettings.new(); es.font_size = 30; es.font_color = Color("#e8dcc0")
	if font: es.font = font
	epi_l.label_settings = es
	epi_l.visible = false
	black.add_child(epi_l)
	cred = VBoxContainer.new()
	cred.anchor_left = 0.5; cred.anchor_right = 0.5
	cred.offset_left = -480; cred.offset_right = 480
	cred.add_theme_constant_override("separation", 6)
	cred.visible = false
	black.add_child(cred)
	_fill_credits(font)

func _fill_credits(font: Font) -> void:
	var f := FileAccess.open("res://data/generique.txt", FileAccess.READ)
	if f == null: return
	for line in f.get_as_text().split("\n"):
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var s := LabelSettings.new()
		if font: s.font = font
		if line.begins_with("= "):
			l.text = line.substr(2); s.font_size = 46; s.font_color = Color("#d9c27a")
		elif line.begins_with("# "):
			l.text = line.substr(2).to_upper(); s.font_size = 22; s.font_color = Color("#8cff5c")
		elif line.contains("\t"):
			var p := line.split("\t")
			l.text = p[0] + "  —  " + p[1]; s.font_size = 19; s.font_color = Color("#e8dcc0")
		else:
			l.text = line; s.font_size = 19; s.font_color = Color("#e8dcc0")
		l.label_settings = s
		cred.add_child(l)

func _bar_tick() -> void:
	if bar_box == null: return
	bar_box.visible = st == 2 and G.mode == "play"
	if not bar_box.visible: return
	var inside := in_zone()
	var l := ceili(hold_left())
	bar_l.text = ("HÉLICOPTÈRE · %d:%02d" % [l / 60, l % 60]) if inside else "HORS DE LA ZONE · LE TEMPS S'ARRÊTE"
	bar_l.label_settings.font_color = Color("#bfffb0") if inside else Color("#ff7a60")
	bar_fill.size.x = 420.0 * clampf(hold / hold_max, 0.0, 1.0)
	bar_fill.color = Color("#6fe36a") if inside else Color("#a04a3a")
