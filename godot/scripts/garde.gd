class_name Garde
## Les longs calculs du chargement dont le résultat est toujours le même (relief, forêt, herbe, lumière qui rebondit…) :
## faits une fois par tools/windows.sh (--garde) et rangés dans data/garde/, le jeu installé n'a plus qu'à les lire.
## Depuis l'éditeur, tout est recalculé : impossible d'y voir un vieux résultat.

const DIR := "res://data/garde/"
static var _d := {}
static var _lu := false

static func _nom() -> String: return DIR + "q%d.bin" % clampi(int(G.settings.quality), 0, 3)

static func prendre(k: String) -> Variant:
	if not _lu:
		_lu = true
		if not Flux.index.is_empty() and FileAccess.file_exists(_nom()):
			var v = bytes_to_var(FileAccess.get_file_as_bytes(_nom()).decompress(200_000_000, FileAccess.COMPRESSION_ZSTD))
			if v is Dictionary: _d = v
	return _d.get(k)

static func ranger(k: String, v: Variant) -> void:
	if "--garde" in OS.get_cmdline_user_args(): _d[k] = v

static func ecrire() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(_nom(), FileAccess.WRITE)
	f.store_buffer(var_to_bytes(_d).compress(FileAccess.COMPRESSION_ZSTD)); f.close()
	print("GARDE %s : %s" % [_nom(), _d.keys()])

static func vider() -> void: _d.clear()
