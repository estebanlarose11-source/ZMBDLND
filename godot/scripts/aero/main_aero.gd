extends "res://scripts/main.gd"
## Le chapitre 2 (« Le Pont aérien ») : le même jeu, dans l'aéroport. Lancé seulement par scenes/aero.tscn (pas dans le menu du jeu).
##   godot res://scenes/aero.tscn -- [--quality=2] [--etape=N] [--photos=liste]

const Muet := preload("res://scripts/aero/muet.gd")
var M: AeroMonde
var ci: AeroCiel
var lum: AeroLumieres
var histoire: AeroHistoire
var envol: AeroEnvol
var final: AeroFinal
var _rangee := false                   # l'arme rangée (club de golf en main)
var missions: AeroMissions
var voitures: Array = []
var voit: AeroVoiturette = null        # celle que l'on conduit
var passager: AeroVoiturette = null    # celle où l'on est passager (à deux : l'autre conduit)
var _pcap := 0.0
var asc := {}                          # ascenseur en marche {q, sens, t}
var cabines := {}                      # nom → cabine
var feux: Array = []
var courant_ok := false
var _peuple := {}                      # numéro du point → zombie
var _tues := {}
var _pt := 0.0
var _ct := 0.0
var _corps := {}
var _recale: Array = []
var _lieu := ""
var _ciel_h := -1.0
var _titre_a := 0.0
var essai = null

func _ready() -> void:
	G.main = self
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="): G.q_imposee = int(G.settings.quality); G.settings.quality = clampi(int(a.substr(10)), 0, 3)
		if a.begins_with("--photos=") or a.begins_with("--essai="): fixed_dt = 1.0 / 30.0; tour = "aero"
	hud = preload("res://scripts/aero/hud_aero.gd").new()
	G.hud = hud
	add_child(hud)
	hud.show_screen("load"); G.chapitre2_en_cours(true)
	await get_tree().process_frame
	await get_tree().process_frame
	_chrono_start()
	Flux.CASE = 36.0                      # l'aéroport est quatre fois plus grand que la ville
	Precharge.start(2)
	get_tree().paused = true
	get_viewport().disable_3d = true
	await _build()
	get_viewport().disable_3d = OS.has_environment("ZB_SANS_3D")
	Precharge.finish()
	get_tree().paused = false
	ready_done = true; G.chapitre2_en_cours(false)
	if OS.has_environment("ZB_MATIERES"): add_child(load("res://tools/matieres.gd").new())
	if "--check" in OS.get_cmdline_user_args(): _check_aero(); get_tree().quit(); return
	if OS.get_environment("ZB_SANS_OPTIM") != "1": Occ.alleger(self, true)
	G.flux = Flux.new(); G.flux.name = "Flux"; add_child(G.flux)
	to_title()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--photos="): essai = load("res://tools/aero/photos_jeu.gd").new(); add_child(essai); essai.lancer(a.substr(9)); return
		if a.begins_with("--essai="): essai = load("res://tools/aero/essai_aero.gd").new(); add_child(essai); essai.lancer(a.substr(8)); return
	if "--gels" in OS.get_cmdline_user_args(): essai = load("res://tools/essai_gels.gd").new(); add_child(essai); essai.lancer(); return
	if "--jouer" in OS.get_cmdline_user_args(): start_game("normal", false)

## tools/windows.sh : le chapitre 2 exporté se construit-il en entier ? (et la liste de ce qu'il lit, dans l'ordre)
func _check_aero() -> void:
	while Zombie.prepare_un(): pass
	while not G.weapons._warm_q.is_empty(): G.weapons._process(0.0)
	print("CHECK chapitre 2 : %d voiturettes, %d lampes, %d vitres, %d fouilles, %d infectés · fichiers absents %s" % [voitures.size(), M.lampes.size(), M.vitres.size(),
		G.fouille.spots.size(), M.infectes.size(), Cat.missing + Mat.missing])

func _aj(n: Node, nom: String) -> Node:
	n.name = nom; add_child(n); return n

