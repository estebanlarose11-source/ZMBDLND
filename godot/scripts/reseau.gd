extends Node
## Jouer à deux, chacun sur son PC, sur le même réseau local ou par Internet avec un code (internet.gd) (G.reseau).
##  - Un joueur héberge (partie neuve ou reprise), l'autre rejoint quand il veut : il reçoit l'état de la partie de
##    l'hôte (le même format que la sauvegarde) et apparaît à côté de lui.
##  - Les morts : chacun est mené par UN des deux PC, celui du joueur le plus proche (`loin` = mené par l'autre). Son
##    propriétaire décide où il va et qui il frappe, l'autre le montre. Quand l'autre joueur est plus près, on le cède.
##  - L'histoire : chaque PC envoie où il en est (`_ou_on_en_est`) ; l'autre rattrape ce qui lui manque avec les mêmes
##    fonctions que d'habitude (`_rattraper`). Tout y est « une fois fait, c'est fait » : l'ordre d'arrivée ne compte pas.
##  - Le sac, les armes, ce qu'on fouille et les blessures restent à chacun.
##  - À zéro de vie on tombe à terre : l'autre peut relever (maintenir « utiliser »). Les deux à terre : perdu.
##  - Seul l'hôte écrit la sauvegarde ; les affaires de l'invité y sont gardées pour la fois suivante.

const PORT := 47654
const PORT_CHERCHE := 47655
const CODE := "ZMBLAND-DUO"
const PRES := 60.0                     # à cette distance on joue « ensemble »
const TERRE_T := 45.0                  # temps à terre avant de revenir tout seul près de l'autre
const RELEVER := 3.0
const ETATS := ["rise", "chase", "attack", "slam", "erre", "cri", "dead"]
const SORTES := ["walk", "jog", "run"]

class Ami:
	var nom := "Équipier"
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var yaw := 0.0
	var pitch := 0.0
	var cible := Vector3.ZERO
	var v := 0.0
	var vie := 1.0
	var terre := false
	var occupe := false                # cinématique, écran de fin : ses morts restent à l'autre
	var torche := true
	var vise := false
	var arme := ""
	var coup := false                  # il frappe (ou accélère, pour la tronçonneuse)
	var coup_t := 9.0
	var couche := 0.0                  # à terre : 0 debout, 1 au sol
	var cap := 0.0
	var zone := ""
	var vu := -99.0                    # dernière nouvelle (s)
	var pret := false                  # il est dans la partie

var net: Node                          # par Internet : internet.gd
var ami := Ami.new()
var hote := false
var invite := false
var pair: ENetMultiplayerPeer
var id_ami := 0
var etat := ""                         # ce qu'on montre dans l'écran « Jouer à deux »
var jeux: Array = []                   # parties trouvées : {ip, nom, quoi, build, vu}
var perso_ami := {}                    # les affaires de l'invité (gardées dans la sauvegarde de l'hôte)
var gen := 0                           # numéro de la partie : ce qui date d'avant un redémarrage est ignoré
var terre := false                     # je suis à terre
var terre_t := 0.0
var _leve_t := -1.0                     # on vient de le relever : ses messages « à terre » encore en route ne comptent plus

var _udp: PacketPeerUDP
var _cherche_t := 0.0
var _suivant := 0
var _par_nid := {}                     # nid → Zombie
var _t := 0.0
var _t_moi := 0.0
var _t_morts := 0.0
var _t_hist := 0.0
var _t_perso := 0.0
var _hist_envoye := ""
var _distant := {}                     # où en est l'autre
var _corps: Node3D
var _h: Humain
var _arme_vue := ""
var _lampe: SpotLight3D
var _nom_l: Label3D
var _lueur: OmniLight3D
var _pas := 0.0
var _allies := {}                      # l'invité : où sont les compagnons chez l'hôte
var _dit_attente := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	net = preload("res://scripts/internet.gd").new()
	net._R = self
	add_child(net)
	multiplayer.peer_connected.connect(_arrive)
	multiplayer.peer_disconnected.connect(_part)
	multiplayer.connected_to_server.connect(_connecte)
	multiplayer.connection_failed.connect(_rate)
	multiplayer.server_disconnected.connect(_hote_parti)

## Ce que le chapitre 2 change (aero/reseau_aero.gd).
var ouverture := "prologue"
func version() -> int: return G.BUILD

func _rate() -> void:
	if net.reessaie(): return
	_fermer(); etat = "Impossible de rejoindre cette partie. Vérifie l'adresse et le pare-feu de l'autre PC."

## Le temps que internet.gd se serve du port (personne n'est encore connecté).
func fermer_port() -> void:
	if pair: pair.close(); pair = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if _udp: _udp.close(); _udp = null
	hote = false

# ------------------------------------------------------------------ petits états
## Une partie à deux est ouverte (l'autre est peut-être encore attendu).
func actif() -> bool:
	return hote or invite

## L'autre joueur est là, dans la partie.
func ami_la() -> bool:
	return actif() and id_ami != 0 and ami.pret

func _ami_joue() -> bool:
	return ami_la() and not ami.terre and not ami.occupe and _t - ami.vu < 3.0

func _dist_ami(p: Vector2) -> float:
	return p.distance_to(Vector2(ami.x, ami.z))

func pres_ami(x: float, z: float, r: float) -> bool:
	return ami_la() and _dist_ami(Vector2(x, z)) < r

## Peut-on poser ici un groupe de morts ? Un seul des deux PC le fait : l'hôte, ou l'invité quand l'hôte est loin.
func peupler(p: Vector2) -> bool:
	if not ami_la(): return true
	if hote: return _dist_ami(p) > 24.0
	return _dist_ami(p) > 110.0 or ami.zone != "ville"

## Qui s'occupe de ce qui se passe ici (vagues de la machine) : l'hôte, sauf s'il est loin et que l'invité y est.
func meneur(p: Vector2) -> bool:
	if not ami_la(): return true
	var moi := Vector2(G.player.x, G.player.z).distance_to(p) < PRES
	var lui := _dist_ami(p) < PRES
	return (moi or not lui) if hote else (moi and not lui)

## Les morts actifs autour de moi (les miens et ceux de l'autre tout près), pour le directeur.
func compte() -> int:
	var P = G.player
	var n := 0
	for zb in G.zombies:
		if zb.dead or zb.calm: continue
		if not zb.loin or Vector2(zb.x - P.x, zb.z - P.z).length() < PRES: n += 1
	return n

func plafond_k() -> float:
	return 1.4 if ami_la() and _dist_ami(Vector2(G.player.x, G.player.z)) < PRES else 1.0

func mon_nom() -> String:
	var n := String(G.settings.get("pseudo", "")).strip_edges()
	return n if n != "" else ("Hôte" if hote else "Équipier")

## Les adresses de ce PC sur le réseau local.
func adresses() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."): out.append(a)
	out.sort_custom(func(a, b): return a.begins_with("192.168.") and not b.begins_with("192.168."))
	return out

# ------------------------------------------------------------------ héberger, chercher, rejoindre, quitter
func heberger() -> bool:
	quitter()
	pair = ENetMultiplayerPeer.new()
	if pair.create_server(PORT, 2) != OK:
		pair = null
		etat = "Impossible d'ouvrir la partie : le jeu est peut-être déjà lancé une autre fois sur ce PC."
		return false
	multiplayer.multiplayer_peer = pair
	hote = true
	_udp = PacketPeerUDP.new()
	if _udp.bind(PORT_CHERCHE) != OK: _udp = null
	print("DUO partie ouverte · ", adresses())
	return true

