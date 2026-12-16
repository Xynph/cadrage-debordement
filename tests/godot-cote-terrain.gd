extends SceneTree
## Côté du terrain sur le terrain 2D (retour testeur du 16/12/2026, référence Football Manager) : au coup d'envoi l'équipe
## qui reçoit (camp 0, à gauche dans le bandeau) défend le côté gauche ; en 2e période les camps s'échangent (joueurs,
## ballon, en-buts, flèche d'attaque) ; les repères fixes du terrain ne bougent pas.
const Terrain = preload("res://ui/contextual/match_terrain_2d.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

## Coup d'envoi tel que le moteur le donne, quel que soit la période : le camp 0 entre 10 et 50 m, le camp 1 entre 50 et 90 m.
static func coup_d_envoi(i: int, periode: int) -> Dictionary:
	var joueurs: Array = []
	for poste in 15:
		joueurs.append([0, poste, 30.0, 4.0 + poste * 4.0, 0])
		joueurs.append([1, poste, 70.0, 4.0 + poste * 4.0, 0])
	return {"i": i, "kind": "kickoff", "scene": {"periode": periode, "possession": 0, "ballon": [50.0, 20.0], "origine": [50.0, 20.0], "joueurs": joueurs}}

func moyenne_ecran(terrain: Control, camp: int) -> float:
	var somme := 0.0
	for poste in 15:
		var place: Vector2 = terrain.places["%d:%d" % [camp, poste]]
		somme += terrain.point(place.x, place.y).x
	return somme / 15.0

func run() -> void:
	var terrain := Terrain.new()
	terrain.size = Vector2(1200, 800)
	root.add_child(terrain)
	await process_frame
	terrain.size = Vector2(1200, 800)
	terrain.gel = true
	var milieu: float = terrain.champ().get_center().x
	for periode: int in [1, 2]:
		terrain.repartir()
		terrain.alimenter([coup_d_envoi(periode * 10, periode)], 1000)
		var gauche := 0 if periode == 1 else 1
		var nom := "%de période" % periode
		check(moyenne_ecran(terrain, gauche) < milieu and moyenne_ecran(terrain, 1 - gauche) > milieu,
			"%s : l'équipe %d à gauche (camp 0 à %.0f px, camp 1 à %.0f px, milieu %.0f)" % [nom, gauche, moyenne_ecran(terrain, 0), moyenne_ecran(terrain, 1), milieu])
		check(terrain.has_method("sens_ecran") and terrain.call("sens_ecran", 0) == (1.0 if periode == 1 else -1.0), "%s : sens d'attaque de l'équipe qui reçoit" % nom)
		check(terrain.has_method("sens_ecran") and terrain.call("sens_ecran", 1) == -terrain.call("sens_ecran", 0), "%s : les deux équipes attaquent en sens opposés" % nom)
		var en_but_0: float = terrain.point(-5.0, 35.0).x
		check((en_but_0 < milieu) == (periode == 1), "%s : l'en-but défendu par l'équipe qui reçoit est de son côté" % nom)
		check((terrain.point(50.0, 0.0).x - milieu) < 0.5, "%s : la ligne médiane reste au milieu" % nom)
	# Passage d'une période à l'autre pendant la lecture : aucun joueur ne traverse le terrain en glissant.
	terrain.repartir()
	terrain.alimenter([coup_d_envoi(30, 1)], 1000)
	terrain.gel = false
	terrain.alimenter([coup_d_envoi(30, 1), coup_d_envoi(31, 2)], 1000)
	terrain.avancer(0.01)
	check(moyenne_ecran(terrain, 0) > milieu and moyenne_ecran(terrain, 1) < milieu, "Reprise de la 2e période : les équipes sont aussitôt dans leur nouveau camp")
	# Maillot jaune : les pions gardent le jaune de l'écusson (et non la crème), un maillot sombre est seulement éclairci.
	terrain.regler_equipes([{"color": "#f2c230"}, {"color": "#1d3566"}])
	check(terrain.has_method("trait_maillot") and terrain.call("trait_maillot", 0).is_equal_approx(Color("#f2c230")), "Un maillot jaune reste jaune sur le terrain")
	check(terrain.has_method("trait_maillot") and terrain.call("trait_maillot", 1).b > terrain.call("trait_maillot", 1).r, "Un maillot bleu nuit reste bleu")
	terrain.free()
	if failures.is_empty(): print("Côté du terrain Godot · %d contrôles réussis" % checks)
	else: printerr("Côté du terrain Godot · %d échecs sur %d contrôles" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)