func _build() -> void:
	# les données du chapitre 1 qui ne servent pas ici
	G.D.DOORS = []; G.D.ITEMS = []; G.D.SERUMS = []; G.D.SPAWNS = []; G.D.OBSTACLES = []; G.D.ROOMS = []; G.D.STATIONS = []
	G.D.ZONES = {"ville": {"name": "Le tarmac"}, "sas": {"name": ""}, "depot": {"name": "Dépôt des voiturettes"}, "gare": {"name": "Gare de l'aéroport"},
		"parking": {"name": "Parking"}, "satellite": {"name": "Le Satellite"}, "tour": {"name": "Tour de contrôle"}, "vigie": {"name": "La vigie"}, "avion": {"name": "À bord"},
		"hotel": {"name": "Hôtel Le Zénith"}, "chambres": {"name": "Hôtel · les chambres"}, "terrasse": {"name": "Hôtel · la terrasse"},
		"terminal1": {"name": "Terminal 1"}, "terminal2": {"name": "Terminal 2"}, "viaduc": {"name": "Dépose des départs"}, "sous1": {"name": "Sous-sol du terminal 1"}, "sous2": {"name": "Sous-sol du terminal 2"}}
	for i in 3: G.D.ZONES["hangar%d" % (i + 1)] = {"name": "Hangar %d" % (i + 1)}; G.D.ZONES["fret%d" % (i + 1)] = {"name": "Hangars du fret"}
	for l in "ABCDE": G.D.ZONES["jetee" + l] = {"name": "Jetée " + l}
	var we := WorldEnvironment.new()
	env = make_env(); we.environment = env; add_child(we); G.world_env = we
	cam = Camera3D.new(); cam.fov = 75.0; cam.near = 0.03; cam.far = 3200.0; cam.current = true; add_child(cam); G.camera = cam
	# l'aéroport
	M = AeroMonde.new(); M.name = "Monde"; add_child(M)
	await M.construire(func(s): await _ml(str(s)))
	for n in M.niveaux: if not G.D.ZONES.has(n.nom): G.D.ZONES[n.nom] = {"name": "À bord" if n.nom.begins_with("cabine") else "Sous-sol"}
	for n in M.niveaux:
		for z in n.zones: if not G.D.ZONES.has(z[4]): G.D.ZONES[z[4]] = {"name": "À bord" if String(z[4]).begins_with("cabine") else String(z[4]).capitalize()}
	var r: Dictionary = M.reperes.crash
	G.D.START = {"x": r.x, "z": r.z, "yaw": r.yaw}
	_apparitions()
	ci = AeroCiel.new(env); _aj(ci, "Ciel")
	lum = AeroLumieres.new(M); _aj(lum, "Lampes")
	G.level = _aj(preload("res://scripts/aero/lumieres_jeu.gd").new(), "Matieres"); G.level.build()
	await _ml("les matières")
	for m in ["act2", "campagne", "batiments", "souterrain", "quetes"]: G.set(m, _aj(Muet.new(m), m))
	G.act2.quartiers = _aj(Muet.new("quartiers"), "quartiers")
	zroot = Node3D.new(); _aj(zroot, "Zombies")
	G.inp = _aj(preload("res://scripts/inp.gd").new(), "Commandes")
	G.fx = _aj(preload("res://scripts/fx.gd").new(), "Effets")
	G.player = _aj(preload("res://scripts/player.gd").new(), "Joueur")
	G.director = _aj(preload("res://scripts/director.gd").new(), "Directeur")
	G.shop = _aj(preload("res://scripts/shop.gd").new(), "Boutique")
	G.sac = _aj(preload("res://scripts/sac.gd").new(), "Sac")
	G.bless = _aj(preload("res://scripts/blessures.gd").new(), "Blessures")
	G.troc = _aj(preload("res://scripts/troc.gd").new(), "Troc")
	for m in ["acces", "quest"]: G.set(m, _aj(Muet.new(m), m))
	G.loot = _aj(preload("res://scripts/loot.gd").new(), "Butin")
	G.bruit = _aj(preload("res://scripts/bruit.gd").new(), "Bruit")
	G.peur = _aj(Muet.new("peur"), "Peur")
	G.speciaux = _aj(preload("res://scripts/speciaux.gd").new(), "Speciaux")
	envol = AeroEnvol.new("Envol"); envol.M = M; add_child(envol); envol.batir(); G.extraction = envol
	G.weapons = _aj(preload("res://scripts/weapons.gd").new(), "Armes")
	Zombie.build_shared()
	await _ml("les infectés")
	G.craft = _aj(preload("res://scripts/aero/craft_aero.gd").new(), "Craft"); G.craft.build()
	histoire = AeroHistoire.new(); histoire.M = M; histoire.main = self; _aj(histoire, "Histoire")
	G.radio = _aj(preload("res://scripts/aero/radio_aero.gd").new(), "Radio")
	G.sauve = _aj(preload("res://scripts/aero/sauvegarde_aero.gd").new(), "Sauvegarde")
	G.bricole = _aj(preload("res://scripts/bricole.gd").new(), "Bricole")
	G.barricades = _aj(Muet.new("barricades"), "Barricades")
	G.fouille = preload("res://scripts/aero/fouille_aero.gd").new(); G.fouille.M = M; _aj(G.fouille, "Fouille"); G.fouille.build()
	G.docs = preload("res://scripts/aero/docs_aero.gd").new(); G.docs.M = M; _aj(G.docs, "Documents"); G.docs.build()
	G.caches = preload("res://scripts/aero/caches_aero.gd").new(); G.caches.M = M; _aj(G.caches, "Caches"); G.caches.build()
	G.zmbd = _aj(preload("res://scripts/aero/zmbd_aero.gd").new(), "Zmbd")
	G.kill.connect(func(zb, _h, _how): G.zmbd.envoler(zb))
	G.melee = _aj(preload("res://scripts/aero/melee_aero.gd").new(), "Melee"); G.melee.build()
	await _ml("les armes")
	G.boites = preload("res://scripts/aero/boites_aero.gd").new()
	var bo: Dictionary = M.reperes.boite; G.boites.ici = [["satellite", bo.x, bo.z, bo.yaw]]
	_aj(G.boites, "Boites"); G.boites.build()
	for m in ["refuges", "inter", "recit", "vivant", "cendres"]: G.set(m, _aj(Muet.new(m), m))
	G.equipe = _aj(preload("res://scripts/aero/equipe_aero.gd").new(), "Equipe"); G.equipe.build()
	G.voix = _aj(preload("res://scripts/voix_jeu.gd").new(), "VoixJeu")
	var vi = preload("res://scripts/aero/vitres_aero.gd").new(); vi.M = M; G.vitres = _aj(vi, "Vitres")
	var sc = preload("res://scripts/aero/scenes.gd").new(); sc.M = M; G.cine = _aj(sc, "Cine"); G.cine.build()
	G.reseau = _aj(preload("res://scripts/aero/reseau_aero.gd").new(), "Reseau")
	await _ml("l'histoire")
	_objets()
	histoire.batir()
	final = AeroFinal.new(); final.M = M; final.main = self; _aj(final, "Final"); final.batir()
	missions = AeroMissions.new(); missions.M = M; missions.main = self; _aj(missions, "Missions"); missions.batir()
	await _ml("les quêtes")
	G.weapons.warm()
	hud.make_icons()
	G.player.reset(G.settings.mode if G.MODES.has(G.settings.mode) else "normal")
	G.shop.reset(); G.troc.reset(); G.sac.reset(); G.bless.reset(); G.craft.reset(); G.radio.reset(); G.director.reset()
	interact_cb = _interact
	apply_settings()
	await _ml("les réglages")
	_faire_pilote()
	await _tout_pret([func(): ci.sous_terre = false, func(): ci.sous_terre = true], true)
	ci.sous_terre = false
	_chrono_end()

