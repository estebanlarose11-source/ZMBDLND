class_name Zombie
extends Node3D
## Un zombie : un des 5 personnages du propriétaire (images devenues volumes fermés par art/zombies/relief.py, données
## dans data/game.json ZGEN), déformé par un petit squelette animé ici (marche, course, bras tendus, attaque, chute).
## Même comportement que src/game/zombies.js + puppet.js du jeu web.

const ATK := 0.95   # durée d'un coup (s) ; le coup porte à 0,42 s
const PARENT := {"root": "", "pelvis": "root", "chest": "pelvis", "head": "chest", "shL": "chest", "elL": "shL", "shR": "chest",
	"elR": "shR", "hipL": "pelvis", "knL": "hipL", "hipR": "pelvis", "knR": "hipR"}
static var SHARED := {}

# ------------------------------------------------------------------ maillage partagé par type
## Zombies en vrai modèle 3D animé (Sketchfab, licence CC-BY : crédits dans REPRENDRE.md et l'écran des crédits).
## walk_v / run_v = vitesse (m/s) à laquelle l'animation ne glisse pas ; atk_from = début du geste joué,
## atk_speed = vitesse du geste (le coup visible tombe vers 0,6 s, comme ATK_AT).
const MODELS := {
	# civil, femme, blouse, brute : modèles Sketchfab sans squelette, recalés sur le squelette du soldat et animés
	# avec ses animations par tools/blender/zombies/ (mêmes noms d'animations, en mètres)
	"civil": {"file": "res://assets/zombies3d/civil.glb", "idle": "zombie_02_Idle", "walk": "zombie_02_Walk", "walk_v": 0.9,
		"run": "zombie_02_Run", "run_v": 1.6, "attack": "zombie_02_Attack", "atk_from": 0.15, "atk_speed": 1.85,
		"death": "zombie_02_Death", "death_from": 0.35, "death_speed": 2.0, "r": 0.25},
	"femme": {"file": "res://assets/zombies3d/femme.glb", "idle": "zombie_02_Idle", "walk": "zombie_02_Walk", "walk_v": 0.85,
		"run": "zombie_02_Run", "run_v": 1.5, "attack": "zombie_02_Attack", "atk_from": 0.15, "atk_speed": 1.85,
		"death": "zombie_02_Death", "death_from": 0.35, "death_speed": 2.0, "r": 0.23},
	"blouse": {"file": "res://assets/zombies3d/blouse.glb", "idle": "zombie_02_Idle", "walk": "zombie_02_Walk", "walk_v": 0.9,
		"run": "zombie_02_Run", "run_v": 1.6, "attack": "zombie_02_Attack", "atk_from": 0.15, "atk_speed": 1.85,
		"death": "zombie_02_Death", "death_from": 0.35, "death_speed": 2.0, "r": 0.26},
	"brute": {"file": "res://assets/zombies3d/brute.glb", "idle": "zombie_02_Idle", "walk": "zombie_02_Walk", "walk_v": 1.08,
		"run": "zombie_02_Run", "run_v": 1.9, "attack": "zombie_02_Attack", "atk_from": 0.15, "atk_speed": 1.6,
		"death": "zombie_02_Death", "death_from": 0.35, "death_speed": 1.7, "r": 0.34, "tint": Color(0.74, 0.74, 0.72)},
	# costume, ouvrier, policier, employee : 2e série (décembre 2026), même chemin que civil (CREDITS.md)
	"costume": {"file": "res://assets/zombies3d/costume.glb", "idle": "zombie_02_Idle", "walk": "zombie_02_Walk", "walk_v": 0.9,
		"run": "zombie_02_Run", "run_v": 1.6, "attack": "zombie_02_Attack", "atk_from": 0.15, "atk_speed": 1.85,
		"death": "zombie_02_Death", "death_from": 0.35, "death_speed": 2.0, "r": 0.25},
	"ouvrier": {"file": "res://assets/zombies3d/ouvrier.glb", "idle": "zombie_02_Idle", "walk": "zombie_02_Walk", "walk_v": 0.92,
		"run": "zombie_02_Run", "run_v": 1.62, "attack": "zombie_02_Attack", "atk_from": 0.15, "atk_speed": 1.8,
		"death": "zombie_02_Death", "death_from": 0.35, "death_speed": 2.0, "r": 0.27},
	"policier": {"file": "res://assets/zombies3d/policier.glb", "idle": "zombie_02_Idle", "walk": "zombie_02_Walk", "walk_v": 0.88,
		"run": "zombie_02_Run", "run_v": 1.56, "attack": "zombie_02_Attack", "atk_from": 0.15, "atk_speed": 1.8,
		"death": "zombie_02_Death", "death_from": 0.35, "death_speed": 2.0, "r": 0.26},
	"employee": {"file": "res://assets/zombies3d/employee.glb", "idle": "zombie_02_Idle", "walk": "zombie_02_Walk", "walk_v": 0.84,
		"run": "zombie_02_Run", "run_v": 1.48, "attack": "zombie_02_Attack", "atk_from": 0.15, "atk_speed": 1.85,
		"death": "zombie_02_Death", "death_from": 0.35, "death_speed": 2.0, "r": 0.23},
	"soldat": {"file": "res://assets/zombies3d/soldat.glb", "idle": "zombie_02_Idle", "walk": "zombie_02_Walk", "walk_v": 0.9,
		"run": "zombie_02_Run", "run_v": 1.6, "attack": "zombie_02_Attack", "atk_from": 0.15, "atk_speed": 1.85,
		"death": "zombie_02_Death", "death_from": 0.35, "death_speed": 2.0, "r": 0.26},
	# le Colosse (boss de la quête 5) : modèle Sketchfab sans squelette (CREDITS.md), recalé sur le squelette du soldat
	# par tools/blender/zombies/colosse.sh ; pas un type de zombie (pas dans ZTYPES) : « h » = sa hauteur avant BOSS_K
	"colosse": {"file": "res://assets/zombies3d/colosse.glb", "idle": "zombie_02_Idle", "walk": "zombie_02_Walk", "walk_v": 1.0,
		"run": "zombie_02_Run", "run_v": 1.75, "attack": "zombie_02_Attack", "atk_from": 0.15, "atk_speed": 1.5,
		"death": "zombie_02_Death", "death_from": 0.35, "death_speed": 1.3, "r": 0.55, "h": 1.75, "tint": Color(0.86, 0.84, 0.82)},
	"hazmat": {"file": "res://assets/zombies3d/hazmat.glb", "idle": "Zombie_Idle", "walk": "Zombie_Walk_Root", "walk_v": 0.45,
		"run": "", "run_v": 1.0, "attack": "Zombie_Skill", "atk_from": 0.55, "atk_speed": 1.6, "death": "", "death_from": 0.0, "death_speed": 1.0, "r": 0.3},
}
const ATK_AT := 0.6        # modèles 3D : le coup porte à 0,6 s (geste plus ample)
const ATK_3D := 1.15

static func build_shared() -> void:
	var sh: Shader = load("res://shaders/zombie.gdshader")
	for id in G.D.ZTYPES:
		if MODELS.has(id):
			SHARED[id] = _model_info(id)
			continue
		var info := _info(id)
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("albedo_tex", load("res://assets/game/zombies/%s.webp" % id))
		m.set_shader_parameter("normal_tex", load("res://assets/game/zombies/%s-n.webp" % id))
		var g: Dictionary = G.D.ZGEN[id]
		var sc: Array = g.scalp
		m.set_shader_parameter("scalp", Color(sc[0], sc[1], sc[2]))
		m.set_shader_parameter("neck_v", g.j.head[1] / g.h)
		m.set_shader_parameter("eye_v", (g.j.head[1] + 0.02 * g.h) / g.h)
		info.mat = m
		info.mesh = _geometry(id, float(G.D.ZTYPES[id].h))
		SHARED[id] = info
	SHARED["colosse"] = _model_info("colosse")       # le boss : prêt dès le début (pas d'à-coup quand il sort)

