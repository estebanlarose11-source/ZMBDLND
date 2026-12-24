class_name AeroMissions
extends Node3D
## Les dix quêtes de l'aéroport, à faire quand on veut. Leur état tient en clés dans histoire.vus (« m:<id> » : commencée,
## « m:<id>:<étape> », « m:<id>:fin ») : on n'en retire jamais, donc la sauvegarde et le jeu à deux les partagent sans rien de plus.
## Les récompenses se donnent une fois par joueur (recus). Le journal (touche J) les liste, on y choisit celle que l'écran suit.

const LISTE := {
	"pull": ["Le pull jaune", "Dans l'hôtel, une mère cherche quelqu'un."],
	"objets": ["Objets trouvés", "Des affaires oubliées traînent dans les terminaux et le Satellite."],
	"rex": ["Rex", "Quelque chose gémit au poste de sûreté du terminal 1."],
	"boites": ["Les boîtes orange", "Les avions écrasés ont encore une histoire à raconter."],
	"navette": ["La navette de Julien", "L'atelier du dépôt pourrait encore servir."],
	"prix": ["Le grand prix du tarmac", "Un damier est peint au sol, à la sortie du dépôt."],
	"douanes": ["Le coffre des douanes", "Les douaniers cachaient un code en trois morceaux."],
	"infirmerie": ["Trois caisses pour l'infirmerie", "L'infirmerie de l'hôtel manque de tout."],
	"swing": ["Le swing du toit", "Quelqu'un a laissé un sac de golf sur la terrasse de l'hôtel."],
	"boum": ["Le grand boum", "Une citerne pleine attend, au dépôt de carburant."],
}
const BUTIN := {"pull": "+25 VIE MAXIMUM", "objets": "UN PISTOLET-MITRAILLEUR", "rex": "REX TE SUIT", "boites": "TROUSSES ET MUNITIONS", "navette": "LA NAVETTE EST PRÊTE", "prix": "MUNITIONS",
	"douanes": "UNE ARBALÈTE", "infirmerie": "SOINS GRATUITS À L'INFIRMERIE", "swing": "TROUSSES ET CIGARETTES", "boum": "MUNITIONS"}
const PIECES := {"pare": ["le pare-buffle", "hangar2", -9.0, 14.0], "phares": ["les gros phares", "fret2", 10.0, 12.0], "moteur": ["le moteur gonflé", "hangar1", 8.0, 12.0]}
const CIBLES := [Vector2(218, 372), Vector2(252, 392), Vector2(268, 352)]
const MEDAILLES := [[140.0, "OR"], [165.0, "ARGENT"], [200.0, "BRONZE"]]
const BOUM := Vector2(951.0, 535.0)

var M: AeroMonde
var main
var suivie := ""
var recus := {}
var prises: Array = []                 # ce qui se prend, se lit, s'ouvre {cle, p, n, node, mark, t, f, h, r, si}
var lina: AeroSuiveur
var rex: AeroSuiveur
var citerne: Node3D
var _nb := -1
var _bip := 0.0
# le grand prix
var course := -1.0
var _pass := 0
var _attente := 0.0
# le golf
var golf := false
var force := -1.0
var balle: Dictionary = {}
var _bnode: MeshInstance3D
var _cible_n: Array = []
# le grand boum
var appat := 0.0
var _appele := 0

func vus() -> Dictionary: return main.histoire.vus
func a(k: String) -> bool: return vus().has("m:" + k)
func finie(id: String) -> bool: return a(id + ":fin")
func compte(id: String, l: Array) -> int: return l.filter(func(k): return a(id + ":" + str(k))).size()

