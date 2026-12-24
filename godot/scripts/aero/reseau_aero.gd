extends "res://scripts/reseau.gd"
## À deux dans l'aéroport : le même fonctionnement qu'au chapitre 1 (chaque mort mené par le PC le plus proche, l'histoire rattrapée des
## deux côtés, à terre et relevé), avec en plus les étages, l'histoire du chapitre 2 et la voiturette (l'un conduit, l'autre est passager).

var niv_ami := "ville"                 # l'étage de l'autre
var voit_ami := -1                     # la voiturette où il est assis (numéro), et sa place : 0 = conducteur, 1 = passager
var siege_ami := 0
var _voit_c := []                      # où est sa voiturette [x, z, cap, vitesse]
var _dits := {}                        # répliques déjà lancées {id: heure}
var _t_niv := 0.0

func _init() -> void: ouverture = "c2_ouverture"
func version() -> int: return G.BUILD + 20000            # une partie du chapitre 1 et une du chapitre 2 ne se mélangent pas

func meme_niveau() -> bool: return niv_ami == AeroNiveau.actuel.nom
func _dist_ami(p: Vector2) -> float: return super(p) if meme_niveau() else 1e6
func _ami_joue() -> bool: return super() and meme_niveau()
func peupler(p: Vector2) -> bool:
	if not ami_la(): return true
	return _dist_ami(p) > (24.0 if hote else 110.0)
func bowling(_quoi: String, _v) -> void: pass
func _oublier() -> void:
	super(); _dits.clear(); voit_ami = -1; _voit_c = []
	if id_ami == 0: niv_ami = "ville"

# ------------------------------------------------------------------ les étages
## Je change d'étage : les morts que je menais ici passent à l'autre s'il y reste.
func quitte_niveau() -> void:
	if ami_la() and meme_niveau():
		for zb in G.zombies:
			if not zb.loin and not zb.dead and not zb.prive and zb.nid != 0 and not zb.gone: _cede.rpc_id(id_ami, _fiche(zb))
	_par_nid.clear()
	_t_niv = 0.0
func nouveau_niveau() -> void:
	if actif() and id_ami != 0: _t_niv = 1.0; _niveau.rpc_id(id_ami, AeroNiveau.actuel.nom)

@rpc("any_peer", "call_remote", "reliable")
func _niveau(n: String) -> void:
	if n == niv_ami: return
	niv_ami = n
	if not meme_niveau() or G.mode == "title": return
	for zb in G.zombies: if not zb.dead and not zb.prive and not zb.loin: super._annoncer(zb)

func _annoncer(zb) -> void: if meme_niveau(): super(zb)

@rpc("any_peer", "call_remote", "reliable")
func _apparait(g: int, f: Dictionary, stats: Dictionary, a_moi: bool) -> void:
	if meme_niveau(): super(g, f, stats, a_moi)

func interact() -> Variant: return super() if meme_niveau() else null

func tick_terre(dt: float, I) -> Variant:
	if terre_t <= dt and ami_la() and not ami.terre and not meme_niveau():
		for n in G.main.M.niveaux: if n.nom == niv_ami: G.main.changer(n)
	return super(dt, I)

# ------------------------------------------------------------------ l'histoire
func dit(l: Array) -> void:
	for id in l: _dits[id] = _t
	if ami_la(): _dit.rpc_id(id_ami, l)
## Déjà lancée chez l'autre à l'instant ?
func deja_dit(id: String) -> bool: return ami_la() and _t - float(_dits.get(id, -99.0)) < 25.0

@rpc("any_peer", "call_remote", "reliable")
func _dit(l: Array) -> void:
	for id in l:
		if deja_dit(id): continue
		_dits[id] = _t; G.radio.say(id)

func _ou_on_en_est() -> Dictionary:
	var H: AeroHistoire = G.main.histoire
	return {"etape": H.etape, "vus": H.vus.keys(), "pompe": snappedf(H.pompe, 1.0), "defense": [G.main.final.vague, G.main.final.reste()], "docs": G.docs.found.duplicate(), "vitres": G.vitres.state(), "objets": G.acces.items.keys()}

func _rattraper() -> void:
	var D := _distant
	if D.is_empty(): return
	var H: AeroHistoire = G.main.histoire
	for k in D.docs: G.docs.partager(k)
	G.vitres.partager(D.get("vitres", []))
	if G.cine.actif: return
	for k in D.vus: H.vus[k] = true
	G.main.missions.partager()
	if invite: G.main.final._loin = D.get("defense", [0, 0])
	if float(D.pompe) > 0.0 and H.pompe <= 0.0 and H.etape == AeroHistoire.CARBURANT: H.pompe = float(D.pompe)
	H.rattrape(int(D.etape), Vector2(ami.x, ami.z))

