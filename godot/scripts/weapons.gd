extends Node3D
## Armes : arme en main (modèles Blender du jeu + bras), tir (balles qui traversent, dispersion, portée), recul,
## flamme et lumière du canon, douilles, rechargement, changement d'arme, couteau, Le Souffleur, Le Fulgurant.
## Même comportement que src/game/weapons.js. La cadence est « programmée » : juste même si les images/s baissent.

const VM_FOV := 58.0
## Armes de 2026 : packs « bras + arme + animations » (assets/armes/<id>.glb, tools/sketchfab/armes.mjs, CC BY 4.0).
## Repère du pack : l'arme vise +Z, le haut est +Y. eye = œil à la hanche (dans ce repère),
## pitch = regard un peu vers le bas (degrés), k = taille (pack → mètres), fov = champ de vision de l'arme en main,
## gun = os de l'arme (flamme du canon), rear / front = cran de mire et guidon (ou les 2 bouts de la lunette),
## back = œil derrière le cran en visée, noads = pas de visée (minigun), scope = lunette (image de la lunette en visée),
## muzzle = bout du canon (repère du pack, sur la pose d'attente), center = milieu de l'arme posée,
## clips = animations : fin du nom, ou [fin du nom, début, fin] (un morceau d'une animation : M4A1),
## hide = maillages cachés (morceaux du corps que la caméra traverse), shine = [clarté, métal, rugosité] de l'arme.
## Gestes de course (xd, saiga, sniper) et de sortie (sniper) empruntés à d'autres packs de Cransh (tools/sketchfab/emprunt.mjs).
## Mires : rear / front ne servent que de point de départ ; les vraies mires sont mesurées sur le modèle
## (_measure_sights) et la visée les recale pile au centre de l'écran à chaque image (_align_sights).
## Valeurs mesurées sur des vues de côté / de dessus quadrillées et des vues à la 1re personne du pack.
const PACKS := {
	"xd": {"k": 1.0, "eye": Vector3(0.08, 0.205, 0.035), "pitch": -3.0, "fov": 58.0, "shine": [1.7, 0.55, 0.42],
		"rear": Vector3(-0.045, 0.147, 0.335), "front": Vector3(-0.045, 0.148, 0.50), "back": 0.36,
		"muzzle": Vector3(-0.045, 0.118, 0.52), "center": Vector3(-0.045, 0.1, 0.42), "gun": "PBody",
		"clips": {"idle": "Idle", "walk": "Walk", "run": "Run", "fire": "Fire", "reload": "Reload_easy", "reload_empty": "Reload_full"}},
	"deagle": {"k": 1.0, "eye": Vector3(0.05, 1.63, 0.15), "pitch": -6.0, "fov": 50.0,
		"rear": Vector3(-0.035, 1.562, 0.33), "front": Vector3(-0.035, 1.564, 0.535), "back": 0.3,
		"muzzle": Vector3(-0.035, 1.53, 0.55), "center": Vector3(-0.035, 1.5, 0.42), "gun": "Weapon",
		"clips": {"draw": "Equip", "idle": "Idle", "walk": "Walk", "run": "Run", "fire": "Fire", "reload": "Reload", "reload_empty": "Reload_Empty"}},
	"sniper": {"k": 1.0, "eye": Vector3(0.05, 0.30, -0.1), "pitch": -3.0, "fov": 58.0, "scope": true,
		"rear": Vector3(-0.05, 0.257, 0.07), "front": Vector3(-0.05, 0.257, 0.25), "back": 0.08,
		"muzzle": Vector3(-0.05, 0.19, 0.69), "center": Vector3(-0.05, 0.17, 0.17), "gun": "Body",
		"clips": {"idle": "_Idle", "draw": "_Draw", "walk": "_Walk", "run": "_Run", "fire": "Shot_nosight", "reload": "_Reload", "reload_empty": "Reload_Full"}},
	"kdw": {"k": 0.342, "eye": Vector3(0.16, 0.62, -0.1), "pitch": -3.0, "fov": 48.0,
		"rear": Vector3(-0.08, 0.42, 0.36), "front": Vector3(-0.08, 0.421, 0.84), "back": 0.45,
		"muzzle": Vector3(-0.08, 0.315, 1.22), "center": Vector3(-0.08, 0.25, 0.7), "gun": "PBody",
		"clips": {"idle": "_Idle", "draw": "_Draw", "walk": "_Walk", "run": "_Run", "fire": "_Shot", "reload": "_Reload_fast", "reload_empty": "_Reload_full"}},
	"scorpion": {"k": 1.0, "eye": Vector3(0.03, 1.63, 0.05), "pitch": -3.0, "fov": 58.0,
		"rear": Vector3(-0.036, 1.582, 0.256), "front": Vector3(-0.036, 1.588, 0.506), "back": 0.28,
		"muzzle": Vector3(-0.03, 1.537, 0.64), "center": Vector3(-0.036, 1.48, 0.3), "gun": "Weapon",
		"clips": {"draw": "Equip", "idle": "Idle", "walk": "Walk", "run": "Run", "fire": "Fire", "reload": "Reload", "reload_empty": "Reload_Empty"}},
	"saiga": {"k": 0.342, "eye": Vector3(0.12, 0.62, -0.25), "pitch": -3.0, "fov": 48.0,
		"rear": Vector3(-0.14, 0.502, 0.70), "front": Vector3(-0.14, 0.505, 1.17), "back": 0.55,
		"muzzle": Vector3(-0.14, 0.385, 1.67), "center": Vector3(-0.14, 0.38, 0.9), "gun": "Saiga",
		"clips": {"idle": "_Idle", "walk": "_Walk", "run": "_Run", "fire": "_Fire", "reload": "_Reload_Fast", "reload_empty": "_Reload_Full"}},
	# fusil à pompe SPAS-12 (pack « Saps-12 ») : crosse repliée enlevée (tools/sketchfab/armes.mjs, CUT) : rien au-dessus
	# de la ligne de mire ; rechargement = entrée, 2 cartouches, sortie mises bout à bout (Comando_ReloadSeq)
	"spas12": {"k": 0.4, "eye": Vector3(-0.06, 3.74, 0.30), "pitch": -3.0, "fov": 50.0,
		"rear": Vector3(-0.252, 3.606, 0.85), "front": Vector3(-0.232, 3.539, 1.953), "back": 0.95,
		"muzzle": Vector3(-0.215, 3.43, 2.15), "center": Vector3(-0.26, 3.45, 1.1), "gun": "Root_0",
		"clips": {"draw": "Comando_Equip", "idle": "Comando_Idle", "walk": "Comando_Walk", "run": "Comando_Run",
			"fire": ["Comando_Fire", 0.0, 1.0], "reload": "Comando_ReloadSeq"}},
	"m4a1": {"k": 1.0, "eye": Vector3(0.07, 1.58, -0.22), "pitch": -3.0, "fov": 58.0,
		"rear": Vector3(-0.05, 1.513, 0.05), "front": Vector3(-0.05, 1.522, 0.43), "back": 0.22,
		"muzzle": Vector3(-0.05, 1.475, 0.63), "center": Vector3(-0.05, 1.42, 0.2), "gun": "Main_j",
		# ses animations commencent par une longue pose immobile : seule la fin bouge
		"clips": {"idle": ["Fire", 0.0, 0.02], "draw": ["Draw", 8.75, 10.0], "fire": ["Fire", 7.5, 8.33], "reload": "Reload", "reload_empty": ["Reload_Empty", 3.45, 7.5]}},
	"ak74": {"k": 0.342, "eye": Vector3(0.17, 0.52, -0.55), "pitch": -3.0, "fov": 58.0,
		"rear": Vector3(-0.045, 0.468, 0.66), "front": Vector3(-0.045, 0.49, 1.72), "back": 0.85,
		"muzzle": Vector3(-0.045, 0.32, 1.98), "center": Vector3(-0.045, 0.3, 0.55), "gun": "PBody",
		"clips": {"idle": "_Idle", "draw": "_Draw", "walk": "_Walk", "run": "_Run", "fire": "_Shot", "reload": "_Reload", "reload_empty": "_Reload_full"}},
	"m134": {"k": 2.025, "eye": Vector3(0.07, 0.86, -0.2), "pitch": -12.0, "fov": 50.0, "noads": true, "tint": Color(0.17, 0.17, 0.16),
		"muzzle": Vector3(-0.005, 0.707, 0.468), "center": Vector3(0.0, 0.63, 0.25), "gun": "Minigun_M-134_Body",
		"clips": {"draw": "Equip", "idle": "Idle", "walk": "Walk", "run": "Sprint", "fire_loop": "Fire", "reload": "Reload"}},
}
const ARM_RX := "arms_arms|arms_0|sleeve|glove|shirt|hardknuckle|mesh_cloths|mesh_body|mesh_watch|hand_mesh"
var W: Dictionary
var vm_root: Node3D                 # suit la caméra
var models := {}
var cur_m = null
var kick := 0.0
var sprint_k := 0.0                 # R3 : pose de course (0 → 1, en douceur)
var kick_r := 0.0
var flash_t := 0.0
var sway := Vector2.ZERO
## L'arme vit dans les mains : un ressort l'entraîne derrière le regard, le pas et le souffle (angles autour de l'œil, radians). En visant, les
## deux mires bougent ensemble et la balle part là où elles pointent (aim_basis).
var tenue := Vector3.ZERO           # x : gauche-droite, y : haut-bas, z : penché
var _tenue_v := Vector3.ZERO
var _elan := Vector3.ZERO           # recul du corps quand on démarre, s'arrête, saute, retombe (mètres)
var _elan_v := Vector3.ZERO
var _av_v := Vector3.ZERO           # vitesse du joueur à l'image d'avant, dans son repère
var _pas_k := 0.0
var _vm_pos := Vector3.ZERO
var last_yaw := INF
var last_pitch := INF
var muzzle_light: OmniLight3D
var last_fire := -9.0               # heure du dernier tir (1re balle pile au centre en visée)
const MARQUE := ["gun", "bolt", "knife", "smash", "lame", "masse", "golf", "scie"]      # ce qui laisse une plaie
const VISE := ["gun", "bolt", "knife", "lame", "masse", "golf", "scie"]                 # ce qui part de l'œil
const FIRST_SHOT := 0.28            # temps sans tirer pour que la balle suivante reparte pile au centre
var flash_mat: StandardMaterial3D
var arms := {}
var P

