extends SceneTree
## Niveau des entraîneurs adverses dans Réglages : le choix part au moteur et reste affiché, avant et après la séance.
const ContextualFlow = preload("helpers/contextual_flow.gd")
var app: Control
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)
	return ok

func run() -> void:
	root.size = Vector2i(2560, 1440)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	check(await rejouer(), "Rejeu du niveau adverse terminé")
	print("NIVEAU_ADVERSE_REPONSE : ", failures, " échec(s)")
	await app._close(0 if failures == 0 else 1)

func attendre_moteur() -> bool:
	while app.waiting: await process_frame
	app.timer.stop()
	return check(not app.waiting and app.bridge.last_response_ok, "Réponse réelle du moteur : " + str(app.last_error))

## Ouvre Réglages et change de niveau par la liste, comme le joueur.
func changer_niveau() -> bool:
	app._navigate("Réglages")
	for i in 3: await process_frame
	if not await attendre_moteur(): return false # La page demande sa mesure de vitesse du monde.
	for i in 3: await process_frame
	var liste := app.find_child("PreferencesOpponentLevel", true, false) as OptionButton
	if not check(liste != null and liste.is_visible_in_tree() and not liste.disabled, "Niveau adverse disponible dans Réglages"): return false
	var difficulte: Dictionary = app.model.decisions.difficulty
	var options: Array = difficulte.options
	if not check(options.size() > 1 and liste.item_count == options.size() and options[liste.selected].id == difficulte.selected, "La liste montre le niveau en cours"): return false
	var index := (liste.selected + 1) % options.size()
	var voulu: Variant = options[index].id
	liste.select(index)
	liste.item_selected.emit(index)
	if not check(app.waiting and app.last_command == "set_opponent_level", "La liste envoie le choix"): return false
	if not await attendre_moteur(): return false
	for i in 3: await process_frame
	liste = app.find_child("PreferencesOpponentLevel", true, false) as OptionButton
	if not check(app.model.decisions.difficulty.selected == voulu, "Le moteur enregistre le niveau adverse choisi"): return false
	return check(liste != null and liste.selected == index, "Le niveau choisi reste affiché")

func rejouer() -> bool:
	if not await attendre_moteur(): return false
	if not check(app._command("new_career", {"mode":"world-champ", "club":29}), "Nouvelle carrière Monde"): return false
	if not await attendre_moteur() or not await ContextualFlow.settle_club_meetings(app, self, check): return false
	app.coach.close()
	if not await changer_niveau(): return false
	if not check(app._command("train", {"mode":"normal"}), "Séance envoyée"): return false
	if not await attendre_moteur(): return false
	return await changer_niveau()
