extends Node
## Les morceaux de zombies (têtes, avant-bras, jambes) que les armes de corps à corps détachent (melee.gd) : découpés
## une fois pour toutes dans chaque modèle, posés dans le repère de leur os → assets/gore/<modèle>_<morceau>.res
##     godot --headless --path . res://tools/morceaux.tscn
const PARTS := {"tete": "Head", "bras_g": "LeftForeArm", "bras_d": "RightForeArm", "jambe_g": "LeftLeg", "jambe_d": "RightLeg"}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/gore")
	var ids: Array = Zombie.MODELS.keys().filter(func(k): return k != "colosse")
	for t in Zombie.REELS:
		for n in Zombie.REELS[t]: ids.append("r_" + n)
	for k in ids:
		var id: String = Zombie.fiche(k).id
		if not Cat.has(id): continue
		var root: Node3D = Cat.scene(id).instantiate()
		var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
		var txt := ""
		for p in PARTS:
			var b := Poupee._find(sk, PARTS[p])
			if b < 0: continue
			var am := _coupe(root, sk, b)
			if am == null: continue
			ResourceSaver.save(am, "res://assets/gore/%s_%s.res" % [k, p], ResourceSaver.FLAG_COMPRESS)
			var n := 0
			for s in am.get_surface_count(): n += am.surface_get_array_index_len(s) / 3
			txt += " %s %d" % [p, n]
		print("MORCEAUX ", k, txt)
		root.free()
	print("MORCEAUX FIN")
	get_tree().quit()

func _sous(sk: Skeleton3D, b: int) -> Dictionary:
	var d := {b: true}
	for i in sk.get_bone_count():
		var c := i
		while c >= 0:
			if c == b: d[i] = true; break
			c = sk.get_bone_parent(c)
	return d

func _coupe(root: Node3D, sk: Skeleton3D, b: int) -> ArrayMesh:
	var sous := _sous(sk, b)
	var am := ArrayMesh.new()
	var src := []
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var sn: Skin = m.skin
		if sn == null: continue
		var dans := {}; var bind := -1
		for i in sn.get_bind_count():
			var bb := sn.get_bind_bone(i)
			if bb < 0: bb = sk.find_bone(sn.get_bind_name(i))
			if sous.has(bb): dans[i] = true
			if bb == b: bind = i
		if dans.is_empty(): continue
		var X: Transform3D = sn.get_bind_pose(bind) if bind >= 0 else sk.get_bone_global_rest(b).affine_inverse()
		for s in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(s)
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bo = a[Mesh.ARRAY_BONES]; var we = a[Mesh.ARRAY_WEIGHTS]
			if bo == null or V.is_empty(): continue
			var par: int = bo.size() / V.size()
			var ok := PackedByteArray(); ok.resize(V.size())
			for i in V.size():
				var w := 0.0
				for j in par:
					if dans.has(bo[i * par + j]): w += we[i * par + j]
				ok[i] = 1 if w > 0.5 else 0
			var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var map := {}; var idx := PackedInt32Array()
			var v2 := PackedVector3Array(); var n2 := PackedVector3Array(); var u2 := PackedVector2Array(); var t2 := PackedFloat32Array()
			var nn = a[Mesh.ARRAY_NORMAL]; var uu = a[Mesh.ARRAY_TEX_UV]; var tt = a[Mesh.ARRAY_TANGENT]
			for t in range(0, I.size(), 3):
				if ok[I[t]] + ok[I[t + 1]] + ok[I[t + 2]] < 2: continue
				for j in 3:
					var i := I[t + j]
					if not map.has(i):
						map[i] = v2.size()
						v2.append(X * V[i]); n2.append((X.basis * nn[i]).normalized())
						if uu != null: u2.append(uu[i])
						if tt != null:
							var tg := (X.basis * Vector3(tt[i * 4], tt[i * 4 + 1], tt[i * 4 + 2])).normalized()
							t2.append_array([tg.x, tg.y, tg.z, tt[i * 4 + 3]])
					idx.append(map[i])
			if idx.is_empty(): continue
			var o := []; o.resize(Mesh.ARRAY_MAX)
			o[Mesh.ARRAY_VERTEX] = v2; o[Mesh.ARRAY_NORMAL] = n2; o[Mesh.ARRAY_INDEX] = idx
			if not u2.is_empty(): o[Mesh.ARRAY_TEX_UV] = u2
			if not t2.is_empty(): o[Mesh.ARRAY_TANGENT] = t2
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
			src.append([String(m.name), s])
	if src.is_empty(): return null
	am.set_meta("src", src)
	return am