func batir() -> void:
	var D: Dictionary = AeroHistoire.donnees().missions
	# 1. Lina, porte C 14
	var pl: Dictionary = main.place("jeteeC", 1.5, 3.0)
	lina = AeroSuiveur.new("lina"); add_child(lina); lina.set_meta("d", [Vector2(pl.p.x, pl.p.z), pl.n, M.reperes.jeteeC.yaw + PI])
	# 3. Rex
	pl = main.place("surete1", -1.8, 4.0)
	rex = AeroSuiveur.new("rex"); add_child(rex); rex.set_meta("d", [Vector2(pl.p.x, pl.p.z), pl.n, M.reperes.surete1.yaw + PI])
	# 2. les objets trouvés
	var ou := [["jeteeB", 2.0, 5.0], ["satellite", 3.0, 6.0], ["jeteeA", -2.0, 5.0], ["bas1", 2.5, 4.0], ["vue_t2", 2.4, 1.6], ["jardin", 3.4, 3.2]]
	for i in 6:
		var o: Array = D.objets[i]
		_prise("objets:" + o[0], "aero/" + o[0], ou[i], "Ramasser : " + o[1].to_lower(), _objet.bind(o))
	# 4. les boîtes orange, près des avions écrasés
	var bo := [Vector2(-52, -640), Vector2(262, 668), Vector2(-1030, -528), Vector2(-948, 84), Vector2(548, 726)]
	for i in 5: _prise("boites:%d" % i, "aero/boite_orange", bo[i], "Prendre l'enregistreur de vol", _boite.bind(i, D.boites[i]))
	# 5. les pièces de la navette
	for k in PIECES: _prise("navette:" + k, {"pare": "ph/old_military_crate", "phares": "aero/carton_grand", "moteur": "craft/batterie_l"}[k], PIECES[k].slice(1), "Prendre " + PIECES[k][0], _piece.bind(k), 0.6)
	# 7. les douanes : trois papiers et le coffre
	var pa := [["fret1", 6.0, 6.0], ["bureau_navettes", 1.6, 1.2], ["labo", -1.6, 1.6]]
	for i in 3: _prise("douanes:%d" % i, "", pa[i], "Lire : " + String(D.douanes[i].titre), _papier.bind(i, D.douanes[i]))
	_prise("douanes:fin", "aero/coffre", ["bas1", -3.0, 5.0], "", _coffre, 1.5, true)
	# 8. les caisses de l'infirmerie
	var ca := [["pharmacie1", 1.8, 1.4], ["pompiers", -3.0, 5.0], ["surete2", -1.6, 1.4]]
	for i in 3: _prise("infirmerie:%d" % i, "ph/medical_box", ca[i], "Prendre la caisse médicale", _caisse.bind(i))
	# 9. les fûts du practice
	for c in CIBLES:
		var f := M.modele("aero/futs_bleus", 1.0, 350.0); f.position = Vector3(c.x, M.dehors.sol(c.x, c.y), c.y); add_child(f)
		var l := OmniLight3D.new(); l.position.y = 2.4; l.omni_range = 9.0; l.light_energy = 2.5; l.light_color = Color(1.0, 0.75, 0.25); f.add_child(l)
		var b := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.16; s.height = 0.32; b.mesh = s; b.position.y = 1.4; var mt := StandardMaterial3D.new(); mt.emission_enabled = true; mt.emission = l.light_color; mt.emission_energy_multiplier = 8.0; b.material_override = mt; f.add_child(b)
		var ha := MeshInstance3D.new(); var qh := QuadMesh.new(); qh.size = Vector2(9, 9); ha.mesh = qh; ha.position.y = 1.8; ha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ha.visibility_range_end = 320.0
		var mh := StandardMaterial3D.new(); mh.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mh.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mh.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; mh.albedo_texture = main.final.lueur; ha.material_override = mh; f.add_child(ha)      # on les voit du toit
		_cible_n.append([l, mt, mh])
	_bnode = MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.05; sp.height = 0.1; _bnode.mesh = sp; var mb := StandardMaterial3D.new(); mb.emission_enabled = true; mb.emission = Color.WHITE; mb.emission_energy_multiplier = 1.5; _bnode.material_override = mb; _bnode.visible = false; add_child(_bnode)
	# 10. la citerne pleine
	citerne = M.modele("aero/citerne"); citerne.position = Vector3(BOUM.x, M.dehors.sol(BOUM.x, BOUM.y), BOUM.y); add_child(citerne); M.dehors.boite(BOUM, Vector2(2.8, 14.8), 0.0, 3.0)

