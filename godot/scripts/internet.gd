extends Node
## Jouer à deux chacun chez soi (G.reseau.net), sans serveur : on s'échange un code de 11 lettres qui contient l'adresse
## publique et le port du PC.
##  1. L'hôte demande à un serveur STUN sous quelle adresse Internet le voit, et à sa box d'ouvrir le port (UPnP).
##  2. L'invité tape le code : si la box de l'hôte est ouverte, il entre directement.
##  3. Sinon son écran montre un code à lui ; l'hôte le tape, et les deux PC s'écrivent en même temps : chaque box croit
##     que l'autre répond et laisse passer (« percer »).

const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const PORT_INVITE := 47656
const STUN := ["stun.l.google.com:19302", "stun.cloudflare.com:3478", "stun1.l.google.com:19302"]
const MAGIE := 0x2112A442
const ESSAI := 120.0                   # l'invité insiste pendant ce temps

var code := ""                         # mon code, à donner à l'autre
var texte := ""                        # ce qui se passe, en clair
var occupe := false
var ouverte := false                   # la box de l'hôte laisse entrer (UPnP)
var _R                                 # reseau.gd
var _th: Thread
var _moi := {}                         # {ip, port, dur}
var _stun_ip := []                     # pour garder le passage ouvert
var _vers := {}                        # l'autre : {ip, port}
var _perce_t := 0.0
var _garde_t := 0.0
var _t := 0.0
var _essai_t := 0.0
var _upnp: UPNP

# ------------------------------------------------------------------ le code
static func en_code(ip: String, port: int, est_hote: bool) -> String:
	var o := ip.split(".")
	if o.size() != 4: return ""
	var v := 1 if est_hote else 0
	for k in 4: v = (v << 8) | int(o[k])
	v = (v << 16) | port
	v = (v << 6) | _somme(v)
	var s := ""
	for k in 11:
		s = ALPHABET[v & 31] + s
		v >>= 5
	return s.substr(0, 4) + "-" + s.substr(4, 4) + "-" + s.substr(8)

static func _somme(v: int) -> int:
	var s := 11
	while v > 0:
		s = (s * 37 + (v & 255) + 5) & 0xFFFF
		v >>= 8
	return (s ^ (s >> 6)) & 63

## {} si ce n'est pas un code (faute de frappe comprise).
static func lire(txt: String) -> Dictionary:
	var t := txt.to_upper().replace("O", "0").replace("I", "1").replace("L", "1").replace("U", "V")
	var v := 0
	var n := 0
	for c in t:
		if c in "- .\t\n\r": continue
		var k := ALPHABET.find(c)
		if k < 0: return {}
		v = (v << 5) | k; n += 1
		if n > 11: return {}
	if n != 11 or _somme(v >> 6) != (v & 63): return {}
	v >>= 6
	var port := v & 0xFFFF
	v >>= 16
	var ip := "%d.%d.%d.%d" % [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255]
	if port == 0 or (v >> 32) > 1: return {}
	return {"ip": ip, "port": port, "hote": ((v >> 32) & 1) == 1}

# ------------------------------------------------------------------ STUN : « sous quelle adresse me vois-tu ? » (dans un fil à part)
static func _serveurs() -> Array:
	var e := OS.get_environment("ZMB_STUN")
	return Array(e.split(",")) if e != "" else STUN

static func _stun(port: int) -> Dictionary:
	var u := PacketPeerUDP.new()
	if u.bind(port, "0.0.0.0") != OK: return {"erreur": "port"}
	var vus := {}
	var serveurs := []
	for s in _serveurs():
		var h: String = s.get_slice(":", 0)
		var ip := h if h.is_valid_ip_address() else IP.resolve_hostname(h, IP.TYPE_IPV4)
		if ip != "": serveurs.append([ip, int(s.get_slice(":", 1))])
	var c := Crypto.new()
	var ids := {}
	var t0 := Time.get_ticks_msec()
	var envoi := -999
	while Time.get_ticks_msec() - t0 < 2500 and vus.size() < mini(2, serveurs.size()):
		if Time.get_ticks_msec() - envoi > 400:
			envoi = Time.get_ticks_msec()
			for k in serveurs.size():
				if vus.has(k): continue
				var id := c.generate_random_bytes(12)
				ids[id.hex_encode()] = k
				var q := PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42]); q.append_array(id)
				u.set_dest_address(serveurs[k][0], serveurs[k][1]); u.put_packet(q)
		while u.get_available_packet_count() > 0:
			var r := u.get_packet()
			if r.size() < 20 or r[0] != 1 or r[1] != 1: continue
			var k: int = ids.get(r.slice(8, 20).hex_encode(), -1)
			var a := _adresse(r)
			if k >= 0 and not a.is_empty(): vus[k] = a
		OS.delay_msec(15)
	u.close()
	if vus.is_empty(): return {"erreur": "muet"}
	var l: Array = vus.values()
	return {"ip": l[0][0], "port": l[0][1], "dur": l.size() > 1 and l[0][1] != l[1][1], "serveurs": serveurs}

