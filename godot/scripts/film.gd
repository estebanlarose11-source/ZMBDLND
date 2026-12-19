extends Node
## Bande-annonce : le jeu se joue tout seul (pilote automatique) pendant que Godot filme chaque image, avec le son.
##   xvfb-run -a godot --path . --write-movie dossier/f.png --fixed-fps 30 --resolution 1920x1080 \
##       --rendering-method gl_compatibility -- --film=sas --quality=2
## Plans : titre, sas, labo, plan, machines, ville, forte (caisse mystère et établi), bricole (armes de l'établi),
## maison (le vaccin), colosse (le boss, puis la victoire). Le plan écrit « FILM debut n fin m » (images à garder), puis quitte.
## Photos (une par lancement, rendu complet) : godot --path . --resolution 1920x1080 -- --photo=labo --photo-out=dossier/ --quality=3
## Il passe par les mêmes commandes qu'un joueur (déplacement, visée, tir, touche d'action) : rien n'est truqué à l'écran.

const FPS := 30.0

var shot := ""
var go = null            # Vector2 : où marcher
var route: Array = []    # points suivants
var run := false
var look = null          # Vector3 : où regarder (sinon vers où l'on marche)
var aim := false         # viser le zombie le plus proche et tirer
var aim_low := 0.25      # viser un peu sous le sommet de la tête
var ads := false
var turn := 7.0
var rate := 6            # coup par coup : une balle toutes les n images
var use_n := 0           # touche d'action pendant n images
var reload_n := 0
var quiet := false       # pas de bandeaux au milieu de l'écran (plan de la maison)
var _f := 0
var start_f := -1
var P


func play(name: String) -> void:
	shot = name
	seed(20261215)
	P = G.player
	await _wait(0.2)
	match name:
		"titre": await shot_titre()
		"sas": await shot_sas()
		"labo": await shot_labo()
		"plan": await shot_plan()
		"machines": await shot_machines()
		"ville": await shot_ville()
		"forte": await shot_forte()
		"bricole": await shot_bricole()
		"maison": await shot_maison()
		"colosse": await shot_colosse()
		"carte":                      # plan en caractères d'une zone (essais) : --film=carte --zone=x0,z0,x1,z1
			_game()
			G.quest.power_now()
			G.main._open_doors()
			var r := [19, -3, 37, 16]
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--zone="): r = Array(a.substr(7).split(",")).map(func(v): return int(v))
			if OS.get_cmdline_user_args().has("--infos"):
				for st in G.D.STATIONS: print("POSTE ", st.gun, " ", st.cost, " use=", st.use, " mur=", st.wall, " x=", st.x, " z=", st.z)
				for d in G.D.DOORS: print("PORTE ", d.id, " centre=", d.mesh.center, " cout=", d.get("cost", 0), " le_long_x=", d.mesh.along_x)
				print("CAISSE ", G.D.BOX)
			for z in range(r[1], r[3]):
				var line := "%4d " % z
				for x in range(r[0], r[2]):
					line += "." if Grid.walkable(Grid.cell_at(x + 0.5, z + 0.5)) else "#"
				print(line)
		_:
			if name.begins_with("photo_"):
				await photo(name.substr(6))
	var info := "FILM %s debut %d fin %d" % [name, start_f, Engine.get_process_frames()]
	print(info)
	if name.begins_with("photo_"):
		get_tree().quit()
		return
	var mp := Engine.get_write_movie_path()
	if mp != "":
		var fa := FileAccess.open(mp.get_base_dir().path_join("film.txt"), FileAccess.WRITE)
		fa.store_line(info)
		fa.close()
	get_tree().quit()


# ------------------------------------------------------------------ outils
func _wait(s: float) -> void:
	for i in int(round(s * FPS)):
		await get_tree().process_frame

func _begin() -> void:
	start_f = Engine.get_process_frames()