static func _info(id: String) -> Dictionary:
	var g: Dictionary = G.D.ZGEN[id]
	var H: float = G.D.ZTYPES[id].h
	var s: float = H / g.h
	var cx: float = g.j.root[0]
	var at := func(n: String) -> Vector3: return Vector3((g.j[n][0] - cx) * s, (g.h - g.j[n][1]) * s, 0.0)
	var rest := {}
	for n in G.D.ZBONES:
		var p: Vector3 = at.call(n)
		if PARENT[n] != "":
			p -= at.call(PARENT[n])
		rest[n] = p
	return {"rest": rest, "head_off": (g.j.head[1] - g.wr.nose[1]) * s * 1.15,
		"body_r": maxf(0.24, (g.j.shL[0] - g.j.shR[0]) * s * 0.42), "neck_y": (g.h - g.j.head[1]) * s, "H": H}

static func _chain(root: Node, n: Node) -> Transform3D:
	var t := Transform3D()
	var cur: Node = n
	while cur and cur != root.get_parent():
		if cur is Node3D: t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

static func _bone(sk: Skeleton3D, part: String) -> int:
	for b in sk.get_bone_count():
		var nm := sk.get_bone_name(b)
		if nm.contains(part) and not nm.contains("Top"): return b
	return -1

## Modèle 3D : boucles des animations, marche sur place (le bassin n'avance plus), taille ramenée à celle du type.
static func _model_info(id: String) -> Dictionary:
	var M: Dictionary = MODELS[id]
	var ps: PackedScene = load(M.file)
	var root: Node3D = ps.instantiate()
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	for k in ["idle", "walk", "run"]:
		if M[k] != "":
			var an := ap.get_animation(M[k])
			an.loop_mode = Animation.LOOP_LINEAR
			# l'animation avance d'elle-même (bassin qui part devant) : on retire la dérive, le jeu déplace le zombie
			# unités du squelette (soldat : millimètres, nouveaux modèles : mètres) : dérive comptée en mètres
			var u_m: float = _chain(root, sk).basis.get_scale().x
			for tr in an.get_track_count():
				if an.track_get_type(tr) != Animation.TYPE_POSITION_3D or not str(an.track_get_path(tr)).contains("Hips"):
					continue
				var nk := an.track_get_key_count(tr)
				if nk < 2: continue
				var a: Vector3 = an.track_get_key_value(tr, 0)
				var drift: Vector3 = an.track_get_key_value(tr, nk - 1) - a
				if Vector2(drift.x, drift.z).length() * u_m < 0.05: continue
				for i in nk:
					var v: Vector3 = an.track_get_key_value(tr, i)
					var f := an.track_get_key_time(tr, i) / an.length
					an.track_set_key_value(tr, i, Vector3(v.x - drift.x * f, v.y, v.z - drift.z * f))
	# un peu moins clairs que sur Sketchfab : ils se fondent dans la pénombre du complexe comme les autres
	for m in root.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			if mat:
				mat.albedo_color = M.get("tint", Color(0.8, 0.8, 0.8))   # la brute : peau de cadavre (tools/blender/zombies/peau.py)
				mat.emission_enabled = false        # le policier : sa texture servait aussi de lumière
				mat.metallic = 0.0                  # peau et tissu (costume, employée : métal 1 dans leur fichier, ils brillaient)
	var head := _bone(sk, "Head")
	var neck := _bone(sk, "Neck")
	# hauteur debout : la tête dans la 1re image de l'animation de repos
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.play(M.idle)
	ap.seek(0.0, true)
	var st := _chain(root, sk)
	var head_y := (st * sk.get_bone_global_pose(head)).origin.y
	var neck_y := (st * sk.get_bone_global_pose(neck)).origin.y
	root.free()
	var H: float = M.h if M.has("h") else G.D.ZTYPES[id].h
	var k := H / (head_y + 0.17)
	return {"scene": ps, "k": k, "H": H, "head": head, "neck": neck, "body_r": M.r, "neck_y": neck_y * k,
		"head_off": 0.1 * k, "rest": {}}

static func _geometry(id: String, H: float) -> ArrayMesh:
	var g: Dictionary = G.D.ZGEN[id]
	var s := H / float(g.h)
	var cx: float = g.j.root[0]
	var NX: int = g.nx
	var NY: int = g.ny
	var vb := Marshalls.base64_to_raw(g.v)
	var qb := Marshalls.base64_to_raw(g.q)
	var n := vb.size() / 11
	var pos := PackedVector3Array(); pos.resize(n * 2)
	var uv := PackedVector2Array(); uv.resize(n * 2)
	var uv2 := PackedVector2Array(); uv2.resize(n * 2)
	var bones := PackedInt32Array(); bones.resize(n * 8)
	var wts := PackedFloat32Array(); wts.resize(n * 8)
	var cols := PackedInt32Array(); cols.resize(n)
	var rows := PackedInt32Array(); rows.resize(n)
	for k in n:
		var o := k * 11
		var c := vb[o]
		var r := vb[o + 1]
		var zf := vb.decode_s16(o + 2) * 1e-4
		var zb := vb.decode_s16(o + 4) * 1e-4
		var sd := vb.decode_s16(o + 6) * 1e-4
		var x = (float(c) / (NX - 1) * g.w - cx) * s
		var y = (g.h - float(r) / (NY - 1) * g.h) * s
		var u := float(c) / (NX - 1)
		var v := float(r) / (NY - 1)
		cols[k] = c; rows[k] = r
		var w0 := vb[o + 10] / 255.0
		for side in 2:
			var m := k + side * n
			pos[m] = Vector3(x, y, zf if side == 0 else zb)
			uv[m] = Vector2(u, v)
			uv2[m] = Vector2(sd, float(side))
			bones[m * 4] = vb[o + 8]; bones[m * 4 + 1] = vb[o + 9]; bones[m * 4 + 2] = 0; bones[m * 4 + 3] = 0
			wts[m * 4] = w0; wts[m * 4 + 1] = 1.0 - w0; wts[m * 4 + 2] = 0.0; wts[m * 4 + 3] = 0.0
	# carreaux de chaque région : devant (vers +z) et dos
	var tris := PackedInt32Array()      # dans le sens du jeu web (inverse des aiguilles)
	var at := PackedInt32Array(); at.resize(NX * NY)
	var vo := 0
	var qo := 0
	for cnt in g.cnt:
		var nv: int = cnt[0]
		var nq: int = cnt[1]
		at.fill(-1)
		for k in range(vo, vo + nv):
			at[rows[k] * NX + cols[k]] = k
		for q in range(qo, qo + nq):
			var c: int = qb[q * 2]
			var r: int = qb[q * 2 + 1]
			var a := at[r * NX + c]
			var b := at[r * NX + c + 1]
			var d := at[(r + 1) * NX + c]
			var e := at[(r + 1) * NX + c + 1]
			tris.append_array([a, d, b, b, d, e, n + a, n + b, n + d, n + b, n + e, n + d])
		vo += nv; qo += nq
	var nrm := PackedVector3Array(); nrm.resize(n * 2)
	for t in range(0, tris.size(), 3):
		var p0 := pos[tris[t]]
		var fn := (pos[tris[t + 1]] - p0).cross(pos[tris[t + 2]] - p0)
		nrm[tris[t]] += fn; nrm[tris[t + 1]] += fn; nrm[tris[t + 2]] += fn
	var tan := PackedFloat32Array(); tan.resize(n * 2 * 4)
	for m in n * 2:
		var nn := nrm[m].normalized()
		if nn.length_squared() < 0.5:
			nn = Vector3(0, 0, 1) if m < n else Vector3(0, 0, -1)
		nrm[m] = nn
		var t3 := (Vector3.RIGHT - nn * nn.x).normalized()
		tan[m * 4] = t3.x; tan[m * 4 + 1] = t3.y; tan[m * 4 + 2] = t3.z
		tan[m * 4 + 3] = 1.0 if nn.cross(t3).y >= 0.0 else -1.0
	var idx := PackedInt32Array(); idx.resize(tris.size())
	for t in range(0, tris.size(), 3):      # Godot : sens des aiguilles d'une montre
		idx[t] = tris[t]; idx[t + 1] = tris[t + 2]; idx[t + 2] = tris[t + 1]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TANGENT] = tan
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = wts
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

static func pick_type(level: float, brutes: int) -> String:
	if level >= 2.0 and brutes < 1 + int(level / 5.0) and randf() < minf(0.14, 0.04 + level * 0.012):
		return "brute"
	var tot := 0.0
	for k in G.D.ZTYPES: tot += G.D.ZTYPES[k].weight
	var u := randf() * tot
	for k in G.D.ZTYPES:
		u -= G.D.ZTYPES[k].weight
		if u < 0.0: return k
	return "civil"