## L'écran « Jouer à deux » est ouvert : on demande à tout le réseau local qui héberge.
func chercher() -> void:
	if actif(): return
	if _udp == null:
		_udp = PacketPeerUDP.new()
		_udp.set_broadcast_enabled(true)
		if _udp.bind(0) != OK: _udp = null; return
		jeux.clear(); _cherche_t = 0.0

func arreter_recherche() -> void:
	if not hote and _udp: _udp.close(); _udp = null

func _tick_recherche(dt: float) -> void:
	if _udp == null: return
	if hote:
		while _udp.get_available_packet_count() > 0:
			var m := _udp.get_packet().get_string_from_utf8()
			if m != CODE + "?": continue
			_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
			_udp.put_packet(JSON.stringify({"c": CODE, "nom": mon_nom(), "build": version(), "plein": id_ami != 0,
				"quoi": _quoi()}).to_utf8_buffer())
		return
	_cherche_t -= dt
	if _cherche_t <= 0.0:
		_cherche_t = 1.5
		var q := (CODE + "?").to_utf8_buffer()
		var buts := ["255.255.255.255", "127.0.0.1"]
		for a in adresses():
			var base: String = a.substr(0, a.rfind(".") + 1)
			for k in range(1, 256): buts.append(base + str(k))      # aussi adresse par adresse : des box coupent la diffusion
		for b in buts:
			_udp.set_dest_address(b, PORT_CHERCHE)
			_udp.put_packet(q)
	while _udp.get_available_packet_count() > 0:
		var j = JSON.parse_string(_udp.get_packet().get_string_from_utf8())
		var ip := _udp.get_packet_ip()
		if not j is Dictionary or j.get("c", "") != CODE: continue
		var d := {"ip": ip, "nom": String(j.nom).left(20), "build": int(j.build), "plein": bool(j.plein), "quoi": String(j.quoi).left(60), "vu": _t}
		var k := -1
		for i in jeux.size():
			if jeux[i].ip == ip or jeux[i].nom == d.nom and jeux[i].quoi == d.quoi: k = i
		if k < 0: jeux.append(d)
		elif jeux[k].ip == ip: jeux[k] = d
	jeux = jeux.filter(func(e): return _t - e.vu < 6.0)

func _quoi() -> String:
	if G.mode == "title": return "au menu"
	var c: int = maxi(0, G.radio.cur)
	return "%s · %d min de jeu" % [String(G.radio.QUESTS[G.radio.steps[c].act]).capitalize(), int(G.time / 60.0)]

func rejoindre(ip: String, port := PORT, port_a_moi := 0, encore := false) -> bool:
	if encore or port_a_moi > 0: fermer_port()
	else: quitter()
	arreter_recherche()
	pair = ENetMultiplayerPeer.new()
	if not ip.strip_edges().is_valid_ip_address() or pair.create_client(ip.strip_edges(), port, 0, 0, 0, port_a_moi) != OK:
		pair = null
		etat = "Cette adresse n'est pas valable (exemple : 192.168.1.12)."
		return false
	multiplayer.multiplayer_peer = pair
	if port_a_moi > 0: pair.get_peer(1).set_timeout(4, 2500, 4000)         # par Internet : de courts essais, souvent
	invite = true
	_suivant = randi_range(1, 2000000) * 2         # pas les numéros d'une connexion d'avant
	etat = "Connexion à %s…" % ip if port_a_moi == 0 else ""
	return true

func quitter() -> void:
	if actif() and pair:
		if id_ami != 0: _adieu.rpc_id(id_ami)
		multiplayer.poll()
	_fermer()

func _fermer() -> void:
	if pair: pair.close()
	pair = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if _udp: _udp.close(); _udp = null
	hote = false; invite = false; id_ami = 0
	net.oublie()
	ami = Ami.new()
	relever_moi(false)
	_oublier()
	_ranger_corps()
	# les morts qu'il menait sont à moi
	for zb in G.zombies: zb.loin = false

func _oublier() -> void:
	_doux.clear()
	_par_nid.clear(); _distant = {}; _hist_envoye = ""; _allies = {}
	_dit_attente = false

@rpc("any_peer", "call_remote", "reliable")
func _adieu() -> void:
	if invite: _hote_parti()
	else: _part(multiplayer.get_remote_sender_id())

var _vu := 0                            # la dernière fois qu'on a eu de ses nouvelles (ms)
func _arrive(id: int) -> void:
	if hote:
		if id_ami != 0 and id_ami != id:              # la place est prise : par un vivant, ou par quelqu'un dont le jeu a planté ?
			if Time.get_ticks_msec() - _vu < 4000:
				_refus.rpc_id(id, "Cette partie est déjà complète : on y joue à deux.")
				return
			var mort := id_ami
			_part(mort); pair.disconnect_peer(mort, true)
		id_ami = id; _vu = Time.get_ticks_msec()
		net.entre()
		pair.get_peer(id).set_timeout(0, 8000, 20000)
		print("DUO connexion ", id)

func _connecte() -> void:
	id_ami = 1
	net.entre()
	pair.get_peer(1).set_timeout(0, 8000, 20000)
	etat = "Connecté, la partie arrive…"
	_bonjour.rpc_id(1, version(), mon_nom())

func _part(id: int) -> void:
	if not hote or id != id_ami: return
	var n := ami.nom
	id_ami = 0
	ami = Ami.new()
	_oublier(); _ranger_corps()
	for zb in G.zombies: zb.loin = false
	G.say(n.to_upper() + " A QUITTÉ LA PARTIE", Color("#ff9a60"))
	if terre: relever_moi(true)

func _hote_parti() -> void:
	if not invite: return
	_fermer()
	etat = "La partie de l'hôte est fermée, ou la connexion est coupée."
	if G.mode != "title": G.main.to_title()
	G.hud.show_screen("duo")

# ------------------------------------------------------------------ entrer dans la partie
@rpc("any_peer", "call_remote", "reliable")
func _bonjour(build: int, nom: String) -> void:
	if not hote: return
	var id := multiplayer.get_remote_sender_id()
	if build != version():
		if absi(build - version()) == 20000: _refus.rpc_id(id, "Vous n'êtes pas dans le même chapitre : ici c'est le chapitre %d. Ouvre-le depuis le menu, puis rejoins la partie." % (2 if version() > 20000 else 1))
		else: _refus.rpc_id(id, "Les deux PC n'ont pas la même version du jeu (ici %d, chez toi %d). Installe la même sur les deux." % [version(), build])
		return
	if id != id_ami: return
	_vu = Time.get_ticks_msec()
	ami.nom = nom.left(20) if nom.strip_edges() != "" else "Équipier"
	if G.mode in ["title", "over", "dead", "fin"]:
		_attends.rpc_id(id)                       # il entrera au prochain départ
		return
	_envoyer_monde()

@rpc("authority", "call_remote", "reliable")
func _refus(txt: String) -> void:
	_fermer()
	etat = txt

@rpc("authority", "call_remote", "reliable")
func _attends() -> void:
	etat = "Connecté. L'hôte va lancer la partie…"

## L'hôte vient de commencer ou de recharger une partie (main.start_game) : l'invité repart avec lui.
func nouvelle_partie() -> void:
	perso_ami = {}
	relever_moi(false)
	if not hote: return
	_oublier()
	gen += 1
	_neuve.call_deferred()

func _neuve() -> void:
	if hote and id_ami != 0 and G.mode != "title": _envoyer_monde()