func _game(radio := false) -> void:
	G.main.start_game("normal", false)
	G.hud.msg_t = 9.0                 # pas de bandeau « NORMAL »
	G.cheat.god = true
	G.cheat.noz = true
	P.points = 4250
	G.time = 17.0                     # pas le conseil du début de partie en bas de l'écran
	G.sauve = null                    # pas de « PARTIE SAUVEGARDÉE » à chaque étape (et rien d'écrit)
	# place aux titres du montage (tools/bande_montage.py) : ni sous-titres de la radio (la voix reste), ni menace
	G.hud.sub_p.visible = false
	G.hud.thr_l.get_parent().visible = false
	if not radio and G.radio:
		G.radio.skip()

## La radio connaît déjà l'étape en cours : elle ne l'annonce pas (seule la suivante sera dite, au bon moment).
func _radio_now() -> void:
	G.radio.skip()
	G.radio.intro_t = 0.0
	G.radio.cur = G.radio._current()

func _place(x: float, z: float, yaw: float, pitch := 0.0) -> void:
	P.x = x; P.z = z; P.yaw = yaw; P.pitch = pitch; P.vx = 0.0; P.vz = 0.0
	Grid.flow_now(x, z)

func _doors(ids: Array) -> void:
	for d in G.D.DOORS:
		if d.id in ids and not d.open:
			G.shop.open_door(d)

func _gun(id: String) -> void:
	G.weapons.take_gun(id)
	P.swap = 0.0; P.swap_to = -1
	for i in P.guns.size():
		if P.guns[i].id == id:
			P.cur = i
	G.weapons.vm_model(id)

func zed(x: float, z: float, kind := "jog", type := "", hp := 160.0, rise := false) -> Zombie:
	var sp := 2.3 if kind == "jog" else (3.4 if kind == "run" else 1.3)
	var zb: Zombie = G.director.spawn(x, z, {"kind": kind, "speed": sp, "hp": hp, "level": 3.0, "type": type})
	if not rise:
		zb.t = 2.0
		zb.state = "chase"
	return zb

func target() -> Variant:
	var best = null
	var bd := 1e9
	for zb in G.zombies:
		if not zb.active: continue
		var dx: float = zb.x - P.x
		var dz: float = zb.z - P.z
		var d := sqrt(dx * dx + dz * dz)
		if d > 30.0: continue
		var a := absf(G.ang_diff(P.yaw, atan2(-dx, -dz)))
		var score := d + a * 6.0
		if score < bd:
			bd = score; best = zb
	return best


