class_name AeroFinal
extends Node3D
## Ce que l'histoire du chapitre 2 a de grand : la voiturette de l'épave, la défense de l'hôtel (trois vagues, deux haut-parleurs qui
## attirent les morts), le camion des pompiers, les épaves de la piste nord à pousser et le balisage à rallumer.

const VAGUES := [8, 11, 14]
const ENSEMBLE := 10                   # jamais plus en même temps : le PC et le joueur doivent suivre
const LEURRE_S := 12.0

var M: AeroMonde
var main
var navette: AeroVoiturette            # celle de l'épave du début
var camion: AeroCamion
var epaves: Array = []
var _feux: Array = []                  # les trois tiers de la piste [lampes, halos]
var lueur: GradientTexture2D           # le point lumineux flou (feux de piste, cibles du golf)
var _allume := [0.0, 0.0, 0.0]
var vague := 0                         # 0 = pas commencée
var a_venir := 0
var morts: Array = []                  # ceux de la vague
var pause_t := 0.0
var _sp := 0.0
var leurres := [0.0, 0.0]
var _loin := [0, 0]                    # à deux : ce que l'hôte annonce [vague, reste]
var _env := 0.0
var _hud_t := 0.0

func batir() -> void:
	navette = AeroVoiturette.new(M, {"x": -557.0, "z": -681.6, "ry": 0.9, "etat": 0}); navette.libre = true; navette.autonomie = 1500.0; navette.nom = "la voiturette de piste"
	main.add_child(navette); main.voitures.append(navette)
	camion = AeroCamion.new(M, {"x": 693.4, "z": 480.0, "ry": PI / 2.0, "etat": 0}); main.add_child(camion); main.voitures.append(camion)
	for e in [["ville/bus", -350.0, -774.0, 1.2], ["aero/traiteur", 60.0, -765.0, 1.9], ["aero/repousseur", 480.0, -772.0, 0.6]]:
		var w := AeroEpave.new(M, epaves.size(), e[0], e[1], e[2], e[3]); add_child(w); epaves.append(w)
	_balisage()

func reset() -> void:
	for e in epaves: e.remettre()
	vague = 0; a_venir = 0; morts = []; pause_t = 0.0; leurres = [0.0, 0.0]; _loin = [0, 0]; _allume = [0.0, 0.0, 0.0]
	for f in _feux: for n in f: n.multimesh.visible_instance_count = 0; n.visible = false

func vus() -> Dictionary: return main.histoire.vus

# ------------------------------------------------------------------ la défense de l'hôtel
func reste() -> int: return a_venir + morts.size()
func texte_defense() -> String:
	var v := vague; var r := reste()
	if G.reseau.invite and G.reseau.ami_la(): v = _loin[0]; r = _loin[1]
	if v == 0: return "Rejoins l'entrée de l'ascenseur de l'hôtel, au terminal 2"
	if r == 0: return "Défends l'entrée de l'hôtel · la vague %d arrive" % mini(v + 1, 3) if v < 3 else "Défends l'entrée de l'hôtel"
	return "Défends l'entrée de l'hôtel · vague %d sur 3 · reste %d" % [v, r]

func _defense(dt: float) -> void:
	var H: AeroHistoire = main.histoire; var P = G.player; var q: Dictionary = M.reperes.ascenseur_hotel
	for i in 2:
		if leurres[i] > 0.0:
			var av: float = leurres[i]; leurres[i] = maxf(0.0, av - dt)
			var r: Dictionary = M.reperes["leurre%d" % i]
			if int(av / 1.5) != int(leurres[i] / 1.5):
				Sfx.play3d("alarm", Vector3(r.x, r.y + 2.2, r.z), 2.0); G.noise(Vector3(r.x, r.y + 1.0, r.z), 60.0, "leurre")
	var d := Vector2(P.x - q.x, P.z - q.z).length()
	var ici: bool = AeroNiveau.actuel == q.n
	if G.reseau.invite and G.reseau.ami_la(): return
	if vague == 0:
		if ici and d < 22.0: vague = 1; a_venir = VAGUES[0]; pause_t = 7.0; H.dit(["c2_df1", "c2_df2"]); Sfx.play("horror_ferraille", -6.0)
		return
	if not ici or d > 95.0:                                     # parti : tout est à refaire en revenant
		if G.reseau.ami_la() and G.reseau._dist_ami(Vector2(q.x, q.z)) < 60.0: pass
		else: vague = 0; a_venir = 0; morts = []; return
	pause_t -= dt; _sp -= dt
	morts = morts.filter(func(z): return is_instance_valid(z) and not z.dead and not z.gone)
	if pause_t > 0.0: return
	if a_venir > 0 and morts.size() < ENSEMBLE and _sp <= 0.0:
		_sp = randf_range(0.5, 1.3)
		var p = _porte(Vector2(q.x, q.z))
		if p != null:
			var st: Dictionary = G.director.zombie_stats(G.director.curves(G.director.level + vague * 0.6, G.md()), G.md())
			morts.append(G.director.spawn(p.x, p.y, st)); a_venir -= 1
	if a_venir == 0 and morts.is_empty():
		if vague >= 3:
			vague = 0; H.dit(["c2_df5", "c2_df6"]); H.va(AeroHistoire.CARBURANT); G.say("L'HÔTEL EST SAUVÉ", Color("#cfe0c0")); munitions(45); G.sac.put_in("trousse"); return
		vague += 1; a_venir = VAGUES[vague - 1]; pause_t = 9.0; H.dit(["c2_df3" if vague == 2 else "c2_df4"]); munitions(24)

