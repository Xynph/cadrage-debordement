extends SceneTree
## Premier jour d'une carrière neuve (audit « débutant » du 28/12/2026), jeu réel, règle du courrier et conférence
## d'arrivée actives : « Continuer » ne quitte pas le 13 juillet tant qu'un courrier, la conférence ou un entretien
## attend une réponse ; la fenêtre d'arrivée reste jusqu'au geste du joueur et compte les nouveaux messages.
const Regle = preload("res://ui/regle_courrier.gd")
const Reception = preload("res://ui/immersive08/reception_canvas.gd")
const Reading = preload("res://ui/immersive08/reception_reading.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func wait_engine() -> void:
	for i in 6: await process_frame
	var until := Time.get_ticks_msec() + 240000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	for i in 6: await process_frame

func today() -> String:
	return str(app.model.get("meta", {}).get("calendarToday", ""))

func etat(t: String) -> void:
	var lab := app.primary_button.get_node_or_null("ContinueLabel") as Label if is_instance_valid(app.primary_button) else null
	print("== ", t, " | ", today(), " route=", app.route, " bouton=", lab.text if lab else "?", " bloquants=", Regle.compte(app), " nonlus=", Reception.unread(app), " actions=", app.actions_obligatoires().map(func(a): return a.type), " stop=", app.model.get("meta", {}).get("advanceUntilEvent", {}).get("stop"))
	var marks: Dictionary = Reception._state(app).marks
	for m: Dictionary in Reception._messages(app):
		var cle: String = Reading.status(m, app.model).key
		if not marks.get(m.id, {}).get("read", false) or cle != "info":
			print("    ", m.id, " ", cle, " lu=", marks.get(m.id, {}).get("read", false), " jour=", Reception._day(m), " ", m.get("subject", ""))

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 0, "start": "premiers-clubs"})
	await wait_engine()
	if is_instance_valid(app.coach): app.coach.close()
	etat("creation")
	var meeting: Variant = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
	check(meeting is Dictionary and meeting.get("kind") == "press", "Conférence de presse d'arrivée le premier jour")
	var Runner = load("res://qa_runner.gd")
	await Runner.settle_club_meetings(app, self, check)
	await wait_engine()
	app._navigate("Bureau")
	await wait_engine()
	etat("apres rendez-vous")
	for i in 30:
		var avant := today()
		app.primary_action()
		await wait_engine()
		etat("appui " + str(i + 1))
		if today() != avant: break
		# Les courriers non lus passent d'abord, un par appui ; puis « ACTION À FAIRE ».
		if not app.actions_obligatoires().is_empty() and Regle.compte(app) == 0: break
	# Entretiens « À répondre » : le courrier lu, la date ne bouge toujours pas ; déclinés depuis la Réception, elle avance.
	var depart := today()
	check(app.actions_obligatoires().any(func(a): return a.type == "entretien"), "Un entretien en attente retient « Continuer »")
	for i in 6:
		if not app.actions_obligatoires().any(func(a): return a.type == "entretien"): break
		app.primary_action()
		await wait_engine()
		var refus := app.find_child("InboxDeclineSceneInvitation", true, false) as Button
		check(app.route == "Réception" and refus != null and not refus.disabled and today() == depart, "L'entretien s'ouvre en Réception, déclinable, sans avancer")
		if refus == null: break
		refus.pressed.emit()
		await wait_engine()
		etat("decline " + str(i + 1))
	for i in 12:
		if today() != depart: break
		app.primary_action()
		await wait_engine()
		etat("reprise " + str(i + 1))
	check(today() != depart, "Tout répondu, « Continuer » avance")
	var fenetre: Control = app.continue_progress
	if fenetre.visible:
		await create_timer(3.4).timeout
		check(fenetre.visible and fenetre.modulate.a == 1.0, "La fenêtre d'arrivée reste")
		print("    fenetre motif=", fenetre.title.text, " / ", fenetre.detail.text, " comptes=", fenetre._comptes.map(func(c): return c[0].text), " recus=", load("res://ui/barre_temps.gd").messages_recus(app).size())
		check(int(fenetre._comptes[2][0].text) >= load("res://ui/barre_temps.gd").messages_recus(app).size(), "La fenêtre compte les nouveaux messages")
	print("PRESSE_ARRIVEE ", JSON.stringify({"checks": checks, "failures": failures}))
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
