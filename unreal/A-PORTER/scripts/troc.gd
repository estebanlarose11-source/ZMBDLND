extends Node
## Refonte H2 (19 décembre 2026) : plus de Z-Dollars (G.troc). On ne gagne rien en tuant ; ce qui a de la valeur,
## c'est ce qu'on trouve en fouillant (conserves, cigarettes, alcool, café, antibiotiques) et qu'on troque contre ce
## qui manque (munitions, piles, trousses) auprès de ceux qui ont survécu (data/troc.json : BIENS, MARCHANDS).
## L'écran de troc est dans hud.gd (« troc »), ouvert par main.open_troc(marchand). Sauvegardé (state / restore).

var D: Dictionary                      # data/troc.json
var biens := {}                        # bien → nombre porté
var marchand := ""                     # celui avec qui on troque (écran ouvert)
var trades := 0                        # trocs faits (essai, score)

func _ready() -> void:
	D = JSON.parse_string(FileAccess.get_file_as_string("res://data/troc.json"))

func reset() -> void:
	biens = {}
	trades = 0

func count(id: String) -> int:
	return int(biens.get(id, 0))

func total() -> int:
	var n := 0
	for k in biens: n += int(biens[k])
	return n

func name_of(id: String, n := 1) -> String:
	var b: Array = D.BIENS[id]
	return String(b[0] if n <= 1 else b[1])

## Ce qu'on trouve dans un meuble de cette sorte (fouille.gd) : un bien plutôt rangé là.
func find(kind: String) -> String:
	var ids: Array = []
	for id in D.BIENS:
		var w := 3 if kind in D.BIENS[id][2] else 1
		for i in w: ids.append(id)
	var id: String = ids[randi() % ids.size()]
	if G.sac and not G.sac.room(id): return ""     # H4 : sac plein, on le laisse
	biens[id] = count(id) + 1
	return id

func can(o: Dictionary) -> bool:
	for id in o.donne:
		if count(String(id)) < int(o.donne[id]): return false
	return true

## Ce que l'offre demande, en clair : « 2 boîtes de conserve + 1 paquet de cigarettes ».
func price(o: Dictionary) -> String:
	var t: PackedStringArray = []
	for id in o.donne:
		var n := int(o.donne[id])
		t.append("%d %s" % [n, name_of(String(id), n)])
	return " + ".join(t)

const RECOIT := {"munitions": "une boîte de munitions", "piles": "des piles neuves", "trousse": "une trousse de soin",
	"bouteille": "une bouteille vide (à lancer)", "brique": "une brique (à lancer)",
	"entretien": "un kit d'entretien (armes)", "bandage": "un bandage", "attelle": "une attelle",
	"dose": "une dose d'inhibiteur"}

func trade(m: String, i: int) -> bool:
	var o: Dictionary = D.MARCHANDS[m].offres[i]
	if not can(o):
		Sfx.play("deny", -6.0)
		return false
	var ok := true
	match String(o.recoit):
		"munitions": ok = G.loot._take("ammo")
		"piles": ok = G.loot._take("pile")
		"trousse": ok = G.loot._take("med")
		"bandage", "attelle", "dose":
			ok = G.bless.give(String(o.recoit))
		"entretien":
			ok = G.sac.room("entretien")
			if ok: biens["entretien"] = count("entretien") + 1
			else: G.sac.full_msg()
		"bouteille", "brique":
			ok = G.bruit.give(String(o.recoit))
			if not ok: G.say("PLUS DE PLACE POUR LANCER", Color("#b8c8b0"))
	if not ok: return false                        # rien pris : il garde ses affaires, on garde les nôtres
	for id in o.donne: biens[id] = count(String(id)) - int(o.donne[id])
	trades += 1
	Sfx.play("pickup", -4.0)
	return true

func state() -> Dictionary:
	return {"biens": biens.duplicate(), "trades": trades}

func restore(s) -> void:
	reset()
	if typeof(s) != TYPE_DICTIONARY: return
	for k in s.get("biens", {}):
		if D.BIENS.has(String(k)): biens[String(k)] = int(s.biens[k])
	trades = int(s.get("trades", 0))
