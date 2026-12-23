extends SceneTree
func _init() -> void: _go.call_deferred()
func _go() -> void:
	for id in ["avion", "gros", "cargo", "jet", "turbo", "tour", "voiturette", "passerelle", "escalator"]:
		var n: Node3D = load("res://assets/aero/%s.glb" % id).instantiate(); root.add_child(n)
		var P := PackedVector3Array()
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var gt: Transform3D = m.global_transform; var fa: PackedVector3Array = gt * m.mesh.get_faces(); P.append_array(fa)
		print("== ", id)
		var ax := 2 if id != "jet" and id != "voiturette" and id != "tour" else (1 if id == "tour" else 0)
		var lo := 1e9; var hi := -1e9
		for v in P: lo = minf(lo, v[ax]); hi = maxf(hi, v[ax])
		for k in 14:
			var a := lerpf(lo, hi, k / 14.0); var b := lerpf(lo, hi, (k + 1) / 14.0)
			var ymin := 1e9; var ymax := -1e9; var wx := 0.0; var bx := Vector2(1e9, -1e9); var bz := Vector2(1e9, -1e9)
			for v in P:
				if v[ax] < a or v[ax] > b: continue
				bx.x = minf(bx.x, v.x); bx.y = maxf(bx.y, v.x); bz.x = minf(bz.x, v.z); bz.y = maxf(bz.y, v.z)
				var lat := v.x if ax == 2 else v.z
				if absf(lat) < (3.6 if id == "gros" else 1.2): ymin = minf(ymin, v.y); ymax = maxf(ymax, v.y)
			print("  %.1f..%.1f  y %.2f %.2f  x %.2f %.2f z %.2f %.2f" % [a, b, ymin, ymax, bx.x, bx.y, bz.x, bz.y])
		n.free()
	quit()
