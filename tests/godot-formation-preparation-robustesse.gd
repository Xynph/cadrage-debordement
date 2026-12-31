extends SceneTree

const Pages = preload("res://ui/immersive08/formation_pages.gd")
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		failures.append(message)
		printerr("FAIL : ", message)
	return ok

func settle() -> void:
	for frame in 8: await process_frame

func wait_engine(expected_ok: bool = true) -> bool:
	var deadline := Time.get_ticks_msec() + 30000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await settle()
	return check(not app.waiting and app.bridge.last_response_ok == expected_ok, "Réponse attendue (%s) · %s · %s" % [expected_ok, app.last_command, app.last_error])

func controle(id: String) -> Control:
	return app.root_content.find_child(id, true, false) as Control

func press(id: String) -> bool:
	var button := controle(id) as Button
	if not check(button != null and not button.disabled, "Bouton disponible · " + id): return false
	button.pressed.emit()
	return true

func ouverture_carriere() -> bool:
	var copie := OS.get_environment("CD_RECETTE_CARRIERE_COPIE")
	if not check(not copie.is_empty(), "2 et 9 · copie de la sauvegarde Monde préparée"): return false
	var club_id: Variant = app.model.club.id
	var variation: Dictionary = app.model.meta.careerVariation.duplicate(true)
	var centre: Array = app.model.decisions.development.academy.filter(func(p: Dictionary): return int(p.age) <= 17)
	if not check(not centre.is_empty(), "2 · jeune à cocher dans la revue"): return false
	var release_name := "Release_" + str(centre[0].id).replace("-", "_")
	Pages.ouvrir(app, "revue")
	await settle()
	var release := controle(release_name) as CheckBox
	if not check(release != null and not release.button_pressed, "2 · case Libérer prête à être cochée"): return false
	release.button_pressed = true
	app._navigate("Effectif")
	app.management_ui.roster.immersive_tab = 4
	app._render()
	await settle()
	if not press("PlanTesterOuvrir"): return false
	await settle()
	if not check(controle("PlanEssais") != null, "9 · atelier disponible avant la bascule"): return false
	var salaire := controle("PlannerSalary") as SpinBox
	if not check(salaire != null, "9 · salaire de l’hypothèse disponible"): return false
	salaire.value += 100
	app._navigate("Bureau")
	await settle()
	if app.waiting and not await wait_engine(): return false
	var generation_avant: Dictionary = app.management_ui.get("academy_intake_draft", {}).duplicate(true)
	var atelier_avant: Dictionary = app.management_ui.get("planning_scenario_drafts", {}).duplicate(true)
	var historique: Array = app.navigation_controller.history.map(func(entry: Dictionary): return entry.route)
	if not check(not generation_avant.get("liberer", {}).is_empty() and not atelier_avant.is_empty() and historique.size() >= 2, "2 et 9 · la navigation préserve les deux brouillons et ajoute des entrées à l’historique"): return false
	var etat_intact := func() -> bool:
		var parcours: Array = app.navigation_controller.history.map(func(entry: Dictionary): return entry.route)
		return (app.management_ui.get("academy_intake_draft") == generation_avant
			and app.management_ui.get("planning_scenario_drafts") == atelier_avant and parcours == historique)
	if not check(app._command("career_slots", {"action":"open", "id":"00000000-0000-4000-8000-000000000000"}), "2 et 9 · demande d’ouverture d’une carrière absente envoyée"): return false
	if not await wait_engine(false): return false
	check(etat_intact.call(), "2 et 9 · un refus préserve les brouillons et l’historique")
	app.open_career_slots()
	if not await wait_engine(): return false
	check(etat_intact.call(), "2 et 9 · lister les carrières préserve les brouillons et l’historique")
	var ouvrir := app.find_child("CareerSlotsOpen_" + copie, true, false) as Button
	if not check(ouvrir != null and not ouvrir.disabled, "2 et 9 · la copie est proposée dans Mes carrières"): return false
	ouvrir.pressed.emit()
	if not await wait_engine(): return false
	var rangees: Array = app.bridge.career_slots.get("saved", [])
	var copie_ouverte := rangees.all(func(entry: Dictionary): return str(entry.id) != copie)
	check(copie_ouverte and app.model.meta.mode == "world" and app.model.club.id == club_id and app.model.meta.careerVariation == variation, "2 et 9 · la copie du même club et de la même graine est ouverte")
	check(not app.management_ui.has("academy_intake_draft") and not app.management_ui.has("planning_scenario_drafts"), "2 et 9 · la sauvegarde ouverte repart sans les deux brouillons")
	check(app.route == "Réception" and app.navigation_controller.history.size() == 1 and app.navigation_controller.cursor == 0, "2 et 9 · la Réception ouvre un nouvel historique")
	return await Flow.settle_club_meetings(app, self, check)

