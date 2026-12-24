extends SceneTree
## Menu pause « Carte de pause » dans la vraie application (carrière Monde) : contenu, clavier gardé dans la fenêtre,
## Ctrl S, Échap et retour du focus, double clic, redimensionnement, nom très long, match (aucune sauvegarde ni
## carnet), sélectionneur, et chaque action. Captures si CD_MENU_PAUSE_CAPTURES et un rendu réel.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")
func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 10) -> void:
	for frame in frames: await process_frame
func wait_engine() -> void:
	var deadline := Time.get_ticks_msec() + 90000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle()
func menu() -> AcceptDialog:
	var node := app.get_node_or_null("ImmersivePauseMenu") as AcceptDialog
	return node if node != null and node.visible and not node.is_queued_for_deletion() else null
func part(name: String) -> Control:
	var d := menu()
	return d.find_child(name, true, false) as Control if d != null else null
func key(code: Key, ctrl := false, alt := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.ctrl_pressed = ctrl
		event.alt_pressed = alt
		event.pressed = down
		root.push_input(event)
		await process_frame
	await settle(4)
func click(at: Vector2, twice := false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move)
	for i in (2 if twice else 1):
		for down in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = at
			event.global_position = at
			event.pressed = down
			event.double_click = i == 1 and down
			root.push_input(event)
			await process_frame
		await settle(2)
	await settle()
func center(control: Control) -> Vector2:
	var at := control.get_global_rect().get_center()
	var window := control.get_window()
	return at + Vector2(window.position) if window != root else at
func capture(name: String) -> void:
	var folder := OS.get_environment("CD_MENU_PAUSE_CAPTURES")
	if folder.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
func size_to(dimensions: Vector2i) -> void:
	root.size = dimensions
	await settle(24)
func fits(label: String) -> void:
	var d := menu()
	if d == null:
		check(false, label + " : menu ouvert")
		return
	var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	check(screen.encloses(Rect2(Vector2(d.position), Vector2(d.size))), label + " : menu dans l'écran %s %s" % [d.position, d.size])
	var inside := Rect2(Vector2.ZERO, Vector2(d.size)).grow(1.5)
	for control: Control in d.find_children("*", "Control", true, false):
		if control.is_visible_in_tree() and (control is Button or control is Label) and control.name != "PauseError":
			check(inside.encloses(control.get_global_rect()), label + " : %s dans la carte %s" % [control.name, control.get_global_rect()])

func close_gabi() -> void:
	var coach: Variant = app.get("coach")
	if not is_instance_valid(coach): return
	coach.speech.set_muted(true)
	if coach.has_method("fermer_bulle"): coach.fermer_bulle()
	if coach.get("expanded") == true and coach.has_method("close"): coach.close()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode":"world-champ", "club":102, "start":"premiers-clubs"})
	await wait_engine()
	check(app._has_career(), "Carrière Monde créée")
	if not app._has_career():
		await finish()
		return
	await Flow.settle_club_meetings(app, self, check)
	app._clear_dialogs()
	close_gabi()
	app._navigate("Bureau")
	await settle()
	await opening()
	await resizing()
	await in_match()
	await national()
	await actions()
	await finish()

func opening() -> void:
	var origin := app.find_child("ImmersiveMenu", true, false) as Button
	check(origin != null, "Bouton Menu de la barre")
	if origin == null: return
	origin.grab_focus()
	var route := str(app.route)
	var today := str(app.model.get("meta", {}).get("calendarToday", ""))
	await key(KEY_ESCAPE)
	var d := menu()
	check(d != null, "Échap ouvre le menu")
	if d == null: return
	check(d.title == "Ta carrière" and app.get_node_or_null("ImmersivePauseVeil") != null, "Fenêtre « Ta carrière » sur un voile")
	check(d.size == Vector2i(980, 470), "Carte de 980 × 470 à 1920 : " + str(d.size))
	var captions := {"PauseResume":"Retour au jeu", "PauseSave":"Sauvegarder", "PauseSaveAs":"Sauvegarder sous", "PauseCareers":"Mes carrières", "ProfileSafetyOpen":"Copies de sécurité", "PauseExport":"Exporter", "PauseImport":"Importer", "PauseSettings":"Paramètres", "PauseHome":"Accueil", "PauseQuit":"Quitter"}
	for id: String in captions:
		var button := part(id) as Button
		check(button != null and button.text == captions[id] and button.is_visible_in_tree(), "Ligne " + captions[id])
	check(d.gui_get_focus_owner() == d.get_ok_button(), "Focus sur « Retour au jeu »")
	check(part("PauseTile_Season") != null and part("PauseTile_Objective") != null, "Tuiles saison et objectif")
	check(part("PauseClubName") != null and (part("PauseClubName") as Label).text == str(app.G.club_name(app.model.club)).to_upper(), "Nom du club")
	var badge := part("ProfileSafetyOpen").get_node_or_null("PauseBadge")
	check(badge != null and (badge.get_child(0) as Label).text.contains("/ 8"), "Quota des copies en pastille")
	var paths := d.find_children("*", "Label", true, false).filter(func(l: Label): return l.text.contains(":/") or l.text.contains("\\"))
	check(paths.is_empty(), "Aucun chemin de dossier")
	fits("1920")
	await capture("menu-pause-1920")
	# Clavier gardé dans la fenêtre ; rien n'agit dessous.
	var stayed := true
	for code: Key in [KEY_TAB, KEY_TAB, KEY_TAB, KEY_TAB, KEY_TAB, KEY_TAB, KEY_TAB, KEY_TAB, KEY_TAB, KEY_TAB, KEY_TAB, KEY_TAB, KEY_DOWN, KEY_DOWN, KEY_DOWN, KEY_DOWN, KEY_DOWN, KEY_DOWN, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_UP]:
		await key(code)
		var owner := d.gui_get_focus_owner()
		stayed = stayed and menu() == d and owner != null and d.is_ancestor_of(owner)
	check(stayed, "Tab et flèches restent dans le menu")
	await key(KEY_J, true)
	await key(KEY_K, true)
	await key(KEY_LEFT, false, true)
	await key(KEY_RIGHT, false, true)
	check(menu() == d and app.route == route and not app.waiting and str(app.model.meta.get("calendarToday", "")) == today, "Ctrl+J, Ctrl+K et Alt+flèches sans effet dessous")
	d.get_ok_button().grab_focus()
	await key(KEY_SPACE)
	await wait_engine()
	check(menu() == null and app.route == route and str(app.model.meta.get("calendarToday", "")) == today, "Espace ferme sur « Retour au jeu » sans continuer")
	# Ctrl S : sauvegarde sans fermer.
	await key(KEY_ESCAPE)
	d = menu()
	await key(KEY_S, true)
	check(app.last_command == "save" and menu() == d, "Ctrl S sauvegarde, le menu reste")
	await wait_engine()
	# La carte relit l’état de la sauvegarde toutes les 150 ms.
	await create_timer(.4).timeout
	check(menu() == d and part("PauseSaveLine") != null and (part("PauseSaveLine") as Label).text.begins_with("Sauvegardé "), "Ligne de sauvegarde à jour")
	await capture("menu-pause-1920-sauvegarde")
	await key(KEY_ESCAPE)
	await settle()
	check(menu() == null and app.get_node_or_null("ImmersivePauseVeil") == null and app.route == route, "Échap ferme, voile levé, même écran")
	origin = app.find_child("ImmersiveMenu", true, false) as Button
	origin.grab_focus()
	app.pause_menu()
	await settle()
	await key(KEY_ESCAPE)
	await settle()
	check(root.gui_get_focus_owner() == app.find_child("ImmersiveMenu", true, false), "Focus rendu à la commande d'origine")
	# Double clic sur « Menu » : un seul menu, Échap le ferme encore.
	await click(center(app.find_child("ImmersiveMenu", true, false) as Control), true)
	check(menu() != null, "Double clic : menu ouvert")
	await key(KEY_ESCAPE)
	await settle()
	check(menu() == null, "Double clic : Échap ferme")
	# Carnet.
	app.pause_menu()
	await settle()
	var link := part("PauseNotebook") as Button
	check(link != null, "Lien « Mon carnet »")
	if link != null:
		link.pressed.emit()
		await settle()
		check(app.get_node_or_null("CoachNotebook") != null and menu() == null, "« Mon carnet » ouvre le carnet")
	app._clear_dialogs()
	await settle()

func resizing() -> void:
	app.pause_menu()
	await settle()
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await size_to(dimensions)
		fits(str(dimensions))
		var expected := Vector2i(1307, 627) if dimensions.x == 2560 else Vector2i(980, 470)
		check(menu() != null and menu().size == expected, "Taille à %s : %s" % [dimensions, menu().size if menu() != null else Vector2i.ZERO])
		check(menu() != null and menu().gui_get_focus_owner() == menu().get_ok_button(), "Focus gardé après redimensionnement " + str(dimensions))
	app._clear_dialogs()
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		await size_to(dimensions)
		app._navigate("Bureau")
		app.pause_menu()
		await settle()
		fits("ouvert à " + str(dimensions))
		await capture("menu-pause-%d" % dimensions.x)
		app._clear_dialogs()
	await size_to(Vector2i(1920, 1080))
	var honest: Dictionary = app.model
	var long: Dictionary = app.model.duplicate(true)
	var club: Dictionary = long.club
	var name := "Association Sportive Interprofessionnelle de la Vallée Supérieure Anticonstitutionnellementissime XV"
	club["name"] = name
	if club.get("presentation") is Dictionary: club.presentation["name"] = name
	for league: Dictionary in long.get("leagues", []):
		if league.get("id") == long.meta.get("leagueId"): league["name"] = "Championnat interrégional de la grande division d'accession occidentale"
	club["rank"] = 14
	club["standingsOpen"] = true
	app.model = long
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await size_to(dimensions)
		app.pause_menu()
		await settle()
		fits("nom très long " + str(dimensions))
		check(part("PauseClubName") != null and (part("PauseClubName") as Label).tooltip_text == name, "Nom entier en infobulle")
		var rank := part("PauseTile_Rank")
		check(rank != null and (rank.get_node("PauseTileValue") as Label).text == "14e", "Tuile du classement quand il est connu")
		await capture("menu-pause-nom-long-%d" % dimensions.x)
		app._clear_dialogs()
		await settle()
	app.model = honest

## Seul le modèle présenté est posé à la main (comme godot-quitter-pendant-match.gd) ; fermeture neutralisée.
func in_match() -> void:
	var honest: Dictionary = app.model
	var value: Dictionary = app.model.duplicate(true)
	value.meta["calendarCadence"] = {"day":0, "matchReady":false, "canAdvance":false}
	value["live"] = {"minute":18, "paused":true, "finished":false, "score":[3, 7]}
	app.model = value
	app.closing = true
	app.last_command = ""
	app.pause_menu()
	await settle()
	var save := part("PauseSave") as Button
	check(save != null and save.disabled, "En match : « Sauvegarder » inactif")
	check(part("PauseNotebook") == null, "En match : pas de carnet")
	check(part("PauseMatchPill") != null, "Pastille « Match en pause »")
	await key(KEY_S, true)
	if save != null: save.pressed.emit()
	await settle()
	check(app.last_command == "" and not app.waiting, "En match : ni Ctrl S ni clic n'envoient de commande")
	await capture("menu-pause-1920-match")
	var quit_button := part("PauseQuit") as Button
	if quit_button != null: await click(center(quit_button), true)
	var confirm: ConfirmationDialog = null
	for child in app.get_children():
		if child is ConfirmationDialog and child.title == "Quitter pendant le match" and not child.is_queued_for_deletion(): confirm = child
	check(confirm != null and confirm.visible, "Double clic sur « Quitter » en match : confirmation")
	await key(KEY_ESCAPE)
	await settle()
	check(confirm == null or not is_instance_valid(confirm) or confirm.is_queued_for_deletion() or not confirm.visible, "Échap ferme la confirmation après un double clic")
	check(menu() == null, "Aucun menu rouvert à sa place")
	app._clear_dialogs()
	app.closing = false
	app.model = honest
	await settle()

func national() -> void:
	var honest: Dictionary = app.model
	var value: Dictionary = app.model.duplicate(true)
	var international: Dictionary = value.get("international", {})
	international["role"] = "nation"
	value["international"] = international
	app.model = value
	app.pause_menu()
	await settle()
	check(part("PauseLeague") != null and (part("PauseLeague") as Label).text == "Sélection nationale", "Sélectionneur : carte de la sélection")
	check(part("PauseTile_Rank") == null and part("PauseTile_Objective") == null and part("PauseNotebook") == null, "Sélectionneur : aucune donnée de club")
	check(part("PauseSave") != null and not (part("PauseSave") as Button).disabled, "Sélectionneur : sauvegarde possible")
	fits("sélectionneur")
	await capture("menu-pause-1920-selectionneur")
	app._clear_dialogs()
	app.model = honest
	await settle()

func press_action(id: String) -> void:
	app._clear_dialogs()
	app._navigate("Bureau")
	await wait_engine()
	app.pause_menu()
	await settle()
	var button := part(id) as Button
	check(button != null and not button.disabled, "Action disponible : " + id)
	if button != null: await click(center(button))
	await wait_engine()
	check(menu() == null and app.get_node_or_null("ImmersivePauseVeil") == null, id + " : menu fermé, voile levé")

func actions() -> void:
	await press_action("PauseCareers")
	var careers := app.get_node_or_null("CareerSlots")
	check(careers != null, "Mes carrières")
	# Écran plein cadre : refermé à la main avant de rouvrir le menu.
	if careers != null:
		app.remove_child(careers)
		careers.queue_free()
	app._clear_dialogs()
	app.pause_menu()
	await settle()
	check(part("PauseCareers").get_node_or_null("PauseBadge") != null, "Nombre de carrières une fois connu")
	await press_action("ProfileSafetyOpen")
	check(app.get_node_or_null("ProfileSafety") != null, "Copies de sécurité")
	await press_action("PauseExport")
	check(app.file_dialog.visible and not app.import_mode, "Exporter")
	app.file_dialog.hide()
	await press_action("PauseImport")
	check(app.file_dialog.visible and app.import_mode, "Importer")
	app.file_dialog.hide()
	await press_action("PauseSettings")
	check(app.route == "Réglages", "Paramètres")
	await press_action("PauseHome")
	check(app.route == "Accueil", "Accueil")

func finish() -> void:
	var file := FileAccess.open(OS.get_environment("CD_MENU_PAUSE_OUTPUT").path_join("report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks, "failures":failures}))
	file.close()
	print("menu pause godot : %d contrôles, %d échecs" % [checks, failures.size()])
	await app._close(0 if failures.is_empty() else 1)
