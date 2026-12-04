extends SceneTree
## Réception : heure de réception venue du moteur (meta.horloge) et courrier pas encore arrivé caché (carrière Monde).
## Captures (fenêtre réelle seulement) : CD_RECEPTION_CAPTURES=<dossier> -> reception-heure-<largeur>.png.
## Imprime une ligne HEURE {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
const ClubMail = preload("res://ui/club_mail.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_RECEPTION_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	for frame in frames: await process_frame

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id)
	await wait_engine()
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

func capture(name: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(captures)
	var image := root.get_viewport().get_texture().get_image()
	check(image.save_png(captures.path_join("reception-heure-" + name + ".png")) == OK, "Capture " + name)


func ids_visibles() -> Array:
	var ids := []
	for message: Dictionary in app.Immersive.Reception._messages(app): ids.append(str(message.id))
	return ids

func message_de(id: String) -> Dictionary:
	for message: Dictionary in app.Immersive.Reception._messages(app):
		if str(message.id) == id: return message
	return {}

func run() -> void:
	root.size = Vector2i(2560, 1440)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	for day in 6:
		if not ClubMail.mails(app.model).is_empty(): break
		await command("advance_day", {"fromDate": app.model.meta.calendarToday})
		await Flow.settle_club_meetings(app, self, check)
	var mails := ClubMail.mails(app.model)
	check(not mails.is_empty(), "Un courrier du club existe")
	if mails.is_empty(): finish(); return
	var mail: Dictionary = mails[0]
	var id := str(mail.id)
	var jour := str(mail.date).left(10)
	app._reset_reception()
	app.management_ui.reception.marks = {}
	var Reception = app.Immersive.Reception
	var avec_moteur := str(message_de(id).get("hour", ""))
	var horloge_moteur: Variant = app.model.meta.get("horloge")
	check(horloge_moteur is Dictionary and horloge_moteur.get("courriers", {}).has(id), "Le moteur fournit l'heure du courrier")
	if horloge_moteur is Dictionary: check(avec_moteur == str(horloge_moteur.courriers.get(id, "")), "Heure affichée = heure du moteur réel (%s)" % avec_moteur)
	app.model.meta.erase("horloge")
	var sans := message_de(id)
	check(not sans.is_empty() and not str(sans.get("hour", "")).is_empty(), "Sans meta.horloge : heure de repli présente")
	var repli := str(sans.get("hour", ""))
	var nb_sans: int = Reception._messages(app).size()
	var non_lus_sans: int = Reception.unread(app)
	# Horloge du jour avant l'heure du courrier : caché partout.
	var courriers := {}
	for item: Dictionary in mails: courriers[str(item.id)] = "07:00"
	courriers[id] = "10:30"
	app.model.meta.horloge = {"date": jour, "heure": "09:00", "version": 1, "courriers": courriers}
	check(not (id in ids_visibles()), "Courrier de 10:30 caché à 09:00 le jour même")
	check(Reception._messages(app).size() == nb_sans - 1, "Un courrier de moins dans la liste")
	check(Reception.unread(app) < non_lus_sans, "Compteur de non lus sans le courrier caché")
	check(not Reception.display_order(app).any(func(m: Dictionary): return str(m.id) == id), "Absent de l'ordre d'affichage (liste et journal du Bureau)")
	# Horloge passée l'heure : visible avec l'heure du moteur.
	app.model.meta.horloge.heure = "10:30"
	check(id in ids_visibles(), "Visible quand l'horloge atteint 10:30")
	check(str(message_de(id).get("hour", "")) == "10:30", "Heure affichée = heure du moteur (%s)" % message_de(id).get("hour", ""))
	check(Reception.unread(app) == non_lus_sans, "Compteur de non lus rétabli")
	# Jour suivant : tout visible, même avec une heure d'horloge basse.
	app.model.meta.horloge = {"date": "2099-01-01", "heure": "06:00", "version": 1, "courriers": courriers}
	check(id in ids_visibles(), "Jour passé : visible")
	# Rendu : l'heure du moteur dans la liste.
	app.model.meta.horloge = {"date": jour, "heure": "21:00", "version": 1, "courriers": courriers}
	app._navigate("Réception", false)
	await settle()
	var heures := []
	for node in app.root_content.find_children("InboxRowHour", "Label", true, false): heures.append((node as Label).text)
	check("10:30" in heures, "La liste affiche 10:30 (%s)" % str(heures))
	await capture(str(root.size.x))
	root.size = Vector2i(1280, 720)
	await settle(10)
	await capture(str(root.size.x))
	# Ancienne sauvegarde : meta.horloge absent -> repli, rien de caché.
	app.model.meta.erase("horloge")
	check(ids_visibles().size() == nb_sans, "Sans meta.horloge : rien de caché")
	check(str(message_de(id).get("hour", "")) == repli, "Sans meta.horloge : même heure de repli")
	finish()

func finish() -> void:
	print("HEURE ", JSON.stringify({"checks": checks, "failures": failures}))
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