## Armes, voiturettes, cabines d'ascenseur, feux.
func _objets() -> void:
	for e in M.chariots + _voitures_en_plus():
		var v := AeroVoiturette.new(M, e); add_child(v); voitures.append(v)
	for q in M.ascenseurs:
		var c := Node3D.new(); c.name = "Cabine_" + str(q.nom); add_child(c)
		c.add_child(Cat.inst("aero/ascenseur")); c.position = Vector3(q.x, q.yb, q.z); c.rotation.y = q.ry
		var pt := Node3D.new(); pt.name = "Portes"; c.add_child(pt)
		for s in [-1.0, 1.0]:
			var mi := MeshInstance3D.new(); mi.mesh = Bloc.box(Vector3(1.0, 2.25, 0.04), 0.004); mi.material_override = Mat.detail(Color(0.62, 0.63, 0.64), 0.85, 0.32, 24.0)
			mi.position = Vector3(s * 1.45, 1.14, 1.18); mi.set_meta("s", s); pt.add_child(mi)
		var l := OmniLight3D.new(); l.position = Vector3(0, 2.05, 0); l.omni_range = 3.2; l.light_energy = 0.9; l.light_color = Color(1.0, 0.92, 0.8); l.distance_fade_enabled = true; l.distance_fade_begin = 40.0; c.add_child(l)
		cabines[q.nom] = c
	for f in M.feux:
		var n := AeroFeu.new(f[0], f[1]); add_child(n); n.prepare(); feux.append(n)
	# les armes que l'on trouve : [clé, arme, repère, décalage de côté, devant]
	for a in [["fret", "spas12", "fret1", 1.4, 1.2], ["sat1", "scorpion", "jardin", 2.0, 1.6], ["sat2", "deagle", "satellite", -2.2, 2.4], ["surete", "m4a1", "surete2", 1.6, 1.0], ["surete1", "ak74", "surete1", 1.6, 1.0],
			["pompier", "saiga", "pompiers", 2.0, 1.4], ["vigie", "sniper", "vigie", 1.6, 0.8]]:
		var w := place(a[2], a[3], a[4])
		if w.is_empty(): continue
		G.caches.poser("aero_" + a[0], a[1], w.p + Vector3(0, 0.04, 0), randf() * TAU, w.n)
	for a in [["hache", "pompiers", -2.4, 2.0], ["golf", "terrasse", 1.6, 1.4], ["batte", "satellite", 2.6, 3.0], ["barre", "atelier", 1.2, 1.2], ["cle", "hangar3", 2.0, 2.0], ["machette", "jardin", -2.2, 2.2]]:
		var w := place(a[1], a[2], a[3])
		if not w.is_empty(): G.melee.poser_aero("aero_" + a[0], a[0], w.p + Vector3(0, 0.05, 0), 1.0)

