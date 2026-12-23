extends SceneTree

# Sauvegarde principale abîmée, précédente intacte : l'accueil du vrai jeu propose de la reprendre, et le clic
# ramène la carrière. Le profil (carrière Monde, `donnees.json` coupé) est préparé par godot-sauvegarde-precedente.cjs.
var app: Control
var failures: Array[String] = []
var checks := 0
var error_messages: Array[String] = []

func _initialize() -> void:
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty():
		quit(2)
		return
	call_deferred("_run")

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)

func _wait(ms: int) -> void:
	var until := Time.get_ticks_msec() + ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	_check(not app.waiting, "La commande se termine")

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.bridge.command_failed.connect(func(message: String): error_messages.append(message))
	app.timer.stop()
	var deadline := Time.get_ticks_msec() + 30000
	while app.model.is_empty() and Time.get_ticks_msec() < deadline: await process_frame
	await _wait(30000)
	var meta: Dictionary = app.model.get("meta", {})
	_check(app.model.get("club") == null and app.route == "Accueil", "Profil abîmé : accueil sans carrière (route %s)" % app.route)
	_check(meta.get("recoveryRequired", false), "Profil abîmé signalé")
	_check(meta.get("previousSave") is Dictionary, "Sauvegarde précédente annoncée par le moteur")
	var reprendre := app.root_content.find_child("EntryRestorePrevious", true, false) as Button
	var zero := app.root_content.find_child("EntryRecover", true, false) as Button
	_check(reprendre != null and reprendre.is_visible_in_tree() and not reprendre.disabled, "Lien de reprise visible et utilisable")
	_check(zero != null and zero.text == "Repartir de zéro", "Lien « Repartir de zéro » présent")
	if reprendre != null:
		print("LIEN ", reprendre.text)
		var motif := RegEx.create_from_string("^Reprendre la sauvegarde du \\d{2}/\\d{2} à \\d{1,2} h \\d{2}$")
		_check(motif.search(reprendre.text) != null, "Texte du lien : « %s »" % reprendre.text)
		reprendre.pressed.emit()
		for i in 3: await process_frame
		await _wait(60000)
		meta = app.model.get("meta", {})
		var club: Variant = app.model.get("club")
		_check(club is Dictionary, "La carrière est de retour après le clic")
		var attendu := OS.get_environment("CD_TEST_CLUB_ATTENDU")
		if club is Dictionary:
			print("CLUB ", club.get("name", ""))
			_check(attendu.is_empty() or str(club.get("name", "")) == attendu, "Club repris : « %s », attendu « %s »" % [club.get("name", ""), attendu])
		_check(not meta.get("recoveryRequired", true), "Plus de profil abîmé après la reprise")
		_check(not meta.get("previousSave") is Dictionary, "Plus de reprise proposée une fois la carrière revenue")
		# L'écran reconstruit remplace l'ancien à la fin de l'image.
		# L'ancien écran peut rester en mémoire le temps d'être libéré : ce qui compte est que le lien ne soit plus affiché.
		var reste: Button = null
		var fin_ecran := Time.get_ticks_msec() + 5000
		while Time.get_ticks_msec() < fin_ecran:
			await process_frame
			reste = app.root_content.find_child("EntryRestorePrevious", true, false) as Button
			if reste == null or reste.is_queued_for_deletion() or not reste.is_visible_in_tree(): break
		print("RESTE ", reste != null, " ", reste != null and reste.is_queued_for_deletion())
		_check(reste == null or reste.is_queued_for_deletion() or not reste.is_visible_in_tree(), "Lien de reprise plus affiché")
		print("ROUTE ", app.route)
		# Comme après une copie de sécurité reprise : le joueur arrive dans sa carrière, sans second clic.
		_check(app.route != "Accueil", "Le joueur arrive dans sa carrière (route %s)" % app.route)
	_check(error_messages.is_empty(), "Aucune erreur du moteur : %s" % str(error_messages))
	app.closing = true
	app.timer.stop()
	if is_instance_valid(app.coach): app.coach.destroy()
	if is_instance_valid(app.soundscape): app.soundscape.dispose()
	app.bridge.stop()
	var close_deadline := Time.get_ticks_msec() + 5000
	while app.bridge.child_pid > 0 and Time.get_ticks_msec() < close_deadline: await process_frame
	_check(app.bridge.child_pid <= 0, "Moteur fermé")
	app.queue_free()
	for i in 3: await process_frame
	print(JSON.stringify({"passed": failures.is_empty(), "checks": checks, "failures": failures, "error_messages": error_messages}))
	quit(0 if failures.is_empty() else 1)
