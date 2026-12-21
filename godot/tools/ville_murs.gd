extends SceneTree
# Triangles de la ville du propriétaire : UV (×3), normale y, hauteur → binaire de float32 (lu par tools/ville_textures.py,
# qui ne cherche les vitres que sur les murs).  godot --headless --path . -s tools/ville_murs.gd -- scratch/ville_murs.bin
func _initialize() -> void:
	await process_frame
	var n: Node3D = load("res://assets/ville/ville.glb").instantiate()
	root.add_child(n)
	await process_frame
	var out := PackedFloat32Array()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var a: Array = mi.mesh.surface_get_arrays(s)
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var I = a[Mesh.ARRAY_INDEX]
			if I == null:
				I = PackedInt32Array(range(V.size()))
			var b: Basis = mi.global_transform.basis
			for t in range(0, I.size(), 3):
				var p0: Vector3 = b * V[I[t]]; var p1: Vector3 = b * V[I[t + 1]]; var p2: Vector3 = b * V[I[t + 2]]
				var nn := (p1 - p0).cross(p2 - p0)
				if nn.length() < 1e-12: continue
				nn = nn.normalized()
				var hy := maxf(maxf(p0.y, p1.y), p2.y)
				for k in 3:
					out.append(U[I[t + k]].x); out.append(U[I[t + k]].y)
				out.append(nn.y); out.append(hy)
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_buffer(out.to_byte_array())
	f.close()
	print("tris ", out.size() / 8)
	quit()
