extends "res://scripts/equipe.gd"
## Élise accompagne Julien à l'aéroport (blessée à la jambe jusqu'à la pharmacie) : elle suit, tire, monte dans la voiturette.
var boite := true                      # sa jambe lui fait mal
var assise := false                    # dans la voiturette ou dans l'avion

func build() -> void:
	super()
	for n in ["elise"]:
		var a := Allie.new()
		a.nom = n; a.name = "Allie_" + n
		a.son = AudioStreamPlayer3D.new(); a.son.bus = "Dialogue"; a.son.unit_size = 7.0; a.son.max_distance = 45.0; a.son.position.y = 1.6
		a.add_child(a.son); a.visible = false
		add_child(a); gens[n] = a
func _corps(a: Allie) -> void:
	if a.h != null or not Humain.existe(a.nom): return
	a.h = Humain.creer(a.nom); a.add_child(a.h); a.h.armer("xd")
func _tick_soin(_dt: float) -> void: pass
func poser_elise() -> void: pass
func reset() -> void:
	super(); boite = true; assise = false

func interact() -> Variant:
	var P = G.player
	var a: Allie = gens.elise
	if a.etat != 2 or not a.visible or assise or G.main.histoire.occupe(): return null
	var v := Vector2(a.x - P.x, a.z - P.z)
	if v.length() > 1.9 or v.normalized().dot(Vector2(-sin(P.yaw), -cos(P.yaw))) < 0.85: return null
	var k: String = G.shop.key()
	return {"text": func(): return k + "  Parler à Élise", "use": func(): G.main.histoire.parler_elise()}

func changer_ordre() -> void:
	if gens.elise.etat != 2: G.say("PERSONNE AVEC TOI", Color("#c8c0a8")); return
	ordre = (ordre + 1) % ORDRES.size()
	G.say("ORDRE · " + String(ORDRES[ordre]).to_upper(), Color("#cfe0c0")); Sfx.play("tick", -8.0)

func _un(a: Allie, i: int, dt: float, bouge: float) -> void:
	if assise: return
	super(a, i, dt, bouge)
	if a.h and a.nom == "elise" and a.h.geste == "course" and boite: a.h.jouer("course_blessee", 0.3, clampf(a.v.length() / 2.6, 0.7, 1.6))

## Elle change de niveau (escalier, ascenseur) avec Julien.
func suivre_niveau() -> void:
	var P = G.player
	for n in gens:
		var a: Allie = gens[n]
		if a.etat == 2 and not assise: _poser(a, libre(Vector2(P.x + sin(P.yaw) * 1.9 + cos(P.yaw) * 0.8, P.z + cos(P.yaw) * 1.9 - sin(P.yaw) * 0.8), 0.0, 4.0))

## Assise à une place (transformation du siège, dans le monde).
func asseoir(t: Transform3D) -> void:
	var a: Allie = gens.elise
	if a.etat != 2: return
	assise = true
	if G.main.voit is AeroCamion or G.main.passager is AeroCamion or G.reseau.conduit() is AeroCamion: a.visible = false; a.x = t.origin.x; a.z = t.origin.z; a.position = t.origin; return
	a.global_transform = t; a.x = t.origin.x; a.z = t.origin.z; a.visible = true; a.v = Vector2.ZERO
	a.yaw = t.basis.get_euler().y
	if a.h:
		a.h.process_mode = Node.PROCESS_MODE_INHERIT; a.h.vise = null; a.h.jouer("assis", 0.2)
		a.h.regarde = G.camera.global_position if a.h.parle() else null
func lever() -> void:
	assise = false
	if gens.elise.etat == 2: suivre_niveau()
