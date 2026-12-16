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

## Pastille du vent du terrain 2D : la flèche suit la période que le terrain montre (mi-temps comprise), à l'écran.
func controler_vent() -> void:
	for cas: Array in [["1re période", 1, false, [0, 1], 1], ["mi-temps, terrain encore en 1re période", 1, true, [0, 1], 1],
			["2e période, camp 0 vent dans le dos", 2, false, [0, 0], -1], ["2e période, camp 1 vent dans le dos", 2, false, [0, 1], 1]]:
		var vue: Control = load("res://ui/contextual/match_between.gd").new()
		var terrain := Terrain.new()
		terrain.periode = int(cas[1])
		var pastille: Control = vue.PastilleMeteo.new()
		vue.terrain = terrain
		vue.meteo_pastille = pastille
		vue._poser_meteo({"period": cas[1], "atBreak": cas[2], "meteo": {"vent": 2, "ventDos": cas[3]}, "teams": []})
		check(pastille.sens == int(cas[4]), "Vent, %s : flèche %d (attendu %d)" % [cas[0], pastille.sens, cas[4]])
		pastille.free()
		terrain.free()
		vue.free()

## Fenêtre Équipe : quand notre équipe attaque vers la gauche, la flèche et le XV sont retournés.
func controler_equipe() -> void:
	for cas: Array in [["à domicile, 1re période", 0, 1, false], ["à l'extérieur, 1re période", 1, 1, true], ["à domicile, 2e période", 0, 2, true]]:
		var fenetre: Control = load("res://ui/contextual/match_equipe.gd").new()
		var vides: Array = []
		vides.resize(15)
		fenetre._model = {"live": {"period": cas[2], "lineup": vides, "direct": {"camp": cas[1]}}}
		var centre := VBoxContainer.new()
		fenetre._terrain(centre)
		var sens := ""
		for l: Node in centre.find_children("*", "Label", true, false):
			if (l as Label).text.contains("SENS DE L'ATTAQUE"): sens = (l as Label).text
		check(sens.contains("◂" if cas[3] else "▸"), "Équipe, %s : « %s »" % [cas[0], sens])
		var pelouse: Control = centre.find_child("TeamPitchField", true, false)
		var arriere: Vector2 = pelouse.places[fenetre.medaillons[14]]
		check((arriere.x < 50.0) == bool(cas[3]), "Équipe, %s : le n° 15 du côté de l'attaque dessinée (x %.0f)" % [cas[0], arriere.x])
		centre.free()
		fenetre.free()

## Fenêtre « Statistiques » : l'équipe qui reçoit à gauche, même quand nous jouons à l'extérieur.
func controler_statistiques() -> void:
	var Stats: Script = load("res://ui/contextual/match_stats_detail.gd")
	var xv: Array = [[{"id": "nous", "nom": "Un Nous"}], [{"id": "eux", "nom": "Un Eux"}]]
	var faits: Array = [{"type": "play", "min": 3, "scene": {"kind": "kick", "team": 0, "possession": 1, "from": {"x": 20}, "to": {"x": 60}}}]
	var d: Dictionary = Stats.donnees(faits, 1, xv, [Color.RED, Color.BLUE], ["NOUS", "EUX"], "3’")
	check(d.clubs == ["EUX", "NOUS"], "Statistiques à l'extérieur : clubs dans l'ordre du bandeau %s" % str(d.clubs))
	check(d.teintes == [Color.BLUE, Color.RED], "Statistiques à l'extérieur : couleurs dans l'ordre du bandeau")
	check(str(d.ids[0][0]) == "eux" and str(d.ids[1][0]) == "nous", "Statistiques à l'extérieur : XV dans l'ordre du bandeau")
	check(int(d.pied[0][0]) == 0 and is_equal_approx(float(d.pied[0][2]), 20.0), "Statistiques à l'extérieur : le coup de pied de l'équipe qui reçoit part de son côté %s" % str(d.pied[0]))
	check(int(d.get("nous", -1)) == 1, "Statistiques à l'extérieur : notre colonne reste connue")
	var domicile: Dictionary = Stats.donnees(faits, 0, xv, [Color.RED, Color.BLUE], ["NOUS", "EUX"], "3’")
	check(domicile.clubs == ["NOUS", "EUX"] and int(domicile.get("nous", -1)) == 0, "Statistiques à domicile : ordre inchangé")

## Légende de la courbe (petite fenêtre d'un chiffre) dans l'ordre du bandeau.
func controler_legende() -> void:
	for nous: int in [0, 1]:
		var fenetre: Control = load("res://ui/contextual/live_view_fenetres_stat.gd").new()
		fenetre.nous_stat = nous
		var cadre := Control.new()
		fenetre._legende_parts(cadre, 0.0, 0.0, [Color.RED, Color.BLUE] as Array[Color], ["NOUS", "EUX"])
		var sigles: Array = cadre.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)
		check(sigles == (["NOUS", "EUX"] if nous == 0 else ["EUX", "NOUS"]), "Légende de la courbe, camp %d : %s" % [nous, str(sigles)])
		cadre.free()
		fenetre.free()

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
	controler_vent()
	controler_equipe()
	controler_statistiques()
	controler_legende()
	if failures.is_empty(): print("Côté du terrain Godot · %d contrôles réussis" % checks)
	else: printerr("Côté du terrain Godot · %d échecs sur %d contrôles" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)
