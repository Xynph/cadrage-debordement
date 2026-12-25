extends SceneTree
# Programme de pré-saison (programme-presaison.cjs) dans le vrai Godot, lancé par tests/godot-reprise.cjs : congés avant la
# reprise, phases et séances dès le premier jour, amical dans la semaine, retouche par le manager, phases dans « La reprise ».
const ContextualFlow = preload("helpers/contextual_flow.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var output := OS.get_environment("CD_REPRISE_UI_OUTPUT")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle() -> void:
	for frame in 12: await process_frame

func commande(nom: String, payload: Dictionary) -> void:
	check(app._command(nom, payload), "Commande acceptée : " + nom)
	var deadline := Time.get_ticks_msec() + 180000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle()
	check(app.bridge.last_response_ok, nom + " : " + app.last_error)

func jusquau(date: String) -> void:
	for n in 40:
		if str(app.model.meta.calendarToday) >= date: return
		check(await ContextualFlow.settle_club_meetings(app, self, check), "Rendez-vous réglés")
		await commande("advance_day", {"fromDate": str(app.model.meta.calendarToday)})

func calendrier() -> void:
	if app.management_ui.get("preparation") is Dictionary: app.management_ui.preparation.sub = ""
	load("res://ui/immersive08/shell.gd").open_training(app)
	await settle()
	app._render()
	await settle()

func noeud(nom: String) -> Control: return app.find_child(nom, true, false) as Control

func capturer(nom: String) -> void:
	for taille: Vector2i in TAILLES:
		root.size = taille
		await settle()
		app._render()
		await settle()
		for semaine in 2:
			var phase := noeud("TrainingWeekPhase_%d" % semaine) as Label
			if phase != null: check(phase.get_minimum_size().x <= phase.size.x + 1 and phase.get_global_rect().end.x <= root.size.x, "Phase « %s » lisible en %d" % [phase.text, taille.x])
		if DisplayServer.get_name() == "headless": continue
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output.path_join("%s-%dx%d.png" % [nom, taille.x, taille.y])) == OK, "Capture " + nom)

func reprise(onglet: String) -> void:
	app._navigate("Préparation")
	await settle()
	app._open_reprise_decision()
	await settle()
	var bouton := noeud("RepriseOnglet_" + onglet) as Button
	check(bouton != null, "Onglet " + onglet)
	if bouton != null: bouton.pressed.emit()
	await settle()

func run() -> void:
	create_timer(420.0).timeout.connect(func():
		printerr("FAIL: suite non terminée en 420 s")
		quit(1))
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 90000
	while app.model.is_empty() and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await commande("new_career", {"mode": "world-champ", "club": 6, "start": "premiers-clubs"})
	check(await ContextualFlow.settle_club_meetings(app, self, check), "Rendez-vous d’accueil")
	var plan: Variant = app.model.calendarPlanning.get("preSaison")
	check(plan is Dictionary and str(plan.reprise) == "2026-07-16", "Programme proposé dès la création")
	if not plan is Dictionary:
		await finish()
		return
	await calendrier()
	check(noeud("TrainingDayOff_2026-07-14") != null, "Avant la reprise : congés, jamais une séance")
	check(noeud("TrainingDayOff_2026-07-16") == null, "Jour de la reprise : au travail")
	var phase := noeud("TrainingWeekPhase_0") as Label
	check(phase != null and phase.text == "REPRISE", "Phase de la première semaine : " + (phase.text if phase else "absente"))
	await capturer("entrainement-reprise")
	await jusquau("2026-07-27")
	await calendrier()
	phase = noeud("TrainingWeekPhase_0") as Label
	check(phase != null and phase.text == "CONQUÊTE", "La phase suit le calendrier : " + (phase.text if phase else "absente"))
	check(noeud("TrainingMatch_2026-08-01") != null, "L’amical est dans la semaine")
	var jours: Array = app.model.clubLife.weekProgram.days
	check(jours.filter(func(j): return j.kind == "seance").size() >= 3, "La semaine dit ses séances")
	await capturer("entrainement-conquete")
	# Le manager retouche une semaine comme en saison, puis suit de nouveau l’adjoint.
	await commande("calendar_session_add", {"date": "2026-07-28", "kind": "strength", "label": "Force"})
	check(app.model.calendarPlanning.camps.semaines[0].personnalisee, "Semaine réglée par le manager")
	await commande("calendar_follow_assistant", {"weekStart": "2026-07-27"})
	await settle()
	phase = noeud("TrainingWeekPhase_0") as Label
	check(phase != null and phase.text.begins_with("✓"), "Adjoint suivi : la phase le dit")
	await reprise("date")
	check(noeud("ReprisePhases") != null, "Les phases dans La reprise")
	check(noeud("ReprisePhase_technique") != null and noeud("ReprisePhase_fraicheur") != null, "Une carte par phase")
	await capturer("la-reprise-phases")
	var regler := noeud("ReprisePhasesTraining") as Button
	check(regler != null, "Accès au réglage des semaines")
	if regler != null:
		regler.pressed.emit()
		await settle()
		check(noeud("TrainingCalendar") != null, "« Régler les semaines » ouvre l’entraînement")
	await finish()

func finish() -> void:
	print("PROGRAMME DE PRÉ-SAISON : %d contrôles ; %d échecs" % [checks, failures.size()])
	await app._close(0 if failures.is_empty() else 1)
