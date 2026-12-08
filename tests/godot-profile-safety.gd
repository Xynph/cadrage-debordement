extends SceneTree
const Rooms = preload("res://qa_runner.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const LONG_NAME := "Association Sportive Olympique Intercommunale des Hauts Plateaux de la Vallée Supérieure XV"
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")
func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)
func settle() -> void:
	for frame in 8: await process_frame
func key(code: Key, ctrl: bool = false, alt: bool = false, shift: bool = false) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.ctrl_pressed = ctrl
		event.alt_pressed = alt
		event.shift_pressed = shift
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	for frame in 3: await process_frame
func wait_engine() -> void:
	var deadline := Time.get_ticks_msec() + 60000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle()
func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	await wait_engine()
	check(not app.waiting and app.bridge.last_response_ok, "Commande moteur : " + id + " " + str(app.last_error))
func capture(id: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await settle()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png(OS.get_environment("CD_SAFETY_OUTPUT").path_join("%s-%d.png" % [id, root.size.x])) == OK, "Capture : " + id)
func resize(value: Vector2i) -> void:
	root.size = value
	DisplayServer.window_set_size(value)
	await settle()
func node(view: Node, id: String) -> Control:
	return view.find_child(id, true, false) as Control
## Double clic réel de la souris au centre d'un contrôle de la fenêtre.
func double_click(view: Window, control: Control) -> void:
	var point := control.get_global_rect().get_center() + Vector2(view.position)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	await process_frame
	for index in 2:
		for down: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = point
			event.global_position = point
			event.button_index = MOUSE_BUTTON_LEFT
			event.double_click = down and index == 1
			event.pressed = down
			root.push_input(event, true)
			await process_frame
	await settle()
## Aucun texte sous le corps de la maquette (12 px, 16 à 2560).
func readable(view: Window) -> bool:
	var floor_size := 16 if root.size.x >= 2560 else 12
	for label: Label in view.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and not label.text.is_empty() and label.get_theme_font_size("font_size") < floor_size: return false
	return true
func megabytes(value: float) -> float:
	return value * 1048576.0
## Le contenu couvre toute la fenêtre (une reconstruction ne le réduit pas à sa taille minimale).
func filled(view: Window) -> bool:
	var surface := node(view, "ProfileSafetySurface")
	return surface != null and surface.position.length() < 1.5 and (surface.size - Vector2(view.size)).length() < 1.5
func inside(view: Window, control: Control) -> bool:
	return control != null and Rect2(Vector2.ZERO, Vector2(view.size)).grow(1.5).encloses(control.get_global_rect())

