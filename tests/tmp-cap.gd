extends SceneTree
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var sortie := OS.get_environment("CAP_SORTIE")
var modeles := OS.get_environment("CAP_MODELES")
func _initialize() -> void: call_deferred("run")
func check(ok: bool, m: String) -> void:
	if not ok: print("FAIL ", m)
func settle(n := 8) -> void:
	for i in n: await process_frame
	var u := Time.get_ticks_msec() + 60000
	while app.waiting and Time.get_ticks_msec() < u: await process_frame
	for i in 4: await process_frame
func gabi() -> void:
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		if app.coach.get("expanded") == true: app.coach.close()
func clic(nom: String) -> void:
	var b := app.root_content.find_child(nom, true, false) as BaseButton
	if b == null: print("ABSENT ", nom)
	else: b.pressed.emit()
	await settle()
func photo(nom: String) -> void:
	gabi()
	await create_timer(.4).timeout
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(sortie.path_join(nom + ".png"))
	RenderingServer.render_loop_enabled = false
	print("PHOTO ", nom)
func vues(etat: String, lesquelles: Array = ["prepa", "face", "monde"]) -> void:
	for t: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(1440, 900)]:
		root.size = t
		DisplayServer.window_set_size(t)
		await settle()
		app._render()
		if "prepa" in lesquelles:
			app.management_ui.erase("preparation")
			app._navigate("Préparation")
			await settle(40)
			await photo("%s-prepa-%d" % [etat, t.y])
		if "face" in lesquelles:
			app._navigate("Composition")
			await settle()
			await clic("TacticsTab0")
			await clic("TacticsVue_face")
			await photo("%s-face-%d" % [etat, t.y])
		if "monde" in lesquelles:
			app._navigate("Classements")
			await settle()
			await clic("CompetitionMonde")
			await photo("%s-monde-%d" % [etat, t.y])
			if app.body_scroll != null:
				app.body_scroll.scroll_vertical = 9999
				await settle()
				await photo("%s-monde-bas-%d" % [etat, t.y])
func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var u := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < u: await process_frame
	app.timer.stop()
	RenderingServer.render_loop_enabled = false
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await settle(20)
	app.timer.stop()
	await Flow.settle_club_meetings(app, self, check, "")
	await vues("jour1")
	app._command("reprise_decide", {"decision": "amicaux", "option": "staff"})
	await settle(20)
	await vues("amical", ["prepa", "face"])
	var faits := {}
	for i in 75:
		await Flow.settle_club_meetings(app, self, check, "")
		await Flow.settle_dilemme(app, self, check)
		await Flow.settle_mandatory_actions(app, self, check, "")
		var j := str(app.model.meta.calendarToday)
		if j >= "2026-08-23" and not faits.has("a"):
			faits.a = 1
			await vues("aout23")
		if j >= "2026-09-13" and not faits.has("b"):
			faits.b = 1
			await vues("sept13")
		if app.model.meta.get("calendarCadence", {}).get("matchReady", false) and j > "2026-09-15":
			await vues("match", ["prepa", "face"])
			break
		await Flow.settle_club_meetings(app, self, check, "")
		await Flow.settle_dilemme(app, self, check)
		await Flow.settle_mandatory_actions(app, self, check, "")
		app._command("advance_day", {"fromDate": j})
		await settle(4)
		app.timer.stop()
		if str(app.model.meta.calendarToday) == j: print("BLOQUE ", j, " ", app.last_error)
	# Trêve en cours de saison (modèle arrangé) : trois matchs joués, le suivant dans deux semaines, aucun dossier.
	app.bridge.set_process(false)
	var m: Dictionary = app.model.duplicate(true)
	m.next = null
	m.decisions.preparation = null
	m.figures.nextFixtureId = m.calendar[3].id
	m.meta.calendarToday = str(m.calendar[2].date).substr(0, 8) + "13" if int(str(m.calendar[2].date).substr(8, 2)) < 13 else str(m.calendar[2].date)
	m.clubLife.reprise = {"available": false}
	for k in 3:
		m.calendar[k].played = true
		m.calendar[k].score = [[24, 17], [12, 12], [31, 9]][k]
	for cote in ["home", "away"]:
		m.calendar[3][cote].standingsOpen = true
		m.calendar[3][cote].points = 9
	app.model = m
	await vues("treve", ["prepa", "face"])
	quit(0)
