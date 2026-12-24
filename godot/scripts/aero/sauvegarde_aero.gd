extends "res://scripts/sauvegarde.gd"
## La partie du chapitre 2 : son propre fichier (celle du chapitre 1 n'est jamais touchée). Écrite toute seule à chaque nouvelle étape
## (histoire.gd) et depuis la pause ; le même état part chez le joueur qui rejoint (reseau_aero.gd).

func _init() -> void: chemin = "user://sauvegarde_chapitre2.json"

func summary() -> String:
	var d = _read()
	if d == null or not d.has("aero"): return ""
	var e: Array = AeroHistoire.ETAPES[clampi(int(d.aero.etape), 0, AeroHistoire.ETAPES.size() - 1)]
	return "%s · %d min de jeu" % [e[1], int(d.get("time", 0.0)) / 60]

func etat(why := "") -> Dictionary:
	var d: Dictionary = super(why)
	var m = G.main; var H: AeroHistoire = m.histoire
	d.aero = {"etape": H.etape, "vus": H.vus.keys(), "heure": H.heure, "pompe": H.pompe, "niv": AeroNiveau.actuel.nom, "y": G.player.y,
		"voit": m.voitures.map(func(v): return [snappedf(v.x, 0.01), snappedf(v.z, 0.01), snappedf(v.cap, 0.01), v.batterie]),
		"v": 2, "epaves": m.final.etat(), "recus": m.missions.recus.keys(), "suivie": m.missions.suivie,
		"courant": m.courant_ok, "boite": G.equipe.boite, "scenes": Array(G.cine.vues).filter(func(s): return String(s).begins_with("c2_"))}
	return d

func charger(d: Dictionary) -> void:
	var m = G.main; var H: AeroHistoire = m.histoire
	var a: Dictionary = d.get("aero", {})
	H.reprise = not a.is_empty() and int(a.etape) > 0
	super(d)
	H.reprise = false
	if a.is_empty(): return
	H.etape = int(a.etape)
	if not a.has("v"): H.etape = {14: AeroHistoire.CARBURANT, 15: AeroHistoire.PLEIN_AVION, 16: AeroHistoire.DECOLLE}.get(H.etape, H.etape)      # partie de la version 19
	for k in a.vus: H.vus[k] = true
	H.heure = float(a.heure); H.pompe = float(a.pompe)
	H.heure_but = maxf(H.heure, float(AeroHistoire.ETAPES[clampi(H.etape, 0, AeroHistoire.ETAPES.size() - 1)][3]))
	m.ciel_force()
	for i in mini(a.voit.size(), m.voitures.size()):
		var v: AeroVoiturette = m.voitures[i]; var q: Array = a.voit[i]
		v.x = float(q[0]); v.z = float(q[1]); v.cap = float(q[2]); v.batterie = float(q[3]); v.poser(9.0)
	m.final.restaurer(a.get("epaves", []))
	m.missions.restaurer(a.get("recus", []), String(a.get("suivie", "")))
	m.courant_ok = bool(a.courant); G.equipe.boite = bool(a.boite)
	for s in a.scenes: if not s in G.cine.vues: G.cine.vues.append(s)
	var P = G.player
	for n in m.M.niveaux: if n.nom == a.niv: m.changer(n, false)
	P.y = AeroNiveau.actuel.sol(P.x, P.z)
	Grid.flow_now(P.x, P.z)
	G.equipe.suivre_niveau()
