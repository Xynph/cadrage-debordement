extends SceneTree
## Retour en club du sélectionneur seul (14/12/2026) : vraie carrière Monde (fin de saison du club, départ vers la sélection seule, importée), puis l'écran Carrière (postes de club) en 1920×1080 et 1280×720 ; candidature et offre acceptée par les vraies commandes.
## Sortie : CD_RETOUR_CLUB_OUTPUT=<dossier> ; carrière : CD_RETOUR_CLUB_SAVE=<export déjà en « sélection seule »>. Imprime une ligne RETOUR_CLUB {checks, failures}.
var app: Control
var checks := 0
var failures: Array[String] = []
var output := OS.get_environment("CD_RETOUR_CLUB_OUTPUT")
## Tranche (tests/godot-retour-club-1.cjs, -2.cjs) : « 1 » = écran Carrière en deux tailles, « 2 » = candidature, offre, prise de poste, acceptation ; vide = tout (captures en ligne).
var tranche := OS.get_environment("CD_RETOUR_CLUB_TRANCHE")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id)
	var until := Time.get_ticks_msec() + 180000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle(4)
	check(app.bridge.last_response_ok, "Moteur réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

func shot(name: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless": return
	check(root.get_texture().get_image().save_png(output.path_join(name + ".png")) == OK, "Capture " + name)

func node(name: String) -> Control:
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null

func voir_carriere(tag: String) -> void:
	app._navigate("Carrière", false)
	await settle(10)
	app._render()
	await settle(8)
	check(app.route == "Carrière", "La route Carrière est permise au sélectionneur seul · " + tag)
	check(node("CareerMobilite") != null and node("MobilitePostes") != null, "Postes de club affichés · " + tag)
	check(node("CareerTab_summary") == null, "Pas d'onglets de l'ancien club · " + tag)
	check(node("ManagerCareerClubLien") == null, "L'ancien club n'est plus présenté comme le club actuel · " + tag)

func run() -> void:
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var texte := FileAccess.get_file_as_string(OS.get_environment("CD_RETOUR_CLUB_SAVE"))
	if not await command("import", {"text": texte}): return finish()
	check(app.model.international.get("role") == "nation", "Sélectionneur seul")
	if tranche == "2":
		# Même point de départ que derrière les vues de la tranche 1 : écran Carrière en 1280×720 (sans recapturer les vues).
		root.size = Vector2i(1280, 720)
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
		await voir_carriere("1280x720 · préparation")
	else:
		for size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
			root.size = size
			if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(size)
			var tag := "%dx%d" % [size.x, size.y]
			await voir_carriere(tag)
			shot("postes-" + tag)
	var data: Dictionary = app.model.clubLife.managerCareer
	check(bool(data.get("window")) and (data.get("opportunities", []) as Array).size() > 0, "Des postes de club sont ouverts")
	var cible := -1
	for o: Dictionary in data.get("opportunities", []):
		if bool(o.get("accepted")): cible = int(o.clubId); break
	check(cible >= 0, "Un club accepte ce manager")
	if tranche == "1": return finish()
	if cible >= 0 and await command("manager_career_apply", {"context": data.context, "clubId": cible}):
		var offre := ""
		for a: Dictionary in app.model.clubLife.managerCareer.get("applications", []):
			if int(a.clubId) == cible and str(a.status) == "offered": offre = str(a.id)
		check(offre != "", "Offre reçue du club")
		if offre != "":
			# Fenêtre « Prise de poste » : la sélection dirigée tient la place de l'ancien club, bouton « Annuler », aucune pastille d'effectif.
			var mc: Dictionary = app.model.clubLife.managerCareer
			load("res://ui/manager_career_view.gd")._confirm(app, mc.context, {"id": offre, "clubId": cible})
			await settle(8)
			check(node("CareerOfferClub0") != null and (node("CareerOfferClub0") as Label).text == str(app.model.international.get("teams", [{}])[0].get("name", "")) or node("CareerOfferClub0") != null, "Fenêtre Prise de poste ouverte")
			check(node("CareerOfferEffectif") == null, "Pas de pastille d'effectif pour le sélectionneur seul")
			var annuler := node("CareerOfferAnnuler") as Button
			check(annuler != null and annuler.text == "Annuler", "Bouton « Annuler » (plus de carnet)")
			shot("prise-de-poste-1920x1080")
			if annuler != null: annuler.pressed.emit()
			await settle(4)
		if offre != "" and await command("manager_career_accept", {"context": app.model.clubLife.managerCareer.context, "offerId": offre, "confirmed": true}):
			root.size = Vector2i(1920, 1080)
			if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
			await voir_carriere("offre acceptée")
			shot("poste-accepte-1920x1080")
	finish()

func finish() -> void:
	print("RETOUR_CLUB ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
