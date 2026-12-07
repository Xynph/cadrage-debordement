extends SceneTree
## « Mes carrières » (écran « Reprendre », 07/12/2026) dans la vraie application : deux carrières Monde, bascule,
## suppression confirmée en place ; tout l'écran tient sans défilement en 1280 × 720, 1920 × 1080 et 2560 × 1440.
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
func wait_engine() -> void:
	var deadline := Time.get_ticks_msec() + 120000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle()
func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	await wait_engine()
	check(not app.waiting and app.bridge.last_response_ok, "Commande moteur : " + id + " " + str(app.last_error))
func view() -> Control:
	var vue := app.get_node_or_null("CareerSlots") as Control
	return vue if vue != null and not vue.is_queued_for_deletion() else null
## Chaque commande et chaque texte visibles de l'écran tiennent dans la fenêtre (aucun défilement, rien de coupé).
## CD_SLOTS_CAPTURES=<dossier> (affichage réel) : une capture par taille, reprendre-<largeur>.png.
func layout_fits(size: Vector2i, nom := "reprendre") -> bool:
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(size)
	root.size = size
	app.size = Vector2(size)
	for frame in 8: await process_frame
	var vue := view()
	if vue == null: return false
	var captures := OS.get_environment("CD_SLOTS_CAPTURES")
	if not captures.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(captures.path_join("%s-%d.png" % [nom, size.x]))
	var cadre := Rect2(Vector2.ZERO, Vector2(size)).grow(1.0)
	var ok := true
	for node in vue.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.get_parent() is ScrollContainer: continue
		if (control is Button or control is Label) and not cadre.encloses(control.get_global_rect()):
			printerr("Hors écran %s : %s %s" % [size, control.name, control.get_global_rect()])
			ok = false
	var titre := vue.find_child("CareerSlotsCurrentName", true, false) as Label
	if titre != null and titre.get_minimum_size().x > titre.size.x + 1.0: ok = false
	return ok
func press(name: String) -> bool:
	var button := app.find_child(name, true, false) as Button
	if button == null or button.disabled or not button.is_visible_in_tree(): return false
	button.pressed.emit()
	return true
func club_name() -> String:
	return str(app.model.get("club", {}).get("name", ""))
func finish() -> void:
	var output := OS.get_environment("CD_SLOTS_OUTPUT")
	var file := FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks, "failures":failures}))
	file.close()
	print("career-slots godot : %d contrôles, %d échecs" % [checks, failures.size()])
	await app._close(0 if failures.is_empty() else 1)

func run() -> void:
	root.size = Vector2i(2560, 1440)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await command("new_career", {"mode":"world-champ", "club":0})
	var first := club_name()
	check(not first.is_empty(), "Première carrière créée")
	# Accueil : « Mes carrières » à côté de « Nouvelle carrière ».
	app._navigate("Accueil")
	await settle()
	check(app.find_child("EntryCareerSlots", true, false) != null, "Accueil : bouton Mes carrières")
	# Menu de la carrière : « Mes carrières ».
	app.pause_menu()
	await settle()
	var menu := app.get_node_or_null("ImmersivePauseMenu") as AcceptDialog
	var listed := false
	if menu != null:
		for button in menu.find_children("*", "Button", true, false): listed = listed or (button as Button).text == "Mes carrières"
		menu.queue_free()
	check(listed, "Menu de la carrière : Mes carrières")
	app.open_career_slots()
	await wait_engine()
	var dialog := view()
	check(dialog != null and dialog.is_visible_in_tree(), "Mes carrières s’ouvre")
	if dialog == null:
		await finish()
		return
	check(dialog.get_global_rect().size.is_equal_approx(Vector2(root.size)), "Écran Reprendre en plein écran")
	check(app.bridge.career_slots.get("active", {}).get("club", "") == first, "Carrière en cours listée")
	var nom_affiche := dialog.find_child("CareerSlotsCurrentName", true, false) as Label
	check(nom_affiche != null and nom_affiche.text == first.to_upper(), "Carrière en cours en grand")
	check(dialog.find_child("CareerSlotsResume", true, false) != null and dialog.find_child("CareerSlotsFigures", true, false) != null, "Reprendre et les quatre repères")
	check(dialog.find_children("CareerSlotsPlaceholder*", "", true, false).size() == 2, "Une seule carrière : deux silhouettes à droite")
	check(await layout_fits(Vector2i(1920, 1080), "reprendre-une"), "Une seule carrière : écran sans défilement en 1920x1080")
	# Reprendre referme l'écran sur la carrière en cours, sans commande.
	check(press("CareerSlotsResume"), "Bouton Reprendre actif")
	await settle()
	check(view() == null and club_name() == first, "Reprendre : retour à la carrière en cours")
	app.open_career_slots()
	await wait_engine()
	# Nouvelle carrière : la première est rangée, pas remplacée.
	check(press("CareerSlotsNew"), "Bouton Nouvelle carrière actif")
	await wait_engine()
	check(view() == null or view().is_queued_for_deletion(), "Dialogue fermé après la nouvelle carrière")
	check(not app._has_career() and app.route == "Création", "Choix du club ouvert, aucune carrière en cours")
	check(app.bridge.career_slots.get("saved", []).size() == 1, "Première carrière rangée")
	await command("new_career", {"mode":"world-champ", "club":1})
	var second := club_name()
	check(not second.is_empty() and second != first, "Seconde carrière créée")
	app.open_career_slots()
	await wait_engine()
	var saved: Array = app.bridge.career_slots.get("saved", [])
	check(saved.size() == 1 and str(saved[0].get("club", "")) == first, "Première carrière proposée à l’ouverture")
	if saved.is_empty():
		await finish()
		return
	var first_id := str(saved[0].id)
	check(saved[0].get("apercu") is Dictionary and saved[0].apercu.get("club", {}).get("name", "") == first, "Carrière rangée avec son aperçu (blason, division)")
	for taille in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		check(await layout_fits(taille), "Écran Reprendre sans défilement ni texte coupé en %dx%d" % [taille.x, taille.y])
	# Échap referme l'écran.
	var echap := InputEventAction.new()
	echap.action = "ui_cancel"
	echap.pressed = true
	Input.parse_input_event(echap)
	await settle()
	check(view() == null, "Échap : retour")
	app.open_career_slots()
	await wait_engine()
	check(press("CareerSlotsOpen_" + first_id), "Bouton Ouvrir actif")
	await wait_engine()
	check(club_name() == first, "Première carrière rouverte")
	app.open_career_slots()
	await wait_engine()
	saved = app.bridge.career_slots.get("saved", [])
	check(saved.size() == 1 and str(saved[0].get("club", "")) == second, "Seconde carrière rangée à son tour")
	if saved.is_empty():
		await finish()
		return
	check(press("CareerSlotsRemove_" + str(saved[0].id)), "Bouton Supprimer actif")
	await settle()
	var confirm := view().find_child("CareerSlotsConfirm", true, false) as Control if view() != null else null
	check(confirm != null and confirm.is_visible_in_tree(), "Suppression : confirmation demandée")
	check(app.bridge.career_slots.get("saved", []).size() == 1, "Rien supprimé avant confirmation")
	if confirm != null:
		check(press("CareerSlotsConfirmOk"), "Confirmation : Supprimer")
		await wait_engine()
	check(app.bridge.career_slots.get("saved", []).is_empty(), "Carrière supprimée après confirmation")
	check(club_name() == first, "Carrière en cours intacte")
	await finish()