## Un objet à prendre : près d'un repère [nom, côté, devant] ou en un point des pistes.
func _prise(cle: String, id: String, ou, t: String, f: Callable, hold := 0.0, reste := false) -> void:
	var p: Vector3; var n: AeroNiveau = M.dehors; var ry := 0.6
	if ou is Vector2: var q := _degage(ou); p = Vector3(q.x, n.sol(q.x, q.y), q.y)
	else:
		if not M.reperes.has(ou[0]): push_warning("mission %s : pas de repère %s" % [cle, ou[0]]); return
		var w: Dictionary = main.place(ou[0], ou[1], ou[2]); p = w.p; n = w.n; ry = M.reperes[ou[0]].yaw
	var g := Node3D.new(); g.position = p; g.rotation.y = ry; add_child(g)
	if id == "":
		var mi := MeshInstance3D.new(); mi.mesh = Bloc.box(Vector3(0.21, 0.004, 0.297), 0.001); mi.position.y = 0.01; var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.93, 0.9, 0.76); mt.roughness = 0.95; mi.material_override = mt; g.add_child(mi)
	else: g.add_child(M.modele(id, 1.0, 120.0))
	var k: Label3D = G.docs._marker(p + Vector3(0, 0.55 if not reste else 1.5, 0)); k.modulate.a = 0.75; k.visible = false
	if id == "aero/boite_orange":
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.4, 0.1); l.omni_range = 5.0; l.light_energy = 0.0; l.position.y = 0.5; g.add_child(l); g.set_meta("l", l)
	if reste: n.boite(Vector2(p.x, p.z), Vector2(0.8, 1.0), ry, 1.3)
	prises.append({"cle": cle, "p": p, "n": n, "node": g, "mark": k, "t": t, "f": f, "h": hold, "reste": reste})

func _degage(c: Vector2) -> Vector2:
	for r in 14:
		for i in 12:
			var q := c + Vector2.from_angle(i * TAU / 12.0) * r
			if Grid.collide(q, 0.9).distance_to(q) < 0.01 and Grid.walkable(Grid.cell_at(q.x, q.y)): return q
	return c

func reset() -> void:
	suivie = ""; recus.clear(); _nb = -1; course = -1.0; _pass = 0; golf = false; force = -1.0; balle = {}; appat = 0.0; _appele = 0; _bnode.visible = false
	for s in [lina, rex]: var d: Array = s.get_meta("d"); s.suit = false; s.poser(d[0], d[1], d[2])
	rex.geste("dort", 0.0)
	citerne.visible = true; citerne.rotation = Vector3.ZERO
	partager()

func restaurer(r: Array, s: String) -> void:
	recus.clear()
	for k in r: recus[k] = true
	suivie = s; _nb = -1; partager()
	if recus.has("pull"): G.player.hp_max = maxf(G.player.hp_max, 125.0)

# ------------------------------------------------------------------ avancer
func ouvrir(id: String) -> void:
	if a(id): return
	vus()["m:" + id] = true; suivie = id
	G.hud._on_message("NOUVELLE QUÊTE · " + String(LISTE[id][0]).to_upper(), Color("#8fd0ff")); Sfx.play("ui_ok", -4.0)
	partager()
func noter(id: String, k: String) -> void:
	ouvrir(id); vus()["m:%s:%s" % [id, k]] = true; suivie = id if not finie(id) else suivie; partager()
func finir(id: String) -> void:
	if finie(id): return
	ouvrir(id); vus()["m:%s:fin" % id] = true; partager()
	if main.essai == null: G.sauve.write.call_deferred("étape")

## Remet le monde d'accord avec les clés (partie rechargée, ou avancée par l'autre joueur) et donne ce qui est dû.
func partager() -> void:
	var v := vus()
	if v.size() == _nb: return
	_nb = v.size()
	for q in prises:
		var pris: bool = v.has("m:" + q.cle)
		if not q.reste: q.node.visible = not pris
	if a("pull:lina") and not finie("pull"): lina.suit = true
	if finie("pull"):
		lina.suit = false; var r: Dictionary = M.reperes.survivant0; lina.poser(Vector2(r.x - cos(r.yaw) * 0.9, r.z + sin(r.yaw) * 0.9), r.n, r.yaw + PI)
	if finie("rex"): rex.suit = true
	for i in 3: var ok := a("swing:%d" % i); _cible_n[i][0].light_color = Color(0.2, 1.0, 0.4) if ok else Color(1.0, 0.75, 0.25); _cible_n[i][1].emission = _cible_n[i][0].light_color; _cible_n[i][2].albedo_color = _cible_n[i][0].light_color
	for k in v:
		if String(k).begins_with("m:navette:m:"):
			var e := String(k).split(":"); main.voitures[int(e[4])].monter_piece(e[3])
	if finie("boum"): _brulee()
	for id in LISTE: if finie(id) and not recus.has(id): _donner(id)