func _envoyer_monde() -> void:
	ami.pret = false
	var d: Dictionary = G.sauve.etat("duo")
	var P = G.player
	if perso_ami.is_empty():
		# première fois : les mêmes armes que l'hôte, un sac vide, tout reste à fouiller
		var p: Dictionary = d.player.duplicate(true)
		p.hp = P.hp_max; p.meds = maxi(1, int(p.meds)); p.battery = 100.0; p.jets = ["bouteille"]
		for g in p.guns: g.wear = minf(float(g.wear), 0.3); g.jam = false
		d.player = p
		for k in ["fouille", "caches", "melee", "troc", "sac", "blessures", "chargeurs"]: d.erase(k)
	else:
		for k in perso_ami: d[k] = perso_ami[k]
	Grid.flow_now(P.x, P.z)
	var q: Vector2 = G.equipe.libre(Vector2(P.x, P.z), 1.0, 4.0)
	d.player.x = q.x; d.player.z = q.y; d.player.yaw = P.yaw
	d.erase("ami")
	_monde.rpc_id(id_ami, JSON.stringify(d), gen, mon_nom(), G.time < 3.0 and G.cine.vues.has(ouverture))

@rpc("authority", "call_remote", "reliable")
func _monde(txt: String, g: int, nom: String, debut: bool) -> void:
	var d = JSON.parse_string(txt)
	if not d is Dictionary: return
	gen = g
	_oublier()
	terre = false
	ami.nom = nom
	id_ami = 1
	G.docs.reading = null
	G.hud.visible = true
	G.sauve.charger(d)
	if debut:
		G.cine.vues.erase(ouverture)
		G.cine.jouer(ouverture)
	ami.pret = true; ami.vu = _t
	_pret.rpc_id(1)
	G.say("TU REJOINS " + nom.to_upper(), Color("#58c8ff"))
	print("DUO partie reçue (%d octets)" % txt.length())

@rpc("any_peer", "call_remote", "reliable")
func _pret() -> void:
	if not hote: return
	ami.pret = true; ami.vu = _t
	G.say(ami.nom.to_upper() + " A REJOINT LA PARTIE", Color("#58c8ff"))
	for zb in G.zombies:
		if not zb.dead and not zb.prive: _annoncer(zb)
	print("DUO l'invité est prêt")

## Ses affaires (l'invité les envoie, l'hôte les garde avec la partie).
func _mes_affaires() -> Dictionary:
	var d: Dictionary = G.sauve.etat("duo")
	var o := {}
	for k in ["player", "chargeurs", "fouille", "caches", "melee", "troc", "sac", "blessures", "craft"]: o[k] = d[k]
	return o

@rpc("any_peer", "call_remote", "reliable")
func _affaires(txt: String, sauver: bool) -> void:
	if not hote: return
	var d = JSON.parse_string(txt)
	if d is Dictionary: perso_ami = d
	if sauver:
		var ok: bool = G.sauve.write("refuge duo")
		G.say("PARTIE SAUVEGARDÉE PAR " + ami.nom.to_upper() if ok else "SAUVEGARDE IMPOSSIBLE", Color("#b8d8a8") if ok else Color("#ff7060"))

## L'invité dort à un refuge : c'est l'hôte qui sauvegarde.
func demander_sauvegarde() -> bool:
	if not ami_la(): return false
	_affaires.rpc_id(1, JSON.stringify(_mes_affaires()), true)
	return true

# ------------------------------------------------------------------ chaque image
func _process(dt: float) -> void:
	_t += dt
	_tick_recherche(dt)
	if not ami_la(): return
	if G.mode == "title": return
	_t_moi -= dt; _t_morts -= dt; _t_hist -= dt; _t_perso -= dt
	if _t_moi <= 0.0:
		_t_moi = 0.05
		_envoyer_moi()
	if _t_morts <= 0.0:
		_t_morts = 0.066
		_envoyer_morts()
	if _t_hist <= 0.0:
		_t_hist = 0.25
		var h := JSON.stringify(_ou_on_en_est())
		if h != _hist_envoye and G.mode != "over":
			_hist_envoye = h
			_histoire.rpc_id(id_ami, h, gen)
		_envoyer_doux()
		_ceder()
		if G.mode == "play" and not G.cine.actif and G.player.alive: _rattraper()
	if invite and _t_perso <= 0.0 and G.mode in ["play", "pause", "sac"] and G.player.alive:
		_t_perso = 20.0
		_affaires.rpc_id(1, JSON.stringify(_mes_affaires()), false)
	_tick_corps(dt)
	_tick_cine()

# ------------------------------------------------------------------ l'autre joueur
func _envoyer_moi() -> void:
	var P = G.player
	var occ: bool = G.mode in ["cine", "fin", "over", "dead"]
	var f := (1 if terre else 0) | (2 if occ else 0) | (4 if P.torch_on and P.torch_k > 0.2 and not terre else 0) | (8 if P.ads > 0.4 else 0)
	var Me = G.melee
	var cac: bool = Me.en_main or Me.coup != null
	if cac and (Me.coup != null and not Me.coup.fait or Me.arme in ["tronco", "aspire"] and Me.regime > 0.5): f |= 16
	_moi.rpc_id(id_ami, PackedFloat32Array([P.x, P.y, P.z, P.yaw, P.pitch, Vector2(P.vx, P.vz).length(), P.hp / P.hp_max, f]), ("+" + (Me.arme if Me.coup == null else Me.coup.arme)) if cac else P.gun().id, G.zone)
	if hote and not G.equipe.sauves().is_empty():
		var a := {}
		for n in G.equipe.sauves():
			var e = G.equipe.gens[n]
			a[n] = [snappedf(e.x, 0.01), snappedf(e.z, 0.01), snappedf(e.yaw, 0.01), snappedf(e.v.length(), 0.1),
				[e.cible.x, e.cible.z] if e.cible != null and is_instance_valid(e.cible) else []]
		_compagnons.rpc_id(id_ami, a, G.equipe.ordre)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _moi(a: PackedFloat32Array, arme: String, zone: String) -> void:
	if a.size() < 8 or (hote and multiplayer.get_remote_sender_id() != id_ami): return
	_vu = Time.get_ticks_msec()
	ami.cible = Vector3(a[0], a[1], a[2]); ami.yaw = a[3]; ami.pitch = a[4]; ami.v = a[5]; ami.vie = a[6]
	var f := int(a[7])
	var avant := ami.terre
	ami.terre = f & 1 != 0 and _t > _leve_t; ami.occupe = f & 2 != 0; ami.torche = f & 4 != 0; ami.vise = f & 8 != 0
	if f & 16 != 0 and not ami.coup: ami.coup_t = 0.0
	ami.coup = f & 16 != 0
	ami.arme = arme; ami.zone = zone
	if _t - ami.vu > 3.0 or Vector2(ami.x - a[0], ami.z - a[2]).length() > 6.0: ami.x = a[0]; ami.y = a[1]; ami.z = a[2]
	ami.vu = _t
	if ami.terre and not avant:
		G.say(ami.nom.to_upper() + " EST À TERRE · VA LE RELEVER", Color("#ff5a40"))
		Sfx.play("sting", -6.0)

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _compagnons(a: Dictionary, ordre: int) -> void:
	_allies = a
	G.equipe.ordre = ordre

func _ranger_corps() -> void:
	if _corps: _corps.queue_free()
	_corps = null; _h = null; _lampe = null; _nom_l = null; _moteur3 = null; _arme_vue = ""

