class_name Esprits
extends Node3D
## La planche du grenier (G.esprits) : une quête à part, qui ne change rien à l'histoire. On pose la main, les esprits
## montent par vagues ; le dernier est Raymond « La Foudre », mort sur sa douzième boule en 1987. Vaincu, il laisse
## s'ouvrir le placard de Gégé, l'homme d'entretien, et ce qu'il y a dedans : l'Aspire Z.

const C := Bowling.PLANCHE
const VAGUES := [5, 7, 9]
const Y := Bowling.A + 0.752
const LP := Vector2(0.66, 0.44)          # la planche, en mètres
const MOT := "BOUH"
const GOUTTE := 0.0                       # la pointe du modèle vers le haut de la planche

var etape := 0                          # 0 endormie, 1 à 3 les vagues, 4 Raymond, 5 fini
var chef = null
var fini := false                       # il a été vaincu : le placard est ouvert
var seance := false                     # c'est ce PC qui mène la séance
var _reste := 0
var _t := 0.0
var _entre := 0.0
var _goutte: Node3D
var _but := Vector2.ZERO
var _mot := ""
var _mot_t := 0.0
var _porte: Array = []
var _k_porte := 0.0
var _vitrine: Node3D
var _boules: Array = []                 # {n, v, t}
var _fond: AudioStreamPlayer
var _bleu := 0.0
var _dit := {}
var _absent := 0.0
var _lum: OmniLight3D

func build() -> void:
	var m := StandardMaterial3D.new(); m.albedo_texture = load("res://assets/bowling/tex/ouija.jpg"); m.roughness = 0.42
	var bois := StandardMaterial3D.new(); bois.albedo_color = Color(0.20, 0.11, 0.06); bois.roughness = 0.5
	var b := MeshInstance3D.new(); b.mesh = Bloc.box(Vector3(LP.x + 0.02, 0.018, LP.y + 0.02), 0.006); b.material_override = bois
	b.position = Vector3(C.x, Y + 0.006, C.y); add_child(b)
	var q := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = LP; q.mesh = pm; q.material_override = m
	q.position = Vector3(C.x, Y + 0.0165, C.y); add_child(q)
	_goutte = Node3D.new(); _goutte.position = Vector3(C.x, Y + 0.03, C.y); add_child(_goutte)
	var lai := StandardMaterial3D.new(); lai.albedo_color = Color(0.85, 0.62, 0.28); lai.metallic = 0.9; lai.roughness = 0.3
	if Cat.has("objet/goutte"): var go := Cat.inst("objet/goutte"); go.position.y = -0.012; go.rotation.y = GOUTTE; _goutte.add_child(go)
	else: _goutte_code(bois, lai)
	# le placard : deux portes, l'engin sur son étagère
	var pl := Vector3(Bowling.PLACARD.x, Bowling.A, Bowling.PLACARD.y)
	for s in [-1.0, 1.0]:
		var g := Node3D.new(); g.position = pl + Vector3(s * 0.66, 0.12, 0.38); add_child(g)
		var d := MeshInstance3D.new(); d.mesh = Bloc.box(Vector3(0.64, 1.94, 0.035), 0.006); d.material_override = bois; d.position = Vector3(-s * 0.33, 0.98, 0); g.add_child(d)
		var h := MeshInstance3D.new(); h.mesh = Bloc.box(Vector3(0.02, 0.16, 0.03), 0.006); h.material_override = lai; h.position = Vector3(-s * 0.60, 0.95, 0.03); g.add_child(h)
		_porte.append(g)
	var et := MeshInstance3D.new(); et.mesh = Bloc.box(Vector3(1.26, 0.03, 0.7), 0.004); et.material_override = bois; et.position = pl + Vector3(0, 0.75, 0.0); add_child(et)
	_vitrine = G.melee.modele("aspire")
	if _vitrine: _vitrine.transform = Transform3D(Basis(Vector3(0, 0, 1), -PI / 2.0) * Basis(Vector3.UP, 0.0), pl + Vector3(-0.32, 1.13, 0.12)); add_child(_vitrine)
	_lum = OmniLight3D.new(); _lum.light_color = Color(1.0, 0.8, 0.5); _lum.omni_range = 2.6; _lum.position = pl + Vector3(0, 1.85, 0.2); _lum.light_energy = 0.0; add_child(_lum)
	_fond = AudioStreamPlayer.new(); _fond.bus = "SFX"; _fond.volume_db = -60.0; add_child(_fond)
	var st = Sfx.pick("esprit_fond")
	if st is AudioStreamOggVorbis: st.loop = true
	_fond.stream = st