# ------------------------------------------------------------------ un zombie
var type := "civil"
var special := ""                     # hurleur | gonfle | rampant (speciaux.gd), vide pour un zombie normal
var cri_t := 0.0                      # hurleur : temps depuis le début du cri
var cri_cd := 3.0
var cri_hp := 0.0
var crawl_wait := false               # rampant : la poupée se met en place à la 1re image (squelette posé)
var kind := "walk"
var x := 0.0
var z := 0.0
var vx := 0.0
var vz := 0.0
var yaw := 0.0
var state := "rise"
var t := 0.0
var atk := 0.0
var atk_hit := false
var flinch := 0.0
var hit_cd := 0.0
var groan_t := 0.0
var dead := false
var gone := false
var hp := 100.0
var max_hp := 100.0
var speed := 1.0
var dmg_k := 1.0
var stuck_t := 0.0
var last_d := 1e9
var sep_x := 0.0
var sep_z := 0.0
var fly = null
var body_r := 0.3
var body_h := 1.5
var H := 1.8
var scale_k := 1.0
## Le Colosse (boss de la quête 5) : la brute ×2,2, énormément de vie, il frappe le sol (onde de choc)
var boss := false
var slam_cd := 4.0
var slam_t := -1.0
var slam_done := false
var stun := 0.0                       # étourdi (Bâton Électrique) : il ne bouge plus et ne frappe plus
var zstep := 0.0
var statue := 0.0                     # apparition (peur.gd) : il reste immobile, tourné vers le joueur, ce temps-là
var dormant := false                  # la horde endormie (batiments.gd) : debout sans bouger tant qu'on ne la réveille pas
var wake_t := -1.0                    # réveil en cours : il bouge dans ce temps-là (les voisins, un peu après)
const WAKE_SHOT := 24.0               # un coup de feu à moins de ça (m) le réveille
var stun_imm := 0.0                   # après un étourdissement, il y résiste un moment (pas d'étourdi sans fin)
var slam_a := 0.0                     # où en est le geste du coup au sol (s d'animation)
var rage := false                     # phase enragée (moins de la moitié de sa vie)
var ring: MeshInstance3D              # cercle rouge au sol : le coup au sol arrive
# sensation de tir (étape 12) : il titube sous les gros coups, boite quand on lui tire dans les jambes, garde ses blessures
var stag := 0.0                       # dégâts encaissés depuis peu (ils retombent vite) : au-delà d'un seuil, il titube
var stag_t := 0.0                     # titube encore ce temps (s)
var stag_dur := 0.7
var stag_cd := 0.0                    # pas deux titubements collés (pas de zombie bloqué sous un tir continu)
var stag_dir := Vector2.ZERO          # sens du coup, au sol
var stag_side := 1.0
var leg_dmg := 0.0                    # dégâts dans les jambes
var lame := false                     # il boite : plus lent, ne court plus
var wounds := 0                       # blessures posées sur le corps (au plus MAX_WOUNDS)
const MAX_WOUNDS := 8
static var WOUND_MESH: SphereMesh
static var WOUND_MAT: StandardMaterial3D
static var WOUND_DARK: StandardMaterial3D
const BOSS_K := 2.2
const SLAM_R := 7.0                   # portée de l'onde de choc (m)
const SLAM_WIND := 1.05               # temps d'annonce avant le coup au sol (bras levés lentement, cercle rouge)
# marionnette
var skel: Skeleton3D
var tilt: Node3D
var mi: MeshInstance3D
var voice: AudioStreamPlayer3D
var bi := {}
var rest := {}
var head_off := 0.0
var ph := 0.0
var arms := 0.0
var arms_t := 0.0
var arms_want := 0.0
var limp := 0.0
var tilt_head := 0.0
var lean := 0.0
var reach := 0.0
var fall_dir := -1.0
var fall_k := 1.0
var dead_t := -1.0
var atk_t := -1.0
var atk_dur := ATK
var p_flinch := 0.0
var hit_side := 0.0
var rising := false
# modèle 3D animé (MODELS)
var mkey := ""                        # modèle montré (le type, ou « colosse » pour le boss)
var ap: AnimationPlayer
var model: Node3D
var cur_anim := ""
var anim_acc := 0.0
var atk_at := 0.42
var atk_len := ATK
# chute des corps (poupée Verlet, poupee.gd) : poussée du dernier coup, endroit touché
var doll: Poupee = null
var push_v := Vector3.ZERO
var push_pt := Vector3.ZERO
var ground_fn := Callable()           # la horde : hauteur du terrain hors de la grille
const CORPSE_T := 25.0                # le corps reste ce temps-là, puis s'enfonce dans le sol

func setup(px: float, pz: float, stats: Dictionary) -> void:
	var brutes := 0
	for o in G.zombies:
		if not o.dead and o.type == "brute": brutes += 1
	type = stats.get("type", "")
	special = stats.get("special", "")
	boss = stats.get("boss", false)
	if type == "":
		type = pick_type(stats.get("level", 0.0), brutes)
	var Z: Dictionary = G.D.ZTYPES[type]
	kind = "jog" if (Z.get("brute", false) and stats.kind == "run") else stats.kind
	x = px; z = pz
	yaw = atan2(G.player.x - x, G.player.z - z)
	dmg_k = Z.dmg
	hp = round(stats.hp * Z.hp); max_hp = hp
	if boss:
		hp = stats.hp; max_hp = hp
		dmg_k = 2.2
	speed = stats.speed * Z.speed
	if Z.get("slow", false):
		# combinaison étanche : il ne court jamais, il avance lentement mais encaisse
		kind = "walk"
		speed = minf(speed, randf_range(1.05, 1.5) * Z.speed)
	groan_t = randf_range(0.5, 4.0)
	mkey = "colosse" if boss else type
	if not SHARED.has(mkey): SHARED[mkey] = _model_info(mkey)      # le Colosse : chargé à sa première sortie
	var info: Dictionary = SHARED[mkey]
	scale_k = BOSS_K if boss else randf_range(0.95, 1.05)
	H = info.H * scale_k
	body_r = info.body_r * scale_k
	body_h = info.neck_y * scale_k
	head_off = info.head_off
	rest = info.rest
	# root (tourné vers où il va) → tilt (chute) → squelette + maillage
	tilt = Node3D.new(); add_child(tilt)
	if info.has("scene"):
		_setup_model(info)
	else:
		_setup_puppet(info)
	scale = Vector3.ONE * scale_k
	voice = AudioStreamPlayer3D.new()
	voice.position.y = 1.5
	voice.bus = "SFX"
	voice.unit_size = 4.0
	voice.max_distance = 90.0 if boss else 40.0
	voice.attenuation_filter_cutoff_hz = 6000.0
	add_child(voice)
	if special != "": _special_setup()
	# allure propre à chacun
	ph = randf_range(0, 6.28); arms_t = randf_range(1, 5); arms_want = 1.0 if randf() < 0.35 else 0.0
	limp = randf_range(-0.25, 0.25); tilt_head = randf_range(-0.25, 0.25); lean = randf_range(0.05, 0.22)
	reach = randf_range(0.4, 1.0) if randf() < 0.5 else 0.0
	fall_dir = -1.0 if randf() < 0.6 else 1.0
	if stats.get("corpse", false) or stats.get("asleep", false):
		# un zombie de la horde abattu (horde.gd) : il est déjà debout, il tombe ; la horde endormie : déjà debout
		state = "chase"
		position = Vector3(x, stats.get("y", 0.0), z)
		if stats.get("asleep", false):
			dormant = true; yaw = stats.get("yaw", yaw); arms_want = 0.0; reach = 0.0
		return
	position = Vector3(x, -H, z)
	G.fx.rise_dust(Vector3(x, 0, z))
	Sfx.play3d("vent", Vector3(x, 0.3, z), -2.0)

func _setup_model(info: Dictionary) -> void:
	model = info.scene.instantiate()
	model.scale = Vector3.ONE * info.k
	tilt.add_child(model)
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	ap = model.find_children("*", "AnimationPlayer", true, false)[0]
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	bi = {"head": info.head, "neck": info.neck}
	head_off = info.head_off
	for m in model.find_children("*", "MeshInstance3D", true, false):
		m.layers = 4
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		# boîte de visibilité large (bras levés, chute) : dans les unités du modèle (centimètres, millimètres…)
		var u: float = _chain(model, m).basis.get_scale().x * info.k
		m.custom_aabb = AABB(Vector3(-1.3, -0.3, -1.3) / u, Vector3(2.6, H + 0.8, 2.6) / u)
		if mi == null: mi = m
	atk_at = ATK_AT
	atk_len = ATK_3D
	ap.play(MODELS[mkey].idle)
	ap.seek(randf() * ap.current_animation_length, true)
	cur_anim = MODELS[mkey].idle