func _faire_corps() -> void:
	_corps = Node3D.new()
	_corps.name = "Equipier"
	G.main.add_child(_corps)
	if Humain.existe("soldat"):
		_h = Humain.creer("soldat")
		_corps.add_child(_h)
	_lampe = SpotLight3D.new()
	_lampe.light_color = G.player.torch.light_color
	_lampe.light_energy = 5.0
	_lampe.spot_range = 24.0; _lampe.spot_angle = 38.0; _lampe.spot_attenuation = 1.2
	_lampe.light_projector = G.player.torch.light_projector
	_lampe.shadow_enabled = int(G.settings.quality) >= 2
	_lampe.distance_fade_enabled = true; _lampe.distance_fade_begin = 45.0; _lampe.distance_fade_length = 15.0
	_lampe.light_volumetric_fog_energy = 0.3
	_corps.add_child(_lampe)
	_lueur = OmniLight3D.new()
	_lueur.light_color = Color(1.0, 0.7, 0.4); _lueur.omni_range = 6.0; _lueur.light_energy = 0.0
	_corps.add_child(_lueur)
	_nom_l = Label3D.new()
	_nom_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nom_l.fixed_size = true; _nom_l.no_depth_test = true
	_nom_l.pixel_size = 0.0011; _nom_l.font_size = 26; _nom_l.outline_size = 8
	_nom_l.font = Paint.font("inter_s")
	_nom_l.modulate = Color("#9fdcff")
	_corps.add_child(_nom_l)

## Son arme de corps à corps : levée sur l'épaule, puis le coup part de haut en bas ; la tronçonneuse pointe devant.
var _moteur3: AudioStreamPlayer3D
func _frappe_ami(dt: float, a: String, dir: Vector3) -> void:
	var o := Vector3(ami.x, ami.y + 1.42, ami.z)
	var av := Vector3(dir.x, 0.0, dir.z).normalized()
	if a in ["tronco", "aspire"]:
		if _moteur3 == null or not is_instance_valid(_moteur3):
			_moteur3 = AudioStreamPlayer3D.new()
			_moteur3.bus = "SFX"; _moteur3.unit_size = 6.0; _moteur3.max_distance = 60.0; _moteur3.position.y = 1.2
			_corps.add_child(_moteur3)
		var s: String = ("tronco_fond" if ami.coup else "tronco_ralenti") if a == "tronco" else ("aspire_fond" if ami.coup else "")
		if s == "": _moteur3.stop()
		if Sfx.groups.has(s) and (_moteur3.stream != Sfx.groups[s][0] or not _moteur3.playing):
			_moteur3.stream = Sfx.groups[s][0]; _moteur3.play()
		_h.vise = o + (av + Vector3(0, -0.35, 0)) * 8.0
		_h.lame = av + Vector3(0, 0.12 if ami.coup else 0.45, 0)
		return
	if _moteur3 and is_instance_valid(_moteur3): _moteur3.stop()
	if ami.coup_t == 0.0: Sfx.play3d("elan_lourd", o, -4.0)
	ami.coup_t += dt
	var k := smoothstep(0.0, 0.16, ami.coup_t) * (1.0 - smoothstep(0.32, 0.7, ami.coup_t))
	var cote := av.cross(Vector3.UP)
	_h.vise = o + (av + Vector3.UP * lerpf(0.05, -0.45, k) + cote * lerpf(0.45, -0.35, k)) * 8.0
	_h.lame = (Vector3.UP + av * -0.35 + cote * 0.3).lerp(av + Vector3.DOWN * 0.45 - cote * 0.5, k)

func _tick_corps(dt: float) -> void:
	if _corps == null: _faire_corps()
	var k := 1.0 - exp(-14.0 * dt)
	ami.x = lerpf(ami.x, ami.cible.x, k); ami.y = lerpf(ami.y, ami.cible.y, k); ami.z = lerpf(ami.z, ami.cible.z, k)
	_corps.position = Vector3(ami.x, ami.y, ami.z)
	ami.couche = move_toward(ami.couche, 1.0 if ami.terre else 0.0, dt * (1.5 if ami.terre else 2.2))
	var P = G.player
	var d := Vector2(ami.x - P.x, ami.z - P.z).length()
	_corps.visible = d < 120.0 and not G.mode in ["cine", "fin", "over", "title"]
	var dir := Vector3(-sin(ami.yaw) * cos(ami.pitch), sin(ami.pitch), -cos(ami.yaw) * cos(ami.pitch))
	if _h:
		# à terre : il bascule sur le dos, assis contre le sol, et ne tourne plus sur lui-même quand il regarde autour
		if not ami.terre: ami.cap = lerp_angle(ami.cap, ami.yaw + PI, minf(1.0, dt * 12.0))
		var kc := G.smooth(ami.couche)
		_h.basis = Basis(Vector3.UP, ami.cap) * Basis(Vector3.RIGHT, -0.95 * kc)
		_h.position = Vector3.UP * lerpf(0.0, 0.13, kc) + (Vector3.UP - _h.basis.y) * 0.52 - Vector3.UP * 0.52 * kc
		_h.blesse = kc
		_h.process_mode = Node.PROCESS_MODE_INHERIT if d < 40.0 else Node.PROCESS_MODE_DISABLED
		if ami.terre:
			_h.jouer("assis", 0.45)
			_h.vise = null; _h.humeur = "peur"
		else:
			if ami.v > 0.3: _h.marcher(ami.v)
			else: _h.jouer("repos", 0.25)
			_h.vise = Vector3(ami.x, ami.y + 1.42, ami.z) + dir * 8.0
			_h.humeur = "dur"
		_h.regarde = null if ami.terre else Vector3(ami.x, ami.y + 1.62, ami.z) + dir * 6.0
		var cac: String = ami.arme.substr(1) if ami.arme.begins_with("+") else ""
		if _arme_vue != ami.arme and (G.WEAPONS.has(ami.arme) or G.melee.ARMES.has(cac)):
			_arme_vue = ami.arme
			if _h.arme: _h.arme.queue_free(); _h.arme = null
			if cac != "": _h.armer_melee(cac)
			else: _h.armer(ami.arme)
		_h.lame = null
		if cac != "" and not ami.terre: _frappe_ami(dt, cac, dir)
		elif _moteur3: _moteur3.stop()
		if _h.arme: _h.arme.visible = not ami.terre and _corps.visible
	_lampe.visible = ami.torche and not ami.terre
	_lampe.position = Vector3(0, 1.45, 0) + dir * 0.35
	if absf(dir.y) < 0.98: _lampe.look_at_from_position(_corps.position + _lampe.position, _corps.position + _lampe.position + dir)
	_lueur.light_energy = maxf(0.0, _lueur.light_energy - dt * 60.0)
	_lueur.position = _lampe.position + dir * 0.4
	_nom_l.position = Vector3(0, 1.1 if ami.terre else 2.05, 0)
	_nom_l.text = ("%s\nÀ TERRE" % ami.nom) if ami.terre else ami.nom
	_nom_l.modulate = Color("#ff6a50") if ami.terre else Color("#9fdcff")
	_nom_l.modulate.a = 1.0 if ami.terre else clampf((d - 2.0) / 2.0, 0.0, 0.85)
	# ses pas
	if ami.v > 0.8 and d < 25.0 and not ami.terre:
		_pas += dt * ami.v * 0.62
		if _pas > 1.0:
			_pas = 0.0
			Sfx.play3d("step", Vector3(ami.x, ami.y + 0.1, ami.z), -10.0 + (4.0 if ami.v > 5.0 else 0.0))

