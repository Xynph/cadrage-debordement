extends SceneTree
## Horloge du match 2D (retour testeur du 16/12/2026, « les secondes bloquent à 59 en simulation ») : quand le terrain
## rejoue une minute avec du retard sur le moteur, les secondes suivent ce que le terrain joue, sans attendre sur « :59 ».
const Terrain = preload("res://ui/contextual/match_terrain_2d.gd")
const Regie = preload("res://ui/contextual/match_temps_forts.gd")
const PAS := 1.0 / 60.0
const MINUTE := 1.5
var checks := 0
var failures: Array[String] = []

class Vue extends Control:
	var clock := Label.new()

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

static func fait(i: int, minute: int) -> Dictionary:
	return {"i": i, "kind": "carry", "minute": minute, "horloge": "%d′" % minute,
		"scene": {"periode": 1, "possession": 0, "ballon": [50.0, 35.0], "joueurs": [[0, 1, 30.0, 30.0, 0], [1, 1, 70.0, 30.0, 0]]}}

static func secondes(texte: String) -> int:
	var morceaux := texte.split(":")
	return int(morceaux[0]) * 60 + int(morceaux[1])

func run() -> void:
	var vue := Vue.new()
	var between: Control = load("res://ui/contextual/match_between.gd").new()
	var terrain := Terrain.new()
	terrain.cadence = MINUTE
	between.terrain = terrain
	var regie: Node = Regie.new()
	regie.view = vue
	regie.between = between
	regie.etat = regie.INTER
	# Cinq faits par minute : le terrain prend plus d'une minute d'horloge pour la jouer, et prend du retard.
	var minute := 12
	var temps := 0.0
	var texte := ""
	var depuis := 0.0
	var plus_long := 0.0
	var reculs := 0
	var vues: Array[String] = []
	var i := 0
	while temps < 14.0:
		if minute < 16 and temps >= (minute - 12) * MINUTE:
			minute += 1
			for n in 5:
				terrain._file.append(fait(i, minute))
				i += 1
			regie._live = {"minute": minute, "finished": false}
			regie._horloge_inter = "%d′" % minute
			regie._horloge_montree = "%d′" % minute
			regie._roule = 0.0
		regie._habiller_horloge()
		var vu: String = vue.clock.text
		if vu != texte:
			if not texte.is_empty() and secondes(vu) < secondes(texte): reculs += 1
			texte = vu
			depuis = temps
			vues.append(vu)
		# Arrêt voulu : plus rien à jouer ni à attendre.
		if vu.ends_with(":59") and terrain.en_retard(): plus_long = maxf(plus_long, temps - depuis)
		terrain.avancer(PAS)
		regie._roule += PAS
		temps += PAS
	check(plus_long < 0.5, "le terrain joue encore : secondes arrêtées %.2f s sur « :59 »" % plus_long)
	check(reculs == 0, "l'horloge ne recule jamais (%d reculs)" % reculs)
	for m in [13, 14, 15, 16]:
		var dans_la_minute := vues.filter(func(h: String): return h.begins_with("%d:" % m))
		check(dans_la_minute.size() >= 20, "minute %d : les secondes défilent (%d valeurs)" % [m, dans_la_minute.size()])
	check(vue.clock.text == "16:59", "dernière minute jouée en entier (%s)" % vue.clock.text)
	controler_posee(regie, between, terrain, vue)
	controler_mon_xv(between)
	regie.free()
	between.free()
	terrain.free()
	vue.clock.free()
	vue.free()
	print("Horloge 2D Godot · %d contrôles %s" % [checks, "réussis" if failures.is_empty() else "dont %d échec(s)" % failures.size()])
	quit(0 if failures.is_empty() else 1)

## Retour testeur (16/12/2026, « des microbloquages à chaque 59 s ») : une minute qui ne change que des chiffres
## (énergie, note, plaquages) met les cartes de Mon XV à jour sans rien reconstruire.
func controler_mon_xv(between: Control) -> void:
	var grille := GridContainer.new()
	grille.columns = 15
	root.add_child(grille)
	between.xv = grille
	var joueurs: Array = []
	for n in 15: joueurs.append({"id": "p%d" % n, "name": "Jean Essai%d" % n, "pos": "Pilier", "condition": 90.0})
	between._remplir_xv(joueurs, {})
	var carte := grille.get_node("MatchBetweenPlayer1")
	var avant := carte.find_children("*", "", true, false)
	for j: Dictionary in joueurs: j.condition = 84.0
	between._remplir_xv(joueurs, {"notes": {"p0": {"note": 7.3, "faits": 4}}})
	var apres := carte.find_children("*", "", true, false)
	var neufs := apres.filter(func(n: Node): return not avant.has(n) and not n.is_queued_for_deletion())
	check(neufs.is_empty(), "Mon XV : %d éléments reconstruits pour une énergie qui bouge" % neufs.size())
	var textes := carte.find_children("*", "Label", true, false).map(func(l: Label): return l.text)
	check(textes.has("84 %") and not textes.has("90 %"), "Mon XV : énergie à jour (%s)" % str(textes))
	check(textes.has("7,3"), "Mon XV : note à jour (%s)" % str(textes))
	# Une alerte qui apparaît, elle, s'écrit sur la carte.
	joueurs[0].condition = 30.0
	between._remplir_xv(joueurs, {})
	check(not carte.find_children("MatchBetweenPlayerAlert", "Label", true, false).is_empty(), "Mon XV : l'alerte « épuisé » apparaît")
	grille.free()

## Vitesse posée (3 s la minute) : le terrain joue l'unique fait d'une minute en moins de 2 s. Les secondes ne
## finissent pas la minute avant le moteur.
func controler_posee(regie: Node, between: Control, terrain: Control, vue: Control) -> void:
	terrain.repartir()
	terrain.cadence = 3.0
	regie.horloge = "lente"
	regie._horloge_vue = []
	var minute := 20
	var temps := 0.0
	var texte := ""
	var depuis := 0.0
	var plus_long := 0.0
	while temps < 11.9:
		if temps >= (minute - 20) * 3.0:
			minute += 1
			terrain._file.append(fait(100 + minute, minute))
			regie._live = {"minute": minute, "finished": false}
			regie._horloge_inter = "%d′" % minute
			regie._horloge_montree = "%d′" % minute
			regie._roule = 0.0
		regie._habiller_horloge()
		var vu: String = vue.clock.text
		if vu != texte:
			texte = vu
			depuis = temps
		if vu.ends_with(":59"): plus_long = maxf(plus_long, temps - depuis)
		terrain.avancer(PAS)
		regie._roule += PAS
		temps += PAS
	check(plus_long < 0.3, "vitesse posée : secondes arrêtées %.2f s sur « :59 »" % plus_long)
