extends SceneTree
## Audit des modèles Sketchfab (V1) : pour chaque modèle du catalogue venu de Sketchfab, ses matériaux
## (textures présentes, rugosité, métal, émission, transparence, sans lumière, couleur moyenne de la texture).
## godot --headless --path . --script tools/audit_sf.gd   →   tools/audit_sf.json + résumé dans la console

func _avg(t: Texture2D) -> Color:
	if t == null: return Color(0, 0, 0, 0)
	var img: Image = t.get_image()
	if img == null: return Color(0, 0, 0, 0)
	img = img.duplicate()
	if img.is_compressed(): img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(16, 16, Image.INTERPOLATE_BILINEAR)
	var s := Color(0, 0, 0, 0); var n := 0
	for y in 16:
		for x in 16:
			var c := img.get_pixel(x, y)
			if c.a < 0.5: continue
			s += c; n += 1
	return s / maxf(1, n) if n > 0 else Color(0, 0, 0, 0)

func _init() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/assets.json"))
	var out := {}
	var by_url := {}
	for id in d:
		var e: Dictionary = d[id]
		if e.get("source", "") != "Sketchfab": continue
		var u: String = e.get("adresse", "")
		if u != "": by_url[u] = by_url.get(u, []) + [id]
		if not ResourceLoader.exists(e.fichier):
			out[id] = {"absent": true}; continue
		var ps: PackedScene = load(e.fichier)
		var root := ps.instantiate()
		var mats := {}
		var st := [root]
		while not st.is_empty():
			var n: Node = st.pop_back()
			st.append_array(n.get_children())
			if n is MeshInstance3D and n.mesh:
				for i in n.mesh.get_surface_count():
					var m: Material = n.get_surface_override_material(i)
					if m == null: m = n.mesh.surface_get_material(i)
					if m: mats[m] = true
		var rows := []
		for m in mats:
			var r := {"type": m.get_class()}
			if m is BaseMaterial3D:
				var b := m as BaseMaterial3D
				var avg := _avg(b.albedo_texture)
				var col := b.albedo_color
				if b.albedo_texture: col = Color(avg.r * col.r, avg.g * col.g, avg.b * col.b)
				r.merge({"tex": b.albedo_texture != null, "nor": b.normal_enabled and b.normal_texture != null,
					"rough_tex": b.roughness_texture != null, "ao": b.ao_enabled, "metal": snappedf(b.metallic, 0.01),
					"metal_tex": b.metallic_texture != null, "rough": snappedf(b.roughness, 0.01),
					"emis": b.emission_enabled, "unshaded": b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED,
					"transp": b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED, "vcol": b.vertex_color_use_as_albedo,
					"col": col.to_html(false), "sat": snappedf(col.s, 0.01), "lum": snappedf(col.get_luminance(), 0.01),
					"tex_px": b.albedo_texture.get_width() if b.albedo_texture else 0})
			rows.append(r)
		out[id] = {"titre": e.get("titre", ""), "tris": e.get("triangles", 0), "mats": rows}
		root.free()
	for u in by_url:
		if by_url[u].size() > 1:
			for id in by_url[u]: out[id]["meme_source"] = by_url[u]
	var f := FileAccess.open("res://tools/audit_sf.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	f.close()
	print("AUDIT %d modèles Sketchfab" % out.size())
	quit()
