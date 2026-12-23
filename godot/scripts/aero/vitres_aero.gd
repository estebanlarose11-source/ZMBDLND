extends Vitres
## Les vitres de l'aéroport (AeroMonde.vitres) à la place de celles de Bellevigne.
var M: AeroMonde
func _ready() -> void:
	super()
	L = M.vitres; _cases.clear()
	for i in L.size():
		var b: Array = L[i]
		for cx in range(floori(b[0] / 4.0), floori(b[3] / 4.0) + 1):
			for cz in range(floori(b[2] / 4.0), floori(b[5] / 4.0) + 1):
				var k := Vector2i(cx, cz)
				if not _cases.has(k): _cases[k] = PackedInt32Array()
				_cases[k].append(i)
