extends Node3D
## Zombies spéciaux (étape 11, tous originaux) : chacun change la façon de jouer.
##   hurleur : maigre et pâle (contour blanc). Quand il voit le joueur à moins de 14 m, il s'arrête et hurle 2,2 s :
##             au bout du cri, des coureurs arrivent (3, 5 en Compliqué) et la menace monte. Le blesser assez fort
##             pendant le cri l'interrompt. Arme utile : n'importe quelle arme précise, vite.
##   gonfle  : énorme et lent (contour vert qui pulse). Il éclate quand il meurt ou quand il arrive au contact : un
##             nuage toxique de 3,2 m pendant 6 s, qui ronge aussi les autres zombies. À tuer de loin (arbalète,
##             lance-scie, fusils).
##   rampant : il rampe au sol (poupée de poupee.gd pilotée), silencieux, petit et difficile à toucher : il sort des
##             recoins et attrape les jambes.
## Ils apparaissent avec la menace (dès 2), en petit nombre : `roll()` est appelé par director.gd à chaque arrivée.

const LIMIT := {"hurleur": 1, "gonfle": 2, "rampant": 3}
const CHANCE := {"hurleur": 0.05, "gonfle": 0.06, "rampant": 0.07}
const MODEL := {"hurleur": "femme", "gonfle": "ouvrier", "rampant": "civil"}
const RIM := {"hurleur": [Color(0.85, 0.92, 1.0), 0.55, 0.15], "gonfle": [Color(0.45, 1.0, 0.25), 0.9, 0.45]}
const CLOUD_R := 3.2
const CLOUD_T := 6.0

var clouds: Array = []              # {p: Vector3, t, light, puff}
var rims := {}
var hurleur_cd := 0.0               # pas deux hurleurs coup sur coup
var forced := ""                    # essais : le prochain zombie sera celui-là

const RIM_SH := """shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform vec3 col : source_color = vec3(1.0);
uniform float k = 0.6;
uniform float pulse = 0.0;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	float p = 1.0 + pulse * sin(TIME * 3.3);
	ALBEDO = col * f * k * p;
}"""

func reset() -> void:
	for c in clouds:
		if is_instance_valid(c.light): c.light.queue_free()
	clouds.clear()
	hurleur_cd = 40.0

## Contour lumineux partagé (une passe en plus, seulement sur ces quelques zombies).
func rim(kind: String) -> Material:
	if not RIM.has(kind): return null
	if not rims.has(kind):
		var sh := Shader.new(); sh.code = RIM_SH
		var m := ShaderMaterial.new(); m.shader = sh
		m.set_shader_parameter("col", RIM[kind][0])
		m.set_shader_parameter("k", RIM[kind][1])
		m.set_shader_parameter("pulse", RIM[kind][2])
		rims[kind] = m
	return rims[kind]

func count(kind: String) -> int:
	var n := 0
	for zb in G.zombies:
		if not zb.dead and zb.special == kind: n += 1
	return n

## À chaque arrivée : peut-être un spécial (modifie stats).
func roll(stats: Dictionary, level: float) -> void:
	var kind := forced
	forced = ""
	if kind == "":
		if level < 2.0: return
		var u := randf()
		for k in ["hurleur", "gonfle", "rampant"]:
			var ch: float = CHANCE[k] * clampf(level / 4.0, 0.5, 1.5)
			if u < ch:
				if count(k) < LIMIT[k] and not (k == "hurleur" and hurleur_cd > 0.0): kind = k
				break
			u -= ch
	if kind == "": return
	stats.special = kind
	stats.type = MODEL[kind]
	match kind:
		"hurleur":
			stats.kind = "jog"; stats.hp = stats.hp * 0.8
			hurleur_cd = 45.0
		"gonfle":
			stats.kind = "walk"; stats.hp = stats.hp * 1.7; stats.speed = stats.speed * 0.8
		"rampant":
			stats.kind = "walk"; stats.hp = stats.hp * 0.6; stats.speed = randf_range(0.9, 1.25)