func generation() -> void:
	var intake: Dictionary = app.model.clubLife.academyIntake
	if not check(intake.get("available", false) and not intake.players.is_empty(), "Génération Monde en attente"): return
	var centre: Array = app.model.decisions.development.academy.filter(func(p: Dictionary): return int(p.age) <= 17)
	if not check(not centre.is_empty(), "Crabos du club à libérer"): return
	var garde_id := str(intake.players[0].id)
	var libere_id := str(centre[0].id)
	var keep_name := "Keep_" + garde_id.replace("-", "_")
	var release_name := "Release_" + libere_id.replace("-", "_")
	Pages.ouvrir(app, "revue")
	await settle()
	var keep := controle(keep_name) as CheckBox
	var release := controle(release_name) as CheckBox
	if not check(keep != null and release != null, "Choix de la nouvelle génération disponibles"): return
	if not press("AcademyIntakeValider"): return
	var resume := controle("AcademyIntakeResume") as Label
	check(resume != null and resume.text.contains("libères 0"), "1 · récapitulatif sans libération")
	release.button_pressed = true
	check(controle("AcademyIntakeConfirm") == null, "1 · cocher Libérer annule immédiatement la confirmation")
	if not press("AcademyIntakeValider"): return
	keep.button_pressed = true
	check(controle("AcademyIntakeConfirm") == null, "1 · cocher Garder annule immédiatement la confirmation")
	if not press("IntakeSheet_" + libere_id.validate_node_name()): return
	await settle()
	check(controle(keep_name) == null, "2 · la fiche a remplacé la revue de génération")
	var retour := InputEventKey.new()
	retour.keycode = KEY_LEFT
	retour.alt_pressed = true
	retour.pressed = true
	check(app.navigation_controller.handle_shortcut(retour), "2 · retour par Alt + gauche")
	await settle()
	keep = controle(keep_name) as CheckBox
	release = controle(release_name) as CheckBox
	if not check(keep != null and release != null and keep.button_pressed and release.button_pressed, "2 · les deux choix reviennent de la fiche"): return
	check(controle("AcademyIntakeConfirm") == null, "2 · le retour exige une nouvelle confirmation")
	if not press("AcademyIntakeValider"): return
	resume = controle("AcademyIntakeResume") as Label
	check(resume != null and resume.text.contains("gardes 1") and resume.text.contains("libères 1"), "1 · récapitulatif reconstruit avec les choix courants")
	if not press("AcademyIntakeConfirmOk") or not await wait_engine(): return
	var academy: Array = app.model.decisions.development.academy
	check(not app.model.clubLife.academyIntake.available and not app.management_ui.has("academy_intake_draft"), "2 · le moteur accepte et solde le brouillon")
	check(academy.any(func(p: Dictionary): return p.id == garde_id) and not academy.any(func(p: Dictionary): return p.id == libere_id), "1 et 2 · le moteur applique les deux choix récapitulés")

func pret() -> void:
	var id := OS.get_environment("CD_RECETTE_JEUNE_PRETABLE")
	Pages.ouvrir(app, "pret", {"player_id":id})
	await settle()
	var clubs := controle("YouthPathwayLoanClub") as OptionButton
	if not check(clubs != null and clubs.item_count > 2, "3 · deux destinations proposées pour ce jeune"): return
	var hote_id: Variant = clubs.get_item_metadata(1)
	var hote_nom := clubs.get_item_text(1)
	clubs.select(1)
	clubs.item_selected.emit(1)
	# Un clic sur le club prête directement : aucun bloc de confirmation ne s'ouvre (règle de Léo).
	check(controle("AdoptedConfirmationOk") == null, "3 · prêt sans confirmation")
	if not await wait_engine(): return
	var parcours: Dictionary = app.model.clubLife.academyPathways
	check(parcours.loans.any(func(p: Dictionary): return p.id == id and p.to == hote_id), "3 · prêt confirmé dans le modèle")
	check(Pages.actuelle(app) == "pret" and controle("YouthPathwayLoanClub") == null, "3 · la même page a retiré le choix du club")
	var zone := controle("FormationAdopte")
	if not check(zone != null, "3 · la page de prêt reste affichée"): return
	var visible := zone.find_children("*", "Label", true, false).any(func(label: Label):
		return label.is_visible_in_tree() and label.text.begins_with("Prêt en cours") and label.text.ends_with(hote_nom))
	check(visible, "3 · le prêt en cours indique le club d’accueil confirmé")