# ------------------------------------------------------------------ chaque image (appelé par main.gd après la lecture des commandes)
func drive(I, dt: float) -> void:
	_f += 1
	if P == null or G.mode != "play":
		return
	if quiet:
		G.hud.msg_t = 9.0
	if OS.get_cmdline_user_args().has("--filmlog") and _f % 15 == 0:
		var n := 0
		for zb in G.zombies: if zb.active: n += 1
		print("t=%.1f pos=(%.1f,%.1f) yaw=%.2f pitch=%.2f zombies=%d tues=%d arme=%s chargeur=%d obj=%s" % [_f / FPS, P.x, P.z, P.yaw, P.pitch, n, G.kills, P.gun().id, P.gun().mag, G.radio.objective()])
	I.mx = 0.0; I.mz = 0.0; I.mouse_x = 0.0; I.mouse_y = 0.0; I.pad_lx = 0.0; I.pad_ly = 0.0
	I.fire = false; I.fire_p = false; I.ads = ads; I.use_p = false; I.reload_p = false
	I.sprint_k = run; I.sprint_p = false; I.jump_p = false
	var eye := Vector3(P.x, 1.62 + P.y, P.z)
	var tgt = look
	var zb = target() if aim else null
	if zb != null:
		tgt = zb.head_pos() - Vector3(0, aim_low, 0)
	if tgt == null and go != null:
		tgt = Vector3(go.x, 1.55, go.y)
	if tgt != null:
		var d: Vector3 = tgt - eye
		var wy: float = atan2(-d.x, -d.z)
		var wp: float = atan2(d.y, sqrt(d.x * d.x + d.z * d.z)) - P.recoil * 0.75
		var k := 1.0 - exp(-turn * dt)
		P.yaw += G.ang_diff(P.yaw, wy) * k
		P.pitch += (wp - P.pitch) * k
		if zb != null and absf(G.ang_diff(P.yaw, wy)) < 0.06 and P.swap <= 0.0:
			var w: Dictionary = G.WEAPONS[P.gun().id]
			if w.auto:
				I.fire = true
			elif _f % rate == 0:
				I.fire = true; I.fire_p = true
	if go == null and not route.is_empty():
		go = route.pop_front()
	if go != null:
		var dx: float = go.x - P.x
		var dz: float = go.y - P.z
		var dist := sqrt(dx * dx + dz * dz)
		if dist > 0.25:
			var s := clampf(dist / 0.9, 0.35, 1.0)
			var fx := -sin(P.yaw); var fz := -cos(P.yaw)
			I.mz = (dx * fx + dz * fz) / dist * s
			I.mx = (dx * cos(P.yaw) - dz * sin(P.yaw)) / dist * s
		else:
			go = null
	if use_n > 0:
		use_n -= 1
		I.use_p = true
	if reload_n > 0:
		reload_n -= 1
		I.reload_p = true


# ------------------------------------------------------------------ les plans
func shot_titre() -> void:
	_begin()
	await _wait(4.6)

## Le sas : le pistolet, puis le M4A1 quand ils arrivent en courant.
func shot_sas() -> void:
	_game(true)                       # la radio d'ouverture parle
	_place(9.5, 13.0, 0.25, -0.02)
	await _wait(0.4)
	_begin()
	zed(13.2, 3.4, "walk", "civil", 80.0, true)
	zed(4.6, 3.8, "walk", "soldat", 80.0, true)
	turn = 2.0
	look = Vector3(9.0, 1.6, -0.5)
	go = Vector2(9.5, 11.6)
	await _wait(1.5)
	look = null
	turn = 6.0
	aim = true; ads = false; rate = 8         # à la hanche : en visée, la main du pistolet cache le centre
	await _wait(3.0)
	ads = false; aim = false
	look = Vector3(9.5, 1.5, 2.0)
	G.weapons.take_gun("m4a1")        # on change d'arme pour de vrai (geste de l'arme)
	await _wait(0.5)
	zed(1.5, 1.5, "run", "soldat", 170.0)
	zed(16.0, 1.6, "run", "hazmat", 150.0)
	zed(14.5, 0.8, "jog", "femme", 150.0)
	zed(2.5, 0.6, "jog", "civil", 150.0)
	await _wait(0.5)
	look = null
	aim = true
	await _wait(4.4)
	aim = false
	look = Vector3(9.0, 1.6, -0.5)
	turn = 2.5
	await _wait(0.8)

## Le laboratoire moderne : on avance, ils surgissent au fond.
func shot_labo() -> void:
	_game()
	_doors(["d1", "d2"])
	_gun("ak74")
	_place(47.5, -13.5, 0.0, 0.0)
	await _wait(0.3)
	_begin()
	go = Vector2(47.5, -20.5)
	look = Vector3(44.0, 1.1, -22.0)
	turn = 2.2
	await _wait(1.6)
	look = Vector3(51.0, 1.2, -26.0)
	await _wait(1.4)
	look = null
	for s in [[46.5, -31.0, "run", "hazmat"], [48.8, -32.5, "run", "soldat"], [47.5, -34.5, "run", "civil"], [45.8, -33.5, "jog", "femme"]]:
		zed(s[0], s[1], s[2], s[3], 700.0)
	turn = 6.0
	await _wait(0.6)
	go = Vector2(48.4, -18.6)          # recule en tirant
	aim = true
	await _wait(7.2)
	aim = false
	look = Vector3(47.5, 1.5, -40.0)
	await _wait(0.8)