## Le hurleur a fini son cri : des coureurs arrivent, la menace monte.
func scream_done(zb) -> void:
	var n := 3 if G.diff == "normal" else 5
	var m := G.md()
	for i in n:
		var s = G.director.pick_spawn(G.player.x, G.player.z)
		if s == null: break
		var st: Dictionary = G.director.zombie_stats(G.director.curves(maxf(G.director.level, 3.0), m), m)
		st.kind = "run"
		G.director.spawn(s.x + 0.5 + randf_range(-0.2, 0.2), s.z + 0.5 + randf_range(-0.2, 0.2), st)
	G.director.spike_v = minf(G.director.T.spikeMax, G.director.spike_v + 0.8)
	G.player.shake = maxf(G.player.shake, 0.06)

## Le gonflé éclate : souffle, puis nuage toxique.
func burst(p: Vector3) -> void:
	Sfx.play3d("gonfle_boom", p + Vector3(0, 1.0, 0), 4.0)
	var P = G.player
	var d := Vector2(P.x - p.x, P.z - p.z).length()
	if d < 2.6:
		P.env_hurt(22.0 * (1.0 - d / 2.6) + 6.0, p)
		P.shake = maxf(P.shake, 0.25)
	for k in 40:
		var a := randf() * TAU
		G.fx.smoke(p + Vector3(0, 1.0, 0), Vector3(cos(a) * randf_range(1.0, 4.0), randf_range(0.2, 1.6), sin(a) * randf_range(1.0, 4.0)),
			randf_range(1.2, 2.4), 0.5, 1.6, Color(0.42, 0.62, 0.16, 0.55), -0.05, 2.0)
	var L := OmniLight3D.new()
	L.light_color = Color(0.5, 1.0, 0.2)
	L.light_energy = 1.6
	L.omni_range = 5.0
	L.shadow_enabled = false
	add_child(L)
	L.global_position = p + Vector3(0, 1.0, 0)
	clouds.append({"p": p, "t": 0.0, "light": L, "puff": 0.0})

func tick(dt: float) -> void:
	hurleur_cd = maxf(0.0, hurleur_cd - dt)
	var P = G.player
	for i in range(clouds.size() - 1, -1, -1):
		var c: Dictionary = clouds[i]
		c.t += dt
		var k: float = 1.0 - clampf((c.t - CLOUD_T + 1.5) / 1.5, 0.0, 1.0)
		c.light.light_energy = 1.6 * k * (0.85 + 0.15 * sin(c.t * 5.0))
		# le nuage se renouvelle (bouffées lentes)
		c.puff -= dt
		if c.puff <= 0.0 and k > 0.2:
			c.puff = 0.12 if int(G.settings.quality) > 0 else 0.25
			var a := randf() * TAU
			var r := randf() * CLOUD_R * 0.8
			G.fx.smoke(c.p + Vector3(cos(a) * r, 0.3, sin(a) * r), Vector3(randf_range(-0.2, 0.2), 0.25, randf_range(-0.2, 0.2)),
				2.2, 0.9, 1.9, Color(0.4, 0.6, 0.15, 0.4), -0.02, 0.5)
		# il ronge : le joueur et les zombies dedans
		if k > 0.3:
			var dp := Vector2(P.x - c.p.x, P.z - c.p.z).length()
			if dp < CLOUD_R:
				c.hurt = c.get("hurt", 0.0) - dt
				P.env_hurt(7.0 * dt, c.p, c.hurt <= 0.0)
				if c.hurt <= 0.0: c.hurt = 0.8
			for zb in G.zombies:
				if zb.dead or not zb.active: continue
				if Vector2(zb.x - c.p.x, zb.z - c.p.z).length() < CLOUD_R:
					G.bricole._dot(zb, 30.0 * dt, "acid")
		if c.t > CLOUD_T:
			c.light.queue_free()
			clouds.remove_at(i)