func _donner(id: String) -> void:
	recus[id] = true
	var P = G.player
	match id:
		"pull": P.hp_max = maxf(P.hp_max, 125.0); P.hp = P.hp_max
		"objets": G.weapons.take_gun("kdw"); AeroFinal.munitions(60)
		"boites": AeroFinal.munitions(90); for i in 3: G.sac.put_in("trousse")
		"prix": AeroFinal.munitions(90 if a("prix:0") else (60 if a("prix:1") else 30))
		"douanes": G.weapons.take_gun("arbalete"); G.weapons.add_loose(G.weapons.cal("arbalete"), 14)
		"infirmerie": P.hp = P.hp_max; G.sac.put_in("dose")
		"swing": G.sac.put_in("cigarettes", 2); G.sac.put_in("trousse"); G.sac.put_in("trousse")
		"boum": AeroFinal.munitions(120 if a("boum:beau") else 40)
	G.hud._on_message("QUÊTE TERMINÉE · " + String(LISTE[id][0]).to_upper(), Color("#a8f0a0")); G.hud.lieu(BUTIN[id]); Sfx.play("ui_ok", 0.0)
	if suivie == id:
		suivie = ""
		for k in LISTE: if a(k) and not finie(k): suivie = k; break

## La quête suivante dans le journal (celle que l'écran montre).
func changer_suivie(id := "") -> void:
	var l := LISTE.keys().filter(func(k): return a(k) and not finie(k)); l.append("")
	suivie = id if id != "" and id != suivie else ("" if id != "" else l[(l.find(suivie) + 1) % l.size()]); Sfx.play("tick", -8.0)

# ------------------------------------------------------------------ où en est-on
## [ce qu'il faut faire, où aller (Vector2 ou null)]
func etat(id: String) -> Array:
	var P := Vector2(G.player.x, G.player.z)
	match id:
		"pull":
			if a("pull:lina"): return ["Ramène Lina à sa mère, à l'hôtel", _rep("survivant0")]
			return ["Cherche une petite fille au pull jaune, porte C 14", _rep("jeteeC")]
		"objets":
			var n := compte(id, AeroHistoire.donnees().missions.objets.map(func(o): return o[0]))
			if n == 6 or (n >= 3 and not a("objets:trois")): return ["Rapporte les objets à la dame de l'étagère, à l'hôtel · %d sur 6" % n, _rep("survivant2")]
			return ["Retrouve les affaires des voyageurs · %d sur 6" % n, _pres_prise(id)]
		"rex": return ["Approche le chien, doucement", _rep("surete1")]
		"boites": return ["Ramasse les enregistreurs des avions écrasés · %d sur 5" % compte(id, range(5)), _pres_prise(id)]
		"navette":
			var m := PIECES.keys().filter(func(k): return a("navette:" + k) and not _monte(k))
			var n := PIECES.keys().filter(_monte).size()
			if m.size() + n == 3 or m.size() > 0 and _pres_prise(id) == null: return ["Gare une voiturette à l'atelier et monte les pièces · %d sur 3" % n, _rep("atelier")]
			return ["Trouve les pièces : hangar 1, hangar 2, fret B · %d sur 3" % (m.size() + n), _pres_prise(id)]
		"prix":
			if course >= 0.0: return ["Fonce ! · %s" % _temps(course), _porte_prix()]
			return ["En voiturette, arrête-toi sur le damier du dépôt (moins de 3 min 20)", _rep("depart_prix")]
		"douanes":
			var n := compte(id, range(3))
			if n == 3: return ["Ouvre le coffre, aux arrivées du terminal 1 · 4 1 7", _rep("bas1")]
			return ["Trouve les chiffres du code · %d sur 3 (%s)" % [n, "fret A, bureau du dépôt, laboratoire"], _pres_prise(id)]
		"infirmerie":
			var n := compte(id, range(3))
			if n == 3: return ["Porte les caisses à l'infirmerie de l'hôtel", _rep("infirmerie")]
			return ["Trouve des caisses médicales : pharmacie du terminal 1, pompiers, sûreté · %d sur 3" % n, _pres_prise(id)]
		"swing": return ["Touche les trois fûts depuis le tapis vert de la terrasse · %d sur 3" % compte(id, range(3)), _rep("swing")]
		"boum":
			if appat > 0.0: return ["Éloigne-toi à plus de 25 m, puis tire sur la citerne" if P.distance_to(BOUM) < 25.0 else "Ils arrivent… tire sur la citerne quand tu veux", main.histoire.vers(BOUM.x, BOUM.y, M.dehors)]
			return ["Accroche une alarme à la citerne pleine, au dépôt de carburant", _rep("boum")]
	return ["", null]

func _rep(r: String) -> Variant:
	if not M.reperes.has(r): return null
	var q: Dictionary = M.reperes[r]; return main.histoire.vers(q.x, q.z, q.n)