## D'autres navettes attendent là où l'histoire en a besoin (pieds du Satellite et du terminal, sous-sol, tour, carburant).
func _voitures_en_plus() -> Array:
	var l := []
	for q in [["rampe_satellite", 6.0, 4.0], ["tour_bas", 7.0, 9.0], ["tour_bas", 10.0, 9.0], ["carburant", -8.0, -9.0], ["hangar2", 6.0, 8.0]]:
		if not M.reperes.has(q[0]): continue
		var r: Dictionary = M.reperes[q[0]]
		var f := Vector2(-sin(r.yaw), -cos(r.yaw)); var c := Vector2(-f.y, f.x)
		var p := Vector2(r.x, r.z) + c * float(q[1]) + f * float(q[2])
		if Grid.collide(p, 1.4).distance_to(p) > 0.3: p = Vector2(r.x, r.z) - f * 6.0
		l.append({"x": p.x, "z": p.y, "ry": float(r.yaw), "etat": 0})
	return l

## Un point près d'un repère : c = de côté (droite), f = devant. {} s'il n'existe pas.
func place(rep: String, c: float, f: float) -> Dictionary:
	if not M.reperes.has(rep): return {}
	var r: Dictionary = M.reperes[rep]
	var a := Vector2(-sin(r.yaw), -cos(r.yaw)); var d := Vector2(-a.y, a.x)
	var p := Vector2(r.x, r.z) + d * c + a * f
	var av := AeroNiveau.actuel
	r.n.entrer(); p = Grid.collide(p, 0.3); av.entrer()
	return {"p": Vector3(p.x, r.n.sol(p.x, p.y), p.y), "n": r.n}

func _apparitions() -> void:
	G.D.SPAWNS = []
	for e in M.infectes: if e.n == AeroNiveau.actuel: G.D.SPAWNS.append({"x": e.x - 0.5, "z": e.z - 0.5, "zone": "sas"})

# ------------------------------------------------------------------ réglages
func apply_settings() -> void:
	super()
	var q := clampi(int(G.settings.quality), 0, 3)
	env.sdfgi_enabled = false; env.volumetric_fog_enabled = false; env.ssr_enabled = false
	if ci:
		ci.expo = float(G.settings.bright); lum.regler(q); _ciel_h = -1.0
		ci.soleil.directional_shadow_max_distance = [90.0, 140.0, 220.0, 260.0][q]

func ciel_force() -> void: _ciel_h = -1.0

func courant() -> void: courant_ok = true

# ------------------------------------------------------------------ partie
func start_game(diff: String, demo: bool) -> void:
	voit = null; passager = null
	asc = {}; courant_ok = false
	M.dehors.entrer(); _apparitions(); _lieu = ""
	_vider()
	histoire.reset(); final.reset(); missions.reset()
	for v in voitures: v.remettre()
	for q in M.ascenseurs: q.e1[5] = q.yb; q.e2[5] = q.yh; cabines[q.nom].position.y = q.yb
	super(diff, demo)
	G.player.y = Rues.floor_y(G.player.x, G.player.z)
	G.shop.zones["sas"] = true
	for k in G.D.ZONES: G.shop.zones[k] = true
	_ciel_h = -1.0
	G.player.torch_on = false
	histoire.lever()

func _vider() -> void:
	clear_zombies(); _peuple.clear(); _tues.clear()

func attract(dt: float) -> void:
	_titre_a += dt * 0.03
	_au_titre = true
	G.weapons.vm_root.visible = false; G.player.torch.visible = false
	var o := Vector3(-585 + sin(_titre_a) * 26.0 + 14.0, 7.0, -690 + cos(_titre_a) * 22.0 + 12.0)
	cam.global_transform = Transform3D(Basis.looking_at(Vector3(-400, 14.0, -200) - o, Vector3.UP), o); cam.fov = 58.0
	histoire.heure = 18.6

func _interact() -> Variant:
	if voit or passager: return {"text": func(): return "" if voit and absf(voit.v) > 1.2 else G.shop.key() + "  Descendre" + (" · Tir : la sirène" if voit is AeroCamion else " de la voiturette"), "use": descendre}
	if not asc.is_empty(): return null
	var P = G.player
	for q in M.ascenseurs:
		if Vector2(P.x - q.x, P.z - q.z).length() < 1.15 and (AeroNiveau.actuel in [q.bas, q.haut]):
			var monte: bool = P.y < (float(q.yb) + float(q.yh)) * 0.5
			return {"text": func(): return G.shop.key() + ("  Monter · " + String(q.etage) if monte else "  Redescendre"), "use": prendre_ascenseur.bind(q, monte)}
	var c: AeroVoiturette = G.reseau.conduit()
	if c and AeroNiveau.actuel == M.dehors and (Vector2(P.x - c.x, P.z - c.z).length() < 2.4 or c is AeroCamion and c.repousser(Vector2(P.x, P.z), 1.3) != Vector2(P.x, P.z)) and absf(c.v) < 2.0:
		return {"text": func(): return "%s  Monter à côté de %s" % [G.shop.key(), G.reseau.ami.nom], "use": monter_passager.bind(c)}
	var it = histoire.interact()
	if it != null: return it
	it = final.interact()
	if it != null: return it
	it = missions.interact()
	if it != null: return it
	it = histoire.interact_gens()
	if it != null: return it
	it = super()
	if it != null: return it
	var v = voiturette_proche(true, 2.1)
	if v == null and AeroNiveau.actuel == M.dehors and final.camion.repousser(Vector2(P.x, P.z), 1.3) != Vector2(P.x, P.z) and not final.camion.occupee: v = final.camion
	if v:
		if histoire.etape < 4 and not v.libre: return {"text": func(): return "Voiturette électrique · il faut la clé du bureau d'accueil", "use": func(): Sfx.play("deny", -6.0)}
		if v.batterie <= 0.0: return {"text": func(): return "Voiturette électrique · batterie vide", "use": func(): Sfx.play("deny", -6.0); histoire.dit(["c2_bat"])}
		return {"text": func(): return G.shop.key() + "  Conduire " + v.nom, "use": monter.bind(v)}
	return null

