extends SceneTree
# Redimensionner la fenêtre ne doit pas ajouter d'étape à l'historique de navigation (Retour / Échap) :
# la pile et la position restent identiques, sur plusieurs écrans, après plusieurs tailles.
const Flow = preload("helpers/contextual_flow.gd")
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
	if is_instance_valid(app):
		var limite := Time.get_ticks_msec() + 30000
		while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func etat() -> String:
	var nav = app.navigation_controller
	return JSON.stringify([nav.history.map(func(e: Dictionary): return [e.route, e.get("player", ""), e.get("detail", {})]), nav.cursor])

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
	for route in ["Réception","Bureau","Effectif","Composition","Préparation","Plan de jeu","Vestiaire","Match","Recrutement","Formation","Centre","Suivi des jeunes","Club","Staff","Travail du club","Stratégie","Finances","Calendrier","Classements","Rivalités","Carrière","FICHE"]:
		if route == "FICHE":
			app._navigate("Effectif")
			await settle(8)
			app.navigation_controller.open_entity({"kind": "player", "id": str(app.model.squad[3].id)})
		else:
			app._navigate(route)
		await settle(10)
		var avant := etat()
		for taille in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1920, 1080)]:
			root.size = taille
			DisplayServer.window_set_size(taille)
			await settle(12)
		var apres := etat()
		check(avant == apres, "%s : historique inchangé après 5 redimensionnements\n avant %s\n apres %s" % [route, avant, apres])
	print("HISTORIQUE REDIMENSIONNEMENT : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