static func _adresse(r: PackedByteArray) -> Array:
	var i := 20
	var simple := []
	while i + 4 <= r.size():
		var typ := (r[i] << 8) | r[i + 1]
		var n := (r[i + 2] << 8) | r[i + 3]
		if i + 4 + n > r.size(): break
		if n >= 8 and r[i + 5] == 1 and typ in [0x0020, 0x0001]:
			var p := (r[i + 6] << 8) | r[i + 7]
			var o := [r[i + 8], r[i + 9], r[i + 10], r[i + 11]]
			if typ == 0x0020:
				p ^= 0x2112
				o = [o[0] ^ 0x21, o[1] ^ 0x12, o[2] ^ 0xA4, o[3] ^ 0x42]
				return ["%d.%d.%d.%d" % o, p]
			simple = ["%d.%d.%d.%d" % o, p]
		i += 4 + n + (4 - n % 4) % 4
	return simple

# ------------------------------------------------------------------ l'hôte
func ouvrir() -> void:
	if occupe or _R.id_ami != 0 or _R.invite: return
	if code != "" and _R.hote: return
	occupe = true; code = ""; ouverte = false
	texte = "Je prépare ton code, quelques secondes…"
	_R.fermer_port()
	_lancer(_prepare_hote.bind(_R.PORT))

func _lancer(f: Callable) -> void:
	if _th: _th.wait_to_finish()
	_th = Thread.new()
	_th.start(f)