func run() -> void:
	await resize(Vector2i(1920, 1080))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await command("new_career", {"mode":"world-champ", "club":29})
	await command("new_career", {"mode":"world-champ", "club":102})
	if not await Rooms.settle_club_meetings(app, self, check): await app._close(1); return
	check(app.model.meta.profileSafety.entries.size() == 1, "Copie durable créée par le moteur")
	var file: String = str(app.model.meta.dataDir).path_join("donnees.json")
	var before := FileAccess.get_sha256(file)
	app.pause_menu()
	await settle()
	var entry := app.find_child("ProfileSafetyOpen", true, false) as Button
	check(entry != null and entry.is_visible_in_tree(), "Copies accessibles depuis le vrai menu Carrière")
	if entry == null:
		await app._close(1)
		return
	entry.grab_focus()
	await key(KEY_ENTER)
	await wait_engine()
	var view := app.get_node_or_null("ProfileSafety") as AcceptDialog
	check(view != null, "Entrée sur le menu ouvre la gestion des copies")
	if view == null:
		await app._close(1)
		return
	check(view.visible and view.title.contains("Copies de sécurité"), "Fenêtre rendue et titrée")
	check(view.size == Vector2i(1340, 760), "Taille de la maquette à 1080p : " + str(view.size))
	var id: String = app.model.meta.profileSafety.entries[0].id
	check(node(view, "ProfileSafetyQuota").text == "1 / 8", "Quota visible")
	check(node(view, "ProfileSafetyBytes").text.ends_with("/ 512 Mio"), "Place disque visible")
	check(node(view, "ProfileSafetySlot_" + id) != null, "Une place occupée")
	for free in range(2, 9): check(node(view, "ProfileSafetyFree_%d" % free) != null, "Place libre %d" % free)
	for row: String in ["club", "season", "round", "date", "size", "match"]:
		check(node(view, "ProfileSafetyRow_" + row) != null, "Comparaison : ligne " + row)
	var restore := node(view, "ProfileSafetyRestore_" + id) as Button
	check(restore != null and not restore.disabled and restore.text.begins_with("Reprendre "), "Reprise nommée sur la bonne copie")
	check(node(view, "ProfileSafetyExport") != null and node(view, "ProfileSafetyImport") != null, "Exporter et importer présents")
	var measured: float = view._next_bytes
	check(measured > megabytes(1), "Le moteur a pesé la carrière ouverte : " + str(measured))
	check(node(view, "ProfileSafetyKept") != null and readable(view), "Carrière en cours annoncée à l'abri, textes lisibles")
	await capture("reel")
	check(filled(view), "Le contenu couvre la fenêtre")

	# Fenêtre ouverte : le clavier reste dedans, rien n'agit dessous.
	var sent: int = app.bridge._next_id
	var route: String = app.route
	var outside := root.gui_get_focus_owner()
	for index in 24:
		await key(KEY_TAB, false, false, index > 16)
		var owner := view.gui_get_focus_owner()
		check(owner != null and view.is_ancestor_of(owner), "Tab reste dans la fenêtre (%d)" % index)
	for code: Key in [KEY_DOWN, KEY_DOWN, KEY_RIGHT, KEY_UP, KEY_LEFT]:
		await key(code)
		var owner := view.gui_get_focus_owner()
		check(owner != null and view.is_ancestor_of(owner), "Les flèches restent dans la fenêtre")
	await key(KEY_J, true)
	await key(KEY_K, true)
	await key(KEY_LEFT, false, true)
	await key(KEY_RIGHT, false, true)
	await settle()
	check(app.bridge._next_id == sent and not app.waiting, "Ctrl+J n'avance pas le temps sous la fenêtre")
	check(app.route == route and is_instance_valid(view) and view.visible, "Alt+flèches ne changent pas l'écran dessous")
	var palette := app.find_child("NavigationPalette", true, false) as Window
	check((palette == null or not palette.visible) and root.gui_get_focus_owner() == outside, "Ctrl+K n'ouvre rien dessous")

	restore = node(view, "ProfileSafetyRestore_" + id) as Button
	restore.grab_focus()
	await key(KEY_ENTER)
	await settle()
	var confirmation := view.find_child("ProfileSafetyConfirm", true, false) as ConfirmationDialog
	check(confirmation != null and confirmation.visible and confirmation.dialog_text.contains("conservée"), "Confirmation explicite et conséquence annoncée")
	if confirmation == null:
		await app._close(1)
		return
	check(confirmation.get_cancel_button().has_focus(), "Annuler reçoit le focus de sécurité")
	check(confirmation.size.x >= 1000 and confirmation.get_label().get_theme_font_size("font_size") >= 22, "Confirmation ample et lisible : " + str(confirmation.size))
	check(confirmation.get_cancel_button().size.x >= 220 and confirmation.get_cancel_button().size.y >= 60, "Annuler reste ample après habillage")
	check((Vector2(confirmation.position) + Vector2(confirmation.size) / 2.0).distance_to(Vector2(root.size) / 2.0) < 30, "Confirmation centrée")
	await capture("confirmation-reprise")
	await key(KEY_ENTER)
	await settle()
	check(FileAccess.get_sha256(file) == before and app.bridge._next_id == sent, "Annulation sans commande ni écriture")

	# Double clic : Échap ferme encore la confirmation, et elle seule.
	for action: String in ["Restore", "Remove"]:
		await double_click(view, node(view, "ProfileSafety%s_%s" % [action, id]))
		check(view.find_child("ProfileSafetyConfirm", true, false) != null, "Double clic : confirmation ouverte " + action)
		await key(KEY_ESCAPE)
		await settle()
		check(is_instance_valid(view) and view.visible and view.find_child("ProfileSafetyConfirm", true, false) == null, "Double clic puis Échap ferme la confirmation " + action)
		if not is_instance_valid(view) or view.find_child("ProfileSafetyConfirm", true, false) != null: break
	check(app.bridge._next_id == sent, "Le double clic n'envoie aucune commande")
	if not is_instance_valid(view) or view.find_child("ProfileSafetyConfirm", true, false) != null:
		if is_instance_valid(view): view.queue_free()
		await settle()
		view = load("res://ui/profile_safety_view.gd").open(app)
		await wait_engine()

	# Export : la fenêtre se ferme et le sélecteur de fichiers du jeu s'ouvre.
	(node(view, "ProfileSafetyExport") as Button).pressed.emit()
	await settle()
	check(app.file_dialog.visible and not app.import_mode and app.get_node_or_null("ProfileSafety") == null, "Exporter ouvre le sélecteur de la carrière")
	app.file_dialog.hide()
	view = load("res://ui/profile_safety_view.gd").open(app)
	await wait_engine()
	(node(view, "ProfileSafetyImport") as Button).pressed.emit()
	await settle()
	check(app.file_dialog.visible and app.import_mode, "Importer ouvre le sélecteur de fichiers")
	app.file_dialog.hide()

	view = load("res://ui/profile_safety_view.gd").open(app)
	await wait_engine()
	await key(KEY_ESCAPE)
	await settle()
	check(app.get_node_or_null("ProfileSafety") == null and app.get_node_or_null("ProfileSafetyVoile") == null and app.find_child("ImmersivePauseMenu", false, false) == null, "Échap ferme la fenêtre et rien d’autre")

	view = load("res://ui/profile_safety_view.gd").open(app)
	await wait_engine()
	(node(view, "ProfileSafetyRestore_" + id) as Button).pressed.emit()
	await settle()
	measured = view._next_bytes
	confirmation = view.find_child("ProfileSafetyConfirm", true, false)
	confirmation.confirmed.emit()
	await wait_engine()
	var written: Array = app.model.meta.profileSafety.entries.filter(func(item): return item.reason == "restauration")
	check(written.size() == 1 and absf(float(written[0].bytes) - measured) < measured * .01, "Le poids annoncé est celui de la copie écrite : %s / %s" % [str(measured), str(written[0].bytes if not written.is_empty() else 0)])
	check(app.bridge.last_response_ok and app.model.club.id == 29, "La confirmation reprend réellement la copie")
	check(app.route == "Réception", "Une reprise par copie ouvre la Réception de la carrière restaurée")
	check(app.model.meta.profileSafetyReceipt.command == "restore_checkpoint", "Reçu de restauration exact")
	check(app.get_node_or_null("ProfileSafety") == null and app.get_node_or_null("ProfileSafetyVoile") == null, "Fenêtre et voile retirés après la reprise")
	view = load("res://ui/profile_safety_view.gd").open(app)
	await wait_engine()
	var removed_id: String = app.model.meta.profileSafety.entries[0].id
	before = FileAccess.get_sha256(file)
	(node(view, "ProfileSafetyRemove_" + removed_id) as Button).pressed.emit()
	await settle()
	confirmation = view.find_child("ProfileSafetyConfirm", true, false)
	check(confirmation != null and confirmation.dialog_text.contains("définitive"), "Suppression explicite avec avertissement")
	check(confirmation.get_cancel_button().has_focus(), "Suppression : Annuler reçoit le focus")
	await capture("confirmation-suppression")
	confirmation.confirmed.emit()
	await wait_engine()
	check(app.bridge.last_response_ok and not app.model.meta.profileSafety.entries.any(func(item): return item.id == removed_id), "Seule la copie choisie est supprimée")
	check(FileAccess.get_sha256(file) == before, "Supprimer une copie préserve le profil actuel")
	check(node(view, "ProfileSafetySlot_" + removed_id) == null and node(view, "ProfileSafetyStatus").visible, "La place est rendue et la suppression annoncée")
	(node(view, "ProfileSafetyClose") as Button).pressed.emit()
	await settle()
	check(app.get_node_or_null("ProfileSafety") == null, "La croix ferme la fenêtre")
	await presentation()

	var report := FileAccess.open(OS.get_environment("CD_SAFETY_OUTPUT").path_join("report.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks":checks,"failures":failures,"display":DisplayServer.get_name()}, "  "))
	report.close()
	print("COPIES DE SÉCURITÉ : %d contrôles ; %d échec(s)" % [checks, failures.size()])
	await app._close(0 if failures.is_empty() else 1)