## Les compagnons, chez l'invité : là où l'hôte les voit (equipe.gd).
func compagnon(a, dt: float) -> void:
	var e = _allies.get(a.nom)
	if e == null: return
	var p := Vector2(e[0], e[1])
	var ici := Vector2(a.x, a.z)
	if ici.distance_to(p) > 5.0: ici = p
	ici = ici.lerp(p, 1.0 - exp(-12.0 * dt))
	a.x = ici.x; a.z = ici.y
	a.yaw = lerp_angle(a.yaw, float(e[2]), minf(1.0, dt * 9.0))
	a.position = Vector3(a.x, Rues.floor_y(a.x, a.z), a.z)
	a.rotation.y = a.yaw
	var d := Vector2(a.x - G.player.x, a.z - G.player.z).length()
	a.visible = d < 70.0
	if a.h == null: return
	a.h.process_mode = Node.PROCESS_MODE_INHERIT if d < 28.0 else Node.PROCESS_MODE_DISABLED
	if float(e[3]) > 0.25: a.h.marcher(float(e[3]))
	elif not a.h.parle(): a.h.jouer("nerveux" if not e[4].is_empty() else "repos", 0.4)
	a.h.vise = Vector3(e[4][0], 1.25, e[4][1]) if not e[4].is_empty() else null
	a.h.regarde = a.h.vise

func changer_ordre() -> void: _ordre.rpc_id(1)
@rpc("any_peer", "call_remote", "reliable")
func _ordre() -> void: G.equipe.changer_ordre()

# ------------------------------------------------------------------ tirs, bruits, objets lancés
func tir(id: String, o: Vector3, fin) -> void:
	if ami_la(): _tir.rpc_id(id_ami, id, o, fin if fin is Vector3 else Vector3.INF)

@rpc("any_peer", "call_remote", "unreliable", 2)
func _tir(id: String, o: Vector3, fin: Vector3) -> void:
	if G.mode in ["cine", "fin", "over", "title"]: return
	Sfx.play3d("shot_" + id, o, 2.0)
	if _lueur and o.distance_to(_corps.position) < 3.5: _lueur.light_energy = 6.0
	if fin.is_finite():
		G.fx.tracer(o, fin)
		G.fx.muzzle_smoke(o, (fin - o).normalized(), false)

func bruit(p: Vector3, rng: float, kind: String) -> void:
	if ami_la() and (rng >= 12.0 or rng >= 6.0 and _dist_ami(Vector2(p.x, p.z)) < 45.0): _bruit.rpc_id(id_ami, p, rng, kind)

@rpc("any_peer", "call_remote", "reliable", 2)
func _bruit(p: Vector3, rng: float, kind: String) -> void:
	if G.mode in ["title", "over", "fin"]: return
	G.noise(p, rng, kind, true)

func jet(kind: String, p: Vector3, v: Vector3) -> void:
	if ami_la(): _jet.rpc_id(id_ami, kind, p, v)
@rpc("any_peer", "call_remote", "reliable")
func _jet(kind: String, p: Vector3, v: Vector3) -> void:
	if G.mode != "title": G.bruit.lancer_loin(kind, p, v)

func alarme(i: int) -> void:
	if ami_la(): _alarme.rpc_id(id_ami, i)
@rpc("any_peer", "call_remote", "reliable")
func _alarme(i: int) -> void:
	G.bruit._ensure_alarms()
	if i >= 0 and i < G.bruit.alarms.size() and G.bruit.alarms[i].t < 0.0: G.bruit.trigger(G.bruit.alarms[i], true)

# ------------------------------------------------------------------ les morts
## Un mort vient d'arriver ici (director.spawn) : l'autre PC le fait apparaître aussi.
func apparu(zb, stats: Dictionary) -> void:
	zb.prive = stats.get("prive", false)
	if stats.get("pharmacien", false): zb.set_meta("pharmacien", true)
	if not ami_la() or zb.prive: return
	_annoncer(zb)

func _numero(zb) -> void:
	if zb.nid == 0:
		_suivant += 2
		zb.nid = _suivant + (0 if hote else 1)
	_par_nid[zb.nid] = zb

func _annoncer(zb) -> void:
	_numero(zb)
	_apparait.rpc_id(id_ami, gen, _fiche(zb), {"type": zb.type, "kind": zb.kind, "speed": zb.speed, "hp": zb.max_hp, "level": 0.0,
		"special": zb.special, "boss": zb.boss, "mkey": zb.mkey, "asleep": zb.dormant, "erre": zb.state == "erre", "yaw": zb.yaw, "pose": "",
		"pharmacien": zb.has_meta("pharmacien")}, zb.loin)

func _fiche(zb) -> Dictionary:
	return {"n": zb.nid, "x": zb.x, "z": zb.z, "yaw": zb.yaw, "hp": zb.hp, "max": zb.max_hp, "s": zb.state, "kind": zb.kind, "v": zb.speed,
		"lame": zb.lame, "rage": zb.rage, "t": zb.t, "slam": zb.slam_cd, "cri": zb.cri_cd, "stat": zb.dormant, "bend": zb.bend, "pose": zb.erre_pose}

## `a_moi` : le PC qui annonce ne le mène pas (il me le rend, après une reconnexion).
@rpc("any_peer", "call_remote", "reliable")
func _apparait(g: int, f: Dictionary, stats: Dictionary, a_moi: bool) -> void:
	if g != gen or G.mode == "title": return
	if _par_nid.has(f.n) and is_instance_valid(_par_nid[f.n]): return
	var zb: Zombie = G.director.poser_loin(f.x, f.z, stats)
	zb.nid = int(f.n)
	_par_nid[zb.nid] = zb
	_remettre(zb, f)
	zb.loin = not a_moi
	zb.net = Vector3(zb.x, zb.yaw, zb.z)
	if zb.dormant: G.batiments.horde.append(zb)
	if stats.get("pharmacien", false):
		zb.set_meta("pharmacien", true)
		G.quetes.pharmacist = zb
		G.quetes.key = maxi(G.quetes.key, 1)
	if zb.boss:
		G.campagne.boss = zb; G.campagne.boss_sorti = true; G.campagne.boss_t = 0.0
		G.say("LE COLOSSE", Color("#ff4a3a"))
		G.cendres.colosse_sorti()

func _remettre(zb, f: Dictionary) -> void:
	zb.x = f.x; zb.z = f.z; zb.yaw = f.yaw; zb.hp = f.hp; zb.max_hp = f.max; zb.speed = f.v; zb.kind = f.kind
	zb.lame = f.lame; zb.rage = f.rage; zb.slam_cd = f.slam; zb.cri_cd = f.cri; zb.dormant = f.stat; zb.bend = f.bend
	var s: String = f.s
	if s in ["attack", "slam", "cri"]: s = "chase"
	zb.state = s
	zb.t = f.t
	zb.erre_pose = f.pose
	zb.erre_home = Vector2(zb.x, zb.z); zb.erre_to = zb.erre_home
	zb.atk_t = -1.0; zb.last_d = 1e9; zb.stuck_t = 0.0; zb.lost_t = 0.0
	if s != "rise": zb.rising = false; zb.position = Vector3(zb.x, zb.gy(), zb.z)

