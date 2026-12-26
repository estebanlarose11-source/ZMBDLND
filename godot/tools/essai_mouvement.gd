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
	print("ESSAI mouvement : %d / %d" % [ok, ok + ko]); get_tree().quit(0 if ko == 0 else 1)
func P0() -> void: G.player.hp = 100.0