## Présentation seule (aucune commande) : cinq copies, une illisible, un secours d'adaptation, un nom très long.
func presentation() -> void:
	var names: Array[String] = []
	for league: Dictionary in app.model.get("leagues", []):
		for club: Dictionary in league.get("rows", []):
			if names.size() < 5: names.append(str(club.name))
	check(names.size() == 5, "Clubs du monde disponibles pour la présentation")
	var specs := [["adaptation-reprise", 1, 5, "2026-09-26T12:12:00.000Z"], ["nouvelle-carriere", 6, 18, "2026-09-02T19:40:00.000Z"], ["import", 2, 1, "2026-08-18T07:05:00.000Z"], ["restauration", 1, 10, "2026-08-11T21:58:00.000Z"], ["nouvelle-carriere", 4, 23, "2026-07-30T16:20:00.000Z"]]
	var entries: Array = []
	var folder := str(app.model.meta.dataDir).path_join("Copies-securite")
	for index in 5:
		var spec: Array = specs[index]
		var id := "presentation-%d" % index
		entries.append({"id":id, "club":names[index], "reason":spec[0], "season":spec[1], "round":spec[2], "createdAt":spec[3], "bytes":23900000, "available":index != 3, "error":"" if index != 3 else "Descriptif illisible ou incompatible."})
		DirAccess.make_dir_recursive_absolute(folder.path_join(id))
		var profile := FileAccess.open(folder.path_join(id).path_join("profil.json"), FileAccess.WRITE)
		profile.store_buffer(PackedByteArray([0]))
		profile.seek(14900000 + index * 1700000)
		profile.store_8(0)
		profile.close()
	app.model.meta.profileSafety = {"entries":entries, "quotaEntries":4, "quotaBytes":91000000, "maxEntries":8, "maxBytes":536870912, "error":""}
	app.model.meta.checkpointRoom = {"bytes":23900000, "reused":false}
	var commands: int = app.bridge._next_id
	var view: AcceptDialog = load("res://ui/profile_safety_view.gd").open(app)
	await settle()
	var chosen := node(view, "ProfileSafetySlot_presentation-1") as Button
	chosen.grab_focus()
	chosen.pressed.emit()
	await settle()
	var instance := view.get_instance_id()
	for resolution: Vector2i in SIZES:
		await resize(resolution)
		var bounds := Rect2(Vector2(view.position), Vector2(view.size))
		check(view.get_instance_id() == instance and Rect2(Vector2.ZERO, Vector2(resolution)).grow(1.5).encloses(bounds), "Même fenêtre entière après redimensionnement " + str(resolution))
		for control: String in ["ProfileSafetyClose", "ProfileSafetyRestore_presentation-1", "ProfileSafetyDelete_presentation-1", "ProfileSafetyExport", "ProfileSafetyImport", "ProfileSafetyTable", "ProfileSafetyQuota", "ProfileSafetyBytes"]:
			check(inside(view, node(view, control)), "Dans la fenêtre : %s %s" % [control, str(resolution)])
		var surface := node(view, "ProfileSafetyScroll") as ScrollContainer
		check(surface.follow_focus, "La liste suit le clavier")
		check(readable(view), "Textes lisibles " + str(resolution))
		var big := node(view, "ProfileSafetyRestore_presentation-1") as Button
		var wide := resolution.x >= 2560
		check(big.get_theme_font_size("font_size") >= (29 if wide else 22) and big.size.y >= (69 if wide else 52), "Action de reprise ample et lisible " + str(resolution))
		if resolution.x == 1280:
			check(node(view, "ProfileSafetySlot_presentation-0").size.y == 64, "Lignes de 64 px à 1280")
		# Quatre copies comptées et un secours d'adaptation : places 5 à 8 libres.
		var last := node(view, "ProfileSafetyFree_8")
		surface.ensure_control_visible(last)
		await settle()
		check(surface.get_global_rect().grow(1.5).encloses(last.get_global_rect()), "Dernière place atteignable " + str(resolution))
		surface.scroll_vertical = 0
		await capture("copies")
	await resize(Vector2i(1280, 720))
	var damaged := node(view, "ProfileSafetySlot_presentation-3") as Button
	damaged.grab_focus()
	damaged.pressed.emit()
	await settle()
	check(view.size == Vector2i(1240, 700), "Fenêtre pleine après un retour à 1280 : " + str(view.size))
	check(filled(view), "Choisir une autre copie garde le contenu en plein cadre : " + str(node(view, "ProfileSafetySurface").size))
	check((node(view, "ProfileSafetyRestore_presentation-3") as Button).disabled and node(view, "ProfileSafetyError") != null, "Copie illisible : cause visible, reprise impossible")
	check(not (node(view, "ProfileSafetyDelete_presentation-3") as Button).disabled, "Copie illisible supprimable")
	await capture("illisible")
	entries[1].club = LONG_NAME
	view._selected = "presentation-1"
	view._render()
	await settle()
	check(filled(view), "Après reconstruction, le contenu reste en plein cadre")
	check(view.size.x <= root.size.x and view.size.y <= root.size.y, "Un nom très long n'élargit pas la fenêtre")
	for control: String in ["ProfileSafetyClose", "ProfileSafetyRemove_presentation-1", "ProfileSafetyRestore_presentation-1", "ProfileSafetyDelete_presentation-1", "ProfileSafetyExport", "ProfileSafetyImport", "ProfileSafetyTable"]:
		check(inside(view, node(view, control)), "Nom très long : %s reste dans la fenêtre" % control)
	await capture("nom-long")
	# Plus grosses copies permises (profil 64 Mio + export 24 Mio) : la limite de 512 Mio tombe à cinq copies, pas à huit.
	for item: Dictionary in entries: item.bytes = int(megabytes(88))
	entries[1].club = names[1]
	entries[0].reason = "import"
	app.model.meta.profileSafety = {"entries":entries, "quotaEntries":5, "quotaBytes":int(megabytes(440)), "maxEntries":8, "maxBytes":536870912, "error":""}
	app.model.meta.checkpointRoom = {"bytes":megabytes(88), "reused":false}
	view.queue_free()
	await settle()
	view = load("res://ui/profile_safety_view.gd").open(app)
	await settle()
	for free in range(6, 9): check((node(view, "ProfileSafetyFreeState_%d" % free) as Label).text == "Plein", "Place %d non annoncée libre" % free)
	check(node(view, "ProfileSafetyFull") != null and node(view, "ProfileSafetyKept") == null and node(view, "ProfileSafetyRoom") == null, "Aucune place libre annoncée, aucune promesse de copie")
	check((node(view, "ProfileSafetyBytes") as Label).get_theme_color("font_color") == view.Charte.ROUGE, "Jauge Mio en rouge")
	check((node(view, "ProfileSafetyRestore_presentation-0") as Button).disabled, "Reprise grisée tant qu'il faut supprimer une copie")
	check(not (node(view, "ProfileSafetyDelete_presentation-0") as Button).disabled, "Suppression toujours possible")
	await capture("plein")
	entries.resize(3)
	app.model.meta.profileSafety.quotaEntries = 3
	app.model.meta.profileSafety.quotaBytes = int(megabytes(264))
	view._render()
	await settle()
	check((node(view, "ProfileSafetyFreeState_4") as Label).text == "Libre" and (node(view, "ProfileSafetyFreeState_5") as Label).text == "Libre" and (node(view, "ProfileSafetyFreeState_6") as Label).text == "Plein", "Trois copies de 88 Mio : deux places utilisables")
	check(not (node(view, "ProfileSafetyRestore_presentation-0") as Button).disabled and node(view, "ProfileSafetyRoom") != null, "Reprise rendue après suppression")
	app.model.meta.erase("checkpointRoom")
	app.model.meta.profileSafety = {"entries":[], "quotaEntries":0, "quotaBytes":0, "maxEntries":8, "maxBytes":536870912, "error":""}
	view._render()
	await settle()
	check(node(view, "ProfileSafetyEmpty") != null and node(view, "ProfileSafetyFree_1") != null and node(view, "ProfileSafetyFree_8") != null, "Sans copie : huit places libres")
	await capture("vide")
	check(app.bridge._next_id == commands, "La présentation n'envoie aucune commande")
	view.queue_free()
	await settle()