func _envoyer_morts() -> void:
	var a := PackedFloat32Array()
	var la := {}
	for zb in G.zombies:
		if zb.gone or zb.prive or zb.dead and zb.nid == 0: continue
		if zb.nid == 0:
			_annoncer(zb)
		la[zb.nid] = true
		if zb.loin or zb.dead: continue
		var code: int = maxi(0, ETATS.find(zb.state)) * 4 + maxi(0, SORTES.find(zb.kind)) + (64 if zb.dormant else 0)
		a.append_array([zb.nid, zb.x, zb.z, zb.yaw, code, zb.hp])
		if a.size() >= 6 * 50:
			_morts.rpc_id(id_ami, a); a = PackedFloat32Array()
	if not a.is_empty(): _morts.rpc_id(id_ami, a)
	# ceux qu'on a rangés (partis loin, apparition finie)
	var partis := PackedInt32Array()
	for n in _par_nid.keys():
		if la.has(n): continue
		var zb = _par_nid[n]
		if is_instance_valid(zb) and not zb.gone and zb in G.zombies: continue
		if not (is_instance_valid(zb) and (zb.dead or zb.loin)): partis.append(n)
		_par_nid.erase(n)
	if not partis.is_empty(): _ranges.rpc_id(id_ami, partis)

@rpc("any_peer", "call_remote", "unreliable_ordered", 3)
func _morts(a: PackedFloat32Array) -> void:
	for i in range(0, a.size() - 5, 6):
		var zb = _par_nid.get(int(a[i]))
		if zb == null or not is_instance_valid(zb) or not zb.loin or zb.dead: continue
		var c := int(a[i + 4])
		zb.recu(a[i + 1], a[i + 2], a[i + 3], ETATS[clampi((c & 63) / 4, 0, ETATS.size() - 1)], SORTES[clampi(c % 4, 0, 2)], a[i + 5], c & 64 != 0)

@rpc("any_peer", "call_remote", "reliable")
func _ranges(l: PackedInt32Array) -> void:
	for n in l:
		var zb = _par_nid.get(n)
		_par_nid.erase(n)
		if zb != null and is_instance_valid(zb) and not zb.dead: zb.gone = true; zb.visible = false

## Ceux qui sont plus près de l'autre joueur passent sous son PC.
func _ceder() -> void:
	if not _ami_joue(): return
	var P = G.player
	var hors: bool = terre or not P.alive or G.mode in ["cine", "fin", "over", "dead"]
	for zb in G.zombies:
		if zb.loin or zb.dead or zb.prive or zb.nid == 0 or zb.state in ["rise", "slam", "cri", "attack"] and not hors or zb.gone: continue
		if _t < zb.net_t: continue
		var moi := Vector2(zb.x - P.x, zb.z - P.z).length()
		var lui := _dist_ami(Vector2(zb.x, zb.z))
		if not hors and lui + (4.0 if zb.boss else 1.8) > moi: continue
		zb.loin = true
		zb.net = Vector3(zb.x, zb.yaw, zb.z)
		_cede.rpc_id(id_ami, _fiche(zb))

@rpc("any_peer", "call_remote", "reliable")
func _cede(f: Dictionary) -> void:
	var zb = _par_nid.get(f.n)
	if zb == null or not is_instance_valid(zb) or zb.dead: return
	var ici := Vector2(zb.x, zb.z)
	_remettre(zb, f)
	if ici.distance_to(Vector2(zb.x, zb.z)) < 1.5: zb.x = ici.x; zb.z = ici.y      # pas de saut à l'écran
	zb.loin = false
	zb.net_t = _t + 1.2

## Brûlures et autres dégâts qui durent : envoyés par paquets.
var _doux := {}
func degats_doux(zb, dmg: float, how: String) -> void:
	var e: Array = _doux.get(zb.nid, [0.0, how, zb])
	e[0] += dmg; e[1] = how
	_doux[zb.nid] = e

func _envoyer_doux() -> void:
	for n in _doux:
		var zb = _doux[n][2]
		if is_instance_valid(zb) and not zb.dead: _degats.rpc_id(id_ami, n, _doux[n][0], false, _doux[n][1], Relief.p(zb.x, 1.0, zb.z), Vector3.ZERO)
	_doux.clear()

## Je touche un mort mené par l'autre PC (weapons.damage_zombie, bricole, equipe) : c'est lui qui compte les dégâts.
func degats(zb, dmg: float, head: bool, how: String, pt: Vector3, dir: Vector3) -> void:
	_degats.rpc_id(id_ami, zb.nid, minf(dmg, 1e7), head, how, pt, dir)

@rpc("any_peer", "call_remote", "reliable")
func _degats(n: int, dmg: float, head: bool, how: String, pt: Vector3, dir: Vector3) -> void:
	var zb = _par_nid.get(n)
	if zb == null or not is_instance_valid(zb) or zb.dead: return
	if zb.loin:                                  # il vient de repartir dans l'autre sens
		_degats.rpc_id(id_ami, n, dmg, head, how, pt, dir)
		return
	zb.hp -= dmg
	if how in ["zap", "smash"]:
		if not zb.boss: zb.stun = maxf(zb.stun, 0.8)
		elif zb.stun_imm <= 0.0: zb.stun = maxf(zb.stun, 0.9 if zb.rage else 1.4); zb.stun_imm = 3.5
	if dmg >= 5.0:
		G.weapons._gicle(zb, pt, head)
	if zb.hp <= 0.0:
		zb.push_v = dir * clampf(dmg / 28.0, 1.4, 5.5); zb.push_pt = pt
		zb.tueur = how
		zb.arme = how if how in G.melee.MOTS else ""; zb.coup_dir = (dir + Vector3.UP * (1.4 if how == "golf" else 0.4)).normalized()
		zb.part = "tete" if head else ("buste" if how == "scie" else ("jambe_" if pt.y - zb.gy() < zb.H * 0.47 else "bras_") + ["g", "d"].pick_random())
		zb.die(head)
		G.kills += 1
	else: zb.hit(pt, dmg, head, dir, dmg >= 8.0 and how in G.weapons.MARQUE)

## Un mort vient de tomber ici (zombie.die) : `tueur` = comment l'autre joueur l'a tué, vide si c'est moi.
func tombe(zb, head: bool) -> void:
	if not ami_la() or zb.loin or zb.prive or zb.nid == 0: return
	_tombe.rpc_id(id_ami, zb.nid, zb.x, zb.z, head, zb.push_v, zb.push_pt, zb.tueur, zb.arme, zb.part, zb.coup_dir)

@rpc("any_peer", "call_remote", "reliable")
func _tombe(n: int, x: float, z: float, head: bool, pv: Vector3, pp: Vector3, tueur: String, arme: String, part: String, cd: Vector3) -> void:
	var zb = _par_nid.get(n)
	if zb == null or not is_instance_valid(zb) or zb.dead: return
	if Vector2(zb.x - x, zb.z - z).length() > 1.0: zb.x = x; zb.z = z; zb.position = Vector3(x, zb.gy(), z)
	zb.hp = 0.0
	zb.push_v = pv; zb.push_pt = pp
	zb.arme = arme; zb.part = part; zb.coup_dir = cd; zb.tueur = tueur
	zb.loin = true
	zb.rising = false
	zb.die(head)
	zb.loin = false
	G.kills += 1
	if tueur != "" and not tueur.begins_with("allie"):          # c'est moi qui l'ai eu : mon butin
		if head: G.heads += 1
		G.player.rumble(0.3, 0.3, 0.08)
		G.kill.emit(zb, head, tueur)

## L'Aspire Z tire à lui un mort que l'autre PC mène.
func tirer(zb, v: Vector2) -> void:
	if ami_la() and zb.nid != 0: _tirer.rpc_id(id_ami, zb.nid, v)

@rpc("any_peer", "call_remote", "unreliable")
func _tirer(n: int, v: Vector2) -> void:
	var zb = _par_nid.get(n)
	if zb != null and is_instance_valid(zb) and not zb.dead: zb.tirer(v)