## La salle du plan : on pose les 3 pièces, le courant revient, le mur s'ouvre.
func shot_plan() -> void:
	_game()
	_doors(["d1", "d2", "p3"])
	G.quest.give_items()
	_radio_now()
	_gun("m4a1")
	_place(58.6, -58.6, 0.4, 0.02)
	await _wait(0.3)
	_begin()
	turn = 3.0
	route = [Vector2(58.3, -63.8), Vector2(56.2, -64.5)]
	look = Vector3(54.0, 1.8, -68.0)
	await _wait(3.0)
	use_n = 1
	await _wait(0.9)
	look = Vector3(49.5, 4.0, -60.5)
	turn = 1.6
	await _wait(2.3)
	turn = 2.4
	look = Vector3(45.4, 1.4, -62.0)
	await _wait(3.4)
	route = [Vector2(50.0, -64.3), Vector2(47.2, -62.2)]
	await _wait(2.0)

## La salle des machines : la dernière vanne, la turbine démarre, le minigun dans l'allée sud.
## (Salle : la turbine occupe x 22 → 34, z 4 → 8 ; allée sud z 9 → 15 ; entrée du sas à l'ouest, x 17-18, z 5-7.)
func shot_machines() -> void:
	_game()
	G.quest.open_secret_now()         # courant rétabli sans les bandeaux de la salle du plan
	G.main._open_doors()
	G.act2._open_valve(G.act2.valves[0])
	G.act2._open_valve(G.act2.valves[1])
	for v in G.act2.valves: v.anim = 1.0 if v.open else 0.0
	_radio_now()
	_gun("ak74")
	_place(32.8, 12.6, -PI / 2 + 0.5, -0.02)
	await _wait(0.3)
	G.hud.msg_t = 9.0
	_begin()
	turn = 3.5
	go = Vector2(35.3, 11.7)
	look = Vector3(36.2, 1.35, 11.0)
	await _wait(1.4)
	use_n = 1
	await _wait(1.5)
	turn = 2.6
	look = Vector3(25.0, 3.2, 12.4)
	go = Vector2(34.4, 12.5)
	await _wait(1.0)
	for s in [[20.4, 11.2, "run", "soldat"], [21.2, 13.6, "run", "civil"], [19.8, 12.4, "jog", "hazmat"], [22.2, 10.2, "run", "femme"]]:
		zed(s[0], s[1], s[2], s[3], 520.0)
	await _wait(0.6)
	look = null
	turn = 7.0
	aim = true; aim_low = 0.5
	await _wait(2.4)
	for s in [[18.6, 6.0, "run", "soldat"], [17.8, 5.4, "run", "civil"], [20.0, 14.2, "run", "femme"], [19.6, 9.8, "jog", "soldat"]]:
		zed(s[0], s[1], s[2], s[3], 520.0)
	await _wait(3.6)
	aim = false
	look = Vector3(27.0, 4.2, 15.4)
	turn = 2.0
	await _wait(1.1)

## Dehors : la ville de 2026 en plein jour, le convoi, ils arrivent par la rue.
func shot_ville() -> void:
	_game()
	G.quest.open_secret_now()
	G.main.demo_do("ville")
	G.radio.skip()
	_gun("ak74")
	_place(28.0, 17.2, PI, 0.12)
	Sfx.stop_all()
	await _wait(0.3)
	G.hud.msg_t = 9.0
	_begin()
	turn = 1.6
	go = Vector2(27.2, 27.0)
	look = Vector3(26.0, 6.0, 60.0)
	await _wait(2.6)
	look = Vector3(25.4, 1.0, 40.0)
	await _wait(2.0)
	for s in [[23.6, 39.5, "run", "civil"], [28.5, 41.0, "jog", "femme"], [26.0, 43.0, "run", "civil"], [30.2, 38.5, "jog", "soldat"]]:
		zed(s[0], s[1], s[2], s[3], 470.0)
	await _wait(0.4)
	go = null
	look = null
	turn = 6.5
	aim = true; aim_low = 0.3
	await _wait(4.8)
	aim = false
	turn = 1.4
	look = Vector3(30.0, 30.0, 300.0)
	await _wait(1.8)