func _ready() -> void:
	W = G.WEAPONS
	P = G.player
	vm_root = Node3D.new()
	G.camera.add_child(vm_root)
	G.mains = preload("res://scripts/mains.gd").new()
	G.mains.name = "Mains"
	G.camera.add_child.call_deferred(G.mains)
	var ar: Node3D = Cat.inst("web/arms")
	for mi in ar.find_children("*", "MeshInstance3D", true, false):
		arms[String(mi.name)] = mi
	add_child(ar)
	ar.visible = false
	flash_mat = StandardMaterial3D.new()
	flash_mat.albedo_texture = _flash_tex()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flash_mat.no_depth_test = false
	flash_mat.albedo_color = Color(1.0, 0.82, 0.62) * 3.0
	_vm_flags(flash_mat)
	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.69, 0.38)
	muzzle_light.omni_range = 12.0
	muzzle_light.omni_attenuation = 1.6
	muzzle_light.light_energy = 0.0
	muzzle_light.shadow_enabled = false
	muzzle_light.light_volumetric_fog_energy = 2.0
	G.main.add_child(muzzle_light)
	# (plus de chargement des armes en tâche de fond : en rendu Vulkan, il se bloquait avec le chargement des zombies
	#  et le jeu restait figé au démarrage ; les armes se chargent une par image pendant l'écran titre, _process)

static func _pack_path(id: String) -> String:
	return Cat.path("armes/" + id)

## Arme d'un pack sans les bras (poste d'achat, caisse mystère) ou avec (arme en main).
func _pack_instance(id: String, hands: bool) -> Dictionary:
	var cfg: Dictionary = PACKS[id]
	var res: PackedScene = load(_pack_path(id))
	var sc: Node3D = res.instantiate()
	var k: float = cfg.k
	var g := Node3D.new()
	g.add_child(sc)
	var ap: AnimationPlayer = null
	for n in sc.find_children("*", "AnimationPlayer", true, false): ap = n
	var sk: Skeleton3D = null
	for n in sc.find_children("*", "Skeleton3D", true, false): sk = n
	var arm_rx := RegEx.create_from_string("(?i)" + ARM_RX)
	var hide_rx := RegEx.create_from_string("(?i)" + cfg.get("hide", "^$"))
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		var nm := String(m.name) + "|" + (m.mesh.resource_name if m.mesh else "")
		var is_arm := arm_rx.search(nm) != null or (m.mesh and arm_rx.search(m.mesh.resource_name) != null)
		if hide_rx.search(nm) != null or (not hands and is_arm):
			m.visible = false
			continue
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if hands else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if hands:
			m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			m.layers = 2
			m.extra_cull_margin = 2.0          # boîtes des maillages animés : jamais coupées au bord de l'écran
			for si in m.mesh.get_surface_count():
				var mat = m.get_active_material(si)
				if mat is BaseMaterial3D:
					var mm: BaseMaterial3D = mat.duplicate()
					_vm_flags(mm, cfg.get("fov", VM_FOV))
					if is_arm and cfg.has("tint"):
						# bras nus du pack (minigun) : manches et gants noirs, comme la tenue des autres armes
						mm.albedo_color = cfg.tint
						mm.roughness = 0.85
					elif is_arm:
						mm.subsurf_scatter_enabled = true
						mm.subsurf_scatter_strength = 0.2
					elif cfg.has("shine"):
						# arme trop sombre et mate (pistolet de départ) : un peu plus claire, reflets d'acier
						var sh: Array = cfg.shine
						mm.albedo_color = Color(mm.albedo_color.r * sh[0], mm.albedo_color.g * sh[0], mm.albedo_color.b * sh[0], mm.albedo_color.a)
						mm.metallic = maxf(mm.metallic, sh[1])
						mm.roughness = minf(mm.roughness, sh[2])
					m.set_surface_override_material(si, mm)
	# yaw : l'arme un peu tournée vers le centre de l'écran (on voit mieux son flanc)
	var R := Basis(Vector3.UP, PI + deg_to_rad(cfg.get("yaw", 0.0))) * Basis(Vector3.RIGHT, deg_to_rad(cfg.get("pitch", 0.0)))
	var d := {"g": g, "sc": sc, "ap": ap, "sk": sk, "id": id, "pack": true, "cfg": cfg}
	if hands:
		# animations avancées à la main dans update_viewmodel, juste avant le recalage des mires : la pose de l'arme
		# et la visée sont celles de la même image (sinon le coup de recul du SPAS-12 sortait l'arme de l'écran)
		if ap: ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var eye: Vector3 = cfg.eye
		# visée : l'œil sur la ligne de mire (cran arrière → guidon), arme tournée pour que cette ligne vise droit devant
		d["qh"] = R.get_rotation_quaternion(); d["ph"] = -(R * eye) * k
		d["qa"] = d.qh; d["pa"] = d.ph
		if not cfg.get("noads", false):
			var rear: Vector3 = cfg.rear
			var dir: Vector3 = ((cfg.front as Vector3) - rear).normalized()
			var Ra := Basis(Vector3.UP, PI) * Basis(Quaternion(dir, Vector3(0, 0, 1)))
			var ae: Vector3 = rear - dir * float(cfg.get("back", 0.3))
			d["qa"] = Ra.get_rotation_quaternion(); d["pa"] = -(Ra * ae) * k
		d["k"] = k
		sc.transform = Transform3D(R.scaled(Vector3.ONE * k), d.ph)
		d["ads_off"] = Vector3.ZERO
		d["muzzle"] = (R * ((cfg.muzzle as Vector3) - eye)) * k
	else:
		# arme seule, centrée, canon vers -Z (comme les anciens modèles)
		var c: Vector3 = cfg.center
		sc.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * k), -(Basis(Vector3.UP, PI) * c) * k)
		d["muzzle"] = (Basis(Vector3.UP, PI) * ((cfg.muzzle as Vector3) - c)) * k
	d["sx"] = 0.0; d["sy"] = 0.0; d["sz"] = 0.0
	d["clips"] = _clips(ap, cfg)
	if hands and ap:
		# arme en main : contrôleur d'animation commun (anim.gd), un état par geste du pack
		var st := {}
		for key in d.clips:
			var cl: Array = d.clips[key]
			st[key] = [cl[0], cl[1], cl[2], key in ["idle", "walk", "run", "fire_loop"]]
		var xf := {}
		for key in st:
			xf[key] = 0.25 if key in ["idle", "walk", "run", "fire_loop"] else (0.04 if key.begins_with("fire") else 0.12)
		d["anim"] = Anim.make(ap, "arme_" + id, st, xf)
	d["loop"] = ""
	d["act"] = ""
	d["act_t"] = 0.0
	if not hands and ap:
		# arme posée : l'image 0 de l'attente, puis l'animation s'arrête (rien à calculer à chaque image)
		g.tree_entered.connect(func():
			var cl = d.clips.get("idle")
			if cl:
				_play_clip(d, "idle", 0.0, 1.0)
				ap.seek(cl[1] if cl[1] >= 0.0 else 0.0, true)
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			# le chargeur de rechange (pour le rechargement) flotte à côté de l'arme posée : caché
			if sk:
				var mag_rx := RegEx.create_from_string("(?i)^(magazine_2|pmag_?2|mag2_j)")
				for b in sk.get_bone_count():
					if mag_rx.search(sk.get_bone_name(b)) != null: sk.set_bone_pose_scale(b, Vector3.ONE * 1e-4)
		, CONNECT_ONE_SHOT)
	return d

## Animations d'un pack : nom → [animation, début, fin] (début < 0 : toute l'animation).
func _clips(ap: AnimationPlayer, cfg: Dictionary) -> Dictionary:
	var out := {}
	if ap == null: return out
	var names := ap.get_animation_list()
	for key in cfg.clips:
		var want = cfg.clips[key]
		var suf: String = String(want[0] if want is Array else want).to_lower()
		for an in names:
			if String(an).to_lower().ends_with(suf):
				out[key] = [an, float(want[1]), float(want[2])] if want is Array else [an, -1.0, -1.0]
				break
	for key in ["idle", "walk", "run", "fire_loop"]:
		if out.has(key) and out[key][1] < 0.0:
			ap.get_animation(out[key][0]).loop_mode = Animation.LOOP_LINEAR
	return out

static func _clip_len(ap: AnimationPlayer, cl: Array) -> float:
	if cl[1] >= 0.0: return cl[2] - cl[1]
	return ap.get_animation(cl[0]).length

## Joue le geste « key » : par le contrôleur commun (arme en main), ou directement (arme posée, image figée).
func _play_clip(m: Dictionary, key: String, blend: float, speed: float, restart := false) -> void:
	if m.has("anim"):
		(m.anim as Anim).go(key, speed, restart)
		return
	var ap: AnimationPlayer = m.ap
	var cl: Array = m.clips[key]
	if cl[1] >= 0.0:
		ap.play_section(cl[0], cl[1], cl[2], blend, speed)
	else:
		if ap.current_animation == cl[0]:
			ap.speed_scale = 1.0
			ap.play(cl[0], blend, speed)
			ap.seek(0.0, true)
		else:
			ap.play(cl[0], blend, speed)

## Geste d'un pack (tir, rechargement, sortie de l'arme) : dure « dur » secondes (0 = vitesse normale).
func pack_act(m: Dictionary, what: String, dur: float = 0.0) -> void:
	if not m.get("pack", false) or m.ap == null: return
	var cl = m.clips.get(what)
	if cl == null: return
	var ln := _clip_len(m.ap, cl)
	var sp := 1.0 if dur <= 0.0 else clampf(ln / dur, 0.35, 4.0)
	_play_clip(m, what, 0.04 if what.begins_with("fire") else 0.12, sp, true)
	m.act = what; m.act_t = ln / sp; m.loop = ""

## Attente, marche, course : quand aucun geste n'est en cours.
func _pack_loop(m: Dictionary, dt: float) -> void:
	if m.ap == null: return
	m.act_t -= dt
	if m.act != "" and m.act_t > 0.0: return
	m.act = ""
	var spd := sqrt(P.vx * P.vx + P.vz * P.vz)
	var want := "idle"
	if P.sprinting and m.clips.has("run"): want = "run"
	elif spd > 1.2 and P.on_ground and m.clips.has("walk") and P.ads < 0.5: want = "walk"
	if not m.clips.has(want): want = "idle"
	if not m.clips.has(want) or m.loop == want: return
	_play_clip(m, want, 0.25, 1.0)
	m.loop = want