# ------------------------------------------------------------------ la voiturette
func voiturette_proche(toutes: bool, r: float, navettes := false) -> Variant:
	if AeroNiveau.actuel != M.dehors: return null
	var best = null
	for v in voitures:
		if not toutes and v.batterie <= 0.0 or v.occupee and v != voit: continue
		if navettes and v.libre: continue
		var d := Vector2(G.player.x - v.x, G.player.z - v.z).length()
		if d < r and absf(v.position.y - G.player.y) < 1.5: r = d; best = v
	return best

func monter(v: AeroVoiturette) -> void:
	voit = v; v.monter()
	G.player.yaw = v.cap; G.player.pitch = -0.04; G.player.vx = 0.0; G.player.vz = 0.0
	v._pv = Vector3.INF; _regard_t = 0.0
	G.hud.lieu("Tourne la vue avec la souris" + ("" if v is AeroCamion else " · %s : changer de vue" % ("RB" if G.inp.dev == "pad" else G.key_name("couteau"))))

func monter_passager(v: AeroVoiturette) -> void:
	passager = v; _pcap = v.cap
	G.player.yaw = v.cap; G.player.pitch = -0.04; G.player.vx = 0.0; G.player.vz = 0.0
	Sfx.play3d("clunk", v.position + Vector3(0, 0.6, 0), -8.0, 1.4)

func descendre() -> void:
	if passager:
		var p := passager.a_cote(); passager = null
		G.player.x = p.x; G.player.z = p.y; G.player.y = Rues.floor_y(p.x, p.y); G.player.vx = 0.0; G.player.vz = 0.0
		return
	if voit == null: return
	var q := voit.a_cote()
	voit.descendre(); voit = null
	G.player.x = q.x; G.player.z = q.y; G.player.y = Rues.floor_y(q.x, q.y); G.player.vx = 0.0; G.player.vz = 0.0
	G.equipe.lever(); G.weapons.vm_root.visible = true

## Juste après la lecture des commandes, avant le joueur.
func commandes_aero(I, dt: float) -> void:
	if G.mode != "play": return
	if voit:
		if not G.player.alive: descendre(); return
		var av := voit.cap
		if voit is AeroCamion and I.fire_p: voit.alarme()
		voit.rouler(dt, clampf(I.mz, -1.0, 1.0), clampf(I.mx, -1.0, 1.0))
		if I.knife_p and not voit is AeroCamion:
			G.settings.vue_voit = 1 if voit.dedans() else 0; G.save_settings(); voit._pv = Vector3.INF; Sfx.play("ads", -10.0)
		_regard(I, dt, wrapf(voit.cap - av, -PI, PI))
		_asseoir()
		I.mx = 0.0; I.mz = 0.0
		for k in ["jump_p", "sprint_p", "sprint_k", "fire", "fire_p", "ads", "reload_p", "swap_p", "knife_p", "melee_p", "throw_p"]: I.set(k, false)
	elif passager:
		if not G.player.alive or G.reseau.terre: descendre(); return
		G.player.yaw += wrapf(passager.cap - _pcap, -PI, PI); _pcap = passager.cap
		_asseoir()
		I.mx = 0.0; I.mz = 0.0
		for k in ["jump_p", "sprint_p", "sprint_k", "knife_p", "melee_p"] + (["fire", "fire_p", "ads", "throw_p"] if passager is AeroCamion else []): I.set(k, false)
	elif missions.commandes(I, dt): pass
	elif not asc.is_empty(): I.jump_p = false; I.sprint_k = false

## La vue au volant : la souris ou le stick droit la tourne librement ; quand on n'y touche plus et qu'on roule, elle revient derrière.
var _regard_t := 0.0                   # secondes de vue libre qui restent
func _regard(I, dt: float, tourne: float) -> void:
	if absf(I.mouse_x) + absf(I.mouse_y) > 0.5 or absf(I.pad_lx) + absf(I.pad_ly) > 0.02: _regard_t = 1.6
	else: _regard_t = maxf(0.0, _regard_t - dt)
	var P = G.player
	if voit.dedans(): P.yaw += tourne                       # assis dedans, la tête tourne avec elle
	else: P.yaw += tourne * (1.0 if _regard_t > 0.0 else 0.35)  # de derrière, on la voit s'inscrire dans le virage
	if _regard_t > 0.0 or absf(voit.v) < 0.8: _ret = 0.0; return
	_ret = minf(1.0, _ret + dt * 1.2)
	P.yaw += wrapf(voit.cap - P.yaw, -PI, PI) * (1.0 - exp(-4.2 * _ret * dt))
	P.pitch = G.damp(P.pitch, -0.04 if voit.dedans() else -0.1, 2.0 * _ret, dt)
