extends Node
## Chapitre 1 : l'arme qui vit et le flou de mouvement (--mouvement). Le même contrôle que le chapitre 2 (tools/aero/essai_aero.gd).
var ok := 0
var ko := 0
func dit(b: bool, t: String) -> void:
	if b: ok += 1
	else: ko += 1
	print(("  ok  " if b else "  NON ") + t)
func im(n: int) -> void:
	for i in n: await get_tree().process_frame

func lancer() -> void:
	var m = G.main; m.fixed_dt = 1.0 / 30.0
	m.start_game("normal", false); G.cheat.noz = true; G.cheat.god = true; m.clear_zombies(); G.cine.rapide = true
	await im(10); G.mode = "play"
	var A = load("res://tools/aero/essai_aero.gd")
	await A._arme_vit(self, G.camera)
	# chaque arme : quand elle bouge en visant, le cran et le guidon restent l'un derrière l'autre
	var I = A.faux(); var W = G.weapons; var cam: Camera3D = G.camera; var pire := 0.0; var qui := ""
	for id in G.WEAPONS:
		if G.WEAPONS[id].get("melee", 0) or G.WEAPONS[id].get("zoom", 0): continue
		W.take_gun(id); I.f = {"ads": true}; await im(34)
		if W.cur_m.get("s_rear") == null: continue
		I.f.mouse_x = 40.0; await im(6)
		var a: Vector3 = cam.global_transform.affine_inverse() * W._sight_g(W.cur_m, "rear"); var b: Vector3 = cam.global_transform.affine_inverse() * W._sight_g(W.cur_m, "front")
		var e := Vector2(a.x / -a.z, a.y / -a.z).distance_to(Vector2(b.x / -b.z, b.y / -b.z))
		if e > pire: pire = e; qui = id
		I.f = {}; await im(3)
	dit(pire < 0.012, "mires alignées pour toutes les armes (pire : %s %.4f)" % [qui, pire])
	# le recul seul ne floute pas
	W.take_gun("m4a1"); await im(30); var fl := 0.0; G.settings.quality = G.settings.quality
	I.f = {"fire": true}
	for i in 25: P0(); await im(1); fl = maxf(fl, G.hud.mvt.dernier if i > 2 else 0.0)
	I.f = {}
	dit(fl < 0.002, "tirer ne floute pas l'image (%.4f)" % fl)
	# les chemins des infectés, refaits case par case, sont les mêmes que refaits en entier ; et vite
	var pire_ms := 0.0
	var mesure := func(f: Callable): f.call(); var t := Time.get_ticks_usec(); Grid.update_flow(G.player.x, G.player.z); return (Time.get_ticks_usec() - t) / 1000.0
	for d in G.D.DOORS: if not d.open: pire_ms = maxf(pire_ms, mesure.call(func(): G.shop.open_door(d)))
	pire_ms = maxf(pire_ms, mesure.call(G.bowling.ouvrir_passage)); pire_ms = maxf(pire_ms, mesure.call(G.club._ouvrir))
	pire_ms = maxf(pire_ms, mesure.call(G.bowling.fermer_passage)); m._open_doors(); Grid.update_flow(G.player.x, G.player.z)
	var a1: PackedByteArray = Grid._mask.duplicate(); Grid._prev.clear(); Grid._mask_ok = false; Grid._build_mask(); var nb := 0
	for i in a1.size(): if a1[i] != Grid._mask[i]: nb += 1
	dit(nb == 0, "chemins : %d cases différentes" % nb); dit(pire_ms < 60.0, "chemins refaits en %.0f ms au pire" % pire_ms)
	print("ESSAI mouvement : %d / %d" % [ok, ok + ko]); get_tree().quit(0 if ko == 0 else 1)
func P0() -> void: G.player.hp = 100.0
