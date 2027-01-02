extends SceneTree
var app: Control
var sortie := OS.get_environment("CD_ARRIVEE_OUTPUT")
var moments := OS.get_environment("CD_ARRIVEE_MOMENTS")
func _initialize() -> void: call_deferred("run")
func settle(n := 10) -> void:
	for i in n: await process_frame
func attendre() -> void:
	var fin := Time.get_ticks_msec() + 300000
	var calme := 0
	while calme < 6 and Time.get_ticks_msec() < fin:
		calme = 0 if app.waiting or not app.queued_action.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	await settle(6)
func degager() -> void:
	app._clear_dialogs()
	if is_instance_valid(app.coach):
		app.coach.close()
		app.coach.visible = false
func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control
func photo(nom: String) -> void:
	await settle(30)
	degager()
	for n: Node in root.find_children("*", "", true, false):
		var sc: Variant = n.get_script()
		if sc is Script and (sc.resource_path.ends_with("dilemme_fenetre.gd") or sc.resource_path.ends_with("imprevu_fenetre.gd")) and "visible" in n: n.visible = false
	await settle(14)
	await create_timer(1.5).timeout
	for passe in 2: RenderingServer.force_draw(false)
	var f := "%s-%s.png" % [nom, OS.get_environment("CD_VISAGES_JEUNES")]
	root.get_texture().get_image().save_png(sortie.path_join(f))
	print("VJ capture ", f)
	if nom.begins_with("centre"):
		var z := root.get_texture().get_image().get_region(Rect2i(262, 282, 460, 445))
		z.resize(1150, 1112, Image.INTERPOLATE_LANCZOS)
		z.save_png(sortie.path_join("zoom-" + f))
func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await settle(60)
	await attendre()
	for cas: String in ["a", "b"]:
		app._command("import", {"text": FileAccess.get_file_as_string(moments.path_join(cas + ".json"))})
		await attendre()
		print("VJ charge ", cas, " ", app.bridge.last_response_ok, " ", app.last_error)
		for m: Dictionary in app.model.clubLife.clubMail.mails:
			if str(m.type) != "arrivee_centre": continue
			degager()
			app._reset_reception(str(m.id))
			app._navigate("Réception", false)
			await settle(10)
			app._render()
			await photo("lettre-" + cas)
		app._navigate("Formation", false)
		await attendre()
		await photo("centre-" + cas)
		for n: Node in app.root_content.find_children("*", "BaseButton", true, false):
			if (n as Control).is_visible_in_tree() and str(n.get("text")).begins_with("U18"):
				print("VJ clic ", n.name)
				(n as BaseButton).pressed.emit()
				break
		await attendre()
		await photo("centre-u18-" + cas)
		var onglets := []
		for n: Node in app.root_content.find_children("*", "BaseButton", true, false):
			if (n as Control).is_visible_in_tree(): onglets.append(str(n.name))
		print("VJ boutons ", cas, " ", onglets.slice(0, 60))
	print("VJ FIN")
	app.closing = true
	app.bridge.stop()
	quit(0)
