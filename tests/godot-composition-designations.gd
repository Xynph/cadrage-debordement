extends SceneTree

const Flow = preload("helpers/contextual_flow.gd")
const Roles = preload("res://ui/immersive08/tactics_roles.gd")
var app: Control
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
	return ok

func attendre() -> void:
	while app.waiting or not app.queued_action.is_empty(): await process_frame

func selection(model: Dictionary) -> Dictionary:
	var resultat := {}
	for ligne: Dictionary in Roles.rows(model):
		resultat[ligne.id] = ligne.ids[int(ligne.selected)]
	return resultat

func parcourir() -> void:
	app._navigate("Composition")
	var ouvrir := app.root_content.find_child("LineupRoles", true, false) as Button
	if not check(ouvrir != null and not ouvrir.disabled, "Tireurs et lanceur accessible"): return
	ouvrir.pressed.emit()
	var lignes := Roles.rows(app.model)
	if not check(lignes.size() >= 3, "Buteur, suppléant et lanceur disponibles"): return
	var listes: Array[OptionButton] = []
	var indices: Array[int] = []
	var joueurs: Array[String] = []
	for i in 3:
		var ligne: Dictionary = lignes[i]
		var choix := app.root_content.find_child("TacticsRole_" + str(ligne.id), true, false) as OptionButton
		if not check(choix != null and not choix.disabled, "Liste active · " + str(ligne.id)): return
		listes.append(choix)
		var ids: Array = ligne.ids
		for j in range(1, ids.size()):
			var id := str(ids[j])
			if j == int(ligne.selected) or id in joueurs: continue
			indices.append(j)
			joueurs.append(id)
			break
		if not check(indices.size() == i + 1, "Un candidat distinct à désigner · " + str(ligne.id)): return
	var historique: Array[Dictionary] = []
	app.bridge.model_changed.connect(func(model: Dictionary): historique.append(selection(model)))
	var attendu := selection(app.model)
	var etapes: Array[Dictionary] = []
	var tactique: Dictionary = app.model.tactics
	# Aucune image entre les trois clics : le pont ne peut livrer la première réponse entre eux.
	for i in 3:
		listes[i].select(indices[i])
		listes[i].item_selected.emit(indices[i])
		check(app.waiting and app.last_command == "set_tactics", "Première réponse encore en attente")
		attendu[lignes[i].id] = joueurs[i]
		etapes.append(attendu.duplicate())
	await attendre()
	check(app.bridge.last_response_ok and historique == etapes, "Trois désignations confirmées dans l’ordre des clics · " + str(historique))
	check(app.model.tactics.attack == tactique.attack and app.model.tactics.defense == tactique.defense, "Consignes d’équipe conservées")
	var buteur := str(lignes[0].id)
	var choix := app.root_content.find_child("TacticsRole_" + buteur, true, false) as OptionButton
	if not check(choix != null and not choix.disabled, "La désignation peut être revue"): return
	choix.select(0)
	choix.item_selected.emit(0)
	await attendre()
	attendu[buteur] = ""
	check(app.bridge.last_response_ok and selection(app.model) == attendu, "Nouvelle désignation volontaire enregistrée")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await attendre()
	if check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"}), "Création Monde envoyée"):
		await attendre()
		if check(app.bridge.last_response_ok, "Création Monde réussie"):
			if check(await Flow.settle_club_meetings(app, self, check), "Rendez-vous réglés"):
				await parcourir()
	app.bridge.stop()
	print("COMPOSITION_DESIGNATIONS ", JSON.stringify({"failures": failures}))
	quit(0 if failures.is_empty() else 1)