## La salle forte : la caisse mystère, puis l'établi (on monte le Bâton Électrique).
## (Caisse : x 39, z -67,5 ; établi : x 42, z -67,6, contre le mur sud.)
func shot_forte() -> void:
	_game()
	G.quest.open_secret_now()
	G.main._open_doors()
	_radio_now()
	_gun("m4a1")
	P.points = 4250
	_place(40.6, -61.2, 0.12, -0.04)
	await _wait(0.3)
	G.hud.msg_t = 9.0
	_begin()
	turn = 2.4
	go = Vector2(39.1, -65.9)
	look = Vector3(39.0, 0.9, -67.5)
	await _wait(2.4)
	use_n = 1                          # on paie la caisse : les armes défilent
	await _wait(4.2)
	use_n = 1                          # on prend l'arme
	await _wait(1.0)
	go = Vector2(42.0, -66.1)
	look = Vector3(42.0, 0.95, -67.6)
	turn = 3.0
	await _wait(1.6)
	G.craft.give_all()
	G.main.open_bench()                # le menu de l'établi : les 8 armes à fabriquer
	await _wait(2.8)
	G.craft.make("baton")
	G.main.close_bench()
	P.swap = 0.0
	look = Vector3(42.0, 1.45, -70.0)
	await _wait(2.2)

## Les armes de l'établi en action, dans le sas (bien éclairé, ils arrivent du fond, au nord).
func shot_bricole() -> void:
	_game()
	G.quest.open_secret_now()
	G.main._open_doors()
	G.craft.give_all()
	for id in ["lancescie", "chalumeau", "impulsion", "baton"]:
		G.craft.make(id)
	_radio_now()
	_gun("lancescie")
	_place(9.5, 11.3, 0.0, -0.03)
	await _wait(0.3)
	G.hud.msg_t = 9.0
	_begin()
	# la lance-scie : la lame rebondit d'un zombie à l'autre
	for s in [[8.3, 5.0, "jog", "civil"], [10.6, 4.4, "jog", "soldat"], [9.4, 3.6, "jog", "femme"]]:
		zed(s[0], s[1], s[2], s[3], 140.0)
	turn = 7.0
	await _wait(0.5)
	aim = true; aim_low = 0.5; rate = 9
	await _wait(2.6)
	aim = false
	# le chalumeau : de près, ils prennent feu
	_gun("chalumeau")
	for s in [[8.8, 8.0, "jog", "ouvrier"], [10.4, 7.6, "jog", "civil"], [9.6, 6.8, "jog", "employee"]]:
		zed(s[0], s[1], s[2], s[3], 160.0)
	look = Vector3(9.5, 1.2, 7.5)
	await _wait(0.6)
	look = null
	aim = true; aim_low = 0.7
	await _wait(2.8)
	aim = false
	# le canon à impulsion : il balaie le groupe
	_gun("impulsion")
	for s in [[8.6, 6.5, "run", "soldat"], [10.2, 6.2, "run", "policier"], [9.4, 5.4, "run", "costume"]]:
		zed(s[0], s[1], s[2], s[3], 150.0)
	look = Vector3(9.5, 1.2, 6.0)
	await _wait(0.7)
	look = null
	aim = true; aim_low = 0.6; rate = 20
	await _wait(1.8)
	aim = false
	# le Bâton Électrique : l'éclair saute de zombie en zombie
	_gun("baton")
	for s in [[8.0, 5.0, "jog", "civil"], [9.4, 4.6, "jog", "brute"], [10.8, 5.2, "jog", "femme"], [8.8, 3.6, "jog", "soldat"], [10.2, 3.4, "jog", "hazmat"]]:
		zed(s[0], s[1], s[2], s[3], 260.0)
	look = Vector3(9.5, 1.2, 4.5)
	await _wait(0.9)
	look = null
	aim = true; aim_low = 0.5; rate = 24
	await _wait(3.4)
	aim = false
	look = Vector3(9.5, 0.4, 6.0)
	turn = 2.0
	await _wait(1.2)