func _goutte_code(bois: StandardMaterial3D, lai: StandardMaterial3D) -> void:
	var gm := MeshInstance3D.new(); gm.mesh = _forme_goutte(); gm.material_override = bois.duplicate(); gm.material_override.albedo_color = Color(0.30, 0.15, 0.07); gm.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED; _goutte.add_child(gm)
	var an := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.021; tm.outer_radius = 0.028; an.mesh = tm; an.position.y = 0.005
	an.material_override = lai; _goutte.add_child(an)
	for a in [Vector3(0.045, -0.006, 0.05), Vector3(-0.045, -0.006, 0.05), Vector3(0, -0.006, -0.07)]:
		var p := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.006; sp.height = 0.012; p.mesh = sp; p.material_override = lai; p.position = a; _goutte.add_child(p)

func _forme_goutte() -> Mesh:
	var pts := PackedVector2Array()
	for k in 40:
		var a := TAU * k / 40.0
		var r := 0.062 + 0.034 * pow(maxf(0.0, -cos(a)), 3.0)          # la pointe vers le haut de la planche
		pts.append(Vector2(sin(a) * r, cos(a) * r))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 40:
		var a := pts[k]; var b := pts[(k + 1) % 40]
		for l in [[b, 1.0], [a, 1.0], [a * 0.32, 1.0], [b * 0.32, 1.0], [b, 1.0], [a * 0.32, 1.0]]:
			st.set_normal(Vector3.UP); st.add_vertex(Vector3(l[0].x, 0.005, l[0].y))
		var n := Vector3(a.x + b.x, 0, a.y + b.y).normalized()
		for l in [[a, 0.005], [a, -0.002], [b, 0.005], [b, 0.005], [a, -0.002], [b, -0.002]]:
			st.set_normal(n); st.add_vertex(Vector3(l[0].x, l[1], l[0].y))
	return st.commit()

## Où est cette lettre sur la planche (repère de la planche, en mètres) ? Le dessin vient de tools/bowling_tex.py.
static func lettre(l: String) -> Vector2:
	var i := "ABCDEFGHIJKLM".find(l); var p := Vector2(768, 560)
	if i >= 0:
		var a := -0.55 + 1.10 * i / 12.0; p = Vector2(768 + 1050 * sin(a), 1370 - 1050 * cos(a))
	else:
		i = "NOPQRSTUVWXYZ".find(l)
		if i >= 0: var b := -0.60 + 1.20 * i / 12.0; p = Vector2(768 + 880 * sin(b), 1370 - 880 * cos(b))
	return Vector2((p.x / 1536.0 - 0.5) * LP.x, (p.y / 1024.0 - 0.5) * LP.y)

## Les bougies virent au bleu (cinématique).
func eteindre() -> void:
	for l in G.bowling.bougies: l.light_color = Color(0.35, 0.7, 1.0)
	_bleu = 1.0

func ecrire(mot: String) -> void: _mot = mot; _mot_t = 0.7

## La goutte vit même pendant la cinématique.
func _process(dt: float) -> void:
	if _goutte == null or G.player == null or not Bowling.dans(G.player.x, G.player.z): return
	if _mot != "":
		_mot_t -= dt
		if _mot_t <= 0.0:
			_but = lettre(_mot[0]) + Vector2(0, 0.0); _mot = _mot.substr(1); _mot_t = 1.05
			Sfx.play3d("ouija_glisse", _goutte.global_position, 4.0, randf_range(0.9, 1.1))
	elif etape > 0 and etape < 5: _but = Vector2(sin(_t * 0.9) * 0.2, cos(_t * 1.3) * 0.1)
	elif etape == 0 and not G.cine.actif: _but = Vector2(0, 0.07)
	var p := Vector2(_goutte.position.x - C.x, _goutte.position.z - C.y)
	p = p.lerp(_but, 1.0 - exp(-5.0 * dt))
	_goutte.position.x = C.x + p.x; _goutte.position.z = C.y + p.y
	_goutte.rotation.y = lerp_angle(_goutte.rotation.y, -(p.x) * 1.5, minf(1.0, dt * 4.0))

