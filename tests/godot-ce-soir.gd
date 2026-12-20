extends SceneTree
## « Ce soir » dans le vrai jeu (Godot réel + worker réel, carrière Monde) : un match joué puis validé mène à l'écran du soir
## (score, joueurs notés du match qui vient de finir, prochain adversaire, arrêt doux) ; tout tient à 1280×720, 1920×1080 et
## 2560×1440 ; « On s'arrête là » quitte vers l'accueil sans rien forcer. CD_CESOIR_CAPTURES=<dossier> : captures.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 5) -> void:
	for frame in frames: await process_frame

func apres() -> Control:
	var director: Node = app.contextual_director
	if not director.active() or director.kind != "live": return null
	var vue: Variant = director.view.get("apres_match")
	return vue if vue is Control and is_instance_valid(vue) and (vue as Control).is_visible_in_tree() else null

func attendre_apres(limite_ms := 240000) -> Control:
	var limite := Time.get_ticks_msec() + limite_ms
	while Time.get_ticks_msec() < limite:
		if apres() != null: return apres()
		var causerie: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		if not app.waiting and causerie is Dictionary:
			app._command("match_talk_continue", {"key": causerie.key, "phase": causerie.phase, "skip": true})
		await settle(10)
	return null

func page() -> Control:
	return app.body.find_child("CeSoir", true, false) as Control

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(await Flow.command_wait(app, self, check, "new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"}), "Carrière Monde créée")
	if is_instance_valid(app.coach): app.coach.close()
	if not await Flow.prepare_match_day(app, self, check): return finish()
	if not await Flow.command_wait(app, self, check, "auto_lineup"): return finish()
	if not await Flow.command_wait(app, self, check, "begin_match"): return finish()
	await Flow._skip_scene_talk(app, self, check)
	app._command("delegate", {})
	var ecran := await attendre_apres()
	check(ecran != null, "L'après-match s'affiche après le match")
	if ecran == null: return finish()
	var notes: Dictionary = app.model.get("live", {}).get("direct", {}).get("notes", {})
	var valider := ecran.find_child("ApresMatchValider", true, false) as Button
	check(valider != null and not valider.disabled, "Valider le résultat actif")
	if valider == null: return finish()
	valider.pressed.emit()
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.get("live") is Dictionary) and Time.get_ticks_msec() < limite: await process_frame
	await settle(20)
	check(app.route == "Ce soir", "Match validé : « Ce soir » s'ouvre (route " + app.route + ")")
	var ce: Variant = app.model.get("ceSoir")
	check(ce is Dictionary and bool(ce.get("afficher", false)), "Le moteur donne le contenu du soir")
	var p := page()
	check(p != null, "La page du soir est construite")
	if p == null: return finish()
	for nom: String in ["CeSoirBloc", "CeSoirScore", "CeSoirJoueurs", "CeSoirEnsuite", "CeSoirArreter"]:
		check(p.find_child(nom, true, false) != null, "Élément présent : " + nom)
	check(p.find_child("CeSoirJoueur1", true, false) != null or notes.is_empty(), "Joueurs du match notés (première ligne)")
	var libelle: String = str(app.primary_text()).to_upper()
	check(libelle.begins_with("CONTINUER") or libelle == "MESSAGES", "Après « Ce soir », l'action suivante de la journée est proposée : " + app.primary_text())
	var dossier := OS.get_environment("CD_CESOIR_CAPTURES")
	for t: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]:
		root.size = t
		await settle(20)
		var q := page()
		check(q != null, "%dx%d : page présente" % [t.x, t.y])
		if q == null: continue
		for nom: String in ["CeSoirScore", "CeSoirJoueurs", "CeSoirEnsuite", "CeSoirArreter"]:
			var c := q.find_child(nom, true, false) as Control
			if c == null: continue
			var r := c.get_global_rect()
			check(r.position.x >= -1.0 and r.end.x <= t.x + 1.0 and r.position.y >= -1.0 and r.end.y <= t.y + 1.0, "%dx%d : %s dans la fenêtre %s" % [t.x, t.y, nom, str(r)])
		if not dossier.is_empty():
			DirAccess.make_dir_recursive_absolute(dossier)
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_png("%s/reel-%dx%d.png" % [dossier, t.x, t.y])
	root.size = Vector2i(1920, 1080)
	await settle(12)
	var arret := page().find_child("CeSoirArreter", true, false) as Button
	check(arret != null and not arret.text.is_empty(), "« On s'arrête là » présent et nommé")
	if arret != null:
		arret.pressed.emit()
		await settle(15)
		check(app.route == "Accueil", "On s'arrête : retour à l'accueil (" + app.route + ")")
	# Enchaîner : le bouton de la journée (CONTINUER ou MESSAGES) avance vraiment, sans rien bloquer.
	var issue := str(ce.get("resultat", {}).get("issue", ""))
	var meta0: Dictionary = app.model.get("meta", {})
	var avant := [str(meta0.get("date", meta0.get("day", ""))), int(meta0.get("week", 0)), app.route]
	var avance := false
	for i in 6:
		if app.primary_text().is_empty(): break
		app.primary_action()
		var attente := Time.get_ticks_msec() + 60000
		while app.waiting and Time.get_ticks_msec() < attente: await process_frame
		await settle(10)
		var meta: Dictionary = app.model.get("meta", {})
		if [str(meta.get("date", meta.get("day", ""))), int(meta.get("week", 0)), app.route] != avant:
			avance = true
			break
	check(avance, "Le bouton de la journée fait avancer après « Ce soir » (issue : %s, route %s)" % [issue, app.route])
	check(not app.waiting, "Rien ne reste bloqué après l'enchaînement")
	finish()

func finish() -> void:
	if failures.is_empty(): print("Ce soir jeu Godot · %d contrôles réussis" % checks)
	else: printerr("Ce soir jeu Godot · %d échec(s) sur %d" % [failures.size(), checks])
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
