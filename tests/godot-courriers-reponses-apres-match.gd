extends SceneTree
## Sonde : après un match joué par le flux de l'interface, chaque réponse proposée (disponible) par un courrier en
## attente doit être acceptée par le moteur.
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

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func command(id: String, payload: Dictionary = {}) -> bool:
	var ok: bool = app._command(id, payload)
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle(4)
	return ok and app.bridge.last_response_ok

func courriers() -> Array:
	return app.model.get("clubLife", {}).get("clubMail", {}).get("mails", []).filter(func(m: Dictionary): return str(m.get("status", "")) == "nouveau")

func essayer(tag: String) -> void:
	for mail: Dictionary in courriers():
		for r: Dictionary in mail.get("reponses", []):
			if not r.get("disponible", false) or r.get("ouvrir", false): continue
			var cmd := await command("club_mail_reply", {"id": mail.id, "choice": r.id})
			var err := str(app.bridge.last_error) if "last_error" in app.bridge else ""
			print("SONDE ", tag, " ", mail.type, "/", r.id, " ", "ok" if cmd else "REFUS " + err, " trained=", app.model.get("meta", {}).get("trained", "?"))
			check(cmd, tag + " " + str(mail.type) + "/" + str(r.id) + " refusée : " + err)
			break

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 90000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await Flow.command_wait(app, self, check, "new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	if is_instance_valid(app.coach): app.coach.close()
	for matchs in range(1, 5):
		await Flow.settle_club_meetings(app, self, check)
		var semaine := int(app.model.get("meta", {}).get("week", -1))
		if not await Flow.play_to_result(app, self, check): break
		await Flow.settle_club_meetings(app, self, check)
		print("SONDE match ", matchs, " trained=", app.model.get("meta", {}).get("trained", "?"), " live=", app.model.get("live", null) != null, " jour=", app.model.meta.calendarToday)
		await essayer("apres-match-" + str(matchs))
		if not await Flow.finish_match_week(app, self, check, semaine): break
	print("SONDE_FIN ", checks, " controles, ", failures.size(), " echec")
	quit(1 if failures.size() > 0 else 0)