func _prepare_hote(port: int) -> void:
	var d := _stun(port)
	_rouvre.call_deferred()
	if not d.has("erreur") and OS.get_environment("ZMB_SANS_UPNP") == "":
		var up := UPNP.new()
		if up.discover(2000, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and up.get_gateway() and up.get_gateway().is_valid_gateway():
			if up.add_port_mapping(port, port, "The Last Breath", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS:
				d["upnp"] = up
				# une box derrière une autre box (ou un opérateur qui partage les adresses) : ouvrir la première ne suffit pas
				d["ouverte"] = up.query_external_address() == d.ip
	_hote_pret.call_deferred(d)

func _rouvre() -> void:
	if not _R.hote: _R.heberger()

func _hote_pret(d: Dictionary) -> void:
	occupe = false
	_upnp = d.get("upnp")
	if d.has("erreur"):
		texte = "Pas de réponse d'Internet. Vérifie la connexion de ce PC et réessaie." if d.erreur == "muet" else "Le port du jeu est déjà pris sur ce PC : ferme l'autre fenêtre du jeu."
		return
	if not _R.hote: texte = ""; return
	_moi = d; _stun_ip = d.serveurs[0]
	ouverte = d.get("ouverte", false)
	code = en_code(d.ip, _R.PORT if ouverte else d.port, true)
	if ouverte: texte = "Donne ce code à ton ami : il le tape ici et il entre. Tu peux déjà lancer la partie."
	elif d.dur: texte = "Donne ce code à ton ami. Ta box est stricte : si ça ne passe pas, ouvre le port UDP %d vers ce PC dans ses réglages." % _R.PORT
	else: texte = "Donne ce code à ton ami. S'il a besoin d'aide pour entrer, il te donnera un code à lui : tape-le ici."
	print("DUO internet ", "ouverte" if ouverte else ("stricte" if d.dur else "à percer"))

# ------------------------------------------------------------------ l'un ou l'autre tape un code
func valider(txt: String) -> void:
	if occupe: return
	var c := lire(txt)
	if c.is_empty():
		texte = "Ce code n'est pas bon. Il a 11 lettres et chiffres, vérifie-le avec ton ami."
		return
	if _R.hote:
		if c.hote: texte = "C'est un code pour rejoindre une partie. Ici il faut le code que ton ami voit sur son écran."; return
		_vers = c; _perce_t = ESSAI
		texte = "J'ouvre le passage vers ton ami…"
		return
	if not c.hote:
		texte = "C'est le code d'un invité : c'est celui qui héberge qui doit le taper."
		return
	occupe = true; code = ""
	texte = "Connexion chez ton ami…"
	_R.quitter()
	_vers = c
	_lancer(_prepare_invite)

func _prepare_invite() -> void:
	var d := _stun(PORT_INVITE)
	_invite_pret.call_deferred(d)

func _invite_pret(d: Dictionary) -> void:
	occupe = false
	if d.has("erreur"):
		texte = "Pas de réponse d'Internet. Vérifie la connexion de ce PC et réessaie."
		return
	_moi = d
	_essai_t = ESSAI
	if d.ip == _vers.ip: texte = "Vous êtes sur la même box : choisis plutôt la partie dans la liste « Rejoindre »."
	if not _R.rejoindre(_vers.ip, _vers.port, PORT_INVITE): _essai_t = 0.0; return
	_t = 0.0

## La connexion n'a pas abouti : on insiste (rend vrai), le temps que l'hôte tape le code.
func reessaie() -> bool:
	if _essai_t <= 0.0 or _vers.is_empty(): return false
	return _R.rejoindre(_vers.ip, _vers.port, PORT_INVITE, true)

func entre() -> void:                  # la connexion est faite
	_essai_t = 0.0; _perce_t = 0.0
	texte = "Connecté."
	if _R.invite: code = ""

func oublie() -> void:                 # la partie est fermée
	_essai_t = 0.0; _perce_t = 0.0; _vers = {}
	if occupe: return
	code = ""; texte = ""; ouverte = false
	if _upnp:
		var up := _upnp
		_upnp = null
		_lancer(func(): up.delete_port_mapping(_R.PORT, "UDP"))

func _process(dt: float) -> void:
	_t += dt
	if _essai_t > 0.0:
		_essai_t -= dt
		if code == "" and _t > 5.0 and _R.invite and _R.id_ami == 0 and _moi.get("ip", "") != _vers.ip:
			code = en_code(_moi.ip, _moi.port, false)
			texte = "La box de ton ami ne laisse pas entrer toute seule : donne-lui ce code, il le tape sur son écran, et vous serez reliés."
		if _essai_t <= 0.0 and _R.id_ami == 0:
			_R.quitter()
			texte = "Impossible de se rejoindre. Celui qui héberge doit ouvrir le port UDP %d dans sa box, ou essayez avec l'autre PC comme hôte." % _R.PORT
	if not _R.hote or _R.pair == null or _R.pair.host == null or code == "": return
	_garde_t -= dt
	if _garde_t <= 0.0:                                  # la box oublie un passage dont on ne se sert pas
		_garde_t = 12.0
		if not _stun_ip.is_empty(): _R.pair.host.socket_send(_stun_ip[0], _stun_ip[1], "ZB".to_ascii_buffer())
	if _perce_t > 0.0 and _R.id_ami == 0:
		_perce_t -= dt
		if fmod(_perce_t, 0.3) < dt:
			_R.pair.host.socket_send(_vers.ip, _vers.port, "ZB".to_ascii_buffer())
		if fmod(_perce_t, 1.5) < dt:                      # une box qui change de port à chaque destinataire prend souvent un voisin
			for k in range(1, 13):
				if _vers.port + k < 65536: _R.pair.host.socket_send(_vers.ip, _vers.port + k, "ZB".to_ascii_buffer())
		if _perce_t <= 0.0: texte = "Ton ami n'est pas arrivé. Redemandez chacun un code et recommencez."

func _exit_tree() -> void:
	if _th: _th.wait_to_finish()
	if _upnp: _upnp.delete_port_mapping(_R.PORT, "UDP")