func _pres_prise(id: String) -> Variant:
	var best = null; var bd := 1e9
	for q in prises:
		if not String(q.cle).begins_with(id + ":") or a(q.cle) or q.reste: continue
		var d := Vector2(q.p.x - G.player.x, q.p.z - G.player.z).length() + (0.0 if q.n == AeroNiveau.actuel else 60.0)
		if d < bd: bd = d; best = q
	return main.histoire.vers(best.p.x, best.p.z, best.n) if best else null
func ligne() -> Array:
	if suivie == "" or finie(suivie): return []
	var e := etat(suivie); return [LISTE[suivie][0], e[0], e[1]]
static func _temps(t: float) -> String: return "%d:%04.1f" % [int(t / 60.0), fmod(t, 60.0)]

# ------------------------------------------------------------------ parler, prendre
func parler(g: Dictionary) -> void:
	var H: AeroHistoire = main.histoire; var i := int(String(g.rep).trim_prefix("survivant")); var l: String = g.ligne
	var n := compte("objets", AeroHistoire.donnees().missions.objets.map(func(o): return o[0]))
	if i == 0 and finie("pull"): l = "c2_sv5"
	elif i == 2 and n == 6 and not finie("objets"): l = "c2_ob2"
	g.h.dire(l, float(G.radio.lines[l].dur)); H.dit([l])
	match i:
		0: ouvrir("pull")
		1: ouvrir("swing")
		2:
			ouvrir("objets")
			if n >= 3 and not a("objets:trois"): vus()["m:objets:trois"] = true; for k in 2: G.sac.put_in("trousse"); G.hud.lieu("2 trousses de soin")
			if n == 6: finir("objets")
		3: ouvrir("infirmerie")
		4: ouvrir("boum")

func _objet(o: Array) -> void:
	noter("objets", o[0]); Sfx.play("pickup"); G.hud.lieu(o[2]); main.histoire.dit(["c2_ob1"])
func _boite(i: int, t: Dictionary) -> void:
	noter("boites", str(i))
	if i == 0 or compte("boites", range(5)) == 1: main.histoire.dit(["c2_bo1"])
	G.docs.read({"id": "boite%d" % i, "kind": "dossier", "titre": t.titre, "entete": t.titre + "  ·  " + t.entete, "texte": t.texte, "found": true, "mark": null, "node": null, "on": "sur"})
	if compte("boites", range(5)) == 5: main.histoire.dit(["c2_bo2"]); finir("boites")
func _piece(k: String) -> void:
	noter("navette", k); Sfx.play("pickup"); G.say(String(PIECES[k][0]).to_upper(), Color("#e8d8a8")); main.histoire.dit(["c2_na1"])
func _papier(i: int, t: Dictionary) -> void:
	noter("douanes", str(i))
	G.docs.read({"id": "douane%d" % i, "kind": "note", "titre": t.titre, "entete": t.entete, "texte": t.texte, "found": true, "mark": null, "node": null, "on": "sur"})
func _coffre() -> void:
	ouvrir("douanes"); Sfx.play("casier_0", 2.0); main.histoire.dit(["c2_do7"]); finir("douanes")
func _caisse(i: int) -> void:
	noter("infirmerie", str(i)); Sfx.play("pickup"); G.say("CAISSE MÉDICALE · %d SUR 3" % compte("infirmerie", range(3)), Color("#e8d8a8"))
func _monte(k: String) -> bool:
	for e in vus(): if String(e).begins_with("m:navette:m:%s:" % k): return true
	return false