func _setup_puppet(info: Dictionary) -> void:
	skel = Skeleton3D.new(); tilt.add_child(skel)
	for n in G.D.ZBONES:
		var b := skel.add_bone(n)
		bi[n] = b
		if PARENT[n] != "":
			skel.set_bone_parent(b, bi[PARENT[n]])
		skel.set_bone_rest(b, Transform3D(Basis(), rest[n]))
	skel.reset_bone_poses()
	mi = MeshInstance3D.new()
	mi.mesh = info.mesh
	mi.material_override = info.mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.layers = 4          # calque à part : ni les taches du décor ni les sondes de reflets ne les touchent
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.custom_aabb = AABB(Vector3(-1.2, -0.2, -1.2), Vector3(2.4, H + 0.6, 2.4))

var active: bool:
	get: return not dead and state != "rise"

func face() -> float:
	return atan2(G.camera.global_position.x - x, G.camera.global_position.z - z)

func head_pos() -> Vector3:
	if ap != null:
		# centre du crâne : dans le prolongement du cou, un peu au-dessus de l'os de la tête
		var h := skel.global_transform * skel.get_bone_global_pose(bi.head).origin
		var n := skel.global_transform * skel.get_bone_global_pose(bi.neck).origin
		return h + (h - n).normalized() * head_off * scale_k
	var gp := skel.get_bone_global_pose(bi.head)
	return skel.global_transform * (gp * Vector3(0, head_off, 0.05))

func tick(dt: float, playing: bool) -> void:
	t += dt; hit_cd -= dt
	var P = G.player
	if state == "dead":
		if doll != null:
			doll.tick(dt)
			if t > CORPSE_T:
				doll.sleep()
				position.y -= dt * 0.3
			if t > CORPSE_T + 2.5: remove()
			return
		if fly != null: flying(dt)
		animate(dt, 0.0, false)
		if t > 4.0 and fly == null: position.y -= dt * 0.4
		if t > 5.5: remove()
		return
	var dx: float = P.x - x
	var dz: float = P.z - z
	var d := maxf(sqrt(dx * dx + dz * dz), 1e-4)
	if dormant and _dormant_tick(dt, d): return
	if statue > 0.0:
		# apparition : immobile, il fixe le joueur (peur.gd le fait disparaître)
		statue -= dt
		yaw += wrapf(atan2(dx, dz) - yaw, -PI, PI) * minf(1.0, dt * 3.0)
		position = Vector3(x, 0, z)
		animate(dt, 0.0, false)
		return
	if state == "rise":
		# il sort de la grille en grimpant, bras levés
		position = Vector3(x, -H * (1.0 - G.smooth(t / 1.2)), z)
		yaw = face(); arms = 1.0; rising = true
		animate(dt, 0.6, false)
		if randf() < 0.25: G.fx.dirt(Vector3(x + randf_range(-0.4, 0.4), 0.1, z + randf_range(-0.4, 0.4)))
		if t >= 1.35:
			state = "chase"; position.y = 0.0; rising = false; arms = 0.0
		return
	if special != "" and _special_tick(dt, d, playing): return
	# où aller : tout droit si le chemin à pied jusqu'au joueur est libre (pas de table, d'étagère, de voiture… entre
	# les deux), sinon la case voisine la plus proche de lui : il contourne. Tout près (< 0,9 m) : droit sur lui.
	var tx: float = P.x
	var tz: float = P.z
	var direct := d < 0.9 or (d < 9.0 and Grid.walk_clear(x, z, P.x - dx / d * 0.35, P.z - dz / d * 0.35))
	if not direct:
		var n = Grid.next_step(x, z)
		if n != null: tx = n.x; tz = n.y
	var ux := tx - x
	var uz := tz - z
	var ul := maxf(sqrt(ux * ux + uz * uz), 1e-6)
	ux /= ul; uz /= ul
	ux += sep_x * 1.4; uz += sep_z * 1.4
	var ul2 := maxf(sqrt(ux * ux + uz * uz), 1e-6)
	ux /= ul2; uz /= ul2
	var sp := speed * (0.35 if flinch > 0.0 else 1.0)
	if state == "attack": sp *= 0.2
	if state == "slam" or stun > 0.0: sp = 0.0
	if not playing and d < 2.5: sp = 0.0
	if stag_t > 0.0:
		# il titube : repoussé dans le sens du coup, de moins en moins, avec un pas de travers
		var e := stag_t / stag_dur
		var kb := 1.9 * e * e
		var sx := -stag_dir.y * stag_side * sin((1.0 - e) * PI * 2.0) * 0.6
		var sz := stag_dir.x * stag_side * sin((1.0 - e) * PI * 2.0) * 0.6
		vx = stag_dir.x * kb + sx; vz = stag_dir.y * kb + sz
	else:
		vx = G.damp(vx, ux * sp, 6.0, dt); vz = G.damp(vz, uz * sp, 6.0, dt)
	x += vx * dt; z += vz * dt
	var c := Grid.collide(Vector2(x, z), 0.3)
	x = c.x; z = c.y
	var rch := (0.85 * BOSS_K * 0.8) if boss else (0.85 if type == "brute" else 0.72)
	if playing and d < rch:
		x = P.x - dx / d * rch; z = P.z - dz / d * rch
	# bloqué ? (progrès < 0,5 m en 2,5 s) → petit pas de côté
	stuck_t += dt
	if stuck_t > 2.5:
		if last_d - d < 0.5 and d > 2.0:
			x += randf_range(-0.4, 0.4); z += randf_range(-0.4, 0.4)
			c = Grid.collide(Vector2(x, z), 0.3); x = c.x; z = c.y
		stuck_t = 0.0; last_d = d
	flinch -= dt
	stag_t = maxf(0.0, stag_t - dt); stag_cd -= dt
	stag = maxf(0.0, stag - max_hp * 0.35 * dt)
	# attaque : bras levés puis abattus, coup donné au milieu du geste
	stun = maxf(0.0, stun - dt)
	if boss and playing:
		_boss_tick(dt, d, dx, dz)
	if playing and stun <= 0.0 and stag_t <= 0.0 and state != "slam":
		var extra := (1.45 if boss else 0.15) if type == "brute" else 0.0
		if state == "chase" and d < 1.25 + extra:
			state = "attack"; atk = 0.0; atk_hit = false; atk_t = 0.0; atk_dur = atk_len
			Sfx.play3d_on(voice, "zatk")
		if state == "attack":
			atk += dt
			if not atk_hit and atk > atk_at:
				atk_hit = true
				if d < 1.55 + extra * 1.3: P.zombie_attack(self)
			if atk > atk_len: state = "chase"
	elif not playing and (state == "attack" or state == "slam"):
		state = "chase"
	if atk_t >= 0.0:
		atk_t += dt
		if atk_t >= atk_dur: atk_t = -1.0
	# grognements
	groan_t -= dt
	if groan_t <= 0.0:
		groan_t = randf_range(2.5, 6.5)
		if state != "attack": Sfx.play3d_on(voice, "zrun" if kind == "run" else "groan")
	position = Vector3(x, 0, z)
	# il se tourne vers là où il marche ; de près (ou en frappant), vers le joueur
	var spd := sqrt(vx * vx + vz * vz)
	# ses pas, tout près (on l'entend venir, surtout dans le dos : plus fort derrière le joueur)
	if d < 10.0 and spd > 0.3 and playing and special != "rampant":
		zstep += dt * spd * 0.85
		if zstep >= 1.0:
			zstep -= 1.0
			var behind := (dx * -sin(P.yaw) + dz * -cos(P.yaw)) / d > 0.2      # il est derrière (le joueur regarde ailleurs)
			Sfx.play3d("step", Vector3(x, 0.1, z), -21.0 + (5.0 if type == "brute" else 0.0) + (12.0 if boss else 0.0) + (4.0 if behind else 0.0) + (1.0 - d / 10.0) * 4.0)
	var want := atan2(dx, dz) if (state == "attack" or d < 2.2 or spd < 0.15 or stag_t > 0.0) else atan2(vx, vz)
	yaw += wrapf(want - yaw, -PI, PI) * minf(1.0, dt * (9.0 if kind == "run" else 6.0))
	animate(dt, spd, kind == "run")