func interact() -> Variant:
	var P = G.player
	if not Bowling.grenier(P.x, P.z) or P.y < Bowling.A - 0.8: return null
	var k: String = G.shop.key()
	var p := Vector2(P.x, P.z)
	if fini and not "aspire" in G.melee.possede and p.distance_to(Bowling.PLACARD + Vector2(0, 0.6)) < 1.4:
		return {"text": func(): return k + "  Prendre · Aspire Z", "use": _prendre}
	if etape == 0 and p.distance_to(C) < 1.5:
		return {"text": func(): return k + ("  Rappeler les esprits" if fini else "  Poser la main sur la planche"), "use": commencer}
	return null

func _prendre() -> void:
	Sfx.play("pickup", -6.0)
	if G.cine and not "aspire" in G.cine.vues and G.mode == "play": G.cine.jouer("aspire", G.melee.donner.bind("aspire"))
	else: G.melee.donner("aspire")

func commencer() -> void:
	if etape > 0 and etape < 5: return
	if G.cine and not "ouija" in G.cine.vues and not G.reseau.ami_la(): G.cine.jouer("ouija", _lancer)
	else: ecrire(MOT); _lancer()

func _lancer() -> void:
	seance = true; _absent = 0.0
	_etape(1); G.reseau.bowling("seance", 1)
	_entre = 3.0; _reste = 0

func _etape(n: int) -> void:
	etape = n; _t = 0.0
	match n:
		1: G.say("ILS ARRIVENT  ·  ÉCLAIRE-LES : LA LAMPE LES REND SOLIDES", Color("#8fdcff")); Sfx.play("esprit_seance", 0.0); if G.voix: G.voix.dire("esprit_debut")
		2, 3: G.say("ENCORE", Color("#8fdcff")); Sfx.play("esprit_seance", -4.0, 1.1); if G.voix: G.voix.dire("esprit_encore")
		4: G.say("RAYMOND « LA FOUDRE »", Color("#7dff9a")); Sfx.play("esprit_seance", 2.0, 0.7); if G.voix: G.voix.compagnon("Raymond", "raymond_vient")
		5:
			etape = 0; seance = false
			if not fini:
				fini = true; Sfx.play3d("esprit_porte", Vector3(Bowling.PLACARD.x, Bowling.A + 1.0, Bowling.PLACARD.y), 3.0)
				G.say("LE PLACARD DE GÉGÉ S'EST OUVERT", Color("#ffd84a"))
			if G.voix: G.voix.compagnon("Raymond", "raymond_fin")
		0: seance = false

## Naissances : en cercle autour de la planche, en partant des murs.
func appeler(p: Vector2, sorte := "ame", pv := 0.0) -> Zombie:
	var ray := sorte == "raymond"
	var n: int = 1 if G.diff == "easy" else (3 if G.diff == "hard" else 2)
	var h: float = pv if pv > 0.0 else ([2200.0, 3200.0, 4200.0][n - 1] if ray else [170.0, 230.0, 300.0][n - 1])
	var zb: Zombie = G.director.spawn(p.x, p.y, {"type": "civil", "special": "esprit", "mkey": "raymond" if ray else "esprit", "hp": h, "kind": "walk", "speed": 2.4 if ray else randf_range(2.2, 3.1), "level": 1.0})
	return zb

func _place() -> Vector2:
	var P = G.player
	for k in 12:
		var q := Vector2(randf_range(156.6, 163.2), randf_range(64.2, 77.2))
		if q.distance_to(Vector2(P.x, P.z)) > 4.0: return q
	return C

func renfort(_z) -> void:
	if not seance: return
	for k in 3: appeler(_place())
	if G.voix: G.voix.compagnon("Raymond", "raymond_rale")

func tombe(zb) -> void:
	if zb == chef or zb.chef:
		chef = null
		if seance: _etape(5); G.reseau.bowling("seance", 5); _vider()

func _vider() -> void:
	for z in G.zombies:
		if z is Esprit and not z.dead and not z.loin and not z.chef: z.hp = 0.0; z.die(false)

func _vivants() -> int:
	var n := 0
	for z in G.zombies:
		if z is Esprit and not z.dead: n += 1
	return n