## Étoile de la flamme du canon (dessinée ici).
func _flash_tex() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	var rays := []
	for i in 7:
		rays.append([i / 7.0 * TAU + randf_range(-0.2, 0.2), randf_range(0.6, 0.98)])
	for j in n:
		for i in n:
			var dx := (i - n / 2.0) / (n / 2.0)
			var dy := (j - n / 2.0) / (n / 2.0)
			var r := sqrt(dx * dx + dy * dy)
			var a := atan2(dy, dx)
			var v := exp(-r * r * 14.0) * 1.2
			for ry in rays:
				var da := absf(wrapf(a - ry[0], -PI, PI))
				var w = 0.16 * (1.0 - r / ry[1])
				if r < ry[1] and da < w:
					v += (1.0 - da / w) * (1.0 - r / ry[1]) * 0.9
			v = clampf(v, 0.0, 1.0)
			img.set_pixel(i, j, Color(1.0, 0.75 + 0.25 * v, 0.45 + 0.55 * v * v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## Matériaux de l'arme en main : champ de vision fixe à 58° et jamais dans les murs.
func _vm_flags(m: BaseMaterial3D, fov: float = VM_FOV) -> void:
	m.use_fov_override = true
	m.fov_override = fov
	m.use_z_clip_scale = true
	m.z_clip_scale = 0.15

func anchors_of(root: Node3D) -> Dictionary:
	var a := {}
	for n in root.find_children("*", "Node3D", true, false):
		var nm := String(n.name)
		var re := RegEx.create_from_string("[._]\\d+$")
		nm = re.sub(nm, "")
		if nm in ["muzzle", "sight", "front", "rh", "lh"] and not a.has(nm):
			a[nm] = G.level._rel(root, n).origin
	return a

## Copie d'un modèle d'arme ; hands = avec les bras du joueur (arme en main).
func gun_instance(id: String, hands: bool) -> Dictionary:
	if PACKS.has(id): return _pack_instance(id, hands)
	var sc: Node3D
	if G.bricole and G.bricole.has_model(id):
		sc = G.bricole.model(id)
	else:
		sc = Cat.inst("web/gun_" + id)
	var a := anchors_of(sc)
	var g := Node3D.new()
	g.add_child(sc)
	if hands:
		if a.has("rh"):
			var h: MeshInstance3D = arms.arm_grip.duplicate()
			h.transform = Transform3D(arms.arm_grip.transform.basis, a.rh)
			sc.add_child(h)
		if a.has("lh") and id != "xd" and id != "knife":
			var src: MeshInstance3D = arms.arm_gripL if (W.has(id) and W[id].get("fg", 0)) else arms.arm_support
			var h2: MeshInstance3D = src.duplicate()
			h2.transform = Transform3D(src.transform.basis, a.lh)
			sc.add_child(h2)
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if hands:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			m.layers = 2
			for s in m.mesh.get_surface_count():
				var mat = m.get_active_material(s)
				if mat is BaseMaterial3D:
					var mm: BaseMaterial3D = mat.duplicate()
					_vm_flags(mm)
					var nm := String(m.name)
					if nm.begins_with("glow"):
						mm.emission_energy_multiplier = 4.0
					elif nm.begins_with("arm"):
						# peau : la lumière passe un peu sous la surface (doigts moins « plastique »)
						mm.subsurf_scatter_enabled = true
						mm.subsurf_scatter_strength = 0.35
						mm.subsurf_scatter_skin_mode = true
					else:
						# arme : acier brossé (reflets étirés) et bois verni (vernis brillant par-dessus)
						mm.roughness *= 0.85
						mm.clearcoat_enabled = true
						mm.clearcoat = 0.35
						mm.clearcoat_roughness = 0.25
						mm.anisotropy_enabled = true
						mm.anisotropy = 0.3
					m.set_surface_override_material(s, mm)
		else:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var muzzle: Vector3 = a.get("muzzle", Vector3(0, 0.03, -0.5))
	var sight: Vector3 = a.get("sight", Vector3(0, 0.06, 0))
	return {"g": g, "a": a, "muzzle": muzzle, "sx": sight.x, "sy": sight.y, "sz": sight.z, "id": id}

func vm_model(id: String) -> Dictionary:
	if not models.has(id):
		var m := gun_instance(id, true)
		m.g.visible = false
		vm_root.add_child(m.g)
		var fm: StandardMaterial3D = flash_mat
		if m.get("pack", false) and float(m.cfg.get("fov", VM_FOV)) != VM_FOV:
			fm = flash_mat.duplicate()       # même champ de vision que l'arme : la flamme reste au bout du canon
			fm.fov_override = m.cfg.fov
		m["fm"] = fm
		m["fls"] = 0.8 if m.get("pack", false) else 1.0
		var q := QuadMesh.new(); q.size = Vector2(0.22, 0.22)
		var fl := MeshInstance3D.new(); fl.mesh = q; fl.material_override = fm
		fl.position = m.muzzle + Vector3(0, 0, -0.02); fl.visible = false; fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.g.add_child(fl)
		var q2 := QuadMesh.new(); q2.size = Vector2(0.11, 0.34)
		var fl2 := MeshInstance3D.new(); fl2.mesh = q2; fl2.material_override = fm
		fl2.position = m.muzzle + Vector3(0, 0, -0.16); fl2.rotation.x = PI / 2; fl2.visible = false
		fl2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.g.add_child(fl2)
		var fl3 := MeshInstance3D.new(); fl3.mesh = q2; fl3.material_override = fm
		fl3.position = fl2.position; fl3.rotation = Vector3(PI / 2, 0, PI / 2); fl3.visible = false
		fl3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.g.add_child(fl3)
		m.fl = fl; m.fl2 = fl2; m.fl3 = fl3
		if m.get("pack", false):
			_pack_muzzle(m)
		models[id] = m
	return models[id]

## Bout du canon qui suit l'os de l'arme (recul, rechargement) : nœud accroché à l'os.
func _pack_muzzle(m: Dictionary) -> void:
	var cfg: Dictionary = m.cfg
	var sk: Skeleton3D = m.sk
	m["mz"] = null
	if sk == null or not cfg.has("gun"): return
	var bi := -1
	for b in sk.get_bone_count():
		if sk.get_bone_name(b).begins_with(cfg.gun): bi = b; break
	if bi < 0: return
	var cl = m.clips.get("idle")
	if cl:
		_play_clip(m, "idle", 0.0, 1.0, true)
		if m.has("anim"): (m.anim as Anim).step(0.0)
		else: m.ap.seek(cl[1] if cl[1] >= 0.0 else 0.0, true)
		m.loop = "idle"
	var ba := BoneAttachment3D.new()
	ba.bone_idx = bi
	sk.add_child(ba)
	var mz := Node3D.new()
	ba.add_child(mz)
	# repère du pack → repère du squelette (le pack n'est pas forcément à l'origine du squelette)
	var bone_g: Transform3D = sk.global_transform * sk.get_bone_global_pose(bi)
	var mz_g: Vector3 = (m.sc as Node3D).global_transform * (cfg.muzzle as Vector3)
	mz.transform = Transform3D(Basis(), bone_g.affine_inverse() * mz_g)
	m["mz"] = mz
	m["s_bone"] = bi
	# cran de mire et guidon accrochés au même os : la visée les recale au centre de l'écran à chaque image
	if not cfg.get("noads", false) and cfg.has("rear"):
		var sm := _measure_sights(m)
		sm["up"] = (sm.rear as Vector3) + (sm.get("up", Vector3.UP) as Vector3) * (0.03 / float(cfg.k))
		for key in ["rear", "front", "up"]:
			var n := Node3D.new()
			ba.add_child(n)
			n.transform = Transform3D(Basis(), bone_g.affine_inverse() * ((m.sc as Node3D).global_transform * (sm[key] as Vector3)))
			m["s_" + key] = n
			if key == "up": continue
			if OS.get_cmdline_user_args().has("--reperes"):
				var dot := MeshInstance3D.new()
				var sp := SphereMesh.new(); sp.radius = 0.0015; sp.height = 0.003
				var dm := StandardMaterial3D.new(); dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				dm.albedo_color = Color(0, 1, 1) if key == "rear" else Color(1, 0, 1)
				_vm_flags(dm, cfg.get("fov", VM_FOV))
				dot.mesh = sp; dot.material_override = dm; dot.layers = 2
				n.add_child(dot)

## Sommets d'un maillage dans sa pose actuelle (repère du MeshInstance3D) : peau calculée ici, os par os.
func _posed_vertices(mm: MeshInstance3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var mesh: Mesh = mm.mesh
	var sk: Skeleton3D = mm.get_node_or_null(mm.skeleton) as Skeleton3D if mm.skin != null else null
	var mats: Array = []
	if sk != null:
		var skin: Skin = mm.skin
		for i in skin.get_bind_count():
			var bb := skin.get_bind_bone(i)
			if bb < 0: bb = sk.find_bone(skin.get_bind_name(i))
			mats.append(sk.get_bone_global_pose(maxi(bb, 0)) * skin.get_bind_pose(i))
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if sk == null or arr[Mesh.ARRAY_BONES] == null:
			out.append_array(vs)
			continue
		var bo = arr[Mesh.ARRAY_BONES]
		var we = arr[Mesh.ARRAY_WEIGHTS]
		var n: int = bo.size() / maxi(vs.size(), 1)
		for i in vs.size():
			var p := Vector3.ZERO
			var wt := 0.0
			for j in n:
				var w: float = we[i * n + j]
				if w <= 0.0: continue
				var bi: int = bo[i * n + j]
				if bi >= mats.size(): continue
				p += (mats[bi] as Transform3D) * vs[i] * w
				wt += w
			out.append(p / wt if wt > 0.0 else vs[i])
	return out

## Les mires mesurées sur le modèle lui-même (pose d'attente). On travaille dans les axes de l'os de l'arme (le canon
## n'est pas toujours droit dans le repère du pack) : profil du haut le long du canon, sur l'axe de l'arme, enveloppe
## convexe, et ses deux sommets les plus proches de rear / front de PACKS. Résultat dans le repère du pack.
## Si la mesure semble fausse (trop loin des valeurs de PACKS), on garde celles de PACKS.
func _measure_sights(m: Dictionary) -> Dictionary:
	var cfg: Dictionary = m.cfg
	var out := {"rear": cfg.rear, "front": cfg.front}
	if cfg.get("scope", false): return out
	var k: float = cfg.k
	var sc: Node3D = m.sc
	var inv := sc.global_transform.affine_inverse()
	var arm_rx := RegEx.create_from_string("(?i)" + ARM_RX)
	var rear: Vector3 = cfg.rear
	var front: Vector3 = cfg.front
	var all := PackedVector3Array()          # sommets de l'arme près du canon (repère du pack)
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var mm: MeshInstance3D = mi
		if not mm.visible or mm.mesh == null: continue
		var nm := String(mm.name) + "|" + mm.mesh.resource_name
		if arm_rx.search(nm) != null: continue
		var xf := inv * mm.global_transform
		for v0 in _posed_vertices(mm):
			var v: Vector3 = xf * v0
			if v.distance_to((rear + front) * 0.5) < (front - rear).length() * 0.5 + 0.1 / k: all.append(v)
	if all.size() < 20: return out
	# on part de l'axe du pack, puis on suit la ligne cran → guidon trouvée (l'arme peut être un peu tournée)
	var o := rear
	var fwd := Vector3(0, 0, 1)
	var uf: float = (front - rear).z
	var pr := rear
	var pf := front
	var ok := false
	var hull: Array = []
	# le haut de l'arme : celui du modèle d'origine (dessiné droit), porté par l'os de l'arme dans la pose d'attente
	var upv := Vector3.UP
	var sk: Skeleton3D = m.get("sk")
	if sk != null and cfg.has("gun"):
		var bi := -1
		for b in sk.get_bone_count():
			if sk.get_bone_name(b).begins_with(cfg.gun): bi = b; break
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			var mm: MeshInstance3D = mi
			if bi < 0 or mm.skin == null or arm_rx.search(String(mm.name) + "|" + mm.mesh.resource_name) != null: continue
			for i in mm.skin.get_bind_count():
				var bb := mm.skin.get_bind_bone(i)
				if bb < 0: bb = sk.find_bone(mm.skin.get_bind_name(i))
				if bb == bi:
					var B: Basis = (inv * sk.global_transform * sk.get_bone_global_pose(bi) * mm.skin.get_bind_pose(i)).basis
					var u2 := (B * Vector3.UP).normalized()
					if u2.y > 0.5: upv = u2
					break
			if upv != Vector3.UP: break
	for it in 5:
		var up := (upv - fwd * upv.dot(fwd)).normalized()
		var side := up.cross(fwd).normalized()
		var near: Array = []
		for v in all:
			var d: Vector3 = v - o
			var u := d.dot(fwd)
			var sd := d.dot(side)
			if u < -0.08 / k or u > uf + 0.04 / k or absf(sd) > 0.03 / k: continue
			near.append(Vector3(u, d.dot(up), sd))
		if near.size() < 20: break
		var hmax := -INF
		for v in near: hmax = maxf(hmax, v.y)
		var s0 := INF
		var s1 := -INF
		for v in near:
			if v.y > hmax - 0.025 / k: s0 = minf(s0, v.z); s1 = maxf(s1, v.z)
		var sc0 := (s0 + s1) * 0.5
		var bin: float = 0.003 / k
		var top := {}
		for v in near:
			if absf(v.z - sc0) > 0.0022 / k: continue
			var bb := int(floor((v.x + 0.08 / k) / bin))
			if not top.has(bb) or v.y > top[bb]: top[bb] = v.y
		if top.size() < 6: break
		var pts: Array = []
		for bb in top.keys(): pts.append(Vector2(-0.08 / k + (bb + 0.5) * bin, top[bb]))
		pts.sort_custom(func(a, c): return a.x < c.x)
		hull = []
		for p in pts:
			while hull.size() >= 2:
				var a: Vector2 = hull[hull.size() - 2]
				var c: Vector2 = hull[hull.size() - 1]
				if (c.x - a.x) * (p.y - a.y) - (c.y - a.y) * (p.x - a.x) >= 0.0: hull.pop_back()
				else: break
			hull.append(p)
		# guidon : le sommet le plus proche de « front » ; cran : le sommet d'avant (rien ne dépasse entre les deux)
		var fi := hull.size() - 1
		for i in hull.size():
			if absf(hull[i].x - uf) < absf(hull[fi].x - uf): fi = i
		var hf: Vector2 = hull[fi]
		var ri := fi - 1
		while ri > 0 and hf.x - hull[ri].x < 0.06 / k: ri -= 1
		if ri < 0: break
		var hr: Vector2 = hull[ri]
		if hf.x - hr.x < 0.06 / k: break
		# milieu de chaque mire sur le côté (cran et guidon mesurés chacun : l'arme peut être un peu tournée)
		var sr := [INF, -INF]
		var sf := [INF, -INF]
		for v in near:
			if absf(v.x - hr.x) < 0.012 / k and v.y > hr.y - 0.01 / k: sr[0] = minf(sr[0], v.z); sr[1] = maxf(sr[1], v.z)
			if absf(v.x - hf.x) < 0.012 / k and v.y > hf.y - 0.01 / k: sf[0] = minf(sf[0], v.z); sf[1] = maxf(sf[1], v.z)
		var cr: float = (sr[0] + sr[1]) * 0.5 if sr[0] < INF else sc0
		var cf: float = (sf[0] + sf[1]) * 0.5 if sf[0] < INF else sc0
		pr = o + fwd * hr.x + up * hr.y + side * cr
		pf = o + fwd * hf.x + up * hf.y + side * cf
		ok = true
		var nf := (pf - pr).normalized()
		if nf.angle_to(fwd) < 0.002: break
		fwd = nf; o = pr; uf = (pf - pr).length()
	if G.main and G.main.tour != "":
		print("MIRE mesure %s : cran %s → %s · guidon %s → %s · axe %s · haut %s · sommets %s" % [m.id, rear, pr, front, pf, fwd, upv,
			hull.map(func(h): return Vector2(snappedf(h.x, 0.001), snappedf(h.y, 0.001)))])
	var lim := maxf(0.12 / k, (front - rear).length() * 0.3)
	if not ok or pr.distance_to(rear) > lim or pf.distance_to(front) > lim: return out
	out.rear = pr; out.front = pf
	out["up"] = (upv - fwd * upv.dot(fwd)).normalized()
	out["measured"] = true
	return out

## Armes en main prêtes à l'avance : celles du joueur tout de suite, les autres une par image une fois chargées.
var _warm_q: Array = []
func warm() -> void:
	vm_model(G.D.START_WEAPON)
	_warm_q = W.keys()
	_warm_q.erase(G.D.START_WEAPON)

func _process(_dt: float) -> void:
	if _warm_q.is_empty(): return
	var id: String = _warm_q[0]
	_warm_q.pop_front()
	vm_model(id)

# ------------------------------------------------------------------ actions
# ------------------------------------------------------------------ H5 : calibres, chargeurs comptés, usure
## Refonte H5 (19 décembre 2026) : les cartouches sont rangées par calibre dans le sac (P.ammo, boîtes d'une case :
## sac.gd), chaque arme a SES chargeurs de rechange (g.mags, cartouches dans chacun). Recharger met le chargeur le
## plus plein ; celui qu'on enlève tombe par terre s'il n'est pas vide (« chargeur entamé abandonné » : on peut revenir
## le ramasser), il reste dans la poche s'il est vide. R tenu : garnir les chargeurs avec les cartouches du sac, une à
## une. Fusil à pompe et armes bricolées (« feed » tube) : chargés cartouche par cartouche depuis le sac.
## Chaque tir use l'arme (g.wear 0 → 1, « usure ») ; une arme usée s'enraye plus souvent (R : désenrayer, la cartouche
## coincée est perdue) ; un kit d'entretien (bien de troc « entretien ») la remet en état depuis l'écran du sac.
## calibre → [nom, cartouches par boîte]
const CAL := {"9mm": ["9 mm", 50], "50ae": [".50 AE", 20], "762": ["7,62 OTAN", 20], "556": ["5,56 OTAN", 30],
	"545": ["5,45 × 39", 30], "12": ["calibre 12", 25], "rivet": ["rivets", 40], "scie": ["lames de scie", 6],
	"cellule": ["cellules", 4], "acide": ["cartouches d'acide", 8], "gaz": ["gaz", 120], "carreau": ["carreaux", 6]}
const HOLD_R := 0.4              # R tenu plus longtemps : garnir les chargeurs
const GARNIR := 0.34             # une cartouche glissée dans un chargeur
const JAM_CLEAR := 1.15
var drops: Array = []            # chargeurs lâchés : {id, n, p (Vector3), node}
var _rh := -1.0                  # depuis quand R est tenu (-1 : relâché)
var garnit := false              # en train de garnir un chargeur
var _garn_t := 0.0
var _rel_kind := ""              # "mag" | "tube" | "jam"

func cal(id: String) -> String:
	return String(W[id].get("cal", "")) if W.has(id) else ""

func feed(id: String) -> String:
	var w: Dictionary = W[id]
	if w.has("energy"): return "energy"
	if w.get("melee", 0): return "melee"
	return String(w.get("feed", "mag"))

func loose(c: String) -> int:
	return int(P.ammo.get(c, 0))

func box(c: String) -> int:
	return int(CAL[c][1]) if CAL.has(c) else 30

func cal_name(c: String) -> String:
	return String(CAL[c][0]) if CAL.has(c) else c

## Cartouches de rechange de l'arme : celles de ses chargeurs (ou celles du sac pour un fusil à pompe).
func spare(g: Dictionary) -> int:
	match feed(g.id):
		"mag":
			var s := 0
			for m in g.get("mags", []): s += int(m)
			return s
		"tube": return loose(cal(g.id))
	return 0

## Range n cartouches dans le sac (autant qu'il y a de place) : rend combien sont rangées.
func add_loose(c: String, n: int) -> int:
	if n <= 0 or c == "": return 0
	var k: int = mini(n, G.sac.ammo_room(c))
	if k > 0: P.ammo[c] = loose(c) + k
	return k

## Une arme : chargeur engagé (mag), chargeurs de rechange, usure.
func new_gun(id: String, mag := -1, mags = null, wear := 0.0) -> Dictionary:
	var w: Dictionary = W[id]
	var ms: Array = []
	if mags == null:
		if feed(id) == "mag":
			for i in int(w.get("start", 1)): ms.append(int(w.mag))
	else:
		for m in mags: ms.append(int(m))
	return {"id": id, "mag": int(w.mag) if mag < 0 else mag, "mags": ms, "wear": wear, "jam": false}

## Le bâton : charges au plus (l'accumulateur s'use).
func cap(g: Dictionary) -> int:
	var w: Dictionary = W[g.id]
	if not w.has("energy"): return int(w.mag)
	return maxi(3, ceili(float(w.mag) * (1.0 - 0.5 * float(g.get("wear", 0.0)))))

## Le chargeur de rechange le plus plein (-1 : aucun qui ait des cartouches).
func best_mag(g: Dictionary) -> int:
	var bi := -1
	var mags: Array = g.get("mags", [])
	for i in mags.size():
		if int(mags[i]) > 0 and (bi < 0 or int(mags[i]) > int(mags[bi])): bi = i
	return bi

func can_reload(g: Dictionary) -> bool:
	if g.get("jam", false): return true
	var w: Dictionary = W[g.id]
	match feed(g.id):
		"mag":
			var b := best_mag(g)
			return b >= 0 and int(g.mags[b]) > int(g.mag) and int(g.mag) < int(w.mag)
		"tube": return int(g.mag) < int(w.mag) and loose(cal(g.id)) > 0
	return false

func start_reload() -> void:
	var g: Dictionary = P.gun()
	var w: Dictionary = W[g.id]
	if P.reload > 0.0 or P.swap > 0.0 or not can_reload(g): return
	garnit = false
	var m = models.get(g.id)
	if g.get("jam", false):                     # désenrayer : on tire la culasse, la cartouche coincée tombe
		_rel_kind = "jam"
		P.reload = JAM_CLEAR * P.rel_k; P.rel_dur = P.reload; P.sprint = false
		Sfx.play("slide_%d" % randi_range(0, 1), -6.0)
		if m != null and m.get("pack", false): pack_act(m, "reload", P.rel_dur)
		return
	_rel_kind = feed(g.id)
	var k := 1.0
	if _rel_kind == "tube" and int(w.mag) > 1:   # quelques cartouches : plus court
		var need: int = mini(int(w.mag) - int(g.mag), loose(cal(g.id)))
		k = 0.35 + 0.65 * float(need) / float(w.mag)
	P.reload = w.rel * P.rel_k * k; P.rel_dur = P.reload; P.sprint = false
	Sfx.reload(g.id, P.rel_dur)
	if m != null and m.get("pack", false):
		pack_act(m, "reload_empty" if g.mag == 0 and m.clips.has("reload_empty") else "reload", P.rel_dur)

## Fin du rechargement (ou du désenrayage).
func _end_reload(g: Dictionary, w: Dictionary) -> void:
	match _rel_kind:
		"jam":
			g.jam = false
			if int(g.mag) > 0: g.mag = int(g.mag) - 1
		"mag":
			var b := best_mag(g)
			if b < 0: return
			var old: int = int(g.mag)
			g.mag = int(g.mags[b]); g.mags.remove_at(b)
			if old > 0: drop_mag(g.id, old)      # chargeur entamé : il tombe par terre
			else: g.mags.append(0)               # vide : dans la poche
		"tube":
			var c := cal(g.id)
			var n: int = mini(int(w.mag) - int(g.mag), loose(c))
			g.mag = int(g.mag) + n; P.ammo[c] = loose(c) - n
	_rel_kind = ""

## R : appui court = recharger (au relâchement), tenu = garnir les chargeurs.
func reload_input(pressed: bool, held: bool, dt: float) -> void:
	if pressed:
		if P.gun().get("jam", false): start_reload(); _rh = -2.0; return
		_rh = 0.0
	if _rh >= 0.0 and held:
		_rh += dt
		if _rh >= HOLD_R and not garnit and garnish_target(P.gun()) != -2:
			garnit = true; _garn_t = GARNIR
	elif not held:
		if _rh >= 0.0 and _rh < HOLD_R: start_reload()
		_rh = -1.0
		garnit = false

## Le chargeur à garnir : un de rechange pas plein (le plus plein d'abord), sinon celui de l'arme (-1) ; -2 : rien à faire.
func garnish_target(g: Dictionary) -> int:
	if feed(g.id) != "mag" or loose(cal(g.id)) <= 0 or g.get("jam", false): return -2
	var w: Dictionary = W[g.id]
	var bi := -2
	var mags: Array = g.get("mags", [])
	for i in mags.size():
		if int(mags[i]) < int(w.mag) and (bi < 0 or int(mags[i]) > int(mags[bi])): bi = i
	if bi >= 0: return bi
	return -1 if int(g.mag) < int(w.mag) else -2

func _garnish(dt: float, g: Dictionary) -> void:
	if not garnit: return
	if P.reload > 0.0 or P.swap > 0.0 or P.knife > 0.0 or P.sprinting:
		return
	_garn_t -= dt
	if _garn_t > 0.0: return
	_garn_t = GARNIR
	var t := garnish_target(g)
	if t == -2:
		garnit = false
		return
	var c := cal(g.id)
	P.ammo[c] = loose(c) - 1
	if t == -1: g.mag = int(g.mag) + 1
	else: g.mags[t] = int(g.mags[t]) + 1
	Sfx.play("shell_%d" % randi_range(0, 2), -20.0, randf_range(1.15, 1.35))

## Ce qu'affiche le bas de l'écran sous les munitions.
func status(g: Dictionary) -> String:
	var w: Dictionary = W[g.id]
	if g.get("jam", false): return "ENRAYÉE · %s POUR DÉSENRAYER" % ("CARRÉ" if G.inp.dev == "pad" else G.key_name("recharger"))
	if garnit:
		var t := garnish_target(g)
		var n: int = int(g.mag) if t == -1 else (int(g.mags[t]) if t >= 0 else 0)
		return "GARNIT UN CHARGEUR · %d/%d" % [n, int(w.mag)]
	var parts: PackedStringArray = []
	match feed(g.id):
		"mag":
			var ms: Array = g.get("mags", [])
			parts.append("%d CHARGEUR%s" % [ms.size(), "S" if ms.size() > 1 else ""])
			var l := loose(cal(g.id))
			if l > 0: parts.append("%d EN VRAC" % l)
		"tube":
			pass
		"energy":
			if float(g.get("wear", 0.0)) > 0.3: parts.append("ACCUMULATEUR USÉ")
	var wr: float = float(g.get("wear", 0.0))
	if wr >= 0.35 and feed(g.id) != "energy": parts.append("ARME %s" % ("TRÈS USÉE" if wr >= 0.7 else "USÉE"))
	return " · ".join(parts)

## Après un tir : l'arme s'use, et peut s'enrayer (plus souvent quand elle est usée).
func wear_shot(w: Dictionary, g: Dictionary) -> void:
	var u: float = float(w.get("usure", 0.0))
	if u <= 0.0: return
	g.wear = minf(1.0, float(g.get("wear", 0.0)) + u)
	var wr: float = g.wear
	var p: float = float(w.get("fiab", 1.0)) * (0.0004 + 0.025 * pow(wr, 2.2))
	if randf() < p:
		g.jam = true
		Sfx.play("dry", -4.0, 0.8)
		G.say("ARME ENRAYÉE", Color("#ff8a5a"))

## Entretien (kit) : l'arme retrouve la plus grande partie de son état.
func maintain(i: int) -> bool:
	if i < 0 or i >= P.guns.size() or G.troc.count("entretien") <= 0: return false
	var g: Dictionary = P.guns[i]
	if float(g.get("wear", 0.0)) < 0.05: return false
	G.troc.biens["entretien"] = G.troc.count("entretien") - 1
	g.wear = maxf(0.0, float(g.wear) - 0.6)
	g.jam = false
	Sfx.play("clunk", -8.0)
	return true

## Le bâton sur la batterie de l'établi : charges pleines.
func recharge_energy() -> bool:
	var done := false
	for g in P.guns:
		if W[g.id].has("energy") and int(g.mag) < cap(g):
			g.mag = cap(g); done = true
	if done:
		Sfx.play("zap_charge", -8.0)
		G.say("BÂTON RECHARGÉ SUR LA BATTERIE DE L'ÉTABLI", Color("#7fe8ff"))
	return done

# ------------------------------------------------------------------ chargeurs par terre
func drop_mag(id: String, n: int, at = null) -> Dictionary:
	var p: Vector3
	if at == null:
		var f := Vector2(-sin(P.yaw), -cos(P.yaw))
		var q := Vector2(P.x, P.z) + f * 0.35
		if not Grid.walkable(Grid.cell_at(q.x, q.y)): q = Vector2(P.x, P.z)
		p = Vector3(q.x, Rues.floor_y(q.x, q.y), q.y)
	else:
		p = at
	var m := MeshInstance3D.new()
	var tall: float = 0.11 if int(W[id].get("pistol", 0)) == 1 else 0.19
	m.mesh = Bloc.box(Vector3(0.028, tall, 0.05), 0.004)
	m.material_override = Mat.detail(Color(0.09, 0.09, 0.085), 0.6, 0.55, 30.0)
	m.position = p + Vector3(0, 0.016, 0)
	m.rotation = Vector3(PI / 2, randf() * TAU, 0)
	add_child(m)
	var e := {"id": id, "n": n, "p": p, "node": m}
	drops.append(e)
	Sfx.play3d("casing_%d" % randi_range(0, 3), p, -6.0, 0.7)
	return e

func mag_interact() -> Variant:
	var me := Vector2(P.x, P.z)
	var best = null
	var bd := 1.2
	for e in drops:
		var d: float = me.distance_to(Vector2(e.p.x, e.p.z))
		if d < bd: bd = d; best = e
	if best == null: return null
	var k: String = G.shop.key()
	var txt: String = "Chargeur de %s · %d cartouche%s" % [W[best.id].name, best.n, "s" if best.n > 1 else ""]
	return {"text": func(): return k + "  Ramasser · " + txt, "use": pick_mag.bind(best)}

func pick_mag(e: Dictionary) -> void:
	var mine = null
	for g in P.guns:
		if g.id == e.id: mine = g
	if mine != null and mine.mags.size() < int(W[e.id].get("mags", 3)):
		mine.mags.append(int(e.n))
		G.say("CHARGEUR · %d CARTOUCHES" % e.n, Color("#e8d8a8"))
	else:                                       # on n'a pas l'arme (ou plus de place) : on prend les cartouches
		var k := add_loose(cal(e.id), int(e.n))
		if k <= 0: G.sac.full_msg(); return
		G.say("%d CARTOUCHES DE %s" % [k, cal_name(cal(e.id)).to_upper()], Color("#e8d8a8"))
		if k < int(e.n):
			e.n = int(e.n) - k
			return
	e.node.queue_free()
	drops.erase(e)
	Sfx.play("mag_in_%d" % randi_range(0, 2), -10.0)

func reset_drops() -> void:
	for e in drops: e.node.queue_free()
	drops.clear()
	_rh = -1.0; garnit = false; _rel_kind = ""

func drops_state() -> Array:
	return drops.map(func(e): return {"id": e.id, "n": e.n, "p": [e.p.x, e.p.y, e.p.z]})

func drops_restore(s) -> void:
	reset_drops()
	if typeof(s) != TYPE_ARRAY: return
	for e in s:
		if W.has(String(e.id)): drop_mag(String(e.id), int(e.n), Vector3(e.p[0], e.p[1], e.p[2]))

func swap_to_idx(to: int) -> void:
	if G.melee.changer(to): return
	if P.guns.size() < 2 or P.swap > 0.0 or P.knife > 0.0: return
	if to < 0: to = (P.cur + 1) % P.guns.size()
	if to == P.cur or to >= P.guns.size(): return
	P.swap = 0.5; P.swap_to = to; P.reload = 0.0
	Sfx.play("swap", -8.0)

## H4 : 2 armes longues et 1 arme de poing. L'arme que prendre « id » remplacerait (-1 : il y a la place) : celle de
## la même sorte, celle en main si elle en est.
func replaced(id: String) -> int:
	var pist: bool = int(W[id].get("pistol", 0)) == 1
	var same: Array = []
	for i in P.guns.size():
		if P.guns[i].id == id: return i
		if (int(W[P.guns[i].id].get("pistol", 0)) == 1) == pist: same.append(i)
	if same.size() < (1 if pist else 2): return -1
	return P.cur if P.cur in same else same[0]

## Nouvelle arme : prend la place libre de sa sorte, sinon remplace une arme de la même sorte. g : l'arme telle
## qu'on la trouve (chargeurs, usure) ; sinon neuve. Une arme qu'on a déjà : on prend son chargeur.
func take_gun(id: String, g = null) -> void:
	var w: Dictionary = W[id]
	for h in P.guns:
		if h.id == id:
			if feed(id) == "mag" and h.mags.size() < int(w.get("mags", 3)): h.mags.append(int(w.mag))
			elif feed(id) == "energy": h.mag = cap(h)
			else: add_loose(cal(id), int(w.mag))
			return
	if g == null:
		g = new_gun(id)
		if feed(id) == "tube": add_loose(cal(id), int(w.mag) * 2)
	var at := replaced(id)
	if at < 0:
		P.guns.append(g); P.swap = 0.5; P.swap_to = P.guns.size() - 1
	else:
		P.guns[at] = g; P.swap = 0.5; P.swap_to = at
	P.reload = 0.0
	if not id in G.guns_got: G.guns_got.append(id)
	Sfx.play("swap", -6.0)
	G.gun_taken.emit(id)

func knife_start() -> void:
	if P.swap > 0.0: return
	G.melee.frapper(false, true)                         # l'arme de corps à corps du moment (melee.gd)

var _auto_reload := -1.0
func tick(dt: float, I, fwd: Vector3) -> void:
	var g: Dictionary = P.gun()
	var w: Dictionary = W[g.id]
	if P.swap > 0.0:
		P.swap -= dt
		if P.swap_to >= 0 and P.swap < 0.25:
			P.cur = P.swap_to; P.swap_to = -1
	if P.reload > 0.0:
		P.reload -= dt
		if P.reload <= 0.0: _end_reload(g, w)
	_garnish(dt, g)
	if G.bowling and G.bowling.pistes.tient(dt, I): return
	if G.melee.tick(dt, I): return
	if _auto_reload >= 0.0:
		_auto_reload -= dt
		if _auto_reload < 0.0 and G.mode == "play": start_reload()
	var busy: bool = P.swap > 0.0 or P.reload > 0.0 or P.knife > 0.0
	var interval: float = 60.0 / (w.rpm * P.rof_k * G.zn("cadence"))
	var now := G.time
	var want: bool = I.fire if w.auto or G.za("auto") else I.fire_p
	if busy or not want:
		if P.next_shot < now: P.next_shot = now
		return
	garnit = false
	if g.get("jam", false):
		if I.fire_p:
			Sfx.play("dry", -6.0)
			G.say("ARME ENRAYÉE · %s" % ("CARRÉ" if G.inp.dev == "pad" else G.key_name("recharger")), Color("#ff8a5a"))
		return
	if g.mag <= 0:
		if I.fire_p:
			if can_reload(g): start_reload()
			else: Sfx.play("dry", -6.0)
		return
	if P.next_shot < now - interval: P.next_shot = now
	var n2 := 0
	while P.next_shot <= now and g.mag > 0 and n2 < 4:
		fire(w, g); P.next_shot += interval; n2 += 1
		wear_shot(w, g)
		if not w.auto or g.get("jam", false): break
	if g.mag == 0 and can_reload(g): _auto_reload = 0.25

# ------------------------------------------------------------------ visée : là où partent les balles
## Direction du regard au moment du tir (centre de l'écran, recul compris).
## De combien les mires s'écartent du centre de l'écran, en angle du monde (l'arme est dessinée avec son propre champ de vision).
func decalage() -> Vector2:
	if P.ads < 0.5 or cur_m == null or W[P.gun().id].get("zoom", 0): return Vector2.ZERO
	var fov: float = float(cur_m.cfg.get("fov", VM_FOV)) if cur_m.get("pack", false) else VM_FOV
	var k: float = tan(deg_to_rad(G.camera.fov) * 0.5) / tan(deg_to_rad(fov) * 0.5) * smoothstep(0.5, 0.95, P.ads)
	return Vector2(tenue.x, tenue.y) * k

## Le ressort de l'arme : calculé par petits pas, pareil à 30 et à 144 images par seconde.
func _tenir(dt: float, look_x: float, look_y: float) -> void:
	var bg: float = float(G.settings.get("bouge", 1.0)); var a: float = P.ads
	var vl := Vector3(P.vx * P.right.x + P.vz * P.right.z, P.vy, P.vx * P.fwd.x + P.vz * P.fwd.z)
	var hs := Vector2(vl.x, vl.z).length()
	_pas_k = G.damp(_pas_k, clampf(hs / 4.2, 0.0, 1.0) if P.on_ground else 0.0, 8.0, dt)
	var tir := 0.35 if G.time - last_fire < 0.25 else 1.0                  # en tirant, on serre l'arme
	var souffle: float = 0.12 if P.held_b > 0.0 else 1.0 + 1.6 * P.puff
	var t := G.time
	# en visant : elle traîne derrière le regard, suit le pas (un huit couché) et respire
	var bx: float = -look_x * 0.0095 + cos(P.bob) * 0.0042 * _pas_k - vl.x * 0.0011 + (sin(t * 0.83) + 0.45 * sin(t * 1.9 + 1.3)) * 0.0011 * souffle
	var by: float = -look_y * 0.0085 - absf(sin(P.bob)) * 0.0050 * _pas_k + 0.0025 * _pas_k + (sin(t * 1.35 + 0.5) + 0.35 * sin(t * 2.7)) * 0.0016 * souffle
	var bz: float = -vl.x * 0.008 + look_x * 0.010 + cos(P.bob) * 0.006 * _pas_k
	var but := Vector3(clampf(bx, -0.024, 0.024) * tir, clampf(by, -0.019, 0.019) * tir, clampf(bz, -0.07, 0.07)) * a
	# à la hanche : plus ample, l'arme a du poids
	but += Vector3(clampf(-look_x * 0.013, -0.075, 0.075) - vl.x * 0.002, clampf(-look_y * 0.011, -0.055, 0.055) + sin(t * 1.35) * 0.002, clampf(look_x * 0.022 - vl.x * 0.012, -0.12, 0.12)) * (1.0 - a)
	but *= bg
	# démarrer, s'arrêter, sauter, retomber : le corps part, l'arme suit
	var dv := (vl - _av_v); _av_v = vl
	if dv.length() < 9.0: _elan_v += Vector3(-dv.x * 0.030, -clampf(dv.y, -4.0, 9.0) * 0.045, dv.z * 0.032) * bg * lerpf(1.0, 0.3, a)
	var n := maxi(1, ceili(dt / 0.008)); var h := dt / n
	var kr := lerpf(150.0, 260.0, a); var am := lerpf(16.0, 23.0, a)      # un peu moins que l'amorti parfait : elle dépasse à peine et revient
	for _i in n:
		_tenue_v += ((but - tenue) * kr - _tenue_v * am) * h; tenue += _tenue_v * h
		_elan_v += (-_elan * 130.0 - _elan_v * 15.0) * h; _elan += _elan_v * h
	_elan = _elan.limit_length(0.05)

func aim_basis() -> Dictionary:
	var de := decalage()
	var pt: float = P.pitch + P.recoil + de.y
	var yw: float = P.yaw + P.recoil_h + de.x
	var cp := cos(pt)
	var d := Vector3(-sin(yw) * cp, sin(pt), -cos(yw) * cp)
	var rgt := Vector3(cos(yw), 0, -sin(yw))
	return {"d": d, "rgt": rgt, "up": rgt.cross(d)}

## Dispersion du tir (le réticule du HUD fait le même calcul). En visée, au sol, la 1re balle part pile au centre
## de l'écran ; en rafale elle s'ouvre un peu (bien moins qu'à la hanche). En l'air : 2 fois plus large.
func spread_now(w: Dictionary, since := 9.0) -> float:
	var moving: bool = sqrt(P.vx * P.vx + P.vz * P.vz) > 1.0
	if G.za("laser") and int(w.get("pel", 1)) == 1: return 0.0
	if P.ads > 0.9 and P.on_ground and int(w.get("pel", 1)) == 1:
		if since > FIRST_SHOT: return 0.0
		return float(w.ads) * (1.1 if moving else 0.7) + P.spread_boost * 0.4
	var s: float = lerpf(w.spr, w.ads, P.ads)
	if moving: s *= lerpf(1.35, 1.1, P.ads)
	if not P.on_ground: s *= 2.0
	return s + P.spread_boost * (1.0 - 0.6 * P.ads)

## Bout du canon de l'arme en main, ramené dans le monde. L'arme est dessinée avec son propre champ de vision
## (VM_FOV) : on prend le point du monde, à la même profondeur, qui tombe au même endroit de l'écran. Les traçantes,
## la lueur et les projectiles partent donc de là où le joueur voit le canon.
func muzzle_world() -> Vector3:
	var cam: Camera3D = G.camera
	var m = cur_m
	var lp := Vector3(0.12 * (1.0 - P.ads), -0.12 + 0.07 * P.ads, -0.7)
	var fov: float = VM_FOV
	if m != null and (m.g as Node3D).visible:
		if m.get("pack", false):
			fov = float(m.cfg.get("fov", VM_FOV))
			if m.get("mz") != null: lp = cam.to_local((m.mz as Node3D).global_position)
			else: lp = cam.to_local((m.g as Node3D).global_transform * (m.muzzle as Vector3))
		else:
			lp = cam.to_local((m.g as Node3D).global_transform * (m.muzzle as Vector3))
	var k := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(fov) * 0.5)
	lp.x *= k; lp.y *= k
	if lp.z > -0.25: lp *= -0.25 / minf(lp.z, -0.01)   # trop près : on recule le point sans changer sa place à l'écran
	var o := cam.global_position
	var mz := cam.global_transform * lp
	# canon dans un mur (joueur collé contre) : on le ramène devant le mur
	var v := mz - o
	var L := v.length()
	if L > 1e-3:
		var t := Grid.ray_t(o, v / L, L)
		if t < L: mz = o + v / L * maxf(0.05, t - 0.08)
	return mz

## Ce que touche le centre de l'écran : distance (mur, sol, zombie) et zombie touché.
func aim_hit(o: Vector3, d: Vector3, maxd := 80.0) -> Dictionary:
	var best := Grid.ray_t(o, d, maxd)
	var bz = null
	for zb in G.zombies:
		if zb.dead: continue
		var h = zb.ray_hit(o, d)
		if h != null and h.t < best: best = h.t; bz = zb
	var Hd = G.act2.horde if G.act2 else null
	if Hd and Hd.visible:
		var hh = Hd.ray_hit(o, d, best)
		if hh != null and hh.t < best: best = hh.t; bz = null
	return {"t": best, "z": bz}

func fire(w: Dictionary, g: Dictionary) -> void:
	if w.has("craft") and w.craft != "rivet":
		# armes bricolées (bricole.gd) ; la masse ne consomme rien
		if w.get("melee", 0) and G.bricole.swing_t > 0.0: return
		if not w.get("melee", 0):
			g.mag -= 1
		if w.has("energy"):                     # H5 : l'accumulateur s'use ; usé, il lui arrive de ne rien lâcher
			g.wear = minf(1.0, float(g.get("wear", 0.0)) + 0.006)
			if randf() < maxf(0.0, float(g.wear) - 0.55) * 0.8:
				Sfx.play("zap_charge", -12.0, 0.6)
				G.say("LE BÂTON GRÉSILLE · RIEN NE PART", Color("#7fe8ff"))
				return
		if G.reseau: G.reseau.tir(g.id, muzzle_world(), null)
		G.noise(Vector3(P.x, P.y, P.z), float(w.get("bruit", 20)), "tir" if w.get("bruit", 20) >= 12 else "pas")    # étape 20
		P.sprint = false
		G.bricole.fire(w, g)
		return
	g.mag -= 1; P.sprint = false
	G.noise(Vector3(P.x, P.y, P.z), float(w.get("bruit", 35)), "tir")       # étape 20 : portée du bruit (data/armes.json)
	if w.get("blast", 0):
		if G.reseau: G.reseau.tir(g.id, muzzle_world(), null)
		blast(w); return
	var cam: Camera3D = G.camera
	var spread: float = spread_now(w, G.time - last_fire)
	last_fire = G.time
	var o := cam.global_position
	var ab := aim_basis()
	var base: Vector3 = ab.d
	var rgt: Vector3 = ab.rgt
	var up: Vector3 = ab.up
	var acc := {}
	var mz := muzzle_world()   # bout du canon, là où on le voit à l'écran
	var pel: int = w.get("pel", 1)
	for i in pel:
		var a := randf() * TAU
		var r := sqrt(randf()) * spread
		var d := (base + rgt * cos(a) * r + up * sin(a) * r).normalized()
		var res := shoot_ray(o, d, w, acc)
		var e = o + d * res.end
		if i == 0 and G.reseau: G.reseau.tir(g.id, mz, e)
		if G.bowling: G.bowling.pistes.balle(o, d, res.end)
		if w.get("splash", 0):
			G.fx.zap(mz, e); splash(e, w)
		else:
			if randf() < (0.25 if pel > 1 else 0.6): G.fx.tracer(mz, e)
			if not res.zombie and res.end < 150.0: G.fx.impact(e, d, res.normal, Grid.mat_at(e, res.normal))
		if G.za("boum") and res.end < 150.0 and i % 3 == 0: G.bricole._explode(e - d * 0.1, {"splash": 3.2, "sdmg": 420.0})
		if not res.zombie and res.end < 150.0: G.bruit.impact(e, 1.5 if w.get("splash", 0) else 0.0)   # étape 20 : alarmes de voiture
	for zb in acc:
		var e2: Dictionary = acc[zb]
		if zb is Zombie: damage_zombie(zb, e2.dmg, e2.head, "gun", e2.pt)
		else: G.act2.horde.damage(zb, e2.dmg, e2.head, e2.pt, base)
	# recul : la visée monte et revient toute seule ; le petit écart sur le côté revient aussi (plus de dérive)
	var rk: float = w.rec * (1.0 - P.ads * 0.45) * (0.0 if G.za("laser") else 1.0)
	P.recoil += rk; P.recoil_h += randf_range(-1, 1) * rk * 0.3 * (1.0 - P.ads * 0.5)
	P.spread_boost = minf(0.04, P.spread_boost + rk * 0.35)
	kick = minf(1.0, kick + (1.0 if w.get("pel", 0) else (0.4 if w.auto else 0.75))); kick_r = randf_range(-1, 1)
	if cur_m != null and cur_m.get("pack", false) and cur_m.ap:
		var interval: float = 60.0 / (w.rpm * P.rof_k)
		if cur_m.clips.has("fire_loop"):
			# minigun : l'animation de tir tourne en boucle tant qu'on tire
			if cur_m.act != "fire_loop": pack_act(cur_m, "fire_loop", 0.0)
			cur_m.act_t = maxf(cur_m.act_t, 0.16)
		elif not w.auto:
			# coup par coup : le geste (culasse du fusil de précision…) finit avant le tir suivant
			var cl = cur_m.clips.get("fire")
			if cl != null:
				var ln := _clip_len(cur_m.ap, cl)
				pack_act(cur_m, "fire", minf(ln, interval * 0.95))
		elif cur_m.act != "fire" or G.time - cur_m.get("fire_at", -9.0) >= maxf(interval * 1.5, 0.11):
			# tir automatique rapide : le geste n'est relancé que s'il a eu le temps de se voir
			pack_act(cur_m, "fire", 0.0)
			cur_m["fire_at"] = G.time
		else:
			cur_m.act_t = maxf(cur_m.act_t, interval * 1.2)
	flash_t = 0.05
	muzzle_light.global_position = mz
	muzzle_light.light_energy = 6.0 if w.get("splash", 0) else 9.0
	muzzle_light.light_color = Color("#5cf2ff") if w.get("splash", 0) else Color(1.0, 0.69, 0.38)
	if not w.get("splash", 0):
		G.fx.muzzle_smoke(mz, base, pel > 1)
		# étincelles de poudre qui jaillissent du canon
		for i in (8 if pel > 1 else 5):
			var sv := (base + rgt * randf_range(-0.3, 0.3) + up * randf_range(-0.25, 0.3)).normalized() * randf_range(5.0, 12.0)
			G.fx.spark(mz + base * 0.06, sv, randf_range(0.05, 0.13), 0.022, Color(1.0, 0.86, 0.55, 1), Color(1.0, 0.42, 0.12, 1), 2.0)
	if not w.get("splash", 0) and g.id != "spas12" and g.id != "sniper" and not w.has("craft"):
		G.fx.casing(mz - base * 0.45 + rgt * 0.1, rgt * randf_range(1.6, 2.4) + Vector3(0, randf_range(1.4, 2.0), 0) + base * -0.4)
	Sfx.shot(g.id)
	P.rumble(0.6 if (w.get("pel", 0) or w.get("zoom", 0)) else 0.25, 0.4 if w.auto else 0.5, 0.06 if w.auto else 0.11)

# ------------------------------------------------------------------ Le Souffleur : bourrasque en cône
func blast(w: Dictionary) -> void:
	var cam: Camera3D = G.camera
	var o := cam.global_position
	var cp := cos(P.pitch)
	var fx := -sin(P.yaw)
	var fz := -cos(P.yaw)
	var dir := Vector3(fx * cp, sin(P.pitch), fz * cp)
	for zb in G.zombies:
		if zb.dead: continue
		var dx: float = zb.x - o.x
		var dz: float = zb.z - o.z
		var d := sqrt(dx * dx + dz * dz)
		if d > w.blast or d < 1e-3: continue
		if (dx * fx + dz * fz) / d < (0.25 if d < 2.2 else w.cone): continue
		if not Grid.line_of_sight(Relief.p(o.x, 1.2, o.z), Relief.p(zb.x, 1.2, zb.z)): continue
		var k: float = 1.0 - d / w.blast
		damage_zombie(zb, 1e7, false, "wind", Relief.p(zb.x, 1.2, zb.z))
		zb.fling(dx / d * (7 + 13 * k), 3 + 5 * k, dz / d * (7 + 13 * k))
	G.fx.wind_blast(o + dir * 0.9, dir, P.yaw)
	P.recoil += w.rec; P.vx -= fx * 3.0; P.vz -= fz * 3.0; P.shake = maxf(P.shake, 0.22)
	kick = 1.0; kick_r = randf_range(-1, 1)
	Sfx.shot("souffleur")
	P.rumble(1.0, 0.8, 0.32)

func shoot_ray(o: Vector3, d: Vector3, w: Dictionary, acc: Dictionary) -> Dictionary:
	var max_t := Grid.ray_t(o, d, 150.0)
	for k in 3:                              # elle traverse les vitres : la vitre tombe, la balle continue
		if not G.vitres.balle(o, o + d * max_t, d): break
		max_t = Grid.ray_t(o, d, 150.0)
	var hits := []
	for zb in G.zombies:
		if zb.dead: continue
		var h = zb.ray_hit(o, d)
		if h != null and h.t < max_t: hits.append({"z": zb, "t": h.t, "head": h.head})
	var Hd = G.act2.horde if G.act2 else null
	if Hd and Hd.visible:
		var hh = Hd.ray_hit(o, d, Grid.ray_t(o, d, 150.0, true))
		if hh != null: hits.append({"z": hh.a, "t": hh.t, "head": hh.head})
	hits.sort_custom(func(a, b): return a.t < b.t)
	var end := max_t
	var pen: int = w.pen
	var hit_any := false
	var in_z := false
	for h in hits:
		if pen <= 0: break
		if not acc.has(h.z): acc[h.z] = {"dmg": 0.0, "head": false, "pt": Vector3.ZERO}
		var e: Dictionary = acc[h.z]
		var dm: float = w.dmg * (w.head if h.head else 1.0) * (0.7 if pen < w.pen else 1.0)
		dm *= clampf(1.0 - (h.t - w.range) / (w.range * 2.5), 0.15 if w.get("pel", 0) else 0.6, 1.0)
		e.dmg += dm; e.head = e.head or h.head; e.pt = o + d * h.t
		pen -= 1; hit_any = true
		if pen <= 0: end = h.t; in_z = true
	# normale du mur / du sol touché (pour les impacts)
	var p := o + d * end
	var nrm := -d
	if absf(p.y - Relief.sol(p.x, p.z)) < 0.04: nrm = Vector3.UP
	else:
		var fx = p.x - floor(p.x)
		var fz = p.z - floor(p.z)
		var ex := minf(fx, 1.0 - fx)
		var ez := minf(fz, 1.0 - fz)
		var c := Grid.cell_at(p.x, p.z)
		if c >= 0 and Grid.ceil[c] > 0.0 and p.y > Grid.ceil[c] - 0.03: nrm = Vector3.DOWN
		elif ex < ez: nrm = Vector3(-signf(d.x), 0, 0)
		else: nrm = Vector3(0, 0, -signf(d.z))
	return {"end": end, "zombie": in_z, "normal": nrm}

## Dégâts sur un zombie (balle, couteau, explosion). Les points et la menace écoutent les signaux.
func _gicle(zb, pt: Vector3, head: bool) -> void:
	if zb.special == "esprit": zb.ecto(pt, 8); Sfx.play3d("esprit_touche", pt, -4.0); return
	G.fx.blood_burst(pt, 16 if head else 8, 1.0)
	Sfx.play3d("flesh_head" if head else "flesh", pt, -2.0)

func damage_zombie(zb, dmg: float, head: bool, how: String, pt: Vector3) -> void:
	if zb.dead: return
	if zb.special == "esprit": dmg *= zb.prise()
	if G.za("tue"): dmg = maxf(dmg, 1e6)
	zb.arme = how if G.melee and how in G.melee.MOTS else ""
	if zb.arme == "": zb.part = ""; zb.coup_dir = Vector3.ZERO
	if zb.loin:
		# mené par l'autre PC : il compte les dégâts, on montre le coup tout de suite
		var ld: Vector3 = pt - G.camera.global_position
		if not how in VISE: ld = Vector3(zb.x - P.x, 0.0, zb.z - P.z)
		ld = ld.normalized() if ld.length() > 1e-3 else Vector3.ZERO
		_gicle(zb, pt, head)
		if dmg >= 8.0 and how in MARQUE: zb.wound(pt, ld, head)
		zb.p_flinch = 1.0
		G.reseau.degats(zb, dmg, head, how, pt, ld)
		G.hit.emit(zb, head, how)
		return
	zb.hp -= dmg
	_gicle(zb, pt, head)
	if zb.hp <= 0.0:
		# le corps part dans le sens du coup (plus fort pour une grosse arme)
		var pd: Vector3 = pt - G.camera.global_position
		pd.y = maxf(pd.y, -0.2)
		zb.push_v = pd.normalized() * clampf(dmg / 28.0, 1.4, 5.5) if pd.length() > 1e-3 else Vector3.ZERO
		zb.push_pt = pt
		if not head and dmg >= 8.0 and how in MARQUE: zb.wound(pt, pd.normalized(), false)
		zb.die(head); G.kills += 1
		if head: G.heads += 1
		P.rumble(0.3, 0.3, 0.08)
		G.kill.emit(zb, head, how)
	else:
		var hd: Vector3 = pt - G.camera.global_position
		if not how in VISE: hd = Vector3(zb.x - P.x, 0.0, zb.z - P.z)
		var mark: bool = dmg >= 8.0 and how in MARQUE
		zb.hit(pt, dmg, head, hd.normalized() if hd.length() > 1e-3 else Vector3.ZERO, mark); G.hit.emit(zb, head, how)

func splash(p: Vector3, w: Dictionary) -> void:
	for zb in G.zombies:
		if zb.dead: continue
		var d := Vector3(zb.x - p.x, (0.9 - p.y) * 0.5, zb.z - p.z).length()
		if d < w.splash: damage_zombie(zb, w.sdmg * (1.0 - d / w.splash * 0.5), false, "gun", Relief.p(zb.x, 1.1, zb.z))

## Visée : petit recalage de l'arme (repère de m.g, qui vaut celui de la caméra quand l'arme est au repos) pour que le
## cran de mire et le guidon soient pile sur l'axe de la caméra (le centre de l'écran), quelle que soit la pose de
## l'animation. Le balancement et le recul s'ajoutent ensuite (vm_root).
## Point de mire maintenant, calculé depuis la pose de l'os : le BoneAttachment3D ne suit l'os qu'à la fin de
## l'image (une image de retard, de trop pendant un geste de tir rapide).
func _sight_g(m: Dictionary, key: String) -> Vector3:
	var n: Node3D = m["s_" + key]
	var sk: Skeleton3D = m.sk
	return sk.global_transform * (sk.get_bone_global_pose(int(m.s_bone)) * n.position)

func _align_sights(m: Dictionary, t: float) -> void:
	var g: Node3D = m.g
	if t <= 0.001 or m.get("s_rear") == null:
		g.transform = Transform3D.IDENTITY
		return
	var sc: Node3D = m.sc
	var gi := g.global_transform.affine_inverse()
	var r: Vector3 = gi * _sight_g(m, "rear")
	var f: Vector3 = gi * _sight_g(m, "front")
	var d := (f - r).normalized()
	if d.z > -0.5: 
		g.transform = Transform3D.IDENTITY
		return
	var q := Quaternion(d, Vector3(0, 0, -1))
	# l'arme droite : le haut des mires vers le haut de l'écran
	var uu: Vector3 = Basis(q) * ((gi * _sight_g(m, "up")) - r)
	var roll := atan2(uu.x, uu.y)
	var Bq := Basis(Vector3(0, 0, 1), roll) * Basis(q)
	var rr: Vector3 = Bq * r
	var C := Transform3D(Bq, Vector3(-rr.x, -rr.y, 0.0))
	g.transform = Transform3D.IDENTITY.interpolate_with(C, t)

# ------------------------------------------------------------------ arme en main (position, balancement, recul, flamme)
func update_viewmodel(dt: float, bob_x: float, bob_y: float) -> Dictionary:
	var g: Dictionary = P.gun()
	var w: Dictionary = W[g.id]
	var m := vm_model(g.id)
	var pk: bool = m.get("pack", false)
	if cur_m != m:
		if cur_m != null:
			cur_m.g.visible = false
			if cur_m.get("pack", false) and cur_m.has("anim"): (cur_m.anim as Anim).set_active(false)
		cur_m = m; m.g.visible = true
		if pk and m.has("anim"):
			(m.anim as Anim).set_active(true)
			m.loop = ""
			pack_act(m, "draw", 0.45)
	if pk: _pack_loop(m, dt)
	if pk and m.has("anim"): (m.anim as Anim).step(dt)
	if pk and m.cfg.get("scope", false):
		m.g.visible = P.ads < 0.9 or P.reload > 0.0
	kick = maxf(0.0, kick - dt * 9.0)
	if last_yaw == INF: last_yaw = P.yaw; last_pitch = P.pitch
	var look_x: float = (P.yaw - last_yaw) / maxf(dt, 1e-3)
	var look_y: float = (P.pitch - last_pitch) / maxf(dt, 1e-3)
	last_yaw = P.yaw; last_pitch = P.pitch
	_tenir(dt, look_x, look_y)
	sway.x = G.damp(sway.x, clampf(look_x, -6, 6), 10.0, dt); sway.y = G.damp(sway.y, clampf(look_y, -6, 6), 10.0, dt)
	var pistol: bool = w.get("pistol", 0) == 1
	var zoom: bool = w.get("zoom", 0) == 1
	var hip := Vector3(0.14, -0.15, -0.38) if pistol else Vector3(0.15, -0.165, -0.43)
	var adsp := Vector3(-m.sx, -m.sy - (0.022 if zoom else 0.008), (-0.3 if pistol else (-0.3 if zoom else -0.17)) - m.sz)
	if pk:
		hip = Vector3.ZERO
		adsp = m.ads_off
	var pos := hip.lerp(adsp, P.ads)
	if pk:
		var t: float = smoothstep(0.0, 1.0, P.ads)
		(m.sc as Node3D).transform = Transform3D(Basis((m.qh as Quaternion).slerp(m.qa, t)).scaled(Vector3.ONE * m.k), (m.ph as Vector3).lerp(m.pa, t))
		_align_sights(m, t)
	var am: float = 1.0 - P.ads * 0.96          # en visée l'arme ne flotte presque plus : la mire reste sur le centre
	if pk and m.loop == "walk": am *= 0.4          # le pas est déjà dans l'animation
	var br := sin(G.time * 1.6) * 0.003 * am
	var heavy: bool = w.get("pel", 0) or zoom
	pos.x += bob_x * 0.6 * am + sway.x * 0.006 * am
	pos.y += -bob_y * 0.35 * am + br - sway.y * 0.005 * am
	var kk: float = kick * (0.45 if pk else 1.0)     # packs : le recul est aussi dans l'animation de tir
	# en visée le recul pousse l'arme vers l'arrière (la mire reste au centre) ; la visée qui monte, c'est la caméra
	pos.z += kk * (0.08 if heavy else 0.045) * (1.0 - P.ads * 0.3); pos.y += kk * 0.008 * (1.0 - P.ads * 0.8)
	var rx: float = kk * (0.16 if heavy else 0.06) * (1.0 - P.ads * 0.85)
	var ry: float = (0.0 if pk else 0.035) * (1.0 - P.ads)
	var rz: float = kick_r * kk * 0.03 - (0.0 if pk else 0.03) * (1.0 - P.ads)
	# course sans geste dans le pack : l'arme se baisse et pivote en douceur, et bat la mesure des pas (R3)
	sprint_k = G.damp(sprint_k, 1.0 if (P.sprinting and not (pk and m.clips.has("run"))) else 0.0, 9.0 if P.sprinting else G.reg("visee", "pose"), dt)
	if sprint_k > 0.001:
		pos += Vector3(0.02 + bob_x * 0.9, -0.05 - bob_y * 0.7, 0) * sprint_k
		ry += 0.75 * sprint_k; rx -= (0.2 - bob_y * 0.8) * sprint_k; rz += (0.25 + bob_x * 0.9) * sprint_k
	if P.reload > 0.0 and not (pk and m.clips.has("reload")):
		var k: float = 1.0 - P.reload / P.rel_dur
		var s := sin(minf(1.0, k * 1.15) * PI)
		pos.y -= s * 0.1; pos.x -= s * 0.04; rx += s * 0.35; rz += s * 0.75
	if P.swap > 0.0 and not (pk and P.swap_to < 0 and m.clips.has("draw")):
		var s2: float = sin((P.swap / 0.5) * PI)
		pos.y -= s2 * 0.3; rx -= s2 * 0.6
	G.mains.tick(dt)
	if G.mains.k > 0.0:                         # il a besoin de ses mains : l'arme descend
		var mk := G.smooth(minf(1.0, G.mains.k * 1.4))
		pos.y -= 0.42 * mk; rx -= 0.5 * mk; rz += 0.2 * mk
	if w.get("melee", 0) and G.bricole.swing_t > 0.0:
		# masse : on lève, on frappe en diagonale, on revient
		var k4: float = 1.0 - G.bricole.swing_t / 0.55
		var a4: float = 0.9 * k4 / 0.4 if k4 < 0.4 else (lerpf(0.9, -0.8, (k4 - 0.4) / 0.2) if k4 < 0.6 else lerpf(-0.8, 0.0, (k4 - 0.6) / 0.4))
		rx += a4; rz -= a4 * 0.5; pos.x -= a4 * 0.08; pos.y += a4 * 0.06
	if G.mode == "dead": pos.y -= 0.6
	# lever ou baisser l'arme : un petit arc, pas une ligne droite
	var arc: float = sin(clampf(P.ads, 0.0, 1.0) * PI)
	rz -= arc * 0.05; pos.y -= arc * 0.010
	# en visant, seul le recul du corps vers l'avant ou l'arrière déplace l'arme : les mires restent alignées entre elles
	pos += _elan * Vector3(1.0 - P.ads, 1.0 - P.ads, 1.0)
	_vm_pos = Vector3(G.damp(_vm_pos.x, pos.x, 25, dt), G.damp(_vm_pos.y, pos.y, 25, dt), G.damp(_vm_pos.z, pos.z, 25, dt))
	# tout tourne autour de l'œil : le cran et le guidon restent l'un derrière l'autre
	vm_root.transform = Transform3D(Basis.from_euler(Vector3(tenue.y, tenue.x, tenue.z))) * Transform3D(Basis.from_euler(Vector3(rx, ry, rz)), _vm_pos)
	G.mains.rotation = Vector3(tenue.y, tenue.x, tenue.z) * 0.8            # les mains et les armes de corps à corps aussi
	vm_root.visible = G.mains.k < 0.97 and not G.za("vue3")
	flash_t -= dt
	var on := flash_t > 0.0
	var blast: bool = w.get("blast", 0) == 1
	var spl: bool = w.get("splash", 0) == 1
	m.fl.visible = on and not blast
	m.fl2.visible = on and not spl and not blast
	m.fl3.visible = m.fl2.visible
	if on and pk and m.get("mz") != null:
		var mp: Vector3 = m.g.to_local((m.mz as Node3D).global_position)
		m.fl.position = mp + Vector3(0, 0, -0.02); m.fl2.position = mp + Vector3(0, 0, -0.14); m.fl3.position = m.fl2.position
	if on:
		m.fl.rotation.z = randf() * TAU
		m.fl.scale = Vector3.ONE * randf_range(0.8, 1.4) * (1.5 if w.get("pel", 0) else 1.0) * m.fls
		(m.fm as StandardMaterial3D).albedo_color = (Color("#7ff6ff") if spl else Color(1.0, 0.82, 0.62)) * 3.0
	muzzle_light.light_energy = maxf(0.0, muzzle_light.light_energy - dt * 180.0)
	return w