## La horde endormie : debout, immobile, elle se réveille à un coup de feu proche, si le joueur arrive tout près (plus
## loin s'il court), si on la touche, ou quand ses voisins se réveillent (batiments.gd : horde_wake).
func _dormant_tick(dt: float, d: float) -> bool:
	var P = G.player
	if wake_t < 0.0 and (G.time - G.shot_t < 0.3 and d < WAKE_SHOT or d < (6.5 if P.sprinting else 3.6)):
		wake(0.0)
	if wake_t >= 0.0:
		wake_t -= dt
		if wake_t <= 0.0:
			dormant = false
			groan_t = 0.0
			if G.batiments: G.batiments.horde_wake(x, z)
			return false
	position = Vector3(x, 0, z)
	if d < 45.0: animate(dt, 0.0, false)      # loin : figé, pas d'animation à calculer
	return true

func wake(delay: float) -> void:
	if dormant and wake_t < 0.0: wake_t = delay

func hit(pt: Vector3, dmg := 0.0, head := false, dir := Vector3.ZERO, mark := false) -> void:
	if dormant: wake(0.0)
	if mark: wound(pt, dir, head)
	if boss: return             # le Colosse ne recule pas sous les balles
	flinch = 0.16
	if dmg > 0.0 and state != "rise":
		# il titube : un tir à la tête, ou beaucoup de dégâts d'un coup (chevrotine, gros calibre, rafale serrée)
		stag += dmg * (1.8 if head else 1.0)
		var seuil := max_hp * (0.5 if type == "brute" else 0.3)
		if stag_cd <= 0.0 and stag_t <= 0.0 and statue <= 0.0 and special != "rampant" and (stag >= seuil or (head and dmg > max_hp * 0.12)):
			var dd := Vector2(dir.x, dir.z)
			if dd.length() < 1e-3: dd = Vector2(x - G.player.x, z - G.player.z)
			stag_dir = dd.normalized()
			stag_dur = randf_range(0.42, 0.55) if type == "brute" else randf_range(0.6, 0.85)
			stag_t = stag_dur; stag_cd = stag_dur + 1.1; stag = 0.0
			stag_side = -1.0 if randf() < 0.5 else 1.0
			if state == "cri":
				cri_cd = 6.0; voice.stop()          # le hurleur : son cri s'étrangle
			if state == "attack" or state == "cri":
				state = "chase"; atk_t = -1.0
			Sfx.play3d_on(voice, "zatk")
		# dans les jambes : il finit par boiter
		if not lame and not head and pt.y - position.y < H * 0.46 and special != "rampant":
			leg_dmg += dmg
			if leg_dmg > max_hp * 0.4:
				lame = true
				speed *= 0.62
				if kind == "run": kind = "jog"
	if hit_cd > 0.0 or state != "chase": return
	hit_cd = 0.5
	hit_side = clampf(((pt.x - x) * cos(yaw) - (pt.z - z) * sin(yaw)) * 3.0, -1.0, 1.0)
	p_flinch = 1.0

func die(head: bool) -> void:
	state = "dead"; dead = true; t = 0.0
	dead_t = 0.0; atk_t = -1.0
	Sfx.play3d("zdie", Vector3(x, 1.2, z), -3.0)
	if boss:
		_ring_off()
		# le Colosse s'écroule : le sol tremble, beaucoup de sang
		Sfx.play3d("thud", Vector3(x, 0.5, z), 8.0)
		G.player.shake = maxf(G.player.shake, 0.9)
		G.player.rumble(1.0, 1.0, 0.8)
		G.fx.blood_burst(Vector3(x, 2.5, z), 80, 2.4)
		for k in 10:
			G.fx.dust(Vector3(x + randf_range(-2, 2), 0.2, z + randf_range(-2, 2)), 8)
	if head:
		var p := head_pos()
		skel.set_bone_pose_scale(bi.head, Vector3.ONE * 0.001)
		G.fx.blood_burst(p, 40, 1.6)
	G.fx.blood_pool(Vector3(x + randf_range(-0.4, 0.4), 0, z + randf_range(-0.4, 0.4)), randf_range(1.2, 2.2))
	if special == "gonfle" and G.speciaux: G.speciaux.burst(Vector3(x, 0.0, z))
	if special == "hurleur" and voice: voice.stop()
	if doll != null and doll.crawl:
		# le rampant : sa poupée lâche tout, simplement
		doll.crawl = false; doll.awake = true; doll.life = 0.0; doll.calm = 0
		doll.impulse(push_v * 0.4)
		_doll_limits()
	elif ap != null:
		doll = Poupee.make(self, skel, push_v, push_pt, ground_fn)
		if doll != null:
			_doll_limits()
			for m in model.find_children("*", "MeshInstance3D", true, false):
				var u: float = _chain(model, m).basis.get_scale().x * SHARED[mkey].k
				m.custom_aabb = AABB(Vector3(-2.5, -1.0, -2.5) / u, Vector3(5.0, H + 2.0, 5.0) / u)

## Pas trop de corps à la fois : au-delà, les plus anciens s'endorment (plus de calcul) ou s'enfoncent plus tôt.
func _doll_limits() -> void:
	var lite: bool = int(G.settings.quality) == 0
	var max_awake := 5 if lite else 10
	var max_bodies := 18 if lite else 36
	var bodies := []
	for o in G.zombies:
		if o != self and is_instance_valid(o) and o.dead and o.doll != null and o.t < CORPSE_T: bodies.append(o)
	bodies.sort_custom(func(a, b): return a.t > b.t)          # les plus anciens d'abord
	var awake := bodies.filter(func(o): return o.doll.awake)
	for i in maxi(0, awake.size() - (max_awake - 1)):
		awake[i].doll.sleep()
	for i in maxi(0, bodies.size() - (max_bodies - 1)):
		bodies[i].t = CORPSE_T

var headless: bool:
	get: return skel.get_bone_pose_scale(bi.head).x < 0.5

## Projeté par Le Souffleur (déjà mort) : il vole en arrière, tape les murs, retombe et glisse.
func fling(fvx: float, fvy: float, fvz: float) -> void:
	if doll != null:
		doll.impulse(Vector3(fvx, fvy, fvz))
		return
	fly = {"vx": fvx, "vy": fvy, "vz": fvz, "y": 0.0, "wall": false}
	fall_dir = -1.0; fall_k = 2.0

func flying(dt: float) -> void:
	var f: Dictionary = fly
	var tx: float = x + f.vx * dt
	var tz: float = z + f.vz * dt
	var c := Grid.collide(Vector2(tx, tz), 0.3)
	x = c.x; z = c.y
	if absf(x - tx) + absf(z - tz) > 1e-4:
		var sp := sqrt(f.vx * f.vx + f.vz * f.vz)
		if not f.wall and sp > 4.0:
			f.wall = true
			G.fx.blood_burst(Vector3(x, f.y + 1.0, z), 24, 1.4)
			Sfx.play3d("thud", Vector3(x, 1.0, z), 0.0)
		f.vx *= -0.2; f.vz *= -0.2
	f.y += f.vy * dt; f.vy -= 22.0 * dt
	if f.y <= 0.0:
		f.y = 0.0
		if f.vy < -4.0:
			f.vy *= -0.25; f.vx *= 0.6; f.vz *= 0.6
			G.fx.dust(Vector3(x, 0.15, z), 6)
		else:
			f.vy = 0.0; f.vx *= exp(-6.0 * dt); f.vz *= exp(-6.0 * dt)
			if sqrt(f.vx * f.vx + f.vz * f.vz) < 0.2:
				fly = null
				G.fx.blood_pool(Vector3(x, 0, z), randf_range(1.2, 2.0))
	else:
		f.vx *= exp(-0.4 * dt); f.vz *= exp(-0.4 * dt)
	position = Vector3(x, f.y, z)

## Titubement : 0 → 1 très vite (le coup), puis retombe (il se rattrape).
func stag_lean() -> float:
	if stag_t <= 0.0: return 0.0
	var u := 1.0 - stag_t / stag_dur
	return clampf(u / 0.12, 0.0, 1.0) * pow(1.0 - u, 1.4)