## La boule fantôme : tout droit, lourde, on l'évite d'un pas.
func boule(o: Vector3, vers: Vector3, net := false) -> void:
	var n := Node3D.new(); add_child(n); n.global_position = o
	var b: Node3D = load("res://assets/bowling/boule3.glb").instantiate(); b.position.y = -0.17; b.scale = Vector3.ONE * 1.6; n.add_child(b)
	for m in b.find_children("*", "MeshInstance3D", true, false):
		var s := StandardMaterial3D.new(); s.albedo_color = Color(0.2, 0.9, 0.4, 0.55); s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.emission_enabled = true; s.emission = Color(0.25, 1.0, 0.45); s.emission_energy_multiplier = 1.4; m.material_override = s
	var l := OmniLight3D.new(); l.light_color = Color(0.4, 1.0, 0.5); l.omni_range = 4.0; l.light_energy = 1.6; n.add_child(l)
	_boules.append({"n": n, "v": (vers - o).normalized() * 10.5, "t": 0.0})
	Sfx.play3d("esprit_boule", o, 3.0)
	if not net: G.reseau.bowling("boulef", [o, vers])

func recu(quoi: String, v) -> void:
	match quoi:
		"seance":
			if int(v) != etape: _etape(int(v))
		"boulef": boule(v[0], v[1], true)

func reset() -> void:
	etape = 0; chef = null; fini = false; seance = false; _entre = 0.0; _reste = 0; _mot = ""; _dit.clear()
	for b in _boules: b.n.queue_free()
	_boules.clear()

func tick(dt: float) -> void:
	var P = G.player
	var la: bool = etape > 0 and etape < 5
	_t += dt
	_bleu = move_toward(_bleu, 1.0 if la else 0.0, dt * 0.7)
	if G.bowling.bougies.size() > 0:
		for l in G.bowling.bougies: l.light_color = Color(1.0, 0.62, 0.28).lerp(Color(0.35, 0.7, 1.0) if etape != 4 else Color(0.35, 1.0, 0.5), _bleu)
	_k_porte = move_toward(_k_porte, 1.0 if fini else 0.0, dt * 0.6)
	for k in 2: _porte[k].rotation.y = (-1.95 if k == 0 else 1.95) * G.smooth(_k_porte)
	if _vitrine: _vitrine.visible = fini and not "aspire" in G.melee.possede
	_lum.light_energy = 2.2 * _k_porte if _vitrine and _vitrine.visible else 0.0
	var vol := _bleu * (1.0 if Bowling.dans(P.x, P.z, 6.0) else 0.0)
	if _fond.stream:
		if vol > 0.02 and not _fond.playing: _fond.play()
		elif vol <= 0.02 and _fond.playing: _fond.stop()
		_fond.volume_db = -10.0 + linear_to_db(maxf(vol, 0.01))
	for i in range(_boules.size() - 1, -1, -1):
		var b: Dictionary = _boules[i]
		b.t += dt; b.n.global_position += b.v * dt; b.n.rotation.x -= dt * 9.0
		var o: Vector3 = b.n.global_position
		var corps := Vector3(P.x, clampf(o.y, P.y, P.y + 1.7), P.z)
		var fini_: bool = b.t > 3.0 or o.y < G.player.y - 0.1 and b.t > 1.5
		if o.distance_to(corps) < 0.55 and P.alive:
			fini_ = true
			var faux := {"x": P.x - b.v.x, "z": P.z - b.v.z, "dmg_k": 1.1}
			P.zombie_attack(faux); P.vx += b.v.x * 0.35; P.vz += b.v.z * 0.35
			Sfx.play3d("bow_strike", o, 2.0)
		if fini_:
			for k in 14: G.fx.spark(o, Vector3(randf_range(-2, 2), randf_range(-1, 3), randf_range(-2, 2)), 0.6, 0.03, Color(0.4, 1.0, 0.5), Color(0.2, 0.8, 0.4, 0.0), 2.0)
			b.n.queue_free(); _boules.remove_at(i)
	if not la: chef = null; return
	if chef == null or not is_instance_valid(chef) or chef.dead:
		chef = null
		for z in G.zombies:
			if z is Esprit and z.chef and not z.dead: chef = z
	G.director.calm_t = maxf(G.director.calm_t, 4.0)          # les morts d'en bas ne montent pas
	if not seance:
		if not G.reseau.ami_la(): _etape(0); _vider()
		return
	# parti loin : ils se rendorment
	_absent = _absent + dt if not Bowling.dans(P.x, P.z, 8.0) else 0.0
	if _absent > 6.0 or not P.alive:
		_etape(0); G.reseau.bowling("seance", 0); G.say("ILS SE SONT RENDORMIS", Color("#8fdcff"))
		for z in G.zombies:
			if z is Esprit and not z.dead and not z.loin: z.hp = 0.0; z.die(false)
		chef = null
		return
	_entre -= dt
	if etape <= 3:
		var total: int = VAGUES[etape - 1]
		if _entre <= 0.0 and _reste < total and _vivants() < 5:
			appeler(_place()); _reste += 1; _entre = randf_range(0.5, 1.6)
		elif _reste >= total and _vivants() == 0 and _entre <= 0.0:
			_reste = 0; _entre = 3.5
			_etape(etape + 1); G.reseau.bowling("seance", etape)
	elif _reste == 0 and _entre <= 0.0:
		_reste = 1; chef = appeler(C + Vector2(0.0, 3.5), "raymond")

