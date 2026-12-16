extends SceneTree
## Courriers de repos et de gêne du moteur (godot-lettre-avis-gabi.cjs) ouverts dans la Réception : l'avis de Gabi est
## dans la bande de réponse, entier, à l'écran en 720p, 1080p et 1440p, et n'est pas répété dans la lettre.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)

func _settle() -> void:
	for frame in 6: await process_frame
	if DisplayServer.get_name() != "headless":
		await create_timer(.4).timeout
		await RenderingServer.frame_post_draw

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await _settle()
	await Flow.settle_club_meetings(app, self, _check)
	var mails: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_LETTRE_MAILS")))
	var dossier := OS.get_environment("CD_LETTRE_CAPTURES")
	var rang := 0
	for mail: Dictionary in mails:
		rang += 1
		mail.id = "mail-%d" % (90000 + rang)
		mail.status = "nouveau"
		app.model.clubLife.clubMail.mails.append(mail)
		for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
			root.size = taille
			if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
			await _settle()
			app._reset_reception(str(mail.id))
			app._navigate("Réception", false)
			await _settle()
			var ou := "%s %dx%d" % [mail.type, taille.x, taille.y]
			var avis := app.root_content.find_child("InboxReplyBandGabi", true, false) as Label
			_check(avis != null and avis.is_visible_in_tree(), ou + " : avis de Gabi hors de la lettre qui défile")
			if avis != null:
				_check(avis.text.contains(str(mail.motGabi)), ou + " : phrase entière : " + avis.text)
				_check(Rect2(Vector2.ZERO, Vector2(taille)).encloses(avis.get_global_rect()), ou + " : à l'écran : " + str(avis.get_global_rect()))
				_check(avis.get_visible_line_count() >= avis.get_line_count(), ou + " : aucune ligne coupée")
				var tuile := app.root_content.find_child("InboxClubMailDelegate", true, false) as Control
				_check(tuile != null and not tuile.get_global_rect().intersects(avis.get_global_rect()) and Rect2(Vector2.ZERO, Vector2(taille)).encloses(tuile.get_global_rect()), ou + " : réponses sous l'avis, à l'écran")
			var corps := app.root_content.find_child("InboxMessageText", true, false) as RichTextLabel
			_check(corps != null and not corps.get_parsed_text().contains(str(mail.motGabi)), ou + " : avis pas répété dans la lettre")
			if not dossier.is_empty(): root.get_texture().get_image().save_png("%s/lettre-%s-%d.png" % [dossier, mail.type, taille.y])
	print("LETTRE_GABI %d controles, %d echec%s" % [checks, failures, "s" if failures > 1 else ""])
	quit(1 if failures > 0 else 0)
