extends Node
## Essai des vitres : `-- --casse` (avec le rendu) : une balle dans des vitres de chaque sorte ; photos avant / après.
func lancer() -> void:
	G.main.start_game("normal", false); G.cheat.noz = true; G.cheat.god = true; G.demo = true
	G.act2.city_seen = true
	var V = G.vitres; var P = G.player
	var faits := 0; var passe := 0; var n := 0
	var photo := {}
	var rates := []
	for i in V.L.size():
		var b: Array = V.L[i]
		var lx: bool = b[3] - b[0] > b[5] - b[2]
		var c := Vector3(b[0] + b[3], b[1] + b[4], b[2] + b[5]) * 0.5
		if b[1] > 1.7: continue
		for s: float in [1.0, -1.0]:
			var nn: Vector3 = (Vector3(0, 0, 1) if lx else Vector3(1, 0, 0)) * s
			var o := c + nn * 2.6
			if not Grid.walkable(Grid.cell_at(o.x, o.z)) or V.touche(o, c - nn * 0.1) == null or V.touche(o, c - nn * 0.1)[0] != i: continue
			if Grid.ray_t(o, -nn, 2.5) < 2.0: continue
			n += 1
			var g := "%s %s" % [G.act2.quartiers.nom(c.x, c.z) if Quartiers.contient(c.x, c.z) else "bourg", "haute" if b[4] - b[1] > 1.6 else "petite"]
			var ph: bool = DisplayServer.get_name() != "headless" and not photo.has(g) and photo.size() < 5 and (not "--bourg" in OS.get_cmdline_user_args() or g.begins_with("bourg") or g.begins_with("Centre") or g.begins_with("Le Co"))
			if ph:
				photo[g] = i
				P.x = o.x + nn.x * 0.8; P.z = o.z + nn.z * 0.8; P.y = Rues.floor_y(P.x, P.z); P.eye_y = P.y
				P.yaw = atan2(nn.x, nn.z); P.pitch = 0.0
				print("LIEU ", photo.size(), " ", snappedf(P.x, 0.1), ",", snappedf(P.z, 0.1), ",", snappedf(rad_to_deg(P.yaw), 1.0))
				await _photo("/tmp/dl/ph/vit_%d_a.png" % photo.size())
			var t0 := Grid.ray_t(o, -nn, 12.0)
			G.weapons.shoot_ray(o, -nn, {"pen": 1, "dmg": 1, "head": 1, "range": 30}, {})
			if V.cassees.has(i): faits += 1
			if Grid.ray_t(o, -nn, 12.0) > t0 + 0.4: passe += 1
			elif rates.size() < 40: rates.append([i, c.snappedf(0.1), t0, Grid.ray_t(o, -nn, 12.0)])
			if ph: await _photo("/tmp/dl/ph/vit_%d_b.png" % photo.size())
			break
	if rates.size() > 0: print("CASSÉES RATÉES ", rates.slice(0, 12))
	print("CASSE %d essais · %d cassées · %d laissent passer la balle · %s" % [n, faits, passe, photo])
	get_tree().quit()

func _photo(p: String) -> void:
	print("PHOTO ", p)
	for k in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)