## Par où ils arrivent : à pied depuis le fond du hall, hors de vue.
func _porte(c: Vector2) -> Variant:
	var P = G.player; var o: Vector3 = G.camera.global_position; var y0: float = AeroNiveau.actuel.sol(c.x, c.y)
	var secours = null
	for i in 40:
		var a := randf() * TAU; var r := randf_range(22.0, 48.0); var q := c + Vector2(cos(a), sin(a)) * r
		q = Vector2(floorf(q.x) + 0.5, floorf(q.y) + 0.5)
		if absf(AeroNiveau.actuel.sol(q.x, q.y) - y0) > 0.6 or not Grid.walkable(Grid.cell_at(q.x, q.y)): continue
		if q.distance_to(Vector2(P.x, P.z)) < 16.0: continue
		var w := Grid.walk_dist(q.x, q.y)
		if w < 0.0 or w > 75.0: continue
		if secours == null: secours = q
		if not Grid.line_of_sight(o, Vector3(q.x, y0 + 1.3, q.y)): return q
	return secours

## Des balles pour les armes que l'on porte.
static func munitions(n: int) -> void:
	for g in G.player.guns:
		var c: String = G.weapons.cal(g.id)
		if c != "": G.weapons.add_loose(c, n if not g.id in ["sniper", "deagle", "saiga", "spas12", "arbalete"] else maxi(4, n / 3))

# ------------------------------------------------------------------ la piste
func degagees() -> int: return epaves.filter(func(e): return e.fini).size()
func epave_suivante() -> Variant:
	var best = null; var bd := 1e9
	for e in epaves:
		var d := Vector2(e.x - G.player.x, e.z - G.player.z).length()
		if not e.fini and d < bd: bd = d; best = e
	return best

func _piste(dt: float) -> void:
	var H: AeroHistoire = main.histoire
	for e in epaves:
		if e.fini or e.reste() > 0.0: continue
		e.fini = true; H.vus["epave%d" % e.num] = true
		Sfx.play("ui_ok"); G.say("ÉPAVE DÉGAGÉE · %d SUR 3" % degagees(), Color("#cfe0c0"))
		if degagees() < 3: H.dit(["c2_pi%d" % degagees()])
		if G.reseau.ami_la(): G.reseau.epave(e, true)
	if main.voit == camion and camion.pousse < 0.3:
		_env -= dt; _hud_t -= dt
		var e = epave_suivante()
		if e and _hud_t <= 0.0 and e.reste() > 0.0: _hud_t = 0.2; G.hud.lieu("Encore %d m" % ceili(e.reste()))
		if _env <= 0.0 and G.reseau.ami_la():
			_env = 0.1
			for w in epaves: if Vector2(w.x - camion.x, w.z - camion.z).length() < 16.0: G.reseau.epave(w, false)
	if H.etape == AeroHistoire.PISTE and degagees() == 3: H.dit(["c2_pi3"]); H.va(AeroHistoire.BALISES)

func allumees() -> int: return range(3).filter(func(i): return vus().has("balise%d" % i)).size()
func balise_suivante() -> Variant:
	var best = null; var bd := 1e9
	for i in 3:
		if vus().has("balise%d" % i): continue
		var r: Dictionary = M.reperes["balise%d" % i]; var d := Vector2(r.x - G.player.x, r.z - G.player.z).length()
		if d < bd: bd = d; best = Vector2(r.x, r.z)
	return best

func _allumer(i: int) -> void:
	var H: AeroHistoire = main.histoire
	H.vus["balise%d" % i] = true; Sfx.play("clunk", 3.0)
	var n := allumees()
	G.say("BALISAGE · %d SUR 3" % n, Color("#ffe9b0"))
	H.dit([["c2_ba1", "c2_ba2", "c2_ba3"][n - 1]])
	if n == 3 and H.etape >= AeroHistoire.BALISES: H.va(AeroHistoire.PLEIN_AVION)
	if main.essai == null: G.sauve.write.call_deferred("étape")