func interact() -> Variant:
	var H: AeroHistoire = main.histoire; var P = G.player
	if golf: return {"text": func(): return G.shop.key() + "  Poser le club", "use": func(): golf = false; force = -1.0}
	if AeroNiveau.actuel == lina.niv and not a("pull:lina") and Vector2(lina.x - P.x, lina.z - P.z).length() < 2.4:
		return H._act("Parler à la petite fille", func(): lina.h.dire("c2_pj1", 4.0); H.dit(["c2_pj1", "c2_pj2", "c2_pj3"]); noter("pull", "lina"))
	if AeroNiveau.actuel == rex.niv and not finie("rex") and Vector2(rex.x - P.x, rex.z - P.z).length() < 2.2:
		return H._act("Tendre la main au chien", func(): H.dit(["c2_rx1", "c2_rx2", "c2_rx3"]); rex.geste("content", 0.4); finir("rex"), 1.2, "rex")
	if AeroNiveau.actuel == M.reperes.swing.n and H.pres("swing", 1.8) and not finie("swing"): return H._act("Prendre un club de golf", func(): ouvrir("swing"); golf = true; force = -1.0; G.hud.lieu("Maintiens le tir pour doser, relâche pour frapper"))
	if H.pres("infirmerie", 2.8):
		if a("infirmerie") and compte("infirmerie", range(3)) == 3 and not finie("infirmerie"): return H._act("Donner les trois caisses", func(): H.dit(["c2_if1"]); finir("infirmerie"))
		if finie("infirmerie") and (P.hp < P.hp_max - 1.0 or G.bless.bleed > 0): return H._act("Se faire soigner", func(): P.hp = P.hp_max; G.bless.bleed = 0; Sfx.play("pickup"), 2.0, "soin")
	if AeroNiveau.actuel == M.dehors:
		if H.pres("atelier", 9.0):
			var v = main.voiturette_proche(true, 14.0); var m := PIECES.keys().filter(func(k): return a("navette:" + k) and not _monte(k))
			if not a("navette"): return H._act("Regarder l'atelier", func(): H.dit(["c2_na0"]); ouvrir("navette"))
			if m.size() > 0:
				if v == null or v is AeroCamion: return {"text": func(): return "Approche une voiturette de l'atelier pour monter les pièces", "use": func(): Sfx.play("deny", -6.0)}
				# toujours sur la même voiturette
				var i: int = main.voitures.find(v)
				for e in vus(): if String(e).begins_with("m:navette:m:"): i = int(String(e).split(":")[4])
				return H._act("Monter " + PIECES[m[0]][0], func():
					vus()["m:navette:m:%s:%d" % [m[0], i]] = true; Sfx.play("horror_ferraille", -8.0, 1.3); partager()
					if PIECES.keys().all(_monte): H.dit(["c2_na2"]); finir("navette"), 2.5, "piece")
		if not finie("boum") and appat <= 0.0 and Vector2(P.x - BOUM.x, P.z - BOUM.y).length() < 8.5 and absf(P.x - BOUM.x) < 3.4:
			return H._act("Accrocher l'alarme à la citerne", func(): H.dit(["c2_gb0", "c2_gb1"]); ouvrir("boum"); alarme(); Sfx.play("clunk"); if G.reseau.ami_la(): G.reseau.citerne(), 2.0, "alarme")
	var best = null; var bd := 1.9; var vue := Vector2(-sin(P.yaw), -cos(P.yaw))
	for q in prises:
		if q.n != AeroNiveau.actuel or a(q.cle): continue
		var w := Vector2(q.p.x - P.x, q.p.z - P.z); var d := w.length()
		if d < bd and absf(q.p.y - P.y) < 1.6 and (d < 0.6 or w.normalized().dot(vue) > 0.3): bd = d; best = q
	if best == null: return null
	if best.cle == "douanes:fin":
		var n := compte("douanes", range(3))
		if n < 3: return {"text": func(): return "Coffre des douanes · il manque %d chiffre%s" % [3 - n, "s" if n < 2 else ""], "use": func(): Sfx.play("deny", -6.0); if not a("douanes"): H.dit(["c2_do6"]); ouvrir("douanes")}
		return H._act("Composer 4 · 1 · 7", _coffre, 1.5, "coffre")
	return H._act(best.t, best.f, best.h, best.cle)

# ------------------------------------------------------------------ le golf : tir maintenu = force, relâché = frappe
func commandes(I, dt: float) -> bool:
	if not golf: return false
	var r: Dictionary = M.reperes.swing
	if not G.player.alive or AeroNiveau.actuel != r.n or finie("swing"): golf = false; return false
	G.player.x = r.x; G.player.z = r.z; G.player.vx = 0.0; G.player.vz = 0.0
	if balle.is_empty():
		if I.fire: force = 0.0 if force < 0.0 else force + dt * 0.75
		elif force >= 0.0: _frapper(dose()); force = -1.0
	I.mx = 0.0; I.mz = 0.0
	for k in ["jump_p", "sprint_p", "sprint_k", "fire", "fire_p", "ads", "reload_p", "swap_p", "knife_p", "melee_p", "throw_p"]: I.set(k, false)
	return true
func dose() -> float: return 0.0 if force < 0.0 else 1.0 - absf(1.0 - fmod(force, 2.0))
func _frapper(k: float) -> void:
	var P = G.player; var b := Basis(Vector3.UP, P.yaw) * Basis(Vector3.RIGHT, 0.62)
	balle = {"p": Vector3(P.x, P.y + 0.1, P.z) + b * Vector3(0.2, 0, -0.6), "v": b * Vector3(0, 0, -1) * lerpf(14.0, 44.0, k), "t": 0.0}
	Sfx.play("batte" if Sfx.pick("batte") else "zhit", -6.0, 1.7); _bnode.visible = true
