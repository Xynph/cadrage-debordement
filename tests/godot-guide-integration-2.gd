extends "godot-guide-integration.gd"
## Seconde moitié du raccord du coach (coupé en deux le 02/12/2026, accord de Léo via le directeur) : validation
## finale, Formation, direct, dialogue prioritaire et réactivation. Préambule et outils hérités de la première
## moitié ; une seule carrière ici, à la taille de la dernière carrière du préambule complet.
func tailles_creation() -> Array:
	return [Vector2i(1920,1080)]
func result_button() -> Button:
	if not app._live().get("finished", false): return null
	# La scène d'après-match recouvre l'ancien écran du direct : sa validation est le bouton que le manager voit.
	var valider := app.find_child("ApresMatchValider", true, false) as Button
	if valider != null and valider.is_visible_in_tree(): return valider
	if is_instance_valid(app.match_screen): return app.match_screen.finish
	return app.primary_button
func priority_controls() -> void:
	app._navigate("Match"); await settle()
	await prepare_match(); await command("begin_match"); await command("delegate")
	for resolution in [Vector2i(1280,800),Vector2i(1440,900),Vector2i(1920,1080)]:
		root.size = resolution; DisplayServer.window_set_size(resolution); await settle()
		app.coach.open_help(); await settle()
		var finish := result_button()
		check(finish != null and not finish.disabled, "Validation finale réelle présente")
		if finish != null: check(not visible_paint_overlaps(finish), "Bulle, portrait et boutons hors validation finale / " + str(resolution.x))
		await capture("coach-resultat-validation-" + str(resolution.x))
	# Real click on the finish action while the coach is open.
	var finish := result_button()
	if finish != null:
		var point := finish.get_global_rect().get_center()
		for pressed in [true,false]:
			var event := InputEventMouseButton.new(); event.button_index = MOUSE_BUTTON_LEFT; event.position = point; event.global_position = point; event.pressed = pressed
			root.push_input(event,true); await process_frame
		var deadline := Time.get_ticks_msec() + 30000
		while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
		await settle(); check(app._live().is_empty(), "Validation de la journée accessible à la souris avec Gabi ouvert")
	await prepare_match(); await command("begin_match"); await command("delegate"); app.coach.open_help(); await settle()
	finish = result_button()
	if finish != null:
		finish.grab_focus(); await process_frame
		for pressed in [true,false]:
			var event := InputEventKey.new(); event.keycode = KEY_ENTER; event.pressed = pressed
			Input.parse_input_event(event); await process_frame
		var deadline := Time.get_ticks_msec() + 30000
		while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
		await settle(); check(app._live().is_empty(), "Validation de la journée accessible au clavier avec Gabi ouvert")
	app._navigate("Formation"); await settle(); app.coach.open_help(); await settle()
	for button in app.root_content.find_children("*", "Button", true, false):
		if str(button.text) == "PREMIER CONTRAT PRO" and button.get_global_rect().intersects(app.body_scroll.get_global_rect()):
			check(not visible_paint_overlaps(button), "Promotion visible hors de la peinture du coach")
	await capture("coach-formation-commandes-1920")
	app.coach.close(); await settle()
## Pendant la mesure de la machine (état d'attente posé à la main : le test ne dépend pas de sa durée réelle), une
## demande explicite d'aide (Réglages ou F1) ouvre quand même Gabi ; une autre attente la retient toujours.
func aide_pendant_la_mesure() -> void:
	app.coach.close(); await settle()
	app.preferences_window(); await settle(); await moteur_libre()
	var reglages: AcceptDialog
	for dialog in app.find_children("*", "AcceptDialog", false, false):
		if dialog.visible: reglages = dialog
	check(reglages != null, "Paramètres disponibles pendant la mesure")
	if reglages == null: return
	var commande: String = app.last_command
	app.waiting = true; app.last_command = "league_benchmark"
	for button in reglages.find_children("*", "Button", true, false):
		if button.text == "Aide du coach": button.pressed.emit(); break
	await settle()
	check(app.coach.visible and app.coach.expanded, "Aide du coach cliquée pendant la mesure : l'aide s'ouvre")
	app.coach.close(); await settle()
	for appui in [true, false]:
		var event := InputEventKey.new(); event.keycode = KEY_F1; event.physical_keycode = KEY_F1; event.pressed = appui
		Input.parse_input_event(event); await process_frame
	await settle()
	check(app.coach.visible and app.coach.expanded, "F1 pendant la mesure : l'aide s'ouvre")
	app.coach.close(); await settle()
	app.last_command = "advance_day"
	app.coach.open_help(); await settle()
	check(not app.coach.expanded, "Pendant une autre attente, l'aide reste retenue")
	app.waiting = false; app.last_command = commande
	await settle()
	# Le calque des premiers pas redessiné par ces ouvertures ne doit pas survivre au coach détruit en fin de suite.
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
func corps() -> void:
	await priority_controls()
	app._navigate("Match"); await settle()
	await prepare_match(); await command("begin_match")
	app.coach.open_help(); await settle()
	check(not app.coach.expanded, "Pas d'aide développée pendant le direct")
	await command("pause", {"paused":true})
	app.coach.open_help(); await settle()
	check(not app.coach.is_visible_in_tree(), "Le direct contextuel garde Gabi masqué même en pause")
	app.confirm("Vérification", "Dialogue réel de réception", func(): pass)
	await settle()
	check(not app.coach.expanded and not app.coach.speech.speaking, "Dialogue prioritaire et parole arrêtée")
	app._clear_dialogs(); await settle()
	await command("delegate"); await command("finish_round")
	app._navigate("Bureau"); await settle()
	app.coach.disable(); await settle()
	check(not app.coach.visible, "Désactivation persistée sans erreur")
	# Première visite des Réglages de cette carrière : la page mesure la machine (league_benchmark) ; on attend la
	# réponse avant de cliquer. Dans la suite d'un seul tenant, la mesure avait été faite par les visites précédentes.
	app.preferences_window(); await settle(); await moteur_libre()
	var dialogs := app.find_children("*", "AcceptDialog", false, false)
	var settings: AcceptDialog
	for dialog in dialogs:
		if dialog.visible: settings = dialog
	check(settings != null, "Paramètres disponibles")
	if settings != null:
		for button in settings.find_children("*", "Button", true, false):
			if button.text == "Aide du coach": button.pressed.emit(); break
	await settle()
	check(app.coach.visible and app.coach.expanded, "Réactivation depuis les paramètres")
	await aide_pendant_la_mesure()
