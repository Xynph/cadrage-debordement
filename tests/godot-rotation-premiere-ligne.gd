extends SceneTree

const ContextualFlow = preload("helpers/contextual_flow.gd")
var app: Control
var controles := 0
var echecs := 0
var captures := OS.get_environment("CD_ROTATION_CAPTURES")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs += 1
		printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	for i in frames:
		await process_frame

func found(id: String) -> Control:
	return app.find_child(id, true, false) as Control

func click_id(id: String) -> void:
	var bouton := found(id) as Button
	check(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, "Bouton " + id)
	if bouton == null or bouton.disabled:
		return
	var parent := bouton.get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	if parent is ScrollContainer:
		parent.ensure_control_visible(bouton)
		await settle()
	if captures.is_empty():
		bouton.pressed.emit()
	else:
		var point := bouton.get_global_rect().get_center()
		check(root.get_visible_rect().has_point(point), "Bouton dans la fenêtre " + id)
		var move := InputEventMouseMotion.new()
		move.position = point
		move.global_position = point
		Input.parse_input_event(move)
		await process_frame
		for down: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			event.position = point
			event.global_position = point
			Input.parse_input_event(event)
			await process_frame
	await settle()

func run() -> void:
	var dim := OS.get_environment("CD_ROTATION_SIZE").split("x")
	var resolution := Vector2i(int(dim[0]), int(dim[1]))
	root.size = resolution
	app = load("res://main.tscn").instantiate()
	if not captures.is_empty(): app.closing = true
	root.add_child(app)
	if not captures.is_empty():
		for fenetre: Signal in [root.size_changed, root.focus_entered]:
			if fenetre.is_connected(app._keep_filled_display): fenetre.disconnect(app._keep_filled_display)
		await process_frame
		app.closing = false
	app.coach.speech.set_muted(true)
	var limite := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < limite: await process_frame
	app.timer.stop()
	var export := OS.get_environment("CD_ROTATION_EXPORT")
	check(app._command("import", {"text": FileAccess.get_file_as_string(export)}), "Import Monde")
	limite = Time.get_ticks_msec() + 120000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	check(not app.waiting and app.model.get("meta", {}).get("edition") == "world-champ", "Carrière Monde chargée")
	await ContextualFlow.settle_club_meetings(app, self, check)
	app.coach.close()
	if not captures.is_empty():
		root.mode = Window.MODE_WINDOWED
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
		root.size = resolution
		DisplayServer.window_set_size(resolution)
		await settle(20)
	app._navigate("Composition")
	await settle()
	var feuille: Array = app.model.get("selection", {}).get("slots", []).duplicate(true)
	await click_id("TacticsVue_doublures") # maquette A (07/12/2026) : les candidats sont dans l'onglet Doublures
	var recherche := found("TacticsCandidateSearch") as LineEdit
	var case_hors := found("TacticsCandidateOutsideOnly") as CheckBox
	check(recherche != null and case_hors != null, "Filtres de candidats accessibles")
	if recherche != null and case_hors != null:
		recherche.text = "joueur volontairement introuvable"
		recherche.text_changed.emit(recherche.text)
		case_hors.button_pressed = true
		await settle()
	await click_id("TacticsRotationOpen")
	check(found("CompositionSubpage_rotation") != null, "Atelier sur la route Composition")
	check(not app.coach.expanded, "La bulle de la feuille libère les échéances")
	app.coach.open_help()
	await settle()
	check(app.coach.expanded, "L’aide de Gabi reste accessible")
	await click_id("GuideClose")
	check(not app.coach.expanded, "La croix ferme l’aide et libère la lecture")
	for index in 4:
		for poste in range(1, 4):
			check(found("TacticsRotation_%d_%d" % [index, poste]) != null, "Poste %d affiché à l’échéance %d" % [poste, index])
	check(found("TacticsRotationFiche_0_1_starter") != null, "Visage du titulaire : lien vers sa fiche")
	check(app.model.get("selection", {}).get("slots") == feuille and not app.waiting, "Ouverture en lecture seule")
	if not captures.is_empty():
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		check(img != null and Vector2i(img.get_size()) == resolution, "Capture à la taille demandée")
		if img != null:
			check(img.save_png(captures.path_join("rotation-%d.png" % resolution.y)) == OK, "Capture enregistrée")
	await click_id("TacticsRotationCandidates")
	check(found("TacticsCandidateRows") != null, "Liste des candidats autonome après retour")
	recherche = found("TacticsCandidateSearch") as LineEdit
	case_hors = found("TacticsCandidateOutsideOnly") as CheckBox
	check(recherche != null and recherche.text.is_empty() and case_hors != null and not case_hors.button_pressed, "Filtres levés pour comparer tous les candidats")
	check(root.gui_get_focus_owner() == recherche, "Focus sur les candidats")
	check(int(app.selected_slot) in [0, 1, 2], "Retour sur un poste exact de première ligne")
	check(app.model.get("selection", {}).get("slots") == feuille and not app.waiting, "Aucune affectation automatique")
	print("ROTATION %d contrôles, %d échec" % [controles, echecs])
	quit(1 if echecs else 0)