func termes() -> Vector3i:
	return Vector3i(int((controle("PlannerSalary") as SpinBox).value), int((controle("PlannerFee") as SpinBox).value), int((controle("PlannerYears") as SpinBox).value))

func choisir(option: OptionButton, index: int) -> void:
	option.select(index)
	option.item_selected.emit(index)

func planning() -> void:
	app._navigate("Effectif")
	app.management_ui.roster.immersive_tab = 4
	app._render()
	await settle()
	if not press("PlanTesterOuvrir"): return
	await settle()
	if not check(controle("PlanEssais") != null, "9 · atelier ouvert depuis le Planificateur"): return
	var candidat := controle("PlannerCandidate") as OptionButton
	if not check(candidat != null and candidat.item_count >= 2, "9 · deux candidats possibles"): return
	var initial := termes()
	(controle("PlannerSalary") as SpinBox).value = initial.x + 100
	(controle("PlannerFee") as SpinBox).value = initial.y + 1000
	(controle("PlannerYears") as SpinBox).value = 3
	var premier := termes()
	choisir(candidat, 1)
	check(int((controle("PlannerYears") as SpinBox).value) == 3, "9 · un candidat sans brouillon garde la durée affichée")
	(controle("PlannerYears") as SpinBox).value = 2
	var second := termes()
	choisir(candidat, 0)
	check(termes() == premier, "9 · le brouillon suit le candidat")
	var kind := controle("PlannerOperationKind") as OptionButton
	choisir(kind, 2)
	choisir(controle("PlannerOperationKind") as OptionButton, 0)
	check(termes() == premier, "9 · le brouillon suit le type d’opération")
	if not press("PlanEssaiFermer"): return
	await settle()
	if not press("PlanTesterOuvrir"): return
	await settle()
	if not check(controle("PlannerSalary") != null and termes() == premier, "9 · les trois champs survivent à la fermeture de l’essai"): return
	if not press("PlannerScenarioAdd") or not await wait_engine(): return
	var operations: Array = app.model.managerPlanning.settings.scenario
	check(operations.size() == 1 and Vector3i(int(operations[0].salary), int(operations[0].fee), int(operations[0].years)) == premier, "9 · enregistrement des champs réellement saisis")
	check(termes() == initial, "9 · seul le brouillon accepté a été soldé")
	choisir(controle("PlannerCandidate") as OptionButton, 1)
	check(termes() == second, "9 · le brouillon de l’autre candidat reste disponible")

	# A a déjà une hypothèse enregistrée avec ces mêmes valeurs.
	choisir(controle("PlannerCandidate") as OptionButton, 0)
	(controle("PlannerSalary") as SpinBox).value = premier.x
	(controle("PlannerFee") as SpinBox).value = premier.y
	(controle("PlannerYears") as SpinBox).value = premier.z
	choisir(controle("PlannerCandidate") as OptionButton, 1)
	if not press("PlannerScenarioAdd"): return
	(controle("PlannerYears") as SpinBox).value = 3
	if not await wait_engine(): return
	operations = app.model.managerPlanning.settings.scenario
	check(operations.size() == 2 and int(operations[1].years) == second.z and termes() == Vector3i(second.x, second.y, 3), "9 · le moteur a reçu la durée de B à l’envoi, la nouvelle saisie reste disponible")
	choisir(controle("PlannerCandidate") as OptionButton, 0)
	if not check(termes() == premier, "9 · enregistrer B préserve la ressaisie de A déjà enregistré"): return
	if not press("PlannerScenarioAdd") or not await wait_engine(): return
	check(termes() == initial, "9 · confirmer à nouveau les mêmes valeurs solde le brouillon de A")

func run() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 30000
	while not app._has_career() and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	if check(app._has_career() and app.model.meta.mode == "world", "Carrière Monde préparée par le moteur"):
		if await Flow.settle_club_meetings(app, self, check):
			await ouverture_carriere()
			await generation()
			await pret()
			await planning()
	if failures.is_empty(): print("FORMATION_PREPARATION_ROBUSTESSE OK")
	await app._close(0 if failures.is_empty() else 1)