func _balle(dt: float) -> void:
	balle.v.y -= 9.8 * dt; balle.p += balle.v * dt; balle.t += dt; _bnode.position = balle.p
	_bnode.scale = Vector3.ONE * clampf(G.camera.global_position.distance_to(balle.p) * 0.05, 1.0, 9.0)      # on la suit des yeux de loin
	if balle.p.y > M.dehors.sol(balle.p.x, balle.p.z) and balle.t < 12.0: return
	var q := Vector2(balle.p.x, balle.p.z); var bd := 1e9; var i := -1
	for c in 3: if q.distance_to(CIBLES[c]) < bd: bd = q.distance_to(CIBLES[c]); i = c
	balle = {}; _bnode.visible = false
	if bd < 7.0:
		Sfx.play("clunk", 2.0, 1.5)
		if a("swing:%d" % i): G.hud.lieu("Celui-là est déjà touché")
		else: noter("swing", str(i)); G.say("DANS LE MILLE · %d SUR 3" % compte("swing", range(3)), Color("#cfe0c0"))
		if compte("swing", range(3)) == 3: main.histoire.dit(["c2_sw1"]); finir("swing")
	else: G.hud.lieu("À %d m du fût %s" % [int(bd), "· trop fort" if q.distance_to(Vector2(G.player.x, G.player.z)) > CIBLES[i].distance_to(Vector2(G.player.x, G.player.z)) else "· trop court"])

# ------------------------------------------------------------------ le grand prix
const PORTES := [Vector2(-875, 180), Vector2(-604, 174), Vector2(-604, 212), Vector2(-204, 212), Vector2(-204, 97), Vector2(-86, 97)]
func _porte_prix() -> Vector2: return PORTES[mini(_pass, PORTES.size() - 1)]
func _prix(dt: float) -> void:
	var v = main.voit
	if v == null or v is AeroCamion:
		if course >= 0.0: course = -1.0; G.hud.lieu("Course abandonnée")
		_attente = 0.0; return
	var p := Vector2(v.x, v.z)
	if course < 0.0:
		if p.distance_to(Vector2(-875, 322)) > 6.0: _attente = 0.0; return
		if absf(v.v) > 0.6: _attente = 0.0; return
		if _attente == 0.0 and not finie("prix"): ouvrir("prix")
		var av := _attente; _attente += dt
		for k in 3: if av < 1.0 + k and _attente >= 1.0 + k: G.say(str(3 - k), Color("#ffe08a")); Sfx.play("tick", 0.0)
		if _attente >= 4.0:
			_attente = 0.0; course = 0.0; _pass = 0; G.say("PARTEZ !", Color("#a8f0a0")); Sfx.play("ui_ok", 3.0)
			if not a("prix:fin"): main.histoire.dit(["c2_gp1", "c2_gp2"])
		return
	course += dt
	if p.distance_to(PORTES[_pass]) > 13.0: return
	_pass += 1
	if _pass < PORTES.size(): Sfx.play("tick", 2.0); return
	var t := course; course = -1.0; var m := -1
	for k in 3: if t <= MEDAILLES[k][0]: m = k; break
	if m < 0: G.say("%s · IL FAUT MOINS DE 3 MIN 20" % _temps(t), Color("#ffb0a0")); return
	G.say("%s · MÉDAILLE %s" % [_temps(t), ("D'" if MEDAILLES[m][1] in ["OR", "ARGENT"] else "DE ") + MEDAILLES[m][1]], Color("#ffe08a"))
	if m == 0: main.histoire.dit(["c2_gp3"])
	if finie("prix") and not a("prix:%d" % m): AeroFinal.munitions(40)
	noter("prix", str(m)); finir("prix")

