extends SceneTree
## Courrier replié (19/12/2026) : les courriers « à savoir » derrière une seule ligne, carrière Monde world-champ.
## Contrôle : une seule ligne, rien de supprimé ni marqué lu, décisions en vue. Capture facultative des trois mises en
## page (CD_COURRIER_CAPTURE = dossier, avec --windowed). Imprime une ligne REPLIE {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	for frame in frames: await process_frame

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id + " · " + app.last_error + " · " + str(app.model.get("meta", {}).get("calendarToday", "")))
	await wait_engine()
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

func reception() -> Variant: return app.Immersive.Reception

func run() -> void:
	var taille := OS.get_environment("CD_COURRIER_TAILLE")
	var parts := (taille if not taille.is_empty() else "2560x1440").split("x")
	root.size = Vector2i(int(parts[0]), int(parts[1]))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	var jours := int(OS.get_environment("CD_COURRIER_JOURS")) if not OS.get_environment("CD_COURRIER_JOURS").is_empty() else 12
	for day in jours:
		if app.model.get("meta", {}).get("calendarCadence", {}).get("matchReady", false):
			if not await Flow.play_to_result(app, self, check): break
		else:
			await Flow.settle_mandatory_actions(app, self, check)
			await command("advance_day", {"fromDate": app.model.meta.calendarToday})
		await Flow.settle_club_meetings(app, self, check)
	app._reset_reception()
	app._navigate("Réception", false)
	await settle()
	await replis()
	finish()

func messages() -> Array: return reception()._messages(app)

func lignes() -> Array:
	return app.root_content.find_children("*", "Button", true, false).filter(func(node: Button): return node.has_meta("message_id") and node.is_visible_in_tree())

func piles() -> Array:
	return app.root_content.find_children("InboxInfosPile*", "Button", true, false).filter(func(node: Button): return node.is_visible_in_tree() and node.has_meta("pile_cle"))

func replis() -> void:
	var Reading: Script = load("res://ui/immersive08/reception_reading.gd")
	var tous := messages()
	var savoir := tous.filter(func(message: Dictionary): return Reading.status(message, app.model).key == "info")
	var decisions := tous.filter(func(message: Dictionary): return Reading.status(message, app.model).key != "info")
	print("COURRIER total=", tous.size(), " savoir=", savoir.size(), " decisions=", decisions.size())
	check(savoir.size() >= 3, "Assez de courrier à savoir pour replier (%d)" % savoir.size())
	var lus_avant: Variant = reception()._state(app).marks.duplicate(true)
	for variante: String in ["A", "B", "C"]:
		OS.set_environment("CD_COURRIER_REPLIE", variante)
		var state: Dictionary = reception()._state(app)
		state.infos_ouvertes = {}
		state.selected = ""
		app._render()
		await settle(10)
		var repliee := piles()
		check(repliee.size() >= 1, variante + " : une ligne d'informations")
		if variante != "B": check(repliee.size() == 1, variante + " : une seule ligne (%d)" % repliee.size())
		var visibles := lignes().map(func(node: Button): return str(node.get_meta("message_id")))
		var ids_savoir := savoir.map(func(message: Dictionary): return str(message.id))
		var ouvert_id := str(reception()._state(app).selected)
		check(not visibles.any(func(id: String): return id in ids_savoir and id != ouvert_id), variante + " : aucune information en ligne séparée tant que repliée")
		await capture(variante + "-repliee")
		if variante == "A" and not repliee.is_empty():
			# A range la ligne après toutes les décisions : seconde capture, liste défilée jusqu'à elle.
			var defilement := app.root_content.find_child("InboxMessageScroll", true, false) as ScrollContainer
			if defilement != null: defilement.scroll_vertical = maxi(0, int(repliee[0].position.y) - 300)
			await capture("A-repliee-defilee")
		for pile: Button in repliee: pile.pressed.emit()
		await settle(10)
		var ouvert := lignes().map(func(node: Button): return str(node.get_meta("message_id")))
		check(ouvert.size() > visibles.size(), variante + " : ouverte, les informations reviennent")
		await capture(variante + "-ouverte")
		check(reception()._state(app).marks == lus_avant, variante + " : rien n'est marqué lu")
		check(messages().size() == tous.size(), variante + " : rien n'est supprimé")
	OS.set_environment("CD_COURRIER_REPLIE", "")

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_COURRIER_CAPTURE")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	await settle(15)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

func finish() -> void:
	print("REPLIE ", JSON.stringify({"checks": checks, "failures": failures}))
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