## L'alarme de la citerne, accrochée par l'un des deux.
func citerne() -> void: _citerne.rpc_id(id_ami)
@rpc("any_peer", "call_remote", "reliable")
func _citerne() -> void: G.main.missions.alarme()

## Une épave que l'un pousse : l'autre la voit bouger.
func epave(e: AeroEpave, fin: bool) -> void:
	if fin: _epave_fin.rpc_id(id_ami, e.num, e.x, e.z, e.ry)
	else: _epave.rpc_id(id_ami, e.num, e.x, e.z, e.ry)
@rpc("any_peer", "call_remote", "unreliable_ordered", 6)
func _epave(i: int, x: float, z: float, ry: float) -> void:
	var e: AeroEpave = G.main.final.epaves[clampi(i, 0, 2)]
	if not e.fini: e.x = x; e.z = z; e.ry = ry; e.placer()
@rpc("any_peer", "call_remote", "reliable")
func _epave_fin(i: int, x: float, z: float, ry: float) -> void:
	var e: AeroEpave = G.main.final.epaves[clampi(i, 0, 2)]
	e.x = x; e.z = z; e.ry = ry; e.fini = true; e.placer()

func _jouer_loin(id: String) -> void:
	var m = G.main
	m.descendre()
	if not meme_niveau():
		for n in m.M.niveaux: if n.nom == niv_ami: m.changer(n)
	m.histoire.scene(id)

# ------------------------------------------------------------------ la voiturette, à deux
func _envoyer_moi() -> void:
	super()
	var m = G.main
	var v: AeroVoiturette = m.voit if m.voit else m.passager
	if v == null: _voit.rpc_id(id_ami, -1, 0, 0.0, 0.0, 0.0, 0.0)
	else: _voit.rpc_id(id_ami, m.voitures.find(v), 0 if m.voit else 1, v.x, v.z, v.cap, v.v)

@rpc("any_peer", "call_remote", "unreliable_ordered", 5)
func _voit(i: int, s: int, x: float, z: float, cap: float, vit: float) -> void:
	var l: Array = G.main.voitures
	if i >= l.size(): return
	if voit_ami >= 0 and (i != voit_ami or s != siege_ami) and siege_ami == 0: _gare()
	if i >= 0 and s == 0 and (voit_ami != i or siege_ami != 0):
		if G.main.voit == l[i]:                          # montés tous les deux au même instant : l'hôte garde le volant
			if hote: return
			G.main.descendre()
		l[i].monter()
	voit_ami = i; siege_ami = s
	if i >= 0 and s == 0: _voit_c = [x, z, cap, vit]
func _gare() -> void:
	var v: AeroVoiturette = G.main.voitures[voit_ami]
	if G.main.voit != v: v.descendre()

## La voiturette où il est, si c'est lui qui conduit.
func conduit() -> AeroVoiturette: return G.main.voitures[voit_ami] if ami_la() and voit_ami >= 0 and siege_ami == 0 else null
## Est-il passager de celle-ci ?
func passager_de(v) -> bool: return ami_la() and voit_ami >= 0 and siege_ami == 1 and G.main.voitures[voit_ami] == v

func _process(dt: float) -> void:
	super(dt)
	if not ami_la() or G.mode == "title": return
	_t_niv -= dt
	if _t_niv <= 0.0: nouveau_niveau()
	var v := conduit()
	if v and not _voit_c.is_empty():
		var k := 1.0 - exp(-12.0 * dt)
		if Vector2(v.x - _voit_c[0], v.z - _voit_c[1]).length() > 6.0: k = 1.0
		v.x = lerpf(v.x, _voit_c[0], k); v.z = lerpf(v.z, _voit_c[1], k); v.cap = lerp_angle(v.cap, _voit_c[2], k); v.v = _voit_c[3]
		v.poser(dt); v.bruit_moteur()

func _tick_corps(dt: float) -> void:
	super(dt)
	if not meme_niveau(): _corps.visible = false
	if voit_ami < 0 or _h == null or ami.terre: return
	var t: Transform3D = G.main.voitures[voit_ami].siege(siege_ami)
	_corps.position = t.origin; _h.transform = Transform3D(t.basis, Vector3.ZERO)
	_h.jouer("assis", 0.2)
	if siege_ami == 0:
		_h.vise = null; _h.lame = null
		if _h.arme: _h.arme.visible = false
		_lampe.visible = false
	_nom_l.position = Vector3(0, 1.75, 0)

func _part(id: int) -> void:
	if hote and id == id_ami and voit_ami >= 0 and siege_ami == 0: _gare()
	super(id)

func compagnon(a, dt: float) -> void:
	if G.equipe.assise: return
	if not meme_niveau(): a.visible = false; return
	super(a, dt)