## Les feux de la piste nord : un point brillant et sa lueur au sol tous les 25 m, en trois tiers. Deux dessins par tiers.
func _balisage() -> void:
	var gt := GradientTexture2D.new(); gt.width = 64; gt.height = 64; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new(); gr.offsets = PackedFloat32Array([0.0, 0.12, 0.4, 1.0]); gr.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0)]); gt.gradient = gr; lueur = gt
	for t in 3:
		var x0: float = [-1250.0, -400.0, 400.0][t]; var x1: float = [-400.0, 400.0, 1250.0][t]; var l := []
		for k in range(ceili(x0 / 25.0), ceili(x1 / 25.0)):
			for e in [-32.0, 32.0]: l.append([Vector3(k * 25.0, 0.0, -770.0 + e), Color(1.0, 0.9, 0.68)])
		l.sort_custom(func(a, b): return absf(a[0].x - [-420.0, 100.0, 620.0][t]) < absf(b[0].x - [-420.0, 100.0, 620.0][t]))
		if t != 1:
			for k in 13: l.append([Vector3(-1251.0 if t == 0 else 1251.0, 0, -794.0 + k * 4.0), Color(0.2, 1.0, 0.45) if t == 0 else Color(1.0, 0.16, 0.08)])
		var f := []
		for q in 2:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
			var qm := QuadMesh.new(); qm.size = Vector2(3.4, 3.4) if q == 0 else Vector2(17, 17); mm.mesh = qm; mm.instance_count = l.size()
			for i in l.size(): mm.set_instance_transform(i, Transform3D(Basis() if q == 0 else Basis(Vector3.RIGHT, -PI / 2.0), l[i][0] + Vector3(0, 0.35 if q == 0 else 0.06, 0))); mm.set_instance_color(i, l[i][1])
			mm.visible_instance_count = 0
			var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_texture = gt; m.vertex_color_use_as_albedo = true; m.albedo_color = Color(2.2, 2.2, 2.2, 1.0) if q == 0 else Color(1, 1, 1, 0.55); m.disable_receive_shadows = true
			if q == 0: m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.visible = false; add_child(n); f.append(n)
		_feux.append(f)

# ------------------------------------------------------------------ la boucle
func interact() -> Variant:
	var H: AeroHistoire = main.histoire
	if H.etape == AeroHistoire.DEFENSE:
		for i in 2:
			if not vus().has("leurre%d" % i) and H.pres("leurre%d" % i, 1.8):
				return H._act("Allumer le haut-parleur (il attire les morts)", func(): vus()["leurre%d" % i] = true; leurres[i] = LEURRE_S; Sfx.play("clunk"))
	if H.etape >= AeroHistoire.CAMION:
		for i in 3:
			if not vus().has("balise%d" % i) and H.pres("balise%d" % i, 2.4): return H._act("Remettre le balisage en marche", _allumer.bind(i), 1.5, "balise%d" % i)
	return null

func tick(dt: float) -> void:
	var H: AeroHistoire = main.histoire
	if H.etape == AeroHistoire.DEFENSE: _defense(dt)
	_piste(dt)
	if H.etape == AeroHistoire.CAMION and main.voit is AeroCamion: H.dit(["c2_cm1", "c2_cm2"]); H.va(AeroHistoire.PISTE)
	elif H.etape == AeroHistoire.CAMION and G.reseau.conduit() is AeroCamion: H.va(AeroHistoire.PISTE)
	elif H.etape == AeroHistoire.BALISES and allumees() == 3: H.va(AeroHistoire.PLEIN_AVION)
	_eclairer(dt)
	for c in [main.voit, main.passager, G.reseau.conduit()]: if c is AeroCamion: c.ecarter(); break
	if main.voit != camion and main.passager != camion and AeroNiveau.actuel == M.dehors:
		for e in epaves:
			if absf(e.x - G.player.x) < 8.0 and absf(e.z - G.player.z) < 8.0:
				var p: Vector2 = main.voit.position_2d() if main.voit else Vector2(G.player.x, G.player.z)
				var q: Vector2 = e.repousser(p, 1.3 if main.voit else 0.36)
				if main.voit: main.voit.x = q.x; main.voit.z = q.y
				else: G.player.x = q.x; G.player.z = q.y

func _eclairer(dt: float) -> void:
	for i in 3:
		if not vus().has("balise%d" % i) or _allume[i] >= 1.0: continue
		_allume[i] = minf(1.0, _allume[i] + dt / 2.6)
		for n in _feux[i]: n.visible = true; n.multimesh.visible_instance_count = int(_allume[i] * n.multimesh.instance_count)

## Après une partie rechargée : les feux allumés, les épaves où elles étaient.
func etat() -> Array: return epaves.map(func(e): return [snappedf(e.x, 0.1), snappedf(e.z, 0.1), snappedf(e.ry, 0.01), e.fini])
func restaurer(l: Array) -> void:
	for i in mini(l.size(), epaves.size()):
		var e: AeroEpave = epaves[i]; var q: Array = l[i]
		e.x = float(q[0]); e.z = float(q[1]); e.ry = float(q[2]); e.fini = bool(q[3]); e.placer()
