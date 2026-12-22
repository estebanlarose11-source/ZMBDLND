extends Node3D
## Butin des zombies (demande du propriétaire du 15 décembre 2026, « survival-horror ») : de temps en temps, un zombie
## abattu recrache une boîte de munitions. On la ramasse en marchant dessus : chaque arme portée reçoit environ un
## chargeur (pas les armes de la caisse mystère : Le Fulgurant, Le Souffleur). Une trousse de soin, plus rare, va
## dans le sac (3 au plus, H ou croix bas pour s'en servir : player.gd).
##
## Chances (`chance()`) : 16 % par zombie, plus quand le joueur manque de munitions (jusqu'à 42 %), et au plus tard
## une boîte toutes les 5 éliminations (data/reglages.json, « munitions »). Les boîtes restent `LIFE` secondes (elles clignotent à la fin).

const LIFE := 50.0
const MAX_ON_GROUND := 14
const BOX_ONLY := ["fulg", "souffleur", "masse", "baton"]   # masse et bâton : sans munitions

var items: Array = []            # {"n": Node3D, "kind": "ammo"|"med", "t": 0.0, "x", "z", "y", "glow": mat}
var since := 0                   # éliminations depuis la dernière boîte
var full_t := 0.0                # « munitions pleines » déjà dit il y a peu
var _mesh := {}
var _glow: StandardMaterial3D
var _med_glow: StandardMaterial3D
var _pile_glow: StandardMaterial3D

## Piles pour la lampe : rares quand elle est pleine, beaucoup plus quand elle faiblit.
func pile_chance() -> float:
	var b: float = G.player.battery
	return 0.03 + (0.3 * clampf((40.0 - b) / 40.0, 0.0, 1.0))

func _ready() -> void:
	G.kill.connect(_on_kill)
	for k in ["ammo", "med", "pile"]: _model(k).free()          # déjà lus et construits une fois : rien à charger quand un infecté tombe

func reset() -> void:
	for it in items:
		it.n.queue_free()
	items.clear()
	since = 0

## Le joueur manque-t-il de munitions ? 0 = plein, 1 = presque vide (arme en main surtout).
func hunger() -> float:
	var P = G.player
	var worst := 0.0
	for i in P.guns.size():
		var g: Dictionary = P.guns[i]
		if g.id in BOX_ONLY: continue
		var w: Dictionary = G.WEAPONS[g.id]
		if G.weapons.feed(g.id) in ["energy", "melee"]: continue
		var full: float = float(w.mag) * (1.0 + float(w.get("mags", 3)))
		var have: float = float(g.mag + G.weapons.spare(g) + (G.weapons.loose(G.weapons.cal(g.id)) if G.weapons.feed(g.id) == "mag" else 0)) / full
		var h := clampf(1.0 - have * 1.6, 0.0, 1.0)
		if i == P.cur: h *= 1.0
		else: h *= 0.6
		worst = maxf(worst, h)
	return worst

func chance() -> float:
	return G.reg("munitions", "chance") + G.reg("munitions", "manque") * hunger()

func _on_kill(zb, _head: bool, how: String) -> void:
	if zb == null or not (zb is Zombie): return
	since += 1
	var y: float = zb.position.y if zb.position.y > -0.5 else 0.0
	if randf() < G.reg("munitions", "trousse") + (G.reg("munitions", "trousse_blesse") if G.player.meds == 0 and G.player.hp < 50.0 else 0.0):
		drop("med", zb.x, zb.z, y)
		return
	if randf() < pile_chance():
		drop("pile", zb.x, zb.z, y)
		return
	if since >= G.reg("munitions", "serie") or randf() < chance():
		since = 0
		drop("ammo", zb.x, zb.z, y)
	elif how in G.melee.MOTS and randf() < 0.25:
		# au couteau, on fouille de près : un peu plus de chances
		since = 0
		drop("ammo", zb.x, zb.z, y)

func drop(kind: String, x: float, z: float, y := 0.0) -> void:
	if items.size() >= MAX_ON_GROUND:
		var old: Dictionary = items.pop_front()
		old.n.queue_free()
	# un peu à côté du corps, sur une case libre
	var a := randf() * TAU
	var px := x + cos(a) * 0.45
	var pz := z + sin(a) * 0.45
	var c := Grid.collide(Vector2(px, pz), 0.25)
	px = c.x; pz = c.y
	var n := Node3D.new()
	n.position = Vector3(px, y, pz)
	n.rotation.y = randf() * TAU
	n.add_child(_model(kind))
	add_child(n)
	items.append({"n": n, "kind": kind, "t": 0.0, "x": px, "z": pz, "y": y})
	Sfx.play3d("clunk", Vector3(px, y + 0.2, pz), -14.0)

