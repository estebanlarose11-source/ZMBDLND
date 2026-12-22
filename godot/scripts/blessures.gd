extends Node
## Refonte H6 (19 décembre 2026) : blessures localisées (G.bless). La vie ne remonte plus seule : il faut se soigner.
##  - saignement : un coup de griffe ouvre parfois une plaie (jusqu'à 3) ; chaque plaie fait perdre de la vie tant
##    qu'elle n'est pas bandée (bandage) ; une trousse de soin arrête tout.
##  - jambe touchée : une chute ou un coup ; on boite (plus lent, pas de course) ; l'attelle permet de marcher presque
##    normalement, sans courir, jusqu'à ce que ça se remette (4 min).
##  - morsure : l'infection monte (12 min jusqu'au bout) ; fièvre, souffle court, puis la mort. Une dose d'inhibiteur
##    la fait redescendre et la retient 3 min ; assez de doses la font disparaître.
## Bandages, attelles et doses vont dans le sac (sac.gd) ; H (croix bas) : bandage s'il y a une plaie, sinon trousse.

const ITEMS := {"bandage": "Bandage", "attelle": "Attelle", "dose": "Dose d'inhibiteur"}
const BLEED_HP := 0.55          # vie perdue par seconde, par plaie
const INFECT_TIME := 720.0      # 12 min de 0 à 100
const DOSE_PAUSE := 180.0
const SPLINT_TIME := 240.0

var items := {}                 # bandage, attelle, dose → nombre
var bleed := 0
var leg := 0                    # 0 saine, 1 touchée, 2 attelle
var leg_t := 0.0
var bite := false
var infect := 0.0
var dose_t := 0.0
var _say_t := 0.0

func count(id: String) -> int:
	return int(items.get(id, 0))

func reset() -> void:
	items = {}
	bleed = 0; leg = 0; leg_t = 0.0; bite = false; infect = 0.0; dose_t = 0.0

## Un coup de zombie : plaie, morsure, jambe (tirages). force : pour les essais ({"bleed": true…}).
func on_hit(zb, force := {}) -> void:
	if G.t_on("god") and force.is_empty(): return
	var bites: bool = zb != null and "grab" in zb and zb.grab
	if force.get("bleed", randf() < 0.4 * G.reg("difficulte", "plaie")):
		if bleed < 3:
			bleed += 1
			G.say("TU SAIGNES · %s : BANDAGE" % _key(), Color("#ff6a50"))
	if force.get("bite", randf() < (0.3 if bites else 0.14) * G.reg("difficulte", "plaie")):
		if not bite:
			bite = true
			infect = maxf(infect, 4.0)
			G.say("MORSURE · L'INFECTION COMMENCE", Color("#b8e05a"))
	if force.get("leg", randf() < 0.08 * G.reg("difficulte", "plaie")):
		_hurt_leg()

## Une chute (vitesse verticale à l'atterrissage, m/s).
func on_fall(vy: float) -> void:
	if vy < -11.0 and not G.t_on("god") and not G.zmbd.amorti(): _hurt_leg()

func _hurt_leg() -> void:
	if leg == 1: return
	leg = 1; leg_t = 0.0
	G.say("JAMBE TOUCHÉE · IL FAUT UNE ATTELLE", Color("#ffb070"))

func _key() -> String:
	return "CROIX BAS" if G.inp != null and G.inp.dev == "pad" else G.key_name("soin")

func tick(dt: float) -> void:
	var P = G.player
	if not P.alive or G.mode != "play": return
	_say_t -= dt
	if bleed > 0 and not G.t_on("god"):
		P.hp -= bleed * BLEED_HP * dt
		if _say_t <= 0.0 and P.hp < 40.0:
			_say_t = 12.0
			G.say("TU PERDS TON SANG · BANDE LA PLAIE", Color("#ff6a50"))
		if randf() < dt * 0.6 * bleed:
			G.fx.blood_burst(Vector3(P.x, P.y + 0.4, P.z), 2, 0.3)
	if bite:
		if dose_t > 0.0: dose_t -= dt
		elif not G.t_on("god"): infect = minf(100.0, infect + dt * 100.0 / INFECT_TIME)
		if infect >= 100.0:
			P.hp = 0.0
	if leg == 2:
		leg_t -= dt
		if leg_t <= 0.0:
			leg = 0
			G.say("TA JAMBE VA MIEUX", Color("#9be36a"))
	if P.hp <= 0.0 and P.alive:
		P.hp = 0.0; P.alive = false
		G.player_dead.emit()

