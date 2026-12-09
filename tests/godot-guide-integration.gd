extends SceneTree
const ContextualFlow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var guide_width_limit := 500.0
func _initialize() -> void:
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty(): quit(2); return
	call_deferred("run")
func check(value: bool, message: String) -> void:
	checks += 1
	if value and message.begins_with("Préparation explicite du rendez-vous : "):print("SDK_MEETING ",Time.get_ticks_msec()," ",message)
	if not value: failures.append(message); printerr("FAIL: ", message)
func settle() -> void:
	for i in 8: await process_frame
func command(id: String, payload: Dictionary = {}, target: String = "") -> void:
	print("SDK_COMMAND ",Time.get_ticks_msec()," godot-guide-integration ",id)
	var previous_week: int=app.model.get("meta",{}).get("week",-1)
	app._command(id, payload, target)
	var deadline := Time.get_ticks_msec() + 30000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	check(not app.waiting and app.bridge.last_response_ok, "Commande réelle " + id)
	if id=="begin_match" and app.bridge.last_response_ok: await ContextualFlow.skip_talk(app,self,"pre",check)
	if id=="finish_round" and app.bridge.last_response_ok: await ContextualFlow.finish_match_week(app,self,check,previous_week)
	await settle()
## En carrière Monde, des pages interrogent le moteur à l'ouverture (devis, fiche du club…) : on attend sa
## réponse avant d'agir, comme le manager (même borne que les commandes).
func moteur_libre() -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle()
func clear_press() -> void:
	# Publishing answers completes the decision; Continue clears its mandatory
	# appointment. Both public transitions are required before daily progression.
	await ContextualFlow.settle_club_meetings(app, self, check)
func prepare_match() -> void:
	for day in 40:
		await clear_press()
		var cadence: Dictionary = app.model.meta.get("calendarCadence", {})
		if cadence.is_empty() or cadence.get("matchReady", false): break
		if not cadence.get("canAdvance", false): break
		await command("advance_day", {"fromDate":app.model.meta.calendarToday})
	await clear_press()