var _ret := 0.0

## Julien au volant, quand on voit la voiturette de derrière (préparé au chargement : rien à lire en montant).
var _pilote: Humain = null
func _faire_pilote() -> void:
	if _pilote or not Humain.existe("julien"): return
	_pilote = Humain.creer("julien"); add_child(_pilote); _pilote.visible = false; _pilote.process_mode = Node.PROCESS_MODE_DISABLED
func _au_volant() -> void:
	if _pilote == null: return
	var on: bool = voit != null and not voit is AeroCamion and not voit.dedans() and G.mode == "play"
	if on != _pilote.visible: _pilote.visible = on; _pilote.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if not on: return
	_pilote.global_transform = voit.siege(0)
	_pilote.jouer("assis", 0.0)

func _asseoir() -> void:
	var v := voit if voit else passager
	var s := v.siege(0 if voit else 1).origin
	G.player.x = s.x; G.player.z = s.z; G.player.y = v.position.y; G.player.vx = 0.0; G.player.vz = 0.0
	if voit: G.weapons.vm_root.visible = false

## Élise monte avec celui qu'elle suit (Julien, l'hôte à deux) : à côté de lui, ou à l'arrière quand la place est prise.
func _elise_en_voiture() -> void:
	var R = G.reseau
	var v: AeroVoiturette = null; var s := 1
	if R.invite and R.ami_la():
		if R.voit_ami >= 0: v = voitures[R.voit_ami]; s = 2 if R.siege_ami == 1 or passager == v else 1
	elif voit: v = voit; s = 2 if R.passager_de(v) else 1
	elif passager: v = passager; s = 2
	if v: G.equipe.asseoir(v.siege(s))
	elif G.equipe.assise: G.equipe.lever()

# ------------------------------------------------------------------ étages : escaliers, ascenseurs, cabines
func changer(n: AeroNiveau, peuple := true) -> void:
	if n == AeroNiveau.actuel: return
	if G.reseau: G.reseau.quitte_niveau()
	n.entrer(); _apparitions(); _vider(); _visibles()
	if G.reseau: G.reseau.nouveau_niveau()
	Grid.flow_now(G.player.x, G.player.z)
	G.equipe.suivre_niveau()
	if peuple: _pt = 0.0

## Ce qui ne peut pas se voir d'où l'on est n'est pas dessiné : les sous-sols depuis les pistes, l'hôtel depuis les sous-sols…
var _vus := ""
func _visibles() -> void:
	var a: String = AeroNiveau.actuel.nom; var P = G.player; var o := Vector2(P.x, P.z)
	var pres := {}
	for n in M.niveaux:
		var nom: String = n.nom; var v := {"Gros": true, "Details": true, "Petits": true, "Objets": true}
		var haut: bool = nom in ["hotel", "chambres", "terrasse"]; var dans: bool = a in ["hotel", "chambres", "terrasse"]
		if nom == a: pass
		elif nom.begins_with("sous"):
			var ok := false
			if a == "ville":
				for p in M.portes: if (p.bas == n or p.haut == n) and o.distance_to(Vector2((p.r[0] + p.r[2]) / 2, (p.r[1] + p.r[3]) / 2)) < 46.0: ok = true
			for k in v: v[k] = ok
		elif nom.begins_with("cabine"):
			var c := Vector2(1e6, 1e6)
			for p in M.portes: if p.bas == n or p.haut == n: c = Vector2((p.r[0] + p.r[2]) / 2, (p.r[1] + p.r[3]) / 2) if o.distance_to(Vector2((p.r[0] + p.r[2]) / 2, (p.r[1] + p.r[3]) / 2)) < o.distance_to(c) else c
			for k in v: v[k] = a == "ville" and o.distance_to(c) < 90.0
		elif a.begins_with("sous"):
			var ok := false
			if nom == "ville":
				for p in M.portes: if (p.bas == AeroNiveau.actuel or p.haut == AeroNiveau.actuel) and o.distance_to(Vector2((p.r[0] + p.r[2]) / 2, (p.r[1] + p.r[3]) / 2)) < 40.0: ok = true
			for k in v: v[k] = ok
		elif haut and not dans: v.Objets = false; v.Petits = false
		elif nom == "vigie" and a != "vigie": v.Objets = o.distance_to(Vector2(-110, 0)) < 160.0; v.Petits = false
		elif haut and dans: v.Objets = absf(n.base - AeroNiveau.actuel.base) < 6.0 and nom != "terrasse"; v.Petits = v.Objets
		elif nom == "ville" and dans: v.Petits = false
		pres[nom] = v
	var cle := str(pres)
	if cle == _vus: return
	_vus = cle
	for nom in M.groupes:
		for k in M.groupes[nom]: M.groupes[nom][k].visible = pres.get(nom, {}).get(k, true)
	var dessous := a.begins_with("sous")
	var g = M.get_node_or_null("Avions"); if g: g.visible = not dessous or pres.ville.Gros
	ci.soleil.directional_shadow_max_distance = 110.0 if a in ["hotel", "chambres", "vigie"] or a.begins_with("cabine") else 260.0
	ci.sous_terre = dessous; ci.lieu = a; ci.ambiance()