func speed_k() -> float:
	var k := 1.0
	if leg == 1: k *= 0.62
	elif leg == 2: k *= 0.86
	if infect > 60.0: k *= 0.92
	return k

func can_sprint() -> bool:
	return leg == 0 and infect < 80.0

## Le souffle s'épuise plus vite avec la fièvre.
func stamina_k() -> float:
	return 1.0 + clampf((infect - 30.0) / 50.0, 0.0, 1.0)

## Se servir d'un soin du sac ; false si ça ne sert à rien maintenant (ou si on n'en a pas).
func use(id: String) -> bool:
	if count(id) <= 0: return false
	match id:
		"bandage":
			if bleed <= 0: return false
			bleed -= 1
			Sfx.play("pickup", -8.0, 0.7)
			G.say("PLAIE BANDÉE" + (" · ENCORE %d" % bleed if bleed > 0 else ""), Color("#9be36a"))
		"attelle":
			if leg != 1: return false
			leg = 2; leg_t = SPLINT_TIME
			Sfx.play("clunk", -10.0)
			G.say("ATTELLE POSÉE · PAS DE COURSE", Color("#9be36a"))
		"dose":
			if not bite: return false
			infect = maxf(0.0, infect - 35.0)
			dose_t = DOSE_PAUSE
			if infect <= 0.0: bite = false
			Sfx.play("drink", -8.0, 1.3)
			G.say("DOSE INJECTÉE · INFECTION %d %%" % roundi(infect) if bite else "DOSE INJECTÉE · L'INFECTION EST TOMBÉE", Color("#b8e05a"))
		_:
			return false
	items[id] = count(id) - 1
	return true

## H / croix bas : le plus urgent (une plaie à bander, sinon la trousse).
func urgent() -> void:
	var P = G.player
	if bleed > 0 and count("bandage") > 0:
		use("bandage"); return
	if P.use_med(): return
	if bleed > 0: G.say("PAS DE BANDAGE NI DE TROUSSE", Color("#ff7060"))
	elif P.meds <= 0: G.say("PAS DE TROUSSE DE SOIN", Color("#ff7060"))

## La trousse arrête aussi tous les saignements.
func on_med() -> void:
	bleed = 0

## Ce qu'on trouve dans une boîte à pharmacie (fouille « trousse ») selon le meuble.
func roll_med(kind: String) -> String:
	var medical: bool = kind in ["medic", "corps_medecin", "trousse"]
	var r := randf()
	if r < 0.42: return "trousse"
	if r < 0.72: return "bandage"
	if r < 0.86: return "attelle"
	return "dose" if medical or randf() < 0.4 else "bandage"

func give(id: String) -> bool:
	if not G.sac.room(id):
		G.sac.full_msg()
		return false
	items[id] = count(id) + 1
	Sfx.play("pickup", -8.0)
	return true

## Une ligne pour le bas de l'écran (vide si rien).
func status() -> String:
	var t: PackedStringArray = []
	if bleed > 0: t.append("SAIGNE" + (" ×%d" % bleed if bleed > 1 else ""))
	if leg == 1: t.append("JAMBE TOUCHÉE")
	elif leg == 2: t.append("ATTELLE")
	if bite: t.append("INFECTION %d %%" % roundi(infect))
	return " · ".join(t)

func state() -> Dictionary:
	return {"items": items.duplicate(), "bleed": bleed, "leg": leg, "leg_t": leg_t, "bite": bite, "infect": infect, "dose_t": dose_t}

func restore(s) -> void:
	reset()
	if typeof(s) != TYPE_DICTIONARY: return
	for k in s.get("items", {}):
		if ITEMS.has(String(k)): items[String(k)] = int(s.items[k])
	bleed = int(s.get("bleed", 0)); leg = int(s.get("leg", 0)); leg_t = float(s.get("leg_t", 0.0))
	bite = bool(s.get("bite", false)); infect = float(s.get("infect", 0.0)); dose_t = float(s.get("dose_t", 0.0))