## Un bras coupé sur un zombie encore debout : l'autre le voit aussi.
func membre(zb, part: String, dir: Vector3) -> void:
	if _echo or not ami_la() or zb.prive or zb.nid == 0: return
	_membre.rpc_id(id_ami, zb.nid, part, dir)

@rpc("any_peer", "call_remote", "reliable")
func _membre(n: int, part: String, dir: Vector3) -> void:
	var zb = _par_nid.get(n)
	if zb != null and is_instance_valid(zb) and not zb.dead and not zb.coupes.has(G.melee._bone(zb, part)): _echo = true; G.melee.couper(zb, part, dir); _echo = false
var _echo := false

# ------------------------------------------------------------------ l'histoire partagée
func _ou_on_en_est() -> Dictionary:
	var Q = G.quest; var A = G.act2; var C = G.campagne; var X = G.quetes; var K = G.cendres
	var d := {"bowling": G.bowling.partage(), "objets": G.acces.items.keys(), "docs": G.docs.found.duplicate(), "vitres": G.vitres.state(),
		"portes": G.D.DOORS.filter(func(e): return e.open).map(func(e): return e.id),
		"pieces": {}, "courant": mini(Q.power, 1), "vannes": A.valves.map(func(v): return v.open), "turbine": A.turbine, "ville": A.city_seen,
		"q": [X.key, X.stab, X.machine, X.sous, X.survivor, X.jerrican], "labo": X.lab_seen, "plan": X.plan,
		"maison": C.house_in, "vaccin": C.vaccine, "final": [C.final, C.final_left],
		"cendres": [K.preuve, K.ordre and K.sortie, K.ville, K.aveu], "appels": K.appels.keys(),
		"sauves": G.equipe.sauves(), "elise": G.equipe.elise, "verrous": G.batiments.unlocked.keys(),
		"groupes": G.batiments._grp.keys().filter(func(k): return G.batiments._grp[k].on),
		"foyers": {}, "planches": {}, "fin": [G.extraction.st, snappedf(G.extraction.hold, 1.0)]}
	for one in G.D.ITEMS: d.pieces[one.id] = ["cachee", "portee", "posee"].find(Q.it[one.id].st)
	var F: Array = A.quartiers.foyers
	for i in F.size():
		if F[i].tues > 0 or not F[i].list.is_empty(): d.foyers[str(i)] = [F[i].tues, 0 if F[i].list.is_empty() else 1]
	for p in G.barricades.portes:
		if p.get("ver", 0) > 0: d.planches[p.id] = [p.n, p.reste, p.ver]
	return d

@rpc("any_peer", "call_remote", "reliable", 4)
func _histoire(txt: String, g: int) -> void:
	if g != gen: return
	var d = JSON.parse_string(txt)
	if d is Dictionary: _distant = d

## Le Cosmos : une boule lancée, la clé, le passage, les esprits (bowling.gd, esprits.gd).
func bowling(quoi: String, v) -> void:
	if ami_la(): _bowling.rpc(quoi, v)

@rpc("any_peer", "call_remote", "reliable")
func _bowling(quoi: String, v) -> void:
	if G.bowling and G.mode != "title": G.bowling.recu(quoi, v)

func _rattraper() -> void:
	var D := _distant
	if D.is_empty(): return
	var Q = G.quest; var A = G.act2; var C = G.campagne; var X = G.quetes; var K = G.cendres
	G.bowling.rattraper(D.get("bowling", []))
	# --- ce qui ne se voit pas, ou presque
	for k in D.objets:
		if not G.acces.has(k):
			G.acces.items[k] = true
			Sfx.play("pickup", -8.0)
			G.say("%s A TROUVÉ %s" % [ami.nom.to_upper(), G.acces.ITEMS[k][0]], Color("#9fdcff"))
	for k in D.docs: G.docs.partager(k)
	G.vitres.partager(D.get("vitres", []))
	if D.ville: A.city_seen = true
	if D.maison: C.house_in = true
	if D.labo: X.lab_seen = true
	X.sous = maxi(X.sous, int(D.q[3]))
	for n in D.appels: K.appels[n] = true
	for k in D.groupes:
		var gr = G.batiments._grp.get(k)
		if gr == null or not gr.on: G.batiments._grp[k] = {"on": true, "q": [], "n": 1, "kills": 1, "list": [], "corps": 0}
	var F: Array = A.quartiers.foyers
	for f in F: f.autre = false
	for i in D.foyers:
		if int(i) >= F.size(): continue
		F[int(i)].tues = maxi(F[int(i)].tues, int(D.foyers[i][0]))
		F[int(i)].autre = int(D.foyers[i][1]) > 0
	for p in G.barricades.portes:
		var e = D.planches.get(p.id)
		if e != null and int(e[2]) > p.get("ver", 0): G.barricades.recu(p, int(e[0]), int(e[1]), int(e[2]))
	# --- les pièces, le courant, les vannes, les portes
	for k in D.pieces:
		if int(D.pieces[k]) >= 1 and Q.it[k].st == "cachee": Q.pick_item(k)
	var pose := false
	for k in D.pieces:
		if int(D.pieces[k]) >= 2 and Q.it[k].st == "portee":
			Q.poser_une(k); pose = true
	if pose: Q.posees()
	if int(D.courant) > 0 and Q.power == 0: Q.power_on(false)
	for i in mini(D.vannes.size(), A.valves.size()):
		if D.vannes[i] and not A.valves[i].open: A._open_valve(A.valves[i])
	if int(D.turbine) >= 2 and A.turbine == 1: A._turbine_done()
	for d in G.D.DOORS:
		if d.open or not d.id in D.portes: continue
		if d.get("secret", false) and not d.shown or d.get("portal", false) and A.turbine < 2: continue
		G.acces._lit(d)
		G.shop.open_door(d)
	for t in D.verrous: G.batiments.open_lock(t)
	# --- les quêtes de la ville (une cinématique au plus à la fois : la suite au prochain passage)
	if int(D.vaccin) >= 1 and C.vaccine == 0: C.take_vaccine()
	if int(D.q[0]) >= 3 and X.key < 3: X._take_key()
	if int(D.q[1]) >= 1 and X.stab == 0: X._take_stab()
	if int(D.q[2]) >= 1 and X.machine == 0: X._start_machine()
	if int(D.q[2]) >= 2 and X.machine == 1: X.machine_t = 0.0
	if int(D.q[2]) >= 3 and X.machine == 2: X._take_vaccine()
	if D.plan and not X.plan: X._take_plan()
	if D.cendres[0] and not K.preuve: K.photographier()
	if int(D.q[5]) >= 1 and X.jerrican == 0: X._take_jerry()
	if int(D.q[5]) >= 2 and X.jerrican == 1: X._fuel()
	if G.cine.actif: return
	if int(D.q[4]) >= 1 and X.survivor == 0: X._knock(); return
	for n in D.sauves:
		if G.equipe.gens[n].etat == 2: continue
		if n == "marc": K.sauver_marc()
		elif n == "camille": G.equipe.sauver("camille", Vector2(ami.x, ami.z))
		else: K.sauver_autre(n)
		return
	if int(D.elise) > 0 and G.equipe.elise == 0: K.liberer(); return
	if D.cendres[3] and not K.aveu and pres_ami(G.player.x, G.player.z, 30.0): K.aveu = true; G.cine.jouer("aveu"); return
	# --- la fin
	if int(D.vaccin) >= 2 and C.vaccine == 1: C.remettre(); return
	if D.cendres[1] and C.final == 1 and K.ordre and not K.sortie: K.ouvrir_sortie()
	if invite and C.final == 1:
		C.final_left = int(D.final[1])
		if int(D.final[0]) >= 2:
			C.final = 2; C.final_left = 0; C.boss_t = -1.0
			G.say("LE COLOSSE EST TOMBÉ", Color("#8cff5c"))
			G.extraction.begin()
	var E = G.extraction
	if int(D.fin[0]) >= 2 and E.st == 1: E.tenir()
	if E.st == 2:
		E.hold = maxf(E.hold, float(D.fin[1]))
		if int(D.fin[0]) >= 3: E.hold = E.hold_max
	if int(D.fin[0]) >= 4 and E.st in [2, 3]:
		if E.st == 2: E.hold = E.hold_max
		elif E.phase == "pose": E.board()

