extends "res://tools/essai_club.gd"
## Essai du ZMBD MENU : `-- --zmbd`. Chaque page se dessine, chaque ligne s'actionne, chaque triche fait ce qu'elle dit.

func lancer() -> void:
	M = G.main; M.fixed_dt = 1.0 / 30.0
	M.start_game("normal", false)
	G.quest.power_now(); M._open_doors(); G.act2.done_now(); G.act2.city_seen = true
	G.cine.rapide = true
	for i in 10: await pas(2)
	G.mode = "play"; G.cheat.noz = true; M.clear_zombies()
	var Z = G.zmbd; var P = G.player
	aller(28.0, 24.0)
	# toutes les pages, toutes les lignes
	var n := 0
	for p in Z.TITRES:
		var l: Array = Z.page(p)
		for e in l:
			n += 1
			if e.s in ["inter", "choix"]:
				Z.choisir(e); await pas(2); if e.s == "inter": Z.choisir(e)
			elif e.s == "acte" and not p in ["histoire", "lieux", "theme", "appel"] and e.t != "Tout remettre à zéro": Z.choisir(e); await pas(1)
	dit("toutes les lignes", n > 70, "%d lignes" % n)
	Z.reset(); G.cheat.god = false; G.cheat.noz = true; M.clear_zombies(); G.mode = "play"
	# god mode
	P.hp = 100.0; Z.basculer("god"); var zb = _un(1.0); P.zombie_attack(zb)
	dit("god mode", P.hp == 100.0); Z.basculer("god"); P.coup_t = -99.0; P.zombie_attack(zb); dit("et sans, ça fait mal", P.hp < 100.0); P.hp = 100.0
	# munitions
	Z._donner("m4a1"); await pas(20); Z.basculer("infini")
	for i in 60: G.inp.fire = true; G.weapons.fire(G.WEAPONS.m4a1, P.gun()); await pas(1)
	dit("munitions infinies", P.gun().id == "m4a1" and P.gun().mag >= 29, str(P.gun().mag)); Z.basculer("infini")
	# un coup = un mort, explosif
	Z.basculer("tue"); zb = _un(4.0); G.weapons.damage_zombie(zb, 1.0, false, "gun", Vector3(zb.x, 1.2, zb.z)); dit("un coup = un mort", zb.dead); Z.basculer("tue")
	Z.basculer("boum"); zb = _un(6.0); var pv: float = zb.hp; G.bricole._explode(Vector3(zb.x, 0.5, zb.z), {"splash": 3.2, "sdmg": 420.0}); dit("explosion", zb.dead or zb.hp < pv); Z.basculer("boum")
	# geler
	M.clear_zombies(); zb = _un(8.0); zb.state = "chase"; Z.val.zombies = 0.0; var a := Vector2(zb.x, zb.z); await pas(30); dit("gelés", Vector2(zb.x, zb.z).distance_to(a) < 0.05)
	Z.val.zombies = 1.0; await pas(60); dit("dégelés", Vector2(zb.x, zb.z).distance_to(a) > 0.3, str(Vector2(zb.x, zb.z).distance_to(a)))
	# tête, taille
	Z.val.tete = 3.0; Z.val.taille = 1.9; Z._appliquer(); await pas(3)
	dit("grosse tête, géant", zb.skel.get_bone_pose_scale(zb.bi.head).x > 2.5 and zb.H > 2.8, "%.1f %.2f m" % [zb.skel.get_bone_pose_scale(zb.bi.head).x, zb.H])
	Z.val.tete = 1.0; Z.val.taille = 1.0; Z._appliquer(); await pas(3); dit("retour à la normale", zb.H < 2.1 and zb.skel.get_bone_pose_scale(zb.bi.head).x < 1.05, "%.2f" % zb.H)
	# invisible
	Z.basculer("fantome"); await pas(5); dit("invisible", zb.state == "erre"); await pas(60); dit("toujours pas vu", zb.state == "erre"); Z.basculer("fantome")
	# danse
	M.clear_zombies(); zb = _un(5.0); Z.basculer("danse"); a = Vector2(zb.x, zb.z); await pas(40); dit("ils dansent", Vector2(zb.x, zb.z).distance_to(a) < 0.05); Z.basculer("danse")
	Z.val.envol = 12.0; Z._tuer(); await pas(4); dit("tous les tuer", zb.dead); Z.val.envol = 1.0; M.clear_zombies()
	for q in ["", "coureur", "hurleur", "gonfle", "rampant", "brute"]: Z._appel(q, 1); await pas(4)
	dit("faire apparaître", G.zombies.size() == 6, str(G.zombies.size())); M.clear_zombies()
	# saut, vol, 3e personne
	G.bless.reset(); Z.val.saut = 3.6; P.vy = 5.4 * G.zn("saut"); P.on_ground = false; var h := 0.0
	for i in 90: await pas(1); h = maxf(h, P.y)
	dit("grand saut sans se casser la jambe", h > 7.0 and G.bless.leg == 0, "%.1f m" % h); Z.val.saut = 1.0
	Z.basculer("vol"); P.x = 30.0; P.z = 40.0; await pas(3); Z.basculer("vol"); await pas(60)
	dit("vol fini hors d'un mur", Grid.collide(Vector2(P.x, P.z), 0.34).distance_to(Vector2(P.x, P.z)) < 0.05 and P.on_ground, "%.1f %.1f" % [P.x, P.z])
	Z.basculer("vue3"); await pas(10); dit("3e personne", Z._corps != null and G.camera.position.distance_to(Vector3(P.x, 1.62 + P.y, P.z)) > 1.0); Z.basculer("vue3"); await pas(2); dit("retour dans la tête", Z._corps == null and G.weapons.vm_root.visible)
	# chaque lieu : on y est debout, hors d'un mur
	for e in Z.LIEUX:
		Z._aller(e); await pas(6)
		dit("aller : " + e[0], Vector2(P.x - e[1], P.z - e[2]).length() < 12.0 and Grid.collide(Vector2(P.x, P.z), 0.34).distance_to(Vector2(P.x, P.z)) < 0.05, "%.1f %.1f" % [P.x, P.z])
	Z._garder(); var gx: float = P.x; aller(28.0, 24.0); Z._revenir(); dit("place gardée", absf(P.x - gx) < 0.1)
	dit("pas de record", G.cheated)
	Z.reset(); dit("tout remis", Engine.time_scale == 1.0 and not G.za("vol"))
	_fin()