## Une blessure qui reste : un trou sombre et luisant, une coulure en dessous, accrochés à l'os le plus proche
## (elle suit le corps, aussi quand il tombe en poupée).
func wound(pt: Vector3, dir: Vector3, head: bool) -> void:
	if wounds >= MAX_WOUNDS or skel == null or headless and head: return
	if int(G.settings.quality) == 0 and wounds >= 4: return
	if WOUND_MESH == null:
		WOUND_MESH = SphereMesh.new(); WOUND_MESH.radius = 0.5; WOUND_MESH.height = 1.0
		WOUND_MESH.radial_segments = 10; WOUND_MESH.rings = 5
		WOUND_MAT = StandardMaterial3D.new()
		WOUND_MAT.albedo_color = Color(0.085, 0.006, 0.004)
		WOUND_MAT.roughness = 0.3; WOUND_MAT.metallic_specular = 0.55
		WOUND_DARK = StandardMaterial3D.new()
		WOUND_DARK.albedo_color = Color(0.012, 0.0, 0.0)
		WOUND_DARK.roughness = 0.5
	# le segment d'os le plus proche du point touché (le rayon touche le cylindre, plus large que le corps) : la
	# blessure est ramenée sur la peau, à l'épaisseur de ce morceau du corps
	var sg: Transform3D = skel.global_transform
	var best := -1
	var bd := INF
	var bq := Vector3.ZERO
	var br := 0.1
	for b in _wound_bones():
		var pb := skel.get_bone_parent(b)
		var e := sg * skel.get_bone_global_pose(b).origin
		var o := sg * skel.get_bone_global_pose(pb).origin if pb >= 0 else e
		var q := Geometry3D.get_closest_point_to_segment(pt, o, e)
		var dd := q.distance_squared_to(pt)
		if dd < bd:
			bd = dd; best = pb if pb >= 0 and not skel.get_bone_name(pb).contains("root") else b
			bq = q; br = _bone_r(skel.get_bone_name(best))
	if head and bi.has("head"):
		# à la tête : sur le crâne, autour de son centre
		best = bi.head; bq = head_pos(); br = 0.095
	if best < 0: return
	var rv := pt - bq
	var nrm := -dir.normalized() if dir.length() > 1e-3 else (G.camera.global_position - pt).normalized()
	if rv.length() < 1e-3: rv = nrm
	var n := rv.normalized().lerp(nrm, 0.35).normalized()
	var spot := bq + rv.normalized() * br * scale_k * (1.4 if boss else 1.0)
	var ba := BoneAttachment3D.new()
	ba.bone_idx = best
	skel.add_child(ba)
	ba.transform = skel.get_bone_global_pose(best)
	var up := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
	var bz := n
	var bx := up.cross(bz).normalized()
	var by := bz.cross(bx)
	var r := randf_range(0.04, 0.055) * (1.3 if head else 1.0) * (1.6 if boss else 1.0)
	var root := Node3D.new()
	ba.add_child(root)
	root.global_transform = Transform3D(Basis(bx, by, bz), spot - n * r * 0.1)
	# plaie sombre et luisante, centre noir, coulure fine et plate en dessous
	var parts := [[Vector3(r, r, r * 0.16), Vector3.ZERO, WOUND_MAT], [Vector3(r, r, r * 0.16) * 0.5, Vector3(0, 0, r * 0.03), WOUND_DARK],
		[Vector3(r * 0.32, r * randf_range(1.8, 3.0), r * 0.08), Vector3(randf_range(-0.2, 0.2) * r, -r * 1.2, -r * 0.01), WOUND_MAT]]
	for pp in parts:
		var m := MeshInstance3D.new()
		m.mesh = WOUND_MESH; m.material_override = pp[2]
		m.layers = 4
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		root.add_child(m)
		m.position = pp[1]
		m.scale = pp[0]
	wounds += 1

## Os où poser une blessure (pas les doigts, les orteils ni la racine), gardés par modèle.
static var WBONES := {}
func _wound_bones() -> Array:
	if WBONES.has(mkey): return WBONES[mkey]
	var out := []
	for b in skel.get_bone_count():
		var nm := skel.get_bone_name(b)
		var skip := false
		for w in ["Index", "Middle", "Pinky", "Ring", "Thumb", "Toe", "Heel", "rootJoint"]:
			if nm.contains(w): skip = true
		if not skip: out.append(b)
	WBONES[mkey] = out
	return out

## Épaisseur (m) du corps autour de cet os : la peau est à cette distance de l'os.
func _bone_r(nm: String) -> float:
	for kv in [["Head", 0.09], ["head", 0.09], ["Neck", 0.06], ["ForeArm", 0.045], ["Hand", 0.04], ["Arm", 0.055],
			["UpLeg", 0.08], ["Leg", 0.06], ["Foot", 0.05], ["Shoulder", 0.09], ["Spine", 0.13], ["Hips", 0.13],
			["chest", 0.13], ["pelvis", 0.13]]:
		if nm.contains(kv[0]): return kv[1] * (1.3 if type == "brute" else 1.0)
	return 0.08

func remove() -> void:
	gone = true
	if ring: ring.queue_free(); ring = null
	queue_free()

# ------------------------------------------------------------------ animation (port de Puppet.update)
func _q(rx: float, ry: float, rz: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, rx) * Quaternion(Vector3.UP, ry) * Quaternion(Vector3.BACK, rz)

## Modèle 3D : l'animation qui va avec ce qu'il fait, à la vitesse de ses pas.
func _animate_model(dt: float, v: float, run: bool) -> void:
	var M: Dictionary = MODELS[mkey]
	if dead_t < 0.0:
		rotation.y = yaw
	p_flinch = maxf(0.0, p_flinch - dt * 5.0)
	var want: String = M.idle
	var spd := 1.0
	if dead_t >= 0.0:
		dead_t += dt
		if M.death != "":
			want = M.death; spd = M.death_speed
		else:
			# pas d'animation de mort : il bascule d'un bloc, les jambes lâchent
			want = M.idle; spd = 0.25
			var f := clampf(dead_t * fall_k / 0.75, 0.0, 1.0)
			tilt.rotation.x = fall_dir * f * f * 1.52
			tilt.position.y = -0.12 * f
	elif atk_t >= 0.0:
		want = M.attack; spd = M.atk_speed
		if boss and state == "slam" and slam_t < SLAM_WIND: spd *= 0.3     # annonce du coup au sol : au ralenti
		if state == "cri": spd *= 0.32                                         # le hurleur : bras levés, il hurle
	elif not rising and v > 0.12:
		if (run or v > 1.7 * scale_k) and M.run != "":
			want = M.run; spd = clampf(v / (M.run_v * scale_k), 0.7, 2.3)
		else:
			want = M.walk; spd = clampf(v / (M.walk_v * scale_k), 0.6, 2.2)
	if want != cur_anim:
		var to_hit: bool = want == M.attack or want == M.death
		ap.play(want, 0.1 if to_hit else 0.3)
		if want == M.attack:
			ap.seek(M.atk_from, false)
		elif want == M.death:
			ap.seek(M.death_from, false)
		cur_anim = want
	ap.speed_scale = spd
	# touché : il part en arrière d'un bloc ; il titube : buste rejeté en arrière puis il se rattrape ; il boite
	if dead_t < 0.0:
		var sg := stag_lean()
		tilt.rotation.x = -p_flinch * 0.16 - sg * 0.3
		tilt.rotation.z = hit_side * p_flinch * 0.12 + stag_side * sg * 0.16 * sin(stag_t * 14.0) + (0.07 if lame else 0.0)
		if stag_t > 0.0: spd *= 0.45
	# BASSE : les zombies loin de toi bougent un peu moins souvent (le processeur respire)
	anim_acc += dt
	if int(G.settings.quality) == 0 and anim_acc < 0.05 and dead_t < 0.0:
		var c: Vector3 = G.camera.global_position
		if (x - c.x) * (x - c.x) + (z - c.z) * (z - c.z) > 14.0 * 14.0:
			return
	ap.advance(anim_acc)
	anim_acc = 0.0