func capture(id: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var file := OS.get_environment("CD_GUIDE_INTEGRATION_CAPTURES").path_join(id + ".png")
	check(root.get_texture().get_image().save_png(file) == OK, "Capture raccord " + id)
func menu_button() -> Button:
	var settings := app.find_child("ImmersiveSidebarAction1", true, false) as Button
	if settings != null: return settings
	for control in app.root_content.find_children("*", "Button", true, false):
		if control.text == "MENU & SAUVEGARDES": return control
	return null
func coach_geometry(context: String) -> void:
	var menu := menu_button()
	if menu == null: return
	check(not menu.get_global_rect().intersects(app.coach.get_global_rect()), "Coach hors du accès aux paramètres après " + context + " / " + str(root.size.x))
	check(app.coach.get_global_rect().position.x >= app.workspace_inset.get_global_rect().position.x, "Coach dans l'espace de travail après " + context)
func menu_input(mouse: bool) -> void:
	# Une page ouverte juste avant peut encore attendre le moteur (league_benchmark du Bureau) : sa réponse reconstruit la
	# coque et libère le bouton entre deux trames sur une machine lente. On attend sa réponse avant d'agir, comme ailleurs.
	await moteur_libre()
	var menu := menu_button()
	check(menu != null and menu.is_visible_in_tree() and not menu.disabled, "Accès aux paramètres visible et actif")
	if menu == null: return
	check(menu.get_global_rect().end.y <= app.size.y, "Accès aux paramètres dans la fenêtre")
	if mouse:
		var point := menu.get_global_rect().get_center()
		var motion := InputEventMouseMotion.new(); motion.position = point; motion.global_position = point
		# Rectangles use logical viewport coordinates, also when canvas_items stretches.
		root.push_input(motion, true); await process_frame
		for pressed in [true, false]:
			var event := InputEventMouseButton.new(); event.button_index = MOUSE_BUTTON_LEFT
			event.position = point; event.global_position = point; event.pressed = pressed
			root.push_input(event, true); await process_frame
	else:
		menu.grab_focus(); await process_frame
		check(menu.has_focus(), "Focus clavier du accès aux paramètres")
		for pressed in [true, false]:
			var event := InputEventKey.new(); event.keycode = KEY_ENTER; event.pressed = pressed
			Input.parse_input_event(event); await process_frame
	await settle()
	# Coque commune : « Réglages » du rail ouvre l'écran Réglages (aucune fenêtre).
	var opened: bool = app.route == "Réglages" and app.root_content.find_child("PreferencesPage", true, false) != null
	check(opened or app.get_children().any(func(child): return child is AcceptDialog and child.visible and child.title in ["Ta carrière", "Paramètres"]), "Accès aux paramètres ouvert par " + ("souris" if mouse else "Entrée") + " / " + str(root.size.x))
	app._clear_dialogs(); await settle()
	if opened: app.navigation_controller._travel(-1); await settle()
func ordinary_routes() -> void:
	# No open_help between the render under test and geometry / input assertions.
	app.coach.close()
	app._navigate("Accueil"); await moteur_libre()
	await command("snapshot")
	for control in app.root_content.find_children("*", "Button", true, false):
		if control.name == "EntryResume": control.pressed.emit(); break
	await settle()
	check(app.route == "Réception", "Reprise réelle vers la Réception depuis l'accueil")
	app._navigate("Bureau"); await moteur_libre()
	coach_geometry("reprise")
	await capture("bureau-coach-compact-" + str(root.size.x))
	await menu_input(true)
	app._navigate("Effectif"); await moteur_libre()
	coach_geometry("navigation compacte")
	await menu_input(false)
	app._navigate("Bureau"); await command("snapshot")
	coach_geometry("snapshot compact")
	app.coach.open_tour(); await settle()
	app.coach.profile.data.step = "effectif"
	app.coach.refresh()
	app.coach._go(); await settle()
	check(app.route == "Effectif", "Navigation réelle par le guide")
	coach_geometry("navigation guide développé")
	await menu_input(true)
	app.coach.open_help(); await settle()
	app._navigate("Bureau"); await moteur_libre()
	check(app.coach.expanded, "Coach réellement développé après navigation")
	coach_geometry("navigation développée")
	await capture("bureau-coach-developpe-" + str(root.size.x))
	await menu_input(false)
	app.coach.open_help(); await settle()
	check(app.coach.expanded, "Coach ouvert avant la commande snapshot")
	await command("snapshot")
	check(not app.coach.expanded, "La garde de commande replie volontairement le coach")
	coach_geometry("snapshot replié")
	await capture("bureau-coach-apres-snapshot-" + str(root.size.x))
	app.coach.close(); await settle()
func accueil_depuis_identites() -> void:
	app._navigate("Accueil")
	await settle()
	var packs := app.root_content.find_child("EntryPacks", true, false) as Button
	var lien_actif := packs != null and packs.is_visible_in_tree() and not packs.disabled
	check(lien_actif, "Le lien Personnalisation est accessible avant la visite")
	if lien_actif: packs.pressed.emit()
	await moteur_libre()
	check(app.pack_manager.accueil_packs_visible() and app.root_content.find_child("EntryResume", true, false) == null,
		"Personnalisation est affiché et masque le menu de l'Accueil")
	var etape_avant: String = app.coach.profile.data.step
	app.coach.profile.data.step = "bienvenue"
	app.coach.open_tour()
	await settle()
	var bouton := app.coach.find_child("GuideNavigate", true, false) as Button
	var actif := bouton != null and bouton.is_visible_in_tree() and not bouton.disabled
	check(app.coach.current_id == "bienvenue" and actif, "Gaston, dit Gabi : Écran est visible et actif depuis Personnalisation")
	if actif: bouton.pressed.emit()
	await settle()
	check(app.route == "Accueil" and not app.has_meta("accueil_sub") and app.root_content.find_child("EntryResume", true, false) != null,
		"Gabi referme la sous-page et réaffiche le menu de l'Accueil")
	check(bouton != null and bouton.disabled, "Le bouton Écran est désactivé une fois le menu affiché")
	app.coach.close()
	app.coach.profile.data.step = etape_avant
	await settle()
func visible_paint_overlaps(control: Control) -> bool:
	for node in app.coach.find_children("*", "Control", true, false):
		if node.is_visible_in_tree() and (str(node.name) == "GuideSpeechBalloon" or node == app.coach.portrait or node is BaseButton):
			if node.get_global_rect().intersects(control.get_global_rect()): return true
	return false
func market_keyboard() -> void:
	app._navigate("Recrutement"); await moteur_libre()
	for expected in ["MarketDirection", "MarketReset"]:
		var candidate: Button
		for control in app.body.find_children("*", "Button", true, false):
			if (expected == "MarketDirection" and ("Croissant" in control.text or "Décroissant" in control.text)) or (expected == "MarketReset" and control.text == "Réinitialiser"):
				candidate = control; break
		check(candidate != null, "Commande du marché présente " + expected)
		if candidate == null: continue
		candidate.grab_focus(); await settle()
		var event := InputEventKey.new(); event.keycode = KEY_ENTER; event.pressed = true
		Input.parse_input_event(event); await process_frame
		event = InputEventKey.new(); event.keycode = KEY_ENTER; event.pressed = false
		Input.parse_input_event(event); await settle()
		var focused := root.gui_get_focus_owner()
		check(focused != null and str(focused.name) == expected, "Focus conservé après Entrée " + expected)
func market_coach_click() -> void:
	var available: Array = app.model.market.filter(func(player: Dictionary): return player.get("available", false))
	check(available.size() >= 2, "Deux vrais joueurs disponibles pour la réception des offres")
	for resolution in [Vector2i(1280,800),Vector2i(1440,900),Vector2i(1920,1080)]:
		root.size = resolution; DisplayServer.window_set_size(resolution); await settle()
		for player: Dictionary in available.slice(0, 2):
			await moteur_libre()
			check(app.navigation_controller.open_market_player(str(player.id)), "Dossier ciblé par son identifiant")
			await settle()
			app.coach.open_help(); await settle()
			var target := app.find_child("OfferRecruitment", true, false) as Button
			if target == null:
				for button: Button in app.root_content.find_children("*", "Button", true, false):
					if button.text == "PROPOSER UN CONTRAT" and str(button.get_meta("player_id", "")) == str(player.id):
						target = button; break
			check(target != null and not target.disabled, "Offre réelle disponible pour " + str(player.id))
			if target == null: continue
			app.body_scroll.ensure_control_visible(target)
			await settle()
			check(app.body_scroll.get_global_rect().intersects(target.get_global_rect()), "Offre amenée dans la zone défilable")
			check(not visible_paint_overlaps(target), "Offre de contrat hors de la peinture de Gabi / " + str(resolution.x))
			var point := target.get_global_rect().get_center()
			for pressed in [true, false]:
				var event := InputEventMouseButton.new(); event.button_index = MOUSE_BUTTON_LEFT; event.position = point; event.global_position = point; event.pressed = pressed
				root.push_input(event, true); await process_frame
			await settle()
			# Accord de Léo via le directeur, 30/11 : la vraie offre est l'écran « Contrat avec l'agent » (plus de fenêtre adoptée).
			check(app.management_ui.get("recrutement_page") is Dictionary and app.management_ui.recrutement_page.get("kind") == "contrat_agent" and str(app.management_ui.recrutement_page.get("player_id", "")) == str(player.id) and not app.get_children().any(func(child): return child is ConfirmationDialog and child.title.begins_with("Offre à ")), "Vraie offre ouverte à la souris avec Gabi / " + str(resolution.x))
			app._clear_dialogs(); app.coach.close(); await settle()
func profile_error() -> void:
	DisplayServer.window_set_size(Vector2i(1280,800))
	app._navigate("Match"); await moteur_libre()
	var filename: String = str(app.model.meta.dataDir).path_join("guide.json")
	var held := filename + ".reception-avant"
	check(DirAccess.rename_absolute(filename, held) == OK, "Préférences de réception préservées")
	check(DirAccess.make_dir_absolute(filename) == OK, "Échec réel préparé au chemin du guide")
	app.coach.open_help(); await settle()
	var error_label: Label = app.coach.find_child("GuideError", true, false)
	check(error_label != null and error_label.is_visible_in_tree() and not app.coach.profile.last_error.is_empty(), "Erreur réelle visible sans Options")
	check(app.coach.reserved_height_changed != null and app.coach.mouse_filter == Control.MOUSE_FILTER_IGNORE and app.coach.find_child("GuideError", true, false).is_visible_in_tree(), "Erreur visible sans bloquer l’espace autour du coach")
	await capture("coach-erreur-integre-1280")
	app.coach.disable(); await settle()
	check(app.coach.visible and not app.coach.expanded and not app.coach.speech.speaking, "Désactivation non persistée explique sa portée de session")
	check(error_label.is_visible_in_tree(), "Erreur reste accessible après désactivation")
	await capture("coach-erreur-desactivation-integree-1280")
	check(DirAccess.remove_absolute(filename) == OK, "Obstacle temporaire retiré")
	check(DirAccess.rename_absolute(held, filename) == OK, "Fichier de préférences conservé puis restauré")
	app.coach.open_help(); await settle()
	check(app.coach.profile.last_error.is_empty(), "Reprise d'écriture explicite après restauration du disque")
	app.coach.close(); await settle()
## Coupée en deux le 02/12/2026 (accord de Léo via le directeur) : godot-guide-integration-2 reprend ce préambule.
func tailles_creation() -> Array:
	return [Vector2i(1280,800), Vector2i(1440,900), Vector2i(1920,1080)]
func corps() -> void:
	await command("export")
	var initial: String = app.model.meta.exportText
	var filename: String = str(app.model.meta.dataDir).path_join("donnees.json")
	var initial_hash := FileAccess.get_sha256(filename)
	await market_keyboard()
	await market_coach_click()
	for resolution in [Vector2i(1280,800), Vector2i(1440,900), Vector2i(1920,1080)]:
		root.size = resolution
		DisplayServer.window_set_size(resolution); await settle()
		await ordinary_routes()
		for route in ["Bureau","Effectif","Composition","Préparation","Recrutement","Finances","Club","Calendrier","Classements","Match","Accueil","Création","Packs","Staff","Formation"]:
			app._navigate(route); await settle(); await moteur_libre()
			coach_geometry("navigation ordinaire " + route)
			app.coach.open_help(); await settle()
			check(app.coach.expanded, "Aide ouverte " + route)
			check(app.coach.get_global_rect().end.y <= app.size.y + 1, "Guide dans la fenêtre " + route)
			check(app.coach.get_global_rect().position.x >= 0, "Guide horizontal " + route)
			var scroll: ScrollContainer = app.entry_scroll if route in ["Accueil","Création","Packs"] else app.body_scroll
			check(is_instance_valid(scroll) and scroll.follow_focus, "Corps défilable " + route)
			if is_instance_valid(scroll):
				check(app.root_content.offset_bottom == 0 and app.coach.get_global_rect().size.x <= guide_width_limit
					and app.coach.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Bulle libre sans panneau interceptant la page " + route)
			await capture(route.to_lower() + "-" + str(resolution.x))
			app.coach.close(); await settle()
	await accueil_depuis_identites()
	await profile_error()
	await command("export")
	check(app.model.meta.exportText == initial, "Visites et tailles sans mutation de carrière/RNG exporté")
	check(FileAccess.get_sha256(filename) == initial_hash, "Visites sans écriture du profil sportif")
func run() -> void:
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	var deadline := Time.get_ticks_msec() + 30000
	while app.model.is_empty() and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	var has_coach: bool = app.get_property_list().any(func(p): return p.name == "coach")
	check(has_coach, "Le coach est raccordé dans la vraie application")
	if has_coach:
		check(is_instance_valid(app.coach), "Une instance native de coach")
		var portrait: TextureRect = app.coach.portrait
		var uses_3d := ResourceLoader.exists("res://guide/assets/gabi.glb", "PackedScene")
		guide_width_limit = 700.0 if uses_3d else 500.0
		if uses_3d:
			check(portrait.texture is ViewportTexture and portrait.find_child("AnimationPlayer", true, false) != null,
				"Portrait 3D réellement chargé et animé")
		else:
			check(portrait.texture is AtlasTexture and portrait.texture.atlas != null, "Atlas original réellement chargé")
		app.coach.speech.set_muted(true)
		for resolution in tailles_creation():
			root.size = resolution
			DisplayServer.window_set_size(resolution); await settle()
			app._navigate("Création"); await moteur_libre()
			await command("new_career", {"mode":"world-champ", "club":29, "start":"veille"}, "Bureau")
			await ContextualFlow.settle_club_meetings(app, self, check)
			coach_geometry("création")
		await corps()
	print("RACCORD COACH : %d contrôles ; %d échec(s)" % [checks, failures.size()])
	app.closing = true; app.timer.stop()
	if has_coach and is_instance_valid(app.coach): app.coach.destroy()
	app.bridge.stop()
	deadline = Time.get_ticks_msec() + 3000
	while app.bridge.child_pid > 0 and Time.get_ticks_msec() < deadline: await process_frame
	app.queue_free(); await settle()
	quit(0 if failures.is_empty() else 1)