# ------------------------------------------------------------------ les cinématiques, ensemble
## Quand l'un trouve un survivant, la scène part chez les deux au même moment : le premier prévient l'autre, chacun
## prépare la sienne derrière un écran noir, et elle commence quand les deux sont prêts (cine.gd : attend_ami).
func cine_debut(id: String, lieu: Transform3D) -> void:
	if not _de_loin: _cine.rpc_id(id_ami, id, lieu)
	_cine_ok.rpc_id(id_ami, id)
func cine_passe(id: String) -> void: _cine_passe.rpc_id(id_ami, id)

var _de_loin := false
var _cine_att: Array = []               # la scène de l'autre, si on ne peut pas la jouer tout de suite
@rpc("any_peer", "call_remote", "reliable")
func _cine(id: String, lieu: Transform3D) -> void:
	if G.cine.scene_id == id and G.cine.actif: return
	_cine_att = [id, lieu, _t]
	_tick_cine()

@rpc("any_peer", "call_remote", "reliable")
func _cine_ok(id: String) -> void: G.cine.ami_pret = id
@rpc("any_peer", "call_remote", "reliable")
func _cine_passe(id: String) -> void: G.cine.ami_passe = id

func _tick_cine() -> void:
	if _cine_att.is_empty(): return
	var id: String = _cine_att[0]
	if id in G.cine.vues or _t - _cine_att[2] > 20.0:      # déjà vue ici : l'autre ne nous attend pas
		_cine_att = []
		_cine_ok.rpc_id(id_ami, id); _cine_passe.rpc_id(id_ami, id)
		return
	if G.cine.actif or G.mode in ["dead", "over", "fin", "title"]: return
	if G.mode != "play": G.hud.show_screen(""); G.mode = "play"      # un menu ouvert : il se ferme
	var lieu: Transform3D = _cine_att[1]
	_cine_att = []
	_de_loin = true
	G.cine.lieu = lieu
	_jouer_loin(id)
	G.cine.lieu = null
	_de_loin = false

func _jouer_loin(id: String) -> void:
	var K = G.cendres
	match id:
		"camille": if G.quetes.survivor == 0: G.quetes._knock()
		"marc": K.sauver_marc()
		"ines", "sami", "hubert": K.sauver_autre(id)
		"elise": K.liberer()
		"trahison": if G.campagne.final == 0: G.campagne.vaccine = 1; G.campagne.remettre()
		"aveu": K.aveu = true; G.cine.jouer(id)
		"ville": K.ville = true; G.cine.jouer(id)

# ------------------------------------------------------------------ à terre, relever
## Zéro de vie (main._on_dead) : renvoie true si on tombe à terre au lieu de mourir.
func tomber() -> bool:
	if not ami_la(): return false
	if terre: return true
	terre = true; terre_t = TERRE_T
	var P = G.player
	P.hp = 0.0; P.ads = 0.0; P.vx = 0.0; P.vz = 0.0; P.reload = 0.0; P.dead_t = 0.0
	P.sprint = false; P.sprinting = false; P.recoil = 0.0; P.recoil_h = 0.0
	G.mains.visible = false; G.mains.k = 0.0; G.melee.coup = null
	G.bless.bleed = 0
	G.weapons.vm_root.visible = false
	_t_moi = 0.0
	return true

## Chaque image à terre (main.gd) : on regarde autour de soi, rien d'autre. Renvoie le texte à l'écran.
func tick_terre(dt: float, I) -> Variant:
	var P = G.player
	var S: Dictionary = G.settings
	var inv := -1.0 if S.invert else 1.0
	P.yaw -= I.pad_lx * 2.4 * S.sens_pad * dt + I.mouse_x * 0.0022 * S.sens_mouse
	P.pitch = clampf(P.pitch - (I.pad_ly * 1.8 * S.sens_pad * dt + I.mouse_y * 0.0022 * S.sens_mouse) * inv, -0.7, 1.1)
	P.dead_t += dt
	P.hp = 0.0
	P.vx = 0.0; P.vz = 0.0; P.alive = false
	P.y = move_toward(P.y, Rues.floor_y(P.x, P.z), dt * 5.0)
	G.weapons.vm_root.visible = false
	terre_t -= dt
	if not ami_la() or ami.terre and hote:
		if ami_la(): _perdu.rpc_id(id_ami)
		_perdu()
		return null
	if terre_t <= 0.0:
		var q: Vector2 = Vector2(ami.x, ami.z)
		Grid.flow_now(q.x, q.y)
		q = G.equipe.libre(q, 1.0, 4.0)
		P.x = q.x; P.z = q.y; P.y = Rues.floor_y(q.x, q.y)
		G.hud.flash_black(1.0)
		relever_moi(true)
		return null
	var loin := int(Vector2(ami.x - P.x, ami.z - P.z).length())
	return {"text": func(): return "[b]À TERRE[/b]  %s peut te relever  ·  %d m  ·  %d s" % [ami.nom, loin, ceili(terre_t)]}

@rpc("authority", "call_remote", "reliable")
func _perdu() -> void:
	terre = false
	G.weapons.vm_root.visible = true
	if G.mode != "play": G.hud.show_screen("")
	G.player.alive = false
	G.mode = "dead"; G.player.dead_t = 0.0; G.win = false
	G.say("VOUS ÊTES TOUS LES DEUX À TERRE", Color("#ff5a40"))

func relever_moi(debout: bool) -> void:
	if not terre: return
	terre = false
	var P = G.player
	P.alive = true
	G.bless.infect = minf(G.bless.infect, 55.0)
	P.dead_t = 0.0; P.coup_t = G.time + 1.5      # le temps de se remettre debout sans reprendre un coup
	P.pitch = clampf(P.pitch, -0.4, 0.4)
	if G.weapons.vm_root: G.weapons.vm_root.visible = true
	if debout:
		P.hp = P.hp_max * 0.35
		P.hurt_t = G.time
		G.say("DEBOUT", Color("#8cff5c"))
		Sfx.play("pickup", -4.0, 0.7)

## Le coéquipier à terre juste devant : maintenir « utiliser » pour le relever.
func interact() -> Variant:
	if not ami_la() or not ami.terre: return null
	if Vector2(ami.x - G.player.x, ami.z - G.player.z).length() > 2.2: return null
	var k := "X" if G.inp.dev == "pad" else G.key_name("utiliser")
	return {"text": func(): return "[b]Maintenir %s[/b]  Relever %s" % [k, ami.nom], "hold": RELEVER, "id": "relever",
		"use": func(): _releve.rpc_id(id_ami); ami.terre = false; _leve_t = _t + 1.0}

@rpc("any_peer", "call_remote", "reliable")
func _releve() -> void:
	relever_moi(true)