func animate(dt: float, v: float, run: bool) -> void:
	if doll != null and doll.crawl:
		rotation.y = 0.0               # la poupée travaille dans le monde : le nœud ne tourne pas
		doll.tick(dt)
		return
	if ap != null:
		_animate_model(dt, v, run)
		return
	if dead_t < 0.0:
		rotation.y = yaw
	var stride := 1.25 if run else 0.62
	ph += dt * (v / stride) * PI * 0.95 + dt * 0.4
	var sn := sin(ph)
	var amp := clampf(v / (3.2 if run else 1.1), 0.0, 1.5 if run else 1.15)
	arms_t -= dt
	if arms_t <= 0.0:
		arms_want = 0.0 if arms_want > 0.0 else (1.0 if randf() < 0.55 else 0.0)
		arms_t = randf_range(1.2, 3.0) if arms_want > 0.0 else randf_range(2.0, 6.0)
	arms += ((0.0 if run else arms_want) - arms) * minf(1.0, dt * 3.5)
	p_flinch = maxf(0.0, p_flinch - dt * 5.0)
	var R := {}       # [position, rx, ry, rz] par os
	for n in G.D.ZBONES:
		R[n] = [rest[n], 0.0, 0.0, 0.0]
	var pel: Vector3 = rest.pelvis
	pel.y += absf(sn) * 0.035 * amp - 0.02 * amp
	R.pelvis = [pel, 0.0, 0.0, sn * 0.06 * amp + limp * 0.12]
	var ch := [lean + (0.18 if run else 0.0), sn * 0.12 * amp, -sn * 0.07 * amp - limp * 0.1]
	var hd := [0.1 + sin(ph * 0.7) * 0.06, 0.0, tilt_head + sin(ph * 0.5 + 1.0) * 0.1]
	var hs := 0.42 * amp
	R.hipL = [rest.hipL, -sn * hs, 0.0, 0.03 + sn * 0.04 * amp]
	R.hipR = [rest.hipR, sn * hs, 0.0, -0.03 + sn * 0.04 * amp]
	R.knL = [rest.knL, maxf(0.0, sin(ph + 0.7)) * 0.85 * amp, 0.0, 0.0]
	R.knR = [rest.knR, maxf(0.0, -sin(ph + 0.7)) * 0.85 * amp, 0.0, 0.0]
	var up := arms
	var hi := up if rising else 0.0
	var fw := 0.0 if rising else maxf(reach * 0.8, up)
	var shL: Array; var shR: Array; var elL: Array; var elR: Array
	if run:
		shL = [sn * 0.9 - 0.25, 0.0, 0.32]; shR = [-sn * 0.9 - 0.25, 0.0, -0.32]
		elL = [-1.1, 0.0, 0.2]; elR = [-1.1, 0.0, -0.2]
	else:
		var sw := 0.12 * amp * (1.0 - fw * 0.7)
		var wob := sin(ph * 0.5) * 0.06
		shL = [sn * sw - fw * (1.32 + sin(ph * 0.9) * 0.1), 0.0, lerpf(0.07 + fw * 0.06, 2.15, hi) + wob]
		shR = [-sn * sw - fw * (1.26 + sin(ph * 0.9 + 1.3) * 0.1), 0.0, -lerpf(0.07 + fw * 0.06, 2.05, hi) - wob]
		elL = [-0.18 - fw * (0.22 + sin(ph * 1.3) * 0.12), 0.0, lerpf(0.05, 0.75 + sin(ph * 1.3) * 0.2, hi)]
		elR = [-0.18 - fw * (0.22 + sin(ph * 1.3 + 1.0) * 0.12), 0.0, -lerpf(0.05, 0.7 + sin(ph * 1.3 + 1.0) * 0.2, hi)]
	# respiration et balancement, même à l'arrêt
	ch[0] += sin(ph * 0.35 + 1.0) * 0.025; ch[2] += sin(ph * 0.23) * 0.03
	# attaque : les bras montent devant lui, puis s'abattent (coup au milieu du geste)
	if atk_t >= 0.0:
		var tt := atk_t / atk_dur
		var raise := G.smooth(tt / 0.42) if tt < 0.42 else 1.0 - G.smooth(clampf((tt - 0.42) / 0.2, 0.0, 1.0)) * 1.12
		var k := minf(1.0, minf(tt, 1.0 - tt) * 8.0)
		shL[0] = lerpf(shL[0], -0.75 - raise * 1.85, k); shR[0] = lerpf(shR[0], -0.7 - raise * 1.85, k)
		shL[2] = lerpf(shL[2], 0.25 + raise * 0.3, k); shR[2] = lerpf(shR[2], -0.25 - raise * 0.3, k)
		elL[0] = lerpf(elL[0], -0.55 + raise * 0.3, k); elR[0] = lerpf(elR[0], -0.55 + raise * 0.3, k)
		ch[0] += (0.4 if tt > 0.42 else -0.15) * k; hd[0] += (0.3 if tt > 0.42 else -0.25) * k
		pel.z += (0.08 if tt > 0.42 else -0.03) * k
		R.pelvis[0] = pel
	# touché : le buste et la tête partent en arrière
	if p_flinch > 0.0:
		ch[0] -= p_flinch * 0.5; hd[0] -= p_flinch * 0.6; ch[2] += hit_side * p_flinch * 0.35
	var sg := stag_lean()
	if sg > 0.0:
		ch[0] -= sg * 0.7; hd[0] -= sg * 0.5; ch[2] += stag_side * sg * 0.3
		shL[2] += sg * 0.8; shR[2] -= sg * 0.8
	# mort : il tombe (en arrière le plus souvent), les membres lâchent
	if dead_t >= 0.0:
		dead_t += dt
		var f := clampf(dead_t * fall_k / 0.75, 0.0, 1.0)
		var fall := f * f
		tilt.rotation.x = fall_dir * fall * 1.52
		tilt.position.y = sin(fall * PI) * 0.05
		R.knL[1] = 0.9 * f; R.knR[1] = 0.6 * f; R.hipL[1] = -0.5 * f
		shL = [0.0, 0.0, lerpf(shL[2], 1.9, f)]; shR = [0.0, 0.0, lerpf(shR[2], -1.5, f)]
		ch = [0.0, 0.0, limp * f]; hd = [-0.3 * f, 0.0, tilt_head + 0.4 * f]
		if dead_t > 0.75 and dead_t < 0.95:
			tilt.position.y = sin((dead_t - 0.75) / 0.2 * PI) * 0.04
	R.chest = [rest.chest, ch[0], ch[1], ch[2]]
	R.head = [rest.head, hd[0], hd[1], hd[2]]
	R.shL = [rest.shL, shL[0], shL[1], shL[2]]; R.shR = [rest.shR, shR[0], shR[1], shR[2]]
	R.elL = [rest.elL, elL[0], elL[1], elL[2]]; R.elR = [rest.elR, elR[0], elR[1], elR[2]]
	for n in R:
		var e: Array = R[n]
		var b: int = bi[n]
		skel.set_bone_pose_position(b, e[0])
		skel.set_bone_pose_rotation(b, _q(e[1], e[2], e[3]))

# ------------------------------------------------------------------ le Colosse : il frappe le sol
## Toutes les 6 à 9 s, s'il est à moins de 9 m : il s'arrête, lève les bras et frappe le sol. L'onde de choc blesse
## et repousse le joueur jusqu'à SLAM_R mètres (plus fort de près) ; poussière en anneau, le sol tremble.
func _boss_tick(dt: float, d: float, dx: float, dz: float) -> void:
	stun_imm = maxf(0.0, stun_imm - dt)
	# phase enragée : à mi-vie il rugit, appelle des renforts, va plus vite et frappe plus souvent
	if not rage and hp < max_hp * 0.5:
		rage = true
		speed *= 1.35
		slam_cd = minf(slam_cd, 1.5)
		Sfx.play3d("thud", Vector3(x, 1.0, z), 6.0)
		Sfx.play3d_on(voice, "zatk")
		G.player.shake = maxf(G.player.shake, 0.5)
		G.player.rumble(0.8, 0.7, 0.9)
		if G.campagne and G.campagne.has_method("boss_rage"): G.campagne.boss_rage(self)
	if state == "slam":
		slam_t += dt
		# l'annonce : le geste avance au ralenti, puis le coup part à pleine vitesse
		slam_a += dt * (0.3 if slam_t < SLAM_WIND else 1.0)
		atk_t = slam_a; atk_dur = atk_len * 1.3
		if not slam_done: _ring_tick(clampf(slam_t / SLAM_WIND, 0.0, 1.0))
		if stun > 0.0 and not slam_done:
			state = "chase"; atk_t = -1.0; slam_cd = randf_range(2.5, 4.0); _ring_off()   # étourdi : coup annulé
			return
		if not slam_done and slam_a >= atk_at * 1.15:
			slam_done = true
			_ring_off()
			_slam(d, dx, dz)
		if slam_a >= atk_len * 1.3:
			state = "chase"; atk_t = -1.0
			slam_cd = randf_range(4.0, 6.0) if rage else randf_range(6.0, 9.0)
		return
	slam_cd -= dt
	if stun <= 0.0 and state == "chase" and slam_cd <= 0.0 and d < 9.0 and d > 2.2:
		state = "slam"; slam_t = 0.0; slam_a = 0.0; slam_done = false
		atk_t = 0.0; atk_dur = atk_len * 1.3
		Sfx.play3d_on(voice, "zatk")
		Sfx.play3d("thud", Vector3(x, 0.3, z), -6.0)
		G.player.rumble(0.25, 0.15, SLAM_WIND)

