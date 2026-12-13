extends SceneTree
# Calendrier : le « ? » est posé en permanence (entièrement visible, cible lisible) et un clic ouvre la petite fenêtre
# de légende ; Échap et le clic hors fenêtre la ferment. Contrôlé à 1280×720, 1920×1080 et 2560×1440.
const Flow = preload("helpers/contextual_flow.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 6) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func finish() -> void:
	print("CALENDRIER AIDE : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		app._navigate("Calendrier")
		await settle(12)
		var nom := "%dx%d" % [taille.x, taille.y]
		var aide := app.find_child("CalendarHelp", true, false) as Button
		check(aide != null, nom + " : le « ? » du Calendrier est présent")
		if aide == null: continue
		var zone := aide.get_global_rect()
		check(aide.is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(taille)).encloses(zone), nom + " : le « ? » est entièrement à l'écran " + str(zone))
		check(zone.size.x >= 24.0 and zone.size.y >= 24.0, nom + " : cible d'au moins 24 px " + str(zone.size))
		aide.pressed.emit()
		await settle(8)
		check(app.find_child("CalendarHelpWindow", true, false) != null, nom + " : un clic sur le « ? » ouvre la fenêtre")
		check(PetiteFenetre.fermer_derniere(app.get_tree()), nom + " : Échap referme la fenêtre")
		await settle(4)
		check(app.find_child("CalendarHelpWindow", true, false) == null, nom + " : la fenêtre est fermée")
		aide.pressed.emit()
		await settle(8)
		var voile := app.find_child("CalendarHelpWindowVoile", true, false) as Button
		check(voile != null, nom + " : voile cliquable derrière la fenêtre")
		if voile != null: voile.pressed.emit()
		await settle(4)
		check(app.find_child("CalendarHelpWindow", true, false) == null, nom + " : un clic hors fenêtre la ferme")
	finish()