## Quête 3 : la maison de la docteure Valcourt, puis le vaccin dans la glacière du bureau.
## (Maison : x 61 → 75, z 59 → 70, porte côté rue en x 67-68 ; glacière : x 64,6, z 60,55.)
func shot_maison() -> void:
	_game()
	G.main.demo_do("maison")
	G.quest.lit = true                 # courant déjà là : pas de bandeau « COURANT RÉTABLI »
	quiet = true
	G.radio.skip()
	_gun("ak74")
	_place(68.0, 75.5, 0.0, 0.04)
	Sfx.stop_all()
	await _wait(0.3)
	G.hud.msg_t = 9.0
	_begin()
	turn = 1.8
	go = Vector2(67.9, 71.6)
	look = Vector3(67.9, 2.0, 66.0)
	await _wait(3.2)
	_place(66.6, 63.2, 0.62, -0.3)     # coupe : dans le bureau, devant la glacière
	look = Vector3(64.6, 0.8, 60.55)
	turn = 3.0
	await _wait(1.4)
	G.campagne.take_vaccine()
	await _wait(2.4)

## Quête 5 : le Colosse sort de terre devant le camp médical ; l'AK-74 ne le ralentit pas, le Bâton Électrique
## l'étourdit et l'abat. Puis la victoire (« ZONE LIBÉRÉE », la radio, l'écran de fin).
func shot_colosse() -> void:
	_game()
	G.main.demo_do("colosse")
	G.radio.skip()
	G.craft.give_all()
	G.craft.make("baton")
	_gun("ak74")
	_place(18.0, 126.5, PI, 0.05)
	Sfx.stop_all()
	var bz = null
	for i in 400:
		await get_tree().process_frame
		bz = G.campagne.boss
		if bz != null: break
	if bz == null:
		print("FILM pas de Colosse")
		return
	# il sort de terre à 12 m devant nous
	bz.x = 18.4; bz.z = 138.5; bz.slam_cd = 99.0
	bz.speed *= 0.45                   # pour le film : il avance moins vite (il reste à distance de la caméra)
	_place(18.0, 126.5, PI, 0.12)
	for s in [[15.8, 137.0, "walk", "soldat"], [21.0, 136.4, "walk", "civil"]]:
		zed(s[0], s[1], s[2], s[3], 40.0)
	G.hud.msg_t = 0.0
	_begin()
	look = Vector3(18.4, 3.2, 138.5)
	turn = 3.0
	await _wait(2.6)
	look = null
	aim = true; aim_low = 0.6
	await _wait(2.4)                   # les deux autres tombent, le Colosse avance sous les balles
	aim = false
	look = Vector3(bz.x, 3.0, bz.z)
	bz.slam_cd = 0.0                   # il frappe le sol : l'onde de choc
	await _wait(2.4)
	_gun("baton")
	bz.hp = minf(bz.hp, 8000.0)
	await _wait(0.5)
	look = null
	aim = true; aim_low = 1.4; rate = 22
	for i in int(5.0 * FPS):
		await get_tree().process_frame
		if bz.dead: break
	aim = false
	look = Vector3(bz.x, 0.6, bz.z)
	turn = 1.5
	await _wait(3.0)
	look = Vector3(18.0, 6.0, 160.0)
	turn = 0.8
	for i in int(12.0 * FPS):
		await get_tree().process_frame
		if G.mode != "play": break
	await _wait(3.0)                   # l'écran de fin