# ------------------------------------------------------------------ le grand boum
func alarme() -> void: appat = 90.0; _appele = 16
func _boum(dt: float) -> void:
	var P = G.player; var d := Vector2(P.x - BOUM.x, P.z - BOUM.y).length()
	var seul: bool = d > 160.0 or AeroNiveau.actuel != M.dehors
	if seul and not (G.reseau.ami_la() and G.reseau._dist_ami(BOUM) < 160.0): appat = 0.0; return
	var av := appat; appat -= dt
	var hote: bool = not (G.reseau.invite and G.reseau.ami_la())
	if hote and int(av / 1.6) != int(appat / 1.6):
		Sfx.play3d("alarm", Vector3(BOUM.x, 2.0, BOUM.y), 3.0); G.noise(Vector3(BOUM.x + randf_range(-3, 3), 1.0, BOUM.y + [9.0, -9.0].pick_random()), 90.0, "leurre")
		for zb in G.zombies: if zb.state == "erre" and zb.alert_t > 0.0 and Vector2(zb.x - BOUM.x, zb.z - BOUM.y).length() > 9.0: zb.hunter = true      # l'alarme les affole : ils pressent le pas
	if hote and _appele > 0 and int(av / 0.6) != int(appat / 0.6) and G.zombies.size() < 24:
		for k in 8:
			var q := BOUM + Vector2.from_angle(randf() * TAU) * randf_range(28.0, 46.0); var dp := q.distance_to(Vector2(P.x, P.z))
			if not Grid.walkable(Grid.cell_at(q.x, q.y)) or dp < 22.0 or Grid.collide(q, 0.4).distance_to(q) > 0.02: continue
			if dp < 45.0 and Grid.line_of_sight(G.camera.global_position, Vector3(q.x, 1.3, q.y)): continue
			var st: Dictionary = G.director.zombie_stats(G.director.curves(G.director.level, G.md()), G.md()); st.erre = true
			G.director.spawn(q.x, q.y, st); _appele -= 1; break
	if appat <= 0.0: G.hud.lieu("L'alarme s'est tue : accroche-la de nouveau"); return
	if not seul and d > 24.0 and G.time - G.shot_t < 0.06:
		var o: Vector3 = G.camera.global_position; var u: Vector3 = -G.camera.global_transform.basis.z
		if AABB(Vector3(BOUM.x - 1.6, 0.0, BOUM.y - 7.6), Vector3(3.2, 3.4, 15.2)).intersects_segment(o, o + u * 160.0): _exploser()

func _exploser() -> void:
	appat = 0.0; var p := Vector3(BOUM.x, 1.4, BOUM.y)
	var n: int = G.zombies.filter(func(z): return not z.dead and AABB(Vector3(BOUM.x - 14.0, -2, BOUM.y - 20.0), Vector3(28, 6, 40)).has_point(Vector3(z.x, 0, z.z))).size()
	for k in 3: G.bricole._explode(p + Vector3(0, 0, (k - 1) * 6.0), {"splash": 17.0, "sdmg": 1400.0})
	G.noise(p, 140.0, "tir")
	if n >= 8: vus()["m:boum:beau"] = true
	G.say("%d MORTS D'UN COUP" % n, Color("#ffb060")); main.histoire.dit(["c2_gb2" if n >= 8 else "c2_gb3"]); finir("boum")
var _brule := false
func _brulee() -> void:
	citerne.rotation = Vector3(0, 0.12, 0.05)
	var noir := StandardMaterial3D.new(); noir.albedo_color = Color(0.045, 0.04, 0.038); noir.roughness = 0.95
	for m in citerne.get_children(): m.material_override = noir
	if _brule: return
	_brule = true
	var f := AeroFeu.new(Vector3(BOUM.x, 1.2, BOUM.y), 2.6); main.add_child(f); f.prepare(); main.feux.append(f)

# ------------------------------------------------------------------ la boucle
func tick(dt: float) -> void:
	var P = G.player; var H: AeroHistoire = main.histoire
	lina.tick(dt, 1 if rex.suit else 0); rex.tick(dt, 0)
	if lina.suit and M.reperes.survivant0.n == AeroNiveau.actuel and H.pres("survivant0", 5.0) and not finie("pull"):
		H.dit(["c2_pj4", "c2_pj5"]); finir("pull")
	if not rex.suit and rex.visible and Vector2(rex.x - P.x, rex.z - P.z).length() < 9.0 and not a("rex"): ouvrir("rex")
	_prix(dt)
	if not balle.is_empty(): _balle(dt)
	if appat > 0.0: _boum(dt)
	_bip -= dt; var bip := _bip <= 0.0
	if bip: _bip = 1.6
	for q in prises:
		var d := Vector2(q.p.x - P.x, q.p.z - P.z).length(); var la: bool = q.n == AeroNiveau.actuel and not a(q.cle)
		q.mark.visible = la and d < 7.0
		if q.node.has_meta("l"):
			var l: OmniLight3D = q.node.get_meta("l"); l.light_energy = 3.5 if la and d < 90.0 and _bip > 1.35 else 0.0
			if bip and la and d < 32.0: Sfx.play3d("tick", q.p + Vector3(0, 0.4, 0), 4.0, 1.6)
