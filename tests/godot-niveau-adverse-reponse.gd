extends SceneTree
## Ouvre le choix sur la page qui disparaît au retour de la séance.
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
	var limite := Time.get_ticks_msec() + 30000
	while app.waiting and Time.get_ticks_msec() < limite:
		await process_frame
	app.timer.stop()
	return check(not app.waiting and app.bridge.last_response_ok, "Réponse réelle du moteur : " + str(app.last_error))

func rejouer() -> bool:
	if not await attendre_moteur(): return false
	if not check(app._command("new_career", {"mode":"world-champ", "club":29}), "Nouvelle carrière Monde"): return false
	if not await attendre_moteur() or not await ContextualFlow.settle_club_meetings(app, self, check): return false
	app.coach.close()
	app.Immersive.open_training(app)
	var page := app.find_child("ImmersiveTraining", true, false) as Control
	if not check(page != null, "Page d’entraînement ouverte"): return false
	var lancer := page.find_child("TrainingValidateWeek", true, false) as Button
	var difficulte: Dictionary = app.model.decisions.difficulty
	var niveau_initial: Variant = difficulte.get("selected")
	var cran := page.find_child("TrainingWeekLevel_%sLink" % niveau_initial, true, false) as Button
	if not check(lancer != null and not lancer.disabled and cran != null, "Séance et niveau adverse disponibles"): return false
	lancer.pressed.emit()
	var charge := app.find_child("PreparationTrain_normal", true, false) as Button
	if not check(charge != null and not charge.disabled, "Charge normale sélectionnable"): return false
	charge.pressed.emit()
	if not check(app.waiting and app.last_command == "train", "Séance en attente de réponse"): return false
	cran.pressed.emit()
	var dialog := app.get_node_or_null("TrainingChoices") as AcceptDialog
	if not check(dialog != null and dialog.visible, "Niveau adverse ouvert pendant l’attente"): return false

	if not await attendre_moteur(): return false
	var limite := Time.get_ticks_msec() + 30000
	while is_instance_valid(page) and Time.get_ticks_msec() < limite:
		await process_frame
	if not check(not is_instance_valid(page) and bool(app.model.meta.trained), "Séance appliquée et ancienne page libérée"): return false
	if not check(is_instance_valid(dialog) and dialog.visible, "Dialogue conservé après le remplacement de la page"): return false
	var nouvelle_difficulte: Dictionary = app.model.decisions.difficulty
	for option: Dictionary in nouvelle_difficulte.options:
		if option.id == niveau_initial: continue
		var nouveau := dialog.find_child("OpponentLevel_" + str(option.id), true, false) as Button
		if not check(nouveau != null and not nouveau.disabled, "Autre niveau sélectionnable"): return false
		nouveau.pressed.emit()
		if not check(app.waiting and app.last_command == "set_opponent_level", "Le bouton conservé envoie le choix"): return false
		if not await attendre_moteur(): return false
		return check(app.model.decisions.difficulty.selected == option.id, "Le moteur enregistre le niveau adverse choisi")
	return check(false, "Au moins un autre niveau est proposé")