func tick(dt: float) -> void:
	var P = G.player
	var pulse := 0.55 + 0.45 * sin(G.time * 4.0)
	if _glow: _glow.emission_energy_multiplier = 1.2 + 1.6 * pulse
	if _med_glow: _med_glow.emission_energy_multiplier = 1.0 + 1.4 * pulse
	if _pile_glow: _pile_glow.emission_energy_multiplier = 1.0 + 1.6 * pulse
	full_t -= dt
	for i in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[i]
		it.t += dt
		var n: Node3D = it.n
		# elle tombe du zombie, rebondit un peu
		var k := minf(it.t / 0.35, 1.0)
		n.position.y = it.y + (1.0 - k) * (1.0 - k) * 0.9 + (sin(minf(it.t, 0.6) * 15.0) * 0.04 * (1.0 - minf(it.t / 0.6, 1.0)) if it.t > 0.35 else 0.0)
		if it.t > LIFE - 6.0:
			n.visible = fmod(it.t, 0.4) < (0.28 if it.t < LIFE - 2.0 else 0.18)
		if it.t > LIFE:
			n.queue_free(); items.remove_at(i); continue
		if not P.alive or G.mode != "play" or it.t < 0.3: continue
		var dx: float = it.x - P.x
		var dz: float = it.z - P.z
		if dx * dx + dz * dz > 0.95 * 0.95 or absf(it.y - P.position.y) > 1.2: continue
		if _take(it.kind):
			n.queue_free(); items.remove_at(i)

## Donne le contenu au joueur ; false s'il n'en a pas besoin (la boîte reste par terre).
func _take(kind: String) -> bool:
	var P = G.player
	if kind == "med":
		if not G.sac.room("trousse"):            # H4 : plus de maximum de 3, la place dans le sac
			if full_t <= 0.0:
				G.sac.full_msg(); full_t = 2.5
			return false
		P.meds += 1
		Sfx.play("pickup", -6.0)
		G.say("TROUSSE DE SOIN +1 · %s POUR SE SOIGNER" % ("CROIX BAS" if G.inp.dev == "pad" else G.key_name("soin")), Color("#7ee08a"))
		return true
	if kind == "pile":
		if not P.add_battery(60.0):
			if full_t <= 0.0:
				G.say("LAMPE CHARGÉE", Color("#b8c8d8")); full_t = 2.5
			return false
		Sfx.play("pickup", -6.0)
		G.say("PILES · LAMPE %d %%" % roundi(P.battery), Color("#8ad0ff"))
		return true
	# H5 : une boîte de cartouches d'un calibre qu'on utilise (l'arme en main deux fois plus souvent), rangée dans le sac
	var Wp = G.weapons
	var cals: Array = []
	for i in P.guns.size():
		var c: String = Wp.cal(P.guns[i].id)
		if c == "" or not Wp.CAL.has(c) or Wp.feed(P.guns[i].id) in ["energy", "melee"]: continue
		if G.sac.ammo_room(c) <= 0: continue
		cals.append(c)
		if i == P.cur:                      # surtout pour l'arme qu'on tient (à deux, chacun ramasse pour la sienne)
			for k in int(G.reg("munitions", "arme_en_main")) - 1: cals.append(c)
	if cals.is_empty():
		if full_t <= 0.0:
			if G.sac: G.sac.full_msg()
			full_t = 2.5
		return false
	var cc: String = cals[randi() % cals.size()]
	var got: int = Wp.add_loose(cc, maxi(4, roundi(Wp.box(cc) * randf_range(G.reg("munitions", "boite")[0], G.reg("munitions", "boite")[1]))))
	if got <= 0: return false
	Sfx.play("pickup", -6.0)
	Sfx.play("mag_in_%d" % randi_range(0, 2), -12.0)
	G.say("%d CARTOUCHES DE %s · DANS LE SAC" % [got, Wp.cal_name(cc).to_upper()], Color("#ffd84a"))
	return true

# ------------------------------------------------------------------ les modèles (faits en code, partagés)
func _model(kind: String) -> Node3D:
	if not _mesh.has(kind):
		_mesh[kind] = _build(kind)
	return (_mesh[kind] as Node3D).duplicate()