func _portes() -> void:
	var P = G.player
	for p in M.portes:
		if AeroNiveau.actuel != p.bas and AeroNiveau.actuel != p.haut: continue
		if P.x < p.r[0] or P.x > p.r[2] or P.z < p.r[1] or P.z > p.r[3]: continue
		var v: float = (Vector2(P.x, P.z) - p.o).dot(p.u) if p.axe == "u" else {"x": P.x, "z": P.z, "y": P.y}[p.axe]
		if v < p.s - 0.12 and AeroNiveau.actuel == p.haut: changer(p.bas); return
		if v > p.s + 0.12 and AeroNiveau.actuel == p.bas: changer(p.haut); return

func prendre_ascenseur(q: Dictionary, monte: bool) -> void:
	asc = {"q": q, "monte": monte, "t": 0.0}
	Sfx.play3d("clunk", Vector3(q.x, G.player.y + 1.0, q.z), -4.0)

const ASC_S := 11.0
func _ascenseur(dt: float) -> void:
	var q: Dictionary = asc.q
	asc.t += dt
	var k := smoothstep(1.2, ASC_S - 1.4, asc.t)
	var y0: float = q.yb if asc.monte else q.yh
	var y1: float = q.yh if asc.monte else q.yb
	var y := lerpf(y0, y1, k)
	q.e1[5] = y; q.e2[5] = y
	var c: Node3D = cabines[q.nom]
	c.position.y = y
	var f := smoothstep(0.0, 1.0, asc.t) * (1.0 - smoothstep(ASC_S - 1.2, ASC_S - 0.1, asc.t))
	for d in c.get_node("Portes").get_children(): d.position.x = d.get_meta("s") * lerpf(1.45, 0.5, f)
	var P = G.player
	P.x = clampf(P.x, q.x - 0.72, q.x + 0.72); P.z = clampf(P.z, q.z - 0.72, q.z + 0.72); P.y = y; P.vy = 0.0; P.on_ground = true
	var vers: AeroNiveau = q.haut if asc.monte else q.bas
	if k > 0.5 and AeroNiveau.actuel != vers: changer(vers)
	var el = G.equipe.gens.elise
	if el.etat == 2 and f > 0.0:
		var w := Basis(Vector3.UP, q.ry) * Vector3(0.55, 0, -0.55)
		el.x = q.x + w.x; el.z = q.z + w.z; el.v = Vector2.ZERO; el.position = Vector3(el.x, y, el.z); el.visible = true
	if asc.t >= ASC_S:
		q.e1[5] = q.yb; q.e2[5] = q.yh
		asc = {}; Sfx.play3d("clunk", Vector3(q.x, y + 1.0, q.z), -4.0, 1.3)
		Grid.flow_now(P.x, P.z)

# ------------------------------------------------------------------ les morts-vivants de l'aéroport : déjà là, ils errent
func _peupler() -> void:
	var P = G.player
	for i in _peuple.keys():
		var zb = _peuple[i]
		if not is_instance_valid(zb) or zb.gone or zb.dead: _peuple.erase(i); _tues[i] = G.time; continue
		if Vector2(zb.x - P.x, zb.z - P.z).length() > 105.0 and not G.reseau.pres_ami(zb.x, zb.z, 80.0): G.zombies.erase(zb); zb.remove(); zb.queue_free(); _peuple.erase(i)
	if G.t_on("noz") or G.mode != "play" or final.vague > 0 or G.zone in ["hotel", "chambres", "terrasse"]: return
	var cap: int = [8, 11, 14, 16][clampi(int(G.settings.quality), 0, 3)]
	if _peuple.size() >= cap: return
	var best := -1; var bd := 70.0
	for i in M.infectes.size():
		var e: Dictionary = M.infectes[i]
		if e.n != AeroNiveau.actuel or _peuple.has(i) or G.time - float(_tues.get(i, -999.0)) < 260.0: continue
		var d := Vector2(e.x - P.x, e.z - P.z).length()
		if d < bd and d > 20.0 and G.reseau.peupler(Vector2(e.x, e.z)):
			if d < 45.0 and Grid.line_of_sight(cam.global_position, Vector3(e.x, e.n.sol(e.x, e.z) + 1.2, e.z)): continue
			bd = d; best = i
	if best < 0: return
	var e: Dictionary = M.infectes[best]
	var st: Dictionary = G.director.zombie_stats(G.director.curves(G.director.level, G.md()), G.md())
	st.erre = true
	_peuple[best] = G.director.spawn(e.x, e.z, st)

