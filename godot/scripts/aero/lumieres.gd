class_name AeroLumieres
extends Node3D
## Des centaines de lampes dans l'aéroport, quelques-unes seulement allumées pour de vrai : les plus proches de l'œil
## (elles montent et baissent en douceur ; le verre des autres brille quand même).

const NB := [10, 16, 26, 36]
var M: AeroMonde
var pool: Array = []             # {l: lumière, i: lampe ou -1, k: intensité}
var cases := {}                  # carré de 24 m → lampes
var t := 0.0
var temps := 0.0
var gain := 1.0                  # plus fort la nuit

func _init(m: AeroMonde) -> void:
	M = m
	for i in M.lampes.size():
		var p: Vector3 = M.lampes[i].p; var k := Vector2i(floori(p.x / 24.0), floori(p.z / 24.0))
		if not cases.has(k): cases[k] = []
		cases[k].append(i)
	regler(2)

func regler(q: int) -> void:
	for e in pool: e.l.queue_free()
	pool.clear()
	for i in NB[q]:
		var l: Light3D = OmniLight3D.new() if i % 4 != 3 else SpotLight3D.new()
		l.visible = false; l.shadow_enabled = q >= 2 and i < 6; l.light_volumetric_fog_energy = 0.6
		add_child(l); pool.append({"l": l, "i": -1, "k": 0.0, "spot": l is SpotLight3D})

func suivre(o: Vector3, dt: float) -> void:
	t -= dt; temps += dt
	if t <= 0.0:
		t = 0.3
		var l := []; var ici: String = AeroNiveau.actuel.nom if AeroNiveau.actuel else ""
		var c := Vector2i(floori(o.x / 24.0), floori(o.z / 24.0))
		for j in range(-3, 4):
			for i in range(-3, 4):
				for n in cases.get(c + Vector2i(i, j), []):
					var a: Dictionary = M.lampes[n]
					var dv: Vector3 = a.p - o; dv.y *= 1.6
					l.append([dv.length() - a.r * 0.8 + (24.0 if a.get("n", "") != ici else 0.0), n])      # d'abord celles de l'étage
		l.sort_custom(func(a, b): return a[0] < b[0])
		var veut := {}
		var no := 0; var ns := 0; var mo := 0; var ms := 0
		for e in pool:
			if e.spot: ms += 1
			else: mo += 1
		for e in l:
			if M.lampes[e[1]].spot:
				if ns < ms: veut[e[1]] = true; ns += 1
			elif no < mo: veut[e[1]] = true; no += 1
		for e in pool:
			if e.i >= 0 and veut.has(e.i): veut.erase(e.i)
			elif e.i >= 0: e.fin = true
		for n in veut:
			for e in pool:
				if e.i < 0 and e.spot == M.lampes[n].spot:
					e.i = n; e.k = 0.0; e.fin = false
					var a: Dictionary = M.lampes[n]
					e.l.position = a.p; e.l.light_color = a.c; e.l.visible = true
					if e.spot: e.l.spot_range = a.r; e.l.spot_angle = 62.0; e.l.rotation = Vector3(-PI / 2, 0, 0); e.l.spot_attenuation = 1.0
					else: e.l.omni_range = a.r; e.l.omni_attenuation = 1.1
					break
	for e in pool:
		if e.i < 0: continue
		var a: Dictionary = M.lampes[e.i]
		e.k = move_toward(e.k, 0.0 if e.get("fin", false) else 1.0, dt * 3.0)
		var v := 1.0
		if a.vit > 0.0: v = 0.15 + 0.85 * step(sin(temps * 13.0 * a.vit + a.k) + sin(temps * 5.1 * a.vit + a.k * 3.0), 0.7)
		e.l.light_energy = a.e * e.k * v * gain
		if e.k <= 0.0 and e.get("fin", false): e.i = -1; e.l.visible = false; e.fin = false

func step(x: float, s: float) -> float: return 1.0 if x < s else 0.0
