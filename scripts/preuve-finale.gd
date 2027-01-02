extends "../tests/godot-ce-soir.gd"
## La finale jouée dans le vrai jeu : ordre réel des écrans, une image à chaque étape.
const Memoire = preload("res://ui/contextual/grand_moment_memoire.gd")
var prefixe := OS.get_environment("CD_PREUVE")
var n := 0

func image(nom: String) -> void:
	await settle(4)
	RenderingServer.force_draw(false)
	n += 1
	root.get_texture().get_image().save_jpg("%s-%d-%s.jpg" % [prefixe, n, nom], .88)

func ecran() -> String:
	var d: Node = app.contextual_director
	return ("scène " + str(d.kind) + (" " + str(d.view.genre) if d.kind == "moment" else "")) if d.active() else "écran " + str(app.route)

func run() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	Memoire.forcer = true
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
		app.coach.visible = false
	print("ORDRE ouverture ", app.model.meta.calendarToday, " ", ecran(), " moment ", str(app.model.get("grandsMoments")).left(200))
	# La qualification, apprise avant : sa scène est la première à l'ouverture.
	app.contextual_director.sync()
	await settle(4)
	print("ORDRE à l'ouverture : ", ecran())
	if app.contextual_director.kind == "moment":
		var q: Control = app.contextual_director.view
		q._poser()
		await settle(30)
		await image("qualification")
		q._ouvert = 1.0
		q.fermer()
	if not await Flow.prepare_match_day(app, self, check): print("FAIL jour de match"); quit(1); return
	await Flow.command_wait(app, self, check, "auto_lineup")
	print("ORDRE jour de match ", app.model.meta.calendarToday, " ", str(app.model.next.get("label", "")))
	if not await Flow.command_wait(app, self, check, "begin_match"): print("FAIL coup d'envoi"); quit(1); return
	await Flow._skip_scene_talk(app, self, check)
	app._command("delegate", {})
	var fin := await attendre_apres(600000)
	if fin == null: print("FAIL après-match"); quit(1); return
	print("ORDRE après-match, score ", app.model.live.score, " équipes ", app.model.live.pair)
	await settle(30)
	await image("apres-match")
	(fin.find_child("ApresMatchValider", true, false) as Button).pressed.emit()
	var limite := Time.get_ticks_msec() + 120000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	await settle(3)
	print("ORDRE juste après « Valider » : ", ecran(), " le ", app.model.meta.calendarToday)
	if app.contextual_director.kind != "moment": print("FAIL pas de scène")
	while app.contextual_director.kind == "moment":
		var v: Control = app.contextual_director.view
		v.set_process(false)
		for t: float in [1.7, 3.4, 6.6]:
			if t < v.fin():
				v._peindre(t)
				await image("scene-%s-%.1f" % [v.genre, t])
		v._poser()
		await settle(40)
		await image("souvenir-" + str(v.genre))
		v._ouvert = 1.0
		v.fermer()
		await settle(10)
		print("ORDRE après la scène : ", ecran())
	await settle(20)
	await image("ensuite")
	# Lundi : la semaine se clôt, la même scène ne revient pas.
	for k in 4:
		await Flow.settle_club_meetings(app, self, check)
		app._command("advance_day", {"fromDate": app.model.meta.calendarToday})
		while app.waiting: await process_frame
		app.timer.stop()
		await settle(3)
		print("ORDRE ", app.model.meta.calendarToday, " ", ecran())
		if app.contextual_director.kind == "moment":
			await image("plus-tard-" + str(app.contextual_director.view.genre))
			app.contextual_director.view._poser()
			app.contextual_director.view._ouvert = 1.0
			app.contextual_director.view.fermer()
	print("ORDRE FIN")
	app.closing = true
	app.bridge.stop()
	quit(0)