## Les corps : seulement ceux du niveau, autour du joueur.
func _cadavres() -> void:
	var o := cam.global_position
	for i in _corps.keys():
		var e: Dictionary = M.corps[i]
		if e.n != AeroNiveau.actuel or Vector2(e.x - o.x, e.z - o.z).length() > 95.0: _corps[i].queue_free(); _corps.erase(i)
	if _corps.size() > 18: return
	var best := -1; var bd := 70.0
	for i in M.corps.size():
		var e: Dictionary = M.corps[i]
		if _corps.has(i) or e.n != AeroNiveau.actuel: continue
		var d := Vector2(e.x - o.x, e.z - o.z).length()
		if d < bd: bd = d; best = i
	if best < 0: return
	var e: Dictionary = M.corps[best]
	var c = Zombie.corpse(self, e.id, Vector3(e.x, e.y, e.z), e.ry)
	if c == null: M.corps[best].n = null; return
	_corps[best] = c; _recale.append([c, 15])

# ------------------------------------------------------------------ boucle
func _process(delta: float) -> void:
	if not ready_done: return
	super(delta)
	var dt := fixed_dt if fixed_dt > 0.0 else minf(0.05, delta)
	var P = G.player
	var o := cam.global_position
	if G.mode == "play" or G.mode == "dead":
		if not asc.is_empty(): _ascenseur(dt); P.update_camera(0.0)
		elif voit == null and passager == null: _portes()
		_elise_en_voiture()
		if missions.golf: G.weapons.vm_root.visible = false; _rangee = true
		elif _rangee: G.weapons.vm_root.visible = true; _rangee = false
		if passager:
			_asseoir(); P.update_camera(0.0); cam.position.y -= 0.2
			if passager is AeroCamion: passager.camera(cam, dt); G.weapons.vm_root.visible = false; P.torch.visible = false
			else: G.weapons.vm_root.visible = true
		elif voit:
			_asseoir(); P.update_camera(0.0); cam.position.y -= 0.2; G.weapons.vm_root.visible = false; P.torch.visible = false
			if not voit.dedans(): voit.camera(cam, dt)
			else: cam.fov = float(G.settings.fov) * (1.0 + 0.06 * clampf(absf(voit.v) / voit.vmax, 0.0, 1.0))
		else:
			for v in voitures:
				var pr := 6.0 if v is AeroCamion else 3.0
				if absf(v.x - P.x) < pr and absf(v.z - P.z) < pr and AeroNiveau.actuel == M.dehors:
					var q: Vector2 = v.repousser(Vector2(P.x, P.z)); P.x = q.x; P.z = q.y
		if G.mode == "play": histoire.tick(dt); final.tick(dt); missions.tick(dt)
		_pt -= dt
		if _pt <= 0.0: _pt = 0.35; _peupler(); _visibles()
	elif G.mode == "cine": histoire.tick(0.0)
	_au_volant()
	_ct -= dt
	if _ct <= 0.0:
		_ct = 0.12; _cadavres()
	for i in range(_recale.size() - 1, -1, -1):
		var c: Array = _recale[i]
		c[1] -= 1
		if is_instance_valid(c[0]): Zombie.fix_corpse(c[0])
		if c[1] <= 0 or not is_instance_valid(c[0]): _recale.remove_at(i)
	for f in feux: f.tick(dt, o)
	_ambiance(dt, o)
	# de jour, la lampe n'éblouit pas ce qui est juste devant
	P.torch.light_energy *= lerpf(0.16, lerpf(0.62, 0.34, ci.dedans), maxf(ci.nuit(), ci.dedans)) * (0.5 if ci.lieu in ["hotel", "chambres"] else (0.6 if ci.lieu.begins_with("sous") or ci.lieu.begins_with("cabine") else 1.0))
	P.torch.spot_angle_attenuation = 1.5

func _ambiance(dt: float, o: Vector3) -> void:
	var e: Array = AeroNiveau.actuel.zone_de(o.x, o.z)
	var couvert: bool = AeroNiveau.actuel != M.dehors or (not e.is_empty() and float(e[5]) > 0.0)
	if AeroNiveau.actuel.nom == "terrasse": couvert = false
	var fond := 1.0 if couvert else 0.0
	ci.dedans = move_toward(ci.dedans, fond, dt * 1.6) if _ciel_h >= 0.0 else fond
	if absf(histoire.heure - _ciel_h) > 0.004: _ciel_h = histoire.heure; ci.regler(_ciel_h)
	ci.ambiance()
	lum.gain = 1.0 + ci.nuit() * (0.2 if ci.lieu in ["hotel", "chambres"] else 0.3)      # l'hôtel a ses propres lampes : la nuit ne doit pas les brûler
	lum.suivre(o, dt)