## Cercle rouge au sol pendant l'annonce : le bord marque la portée, un anneau se resserre jusqu'au coup.
const RING_SH := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float prog = 0.0;
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float edge = smoothstep(0.035, 0.0, abs(r - 0.97));
	float wave = smoothstep(0.05, 0.0, abs(r - (1.0 - prog))) * 0.8;
	float fill = (1.0 - smoothstep(0.9, 1.0, r)) * (0.10 + 0.22 * prog);
	float a = (edge * (0.6 + 0.4 * prog) + wave + fill) * step(r, 1.02);
	ALBEDO = vec3(1.0, 0.12, 0.05) * a;
}"""
static var ring_mat: ShaderMaterial

func _ring_tick(k: float) -> void:
	if ring == null:
		if ring_mat == null:
			var sh := Shader.new(); sh.code = RING_SH
			ring_mat = ShaderMaterial.new(); ring_mat.shader = sh
		ring = MeshInstance3D.new()
		var q := PlaneMesh.new(); q.size = Vector2(SLAM_R * 2.0, SLAM_R * 2.0)
		ring.mesh = q
		ring.material_override = ring_mat.duplicate()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(ring)
	ring.visible = true
	ring.position = Vector3(x, (ground_fn.call(x, z) if ground_fn.is_valid() else 0.0) + 0.06, z)
	ring.material_override.set_shader_parameter("prog", k)

func _ring_off() -> void:
	if ring: ring.visible = false

func _slam(d: float, dx: float, dz: float) -> void:
	var pos := Vector3(x, 0.1, z)
	Sfx.play3d("thud", pos, 9.0)
	Sfx.play3d("gate", pos, -8.0)
	for k in 16:
		var a := k / 16.0 * TAU
		G.fx.dust(Vector3(x + sin(a) * 2.2, 0.15, z + cos(a) * 2.2), 5)
	var P = G.player
	var k2 := clampf(1.0 - d / SLAM_R, 0.0, 1.0)
	P.shake = maxf(P.shake, 0.25 + 0.6 * k2)
	P.rumble(0.6 + 0.4 * k2, 0.4 + 0.6 * k2, 0.5)
	if k2 > 0.0:
		P.slam_hit(G.md().damage * 1.7 * (0.35 + 0.65 * k2), self, dx / d * (3.0 + 7.0 * k2), dz / d * (3.0 + 7.0 * k2))

# ------------------------------------------------------------------ le rayon (o, d) touche-t-il ce zombie ?
## Tête = sphère sur l'os de la tête, corps = cylindre. Renvoie {t, head} ou null.
func ray_hit(o: Vector3, d: Vector3) -> Variant:
	if doll != null and doll.crawl:
		# le rampant : des boules le long du corps couché (tête, buste, ventre, bassin)
		var best := INF
		var hd := false
		for i in [Poupee.HED, Poupee.CHS, Poupee.SPN, Poupee.HIP]:
			var hv: Vector3 = o - doll.pos[i]
			var rr := 0.16 if i == Poupee.HED else 0.21
			var bb := hv.dot(d)
			var disc := bb * bb - (hv.dot(hv) - rr * rr)
			if disc < 0.0: continue
			var tt := -bb - sqrt(disc)
			if tt > 0.0 and tt < best: best = tt; hd = i == Poupee.HED
		return null if best == INF else {"t": best, "head": hd}
	var tb := INF
	var px := o.x - x
	var pz := o.z - z
	var a := d.x * d.x + d.z * d.z
	var r := body_r * (1.15 if boss else 1.0)
	if a > 1e-9:
		var b := 2.0 * (px * d.x + pz * d.z)
		var c := px * px + pz * pz - r * r
		var disc := b * b - 4.0 * a * c
		if disc >= 0.0:
			var s := sqrt(disc)
			for tt in [(-b - s) / (2.0 * a), (-b + s) / (2.0 * a)]:
				if tt > 0.0:
					var y: float = o.y + d.y * tt - position.y
					if y > 0.0 and y < body_h:
						tb = tt
						break
	var th := INF
	if not headless:
		var h := head_pos()
		var hv := o - h
		var rr := (0.24 if type == "brute" else 0.19) * (scale_k if boss else 1.0)
		var b2 := hv.dot(d)
		var c2 := hv.dot(hv) - rr * rr
		var disc2 := b2 * b2 - c2
		if disc2 >= 0.0:
			var tt2 := -b2 - sqrt(disc2)
			if tt2 > 0.0: th = tt2
	if th == INF and tb == INF:
		return null
	return {"t": th, "head": true} if th <= tb else {"t": tb, "head": false}


# ------------------------------------------------------------------ zombies spéciaux (étape 11, speciaux.gd)
func _special_setup() -> void:
	var rm: Material = G.speciaux.rim(special) if G.speciaux else null
	if model:
		for m in model.find_children("*", "MeshInstance3D", true, false):
			if rm: m.material_overlay = rm
			if special == "rampant":
				var u: float = _chain(model, m).basis.get_scale().x * SHARED[mkey].k
				m.custom_aabb = AABB(Vector3(-2.5, -1.0, -2.5) / u, Vector3(5.0, H + 2.0, 5.0) / u)
	match special:
		"gonfle":
			if model: model.scale *= Vector3(1.38, 1.02, 1.38)
			body_r *= 1.35
			dmg_k *= 1.2
			voice.pitch_scale = 0.8
		"hurleur":
			if model: model.scale *= Vector3(0.92, 1.07, 0.92)
			H *= 1.07; body_h *= 1.07
			cri_cd = randf_range(1.0, 3.0)
		"rampant":
			body_h = 0.55
			dmg_k *= 0.7
			voice.unit_size = 2.0
			crawl_wait = ap != null

## Renvoie true quand le spécial a tout fait cette image (le hurleur qui hurle).
func _special_tick(dt: float, d: float, playing: bool) -> bool:
	match special:
		"rampant":
			if crawl_wait:
				crawl_wait = false
				ap.advance(0.0)
				doll = Poupee.make(self, skel, Vector3.ZERO, Vector3.ZERO, ground_fn)
				if doll == null:
					special = ""
				else:
					ap.active = false
					doll.start_crawl()
		"gonfle":
			# au contact, il éclate tout seul
			if playing and d < 1.7 and stun <= 0.0:
				hp = 0.0
				die(false)
				return true
		"hurleur":
			cri_cd -= dt
			var P = G.player
			if state == "cri":
				cri_t += dt
				vx = 0.0; vz = 0.0
				yaw += wrapf(atan2(P.x - x, P.z - z) - yaw, -PI, PI) * minf(1.0, dt * 6.0)
				atk_t = cri_t * 0.5; atk_dur = 2.0
				if hp < cri_hp - max_hp * 0.3 or stun > 0.0 or not playing:
					# blessé assez fort : le cri s'étrangle
					state = "chase"; atk_t = -1.0; cri_cd = 6.0
					voice.stop()
					Sfx.play3d("zdie", Vector3(x, 1.5, z), -8.0)
					return true
				if cri_t >= 2.2:
					state = "chase"; atk_t = -1.0; cri_cd = randf_range(14.0, 18.0)
					G.speciaux.scream_done(self)
				position = Vector3(x, 0, z)
				animate(dt, 0.0, false)
				return true
			if playing and cri_cd <= 0.0 and state == "chase" and d < 14.0 and d > 3.0 and \
					Grid.line_of_sight(head_pos(), G.camera.global_position):
				state = "cri"; cri_t = 0.0; cri_hp = hp
				Sfx.play3d_on(voice, "hurleur_cri")
				voice.volume_db += 6.0
				return true
	return false