func _mat(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	return Mat.detail(col, metal, rough, 14.0)          # R5 b : vraie surface (relief, rugosité)

func _box(root: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.layers = 1
	root.add_child(mi)

func _build(kind: String) -> Node3D:
	var root := Node3D.new()
	if kind == "ammo":
		# caisse à munitions en métal vert armée, poignée, bande jaune et liseré lumineux pour la trouver dans le noir
		var body := _mat(Color("#3f4529"), 0.55, 0.5)
		var dark := _mat(Color("#23261a"), 0.7, 0.4)
		var band := _mat(Color("#d9b02c"), 0.1, 0.6)
		_box(root, Vector3(0.36, 0.17, 0.2), Vector3(0, 0.085, 0), body)
		_box(root, Vector3(0.37, 0.03, 0.21), Vector3(0, 0.175, 0), dark)
		_box(root, Vector3(0.14, 0.02, 0.03), Vector3(0, 0.2, 0), dark)
		_box(root, Vector3(0.365, 0.035, 0.205), Vector3(0, 0.09, 0), band)
		_glow = _mat(Color("#ffd84a"), 0.0, 0.4)
		_glow.emission_enabled = true
		_glow.emission = Color("#ffcf40")
		_glow.emission_energy_multiplier = 2.0
		_box(root, Vector3(0.3, 0.012, 0.012), Vector3(0, 0.193, 0.09), _glow)
		_box(root, Vector3(0.3, 0.012, 0.012), Vector3(0, 0.193, -0.09), _glow)
		# 2 chargeurs posés à côté
		_box(root, Vector3(0.03, 0.11, 0.07), Vector3(0.25, 0.055, 0.03), dark)
		_box(root, Vector3(0.03, 0.11, 0.07), Vector3(0.29, 0.05, -0.04), dark)
	elif kind == "pile" and Cat.has("butin/piles"):
		# un vrai lot de piles (Sketchfab), un peu agrandi pour se voir, et le liseré bleu lumineux
		var pm := Cat.inst("butin/piles"); pm.scale = Vector3.ONE * 1.6; root.add_child(pm)
		_pile_glow = _mat(Color("#40b0ff"), 0.0, 0.4)
		_pile_glow.emission_enabled = true
		_pile_glow.emission = Color("#40b0ff")
		_pile_glow.emission_energy_multiplier = 1.8
		_box(root, Vector3(0.12, 0.004, 0.012), Vector3(0, 0.097, 0), _pile_glow)
	elif kind == "pile":
		# deux grosses piles et un liseré bleu lumineux
		var cell := _mat(Color("#202428"), 0.4, 0.45)
		var cap := _mat(Color("#b8bcc0"), 0.9, 0.3)
		_pile_glow = _mat(Color("#40b0ff"), 0.0, 0.4)
		_pile_glow.emission_enabled = true
		_pile_glow.emission = Color("#40b0ff")
		_pile_glow.emission_energy_multiplier = 1.8
		for k in 2:
			var px := -0.045 + k * 0.09
			var c := MeshInstance3D.new(); var cm := CylinderMesh.new()
			cm.top_radius = 0.035; cm.bottom_radius = 0.035; cm.height = 0.19; cm.radial_segments = 14
			c.mesh = cm; c.material_override = cell; c.position = Vector3(px, 0.035, 0); c.rotation.x = PI / 2
			root.add_child(c)
			_box(root, Vector3(0.03, 0.03, 0.012), Vector3(px, 0.035, 0.1), cap)
			_box(root, Vector3(0.072, 0.072, 0.02), Vector3(px, 0.035, 0.03), _pile_glow)
	else:
		# trousse de soin : la vraie trousse (Sketchfab) si elle est là, sinon un sac blanc ; croix verte lumineuse dessus
		var top := 0.142
		if Cat.has("butin/trousse"):
			root.add_child(Cat.inst("butin/trousse"))
			top = 0.133
		else:
			var bag := _mat(Color("#d8d6cc"), 0.0, 0.8)
			_box(root, Vector3(0.3, 0.14, 0.2), Vector3(0, 0.07, 0), bag)
			_box(root, Vector3(0.12, 0.02, 0.03), Vector3(0, 0.15, 0), _mat(Color("#303030"), 0.2, 0.6))
		_med_glow = _mat(Color("#2fd05a"), 0.0, 0.5)
		_med_glow.emission_enabled = true
		_med_glow.emission = Color("#2fe060")
		_med_glow.emission_energy_multiplier = 1.8
		_box(root, Vector3(0.12, 0.004, 0.035), Vector3(0, top, 0), _med_glow)
		_box(root, Vector3(0.035, 0.004, 0.12), Vector3(0, top, 0), _med_glow)
		_box(root, Vector3(0.004, 0.08, 0.025), Vector3(0.151, 0.07, 0), _med_glow)
		_box(root, Vector3(0.004, 0.025, 0.08), Vector3(0.151, 0.07, 0), _med_glow)
	return root
