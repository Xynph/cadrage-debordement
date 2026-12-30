extends SceneTree
## Mesure des appuis sur « Continuer » dans le vrai jeu (Godot réel + moteur réel, carrière Monde, courrier non lu retenu) :
## chaque appui est l'action du bouton doré, comptée selon ce qu'elle fait : lire, avancer, autre. Les réponses aux
## décisions et aux rendez-vous sont données par les commandes de leurs écrans et comptées à part.
## Lancé par scripts/mesure-appuis-courrier.cjs. CD_APPUIS_RYTHME, CD_APPUIS_SEMAINES, CD_APPUIS_CLUB, CD_APPUIS_DEPART.
const Flow = preload("../tests/helpers/contextual_flow.gd")
const Regle = preload("res://ui/regle_courrier.gd")
const Reception = preload("res://ui/immersive08/reception_canvas.gd")
const ClubMail = preload("res://ui/club_mail.gd")
var app: Control
var debut := ""
var semaines := {}
var jour1 := {}
var types := {}
var echecs: Array[String] = []

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok: echecs.append(message)
func settle(n := 3) -> void:
	for i in n: await process_frame
func attendre() -> void:
	var fin := Time.get_ticks_msec() + 240000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	await settle()
func today() -> String: return str(app.model.get("meta", {}).get("calendarToday", "")).left(10)
func ecart() -> int:
	return int((Time.get_unix_time_from_datetime_string(today()) - Time.get_unix_time_from_datetime_string(debut)) / 86400)
func noter(quoi: String, n := 1) -> void:
	var s := str(floori(ecart() / 7.0) + 1)
	if not semaines.has(s): semaines[s] = {}
	semaines[s][quoi] = int(semaines[s].get(quoi, 0)) + n
	if today() == debut: jour1[quoi] = int(jour1.get(quoi, 0)) + n

func genre(message: Dictionary) -> String:
	if message.has("club_mail"): return str(message.club_mail.get("type", "")) + ("+rep" if ClubMail.awaiting(app.model, message.club_mail) else "")
	for cle: String in ["press_invitation", "scene_invitation", "calendar_notice", "international_event"]:
		if message.has(cle): return cle
	return "actualite: " + str(message.get("text", "")).left(70)

func non_lus() -> Dictionary:
	var r := {}
	for m: Dictionary in Reception._messages(app):
		if not Reception._state(app).marks.get(m.id, {}).get("read", false): r[str(m.id)] = genre(m)
	return r

func regler() -> void:
	for essai in 20:
		var ids: Array = Regle.decisions(app.model)
		if ids.is_empty(): break
		var fait := false
		for mail: Dictionary in ClubMail.mails(app.model):
			if str(mail.id) != str(ids[0]): continue
			for reponse: Dictionary in mail.reponses:
				if reponse.get("disponible", true):
					noter("reponses")
					await Flow.command_wait(app, self, check, "club_mail_reply", {"id": str(mail.id), "choice": str(reponse.id)})
					fait = true
					break
		if not fait: await Flow.command_wait(app, self, check, "calendar_mail_decide", {"id": str(ids[0]), "choice": "keep"})
	await Flow.settle_club_meetings(app, self, check)
	await Flow.settle_mandatory_actions(app, self, check)

func run() -> void:
	root.size = Vector2i(1600, 900)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var fin := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	var t0 := Time.get_ticks_msec()
	app.user_preferences.set_value("continue_rythme", OS.get_environment("CD_APPUIS_RYTHME"))
	await Flow.command_wait(app, self, check, "new_career", {"mode": "world-champ", "club": int(OS.get_environment("CD_APPUIS_CLUB")), "start": OS.get_environment("CD_APPUIS_DEPART")})
	debut = today()
	var limite := int(OS.get_environment("CD_APPUIS_SEMAINES")) * 7
	var bloque := 0
	while bloque < 25 and ecart() < limite and Time.get_ticks_msec() - t0 < int(OS.get_environment("CD_APPUIS_DUREE")) * 1000:
		# Lire, par le bouton doré : ce que chaque appui a fait passer de non lu à lu.
		var garde := 0
		while Regle.compte(app) > 0 and garde < 80:
			var avant := non_lus()
			app.primary_action()
			await settle()
			garde += 1
			var apres := non_lus()
			var lus: Array = avant.keys().filter(func(id: String): return not apres.has(id)).map(func(id: String): return avant[id])
			noter("lectures")
			noter("lettres", lus.size())
			for g: String in lus: types[g] = int(types.get(g, 0)) + 1
			print("APPUI ", today(), " lit ", " / ".join(PackedStringArray(lus)))
		await regler()
		if Regle.compte(app) > 0: continue
		# Jour de match : confié au staff, hors du compte des appuis du courrier.
		if app.model.get("meta", {}).get("calendarCadence", {}).get("matchReady", false):
			noter("matchs")
			if Flow.friendly_day(app.model): await Flow.pass_friendly(app, self, check)
			else: await Flow.play_to_result(app, self, check)
			await Flow.settle_club_meetings(app, self, check)
			continue
		var date := today()
		app.primary_action()
		await attendre()
		if is_instance_valid(app.continue_progress): app.continue_progress.dismiss()
		await settle(2)
		if today() != date:
			bloque = 0
			noter("avances")
			print("APPUI ", today(), " arrivée ", app.model.meta.get("advanceUntilEvent", {}).get("stop", {}).get("kind", "") if app.model.meta.get("advanceUntilEvent") is Dictionary else "")
		else:
			bloque += 1
			noter("autres")
			print("APPUI ", date, " sur place, ", app.route, " ", app.primary_text(), " | ", app.model.meta.get("advanceUntilEvent", {}), " | ", app.actions_obligatoires().map(func(x: Dictionary): return str(x.type) + ":" + str(x.id)), " | ", app._daily_progression(), " | ", Regle.compte(app), " ", Regle.decisions(app.model))
	print("APPUIS ", JSON.stringify({"rythme": OS.get_environment("CD_APPUIS_RYTHME"), "du": debut, "au": today(), "jour1": jour1, "semaines": semaines, "types": types, "echecs": echecs, "secondes": (Time.get_ticks_msec() - t0) / 1000}))
	app.closing = true
	app.bridge.stop()
	quit(0)