# ------------------------------------------------------------------ photos (rendu complet, sans l'interface)
func _photo_out() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--photo-out="): return a.substr(12)
	return "user://"

func _snap(nm: String, hud := false) -> void:
	G.hud.visible = hud
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_photo_out().path_join(nm + ".png"))
	print("PHOTO ", nm)
	G.hud.visible = true

func photo(nm: String) -> void:
	match nm:
		"sas":                      # trois zombies arrivent sur le comptoir, le M4A1 crache
			_game()
			_gun("m4a1")
			_place(9.5, 12.2, 0.0, -0.02)
			_radio_now()
			for s in [[7.6, 7.4, "walk", "soldat"], [10.6, 7.0, "walk", "hazmat"], [12.6, 8.6, "walk", "civil"]]:
				zed(s[0], s[1], s[2], s[3], 5000.0)
			await _wait(1.4)
			aim = true; aim_low = 0.6
			await _wait(0.5)
			await _snap("photo_sas")
		"labo":                     # le laboratoire de 2026, deux zombies en combinaison entre les paillasses
			_game()
			_doors(["d1", "d2"])
			_gun("ak74")
			_place(46.2, -15.5, -0.22, -0.04)
			_radio_now()
			for s in [[48.4, -24.5, "walk", "hazmat"], [50.6, -27.0, "walk", "hazmat"], [45.8, -29.0, "walk", "soldat"]]:
				zed(s[0], s[1], s[2], s[3], 5000.0)
			look = Vector3(48.0, 1.3, -26.0)
			await _wait(1.8)
			await _snap("photo_labo")
		"plan":                     # le mur du plan, les 3 pièces posées, le courant revenu
			_game()
			_doors(["d1", "d2", "p3"])
			G.quest.power_now()
			G.quest.power_t = 3.0
			_radio_now()
			_gun("m4a1")
			_place(57.2, -62.8, 0.62, 0.06)
			await _wait(2.0)
			await _snap("photo_plan")
		"machines":                 # la turbine démarre (gyrophares rouges), le minigun face à la vague
			_game()
			G.quest.open_secret_now()
			G.main._open_doors()
			for v in G.act2.valves: G.act2._open_valve(v)
			for v in G.act2.valves: v.anim = 1.0
			_radio_now()
			_gun("ak74")
			_place(33.4, 10.8, 1.25, 0.02)
			for s in [[25.0, 6.0, "jog", "soldat"], [26.5, 8.8, "jog", "civil"], [24.0, 9.6, "jog", "femme"], [27.6, 5.0, "jog", "hazmat"]]:
				zed(s[0], s[1], s[2], s[3], 5000.0)
			await _wait(1.2)
			aim = true; aim_low = 0.6
			await _wait(0.6)
			await _snap("photo_machines")
		"ville":                    # la ville au soleil, la voiture de police, ils arrivent par la rue
			_game()
			G.quest.open_secret_now()
			G.main.demo_do("ville")
			_radio_now()
			_gun("ak74")
			_place(27.4, 29.0, PI + 0.06, 0.02)
			for s in [[24.4, 43.5, "walk", "civil"], [28.8, 45.5, "walk", "femme"], [30.6, 41.5, "walk", "civil"]]:
				zed(s[0], s[1], s[2], s[3], 5000.0)
			await _wait(1.8)
			await _snap("photo_ville")
		"carrefour":                # le carrefour, le camion de pompiers, les tours au loin
			_game()
			G.quest.open_secret_now()
			G.main.demo_do("ville")
			_radio_now()
			_gun("m4a1")
			_place(40.0, 78.5, PI / 2 + 0.25, 0.05)
			await _wait(1.0)
			await _snap("photo_carrefour")