func state() -> Dictionary: return {"fini": fini}
func restore(d: Dictionary) -> void: fini = bool(d.get("fini", false)); _k_porte = 1.0 if fini else 0.0

## L'essai (tools/essai_bowling.gd) : toute la séance, à la batte et à la lampe, en vrai.
func essai(T) -> void:
	G.cine.vues.append("ouija"); G.cine.vues.append("aspire")
	T.aller(160.0, 71.3, 0.0)
	var it = interact()
	T.dit("la planche se propose", it != null)
	commencer()
	G.main.fixed_dt = 1.0 / 20.0
	var nb := 0; var vus := {}; var mal := 0; var t0 := Time.get_ticks_msec(); var temps := 0.0
	G.player.hp = G.player.hp_max; G.cheat.god = true
	while etape > 0 and Time.get_ticks_msec() - t0 < 45000:
		await get_tree().process_frame
		temps += 1.0 / 20.0
		for z in G.zombies:
			if z is Esprit and not z.dead and z.state != "rise":
				if not vus.has(z): vus[z] = temps
				if z.position.y < Bowling.A - 0.5: mal += 1
				if temps - vus[z] > (1.2 if not z.chef else 9.0): G.weapons.damage_zombie(z, 5000.0, false, "gun", z.position + Vector3.UP); nb += 1
	T.dit("séance terminée", etape == 0 and fini, "%d esprits, %.0f s, %d hors du grenier" % [nb, temps, mal])
	T.dit("les vagues puis Raymond", nb >= 21)
	await T.att(1.0)
	T.aller(158.6, 63.9, 0.0); it = interact()
	T.dit("l'Aspire Z attend dans le placard", it != null and String(it.text.call()).contains("Aspire Z"))
	if it: it.use.call()
	T.dit("on l'a en main", G.melee.arme == "aspire" and G.melee.en_main)
	# aspirer : un marcheur, un gros, un esprit
	T.aller(144.0, 58.0, 0.0); await T.att(0.2)
	for s in [["civil", ""], ["brute", ""], ["civil", "esprit"]]:
		var z = G.director.spawn(144.0, 53.5, {"type": s[0], "special": s[1], "hp": 160.0, "kind": "walk", "speed": 0.6, "level": 1.0})
		if z.anim: z.state = "chase"; z.position.y = 0.1
		z.t = 1.3; z.dormant = false
		var t1 := Time.get_ticks_msec(); var tt := 0.0
		while is_instance_valid(z) and not z.gone and Time.get_ticks_msec() - t1 < 9000:
			G.melee.force_feu = true; await get_tree().process_frame; tt += 0.05
		G.melee.force_feu = false
		T.dit("aspiré : %s %s" % s, not is_instance_valid(z) or z.gone, "%.1f s, réservoir %.1f" % [tt, G.melee.sac])
	var plein: float = G.melee.sac
	var v = G.director.spawn(144.0, 54.5, {"type": "civil", "special": "", "hp": 200.0, "kind": "walk", "speed": 0.5, "level": 1.0}); v.state = "chase"; v.position.y = 0.1
	await T.att(0.3)
	G.melee.recracher(); await T.att(0.4)
	T.dit("il recrache", plein > 1.0 and G.melee.sac < 0.1 and v.dead)
