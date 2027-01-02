extends SceneTree
## Deux semaines de courrier (Léo, 02/01/2027), vraie carrière Monde et vrai moteur : une vieille lettre quitte la liste, une lettre
## étoilée reste (étoile posée au clic, ou gardée par l'écran seul avant la règle), un lien vers une lettre partie ouvre la Réception,
## la dernière ligne de la liste dit la durée. Captures : CD_COURRIER_CAPTURE = dossier. Imprime SEMAINES {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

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
	check(app._command(id, payload), "Commande acceptée · " + id + " · " + app.last_error + " · " + str(app.model.get("meta", {}).get("calendarToday", "")))
	await wait_engine()
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

func reception() -> Variant: return app.Immersive.Reception
func lettres() -> Array: return app.model.clubLife.clubMail.mails
func lettre(id: String) -> Dictionary:
	for mail: Dictionary in lettres():
		if str(mail.id) == id: return mail
	return {}

func jour() -> void:
	if app.model.get("meta", {}).get("calendarCadence", {}).get("matchReady", false): await Flow.play_to_result(app, self, check)
	else:
		await Flow.settle_mandatory_actions(app, self, check)
		await command("advance_day", {"fromDate": app.model.meta.calendarToday})
	await Flow.settle_club_meetings(app, self, check)

func lancer() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await wait_engine()

## Le jeu est fermé puis rouvert sur le même profil : la session est vide, la carrière et la mémoire de la Réception restent.
func relancer() -> void:
	app._navigate("Réception", false)
	await settle(10)
	await command("save")
	app.bridge.stop()
	root.remove_child(app)
	app.free()
	await settle(4)
	await lancer()

func message(id: String, tout := false) -> Dictionary:
	for item: Dictionary in reception()._messages(app, tout):
		if str(item.id) == id: return item
	return {}

func sorte(champ: String) -> Array:
	return reception()._messages(app, true).filter(func(m: Dictionary): return m.has(champ))

func actualites() -> Array:
	return reception()._messages(app, true).filter(func(m: Dictionary): return str(m.id).length() > 64 and not m.has("club_mail") and not m.has("international_event"))

## Étoile posée au clic sur la lettre ouverte.
func cliquer(id: String) -> void:
	reception().open_message(app, id)
	await settle(10)
	app.root_content.find_child("InboxToggleFavorite", true, false).pressed.emit()
	await wait_engine()

func avis(numero: int, adversaire: String) -> Dictionary:
	return {"id": "calendar-date-%d" % numero, "fixtureId": "essai-%d" % numero, "fromDate": "2026-09-19", "toDate": "2026-09-20", "planFromDate": "2026-09-19", "opponent": adversaire, "status": "kept"}

func run() -> void:
	var taille := OS.get_environment("CD_COURRIER_TAILLE")
	var parts := (taille if not taille.is_empty() else "1280x720").split("x")
	root.size = Vector2i(int(parts[0]), int(parts[1]))
	await lancer()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille", "feuille": "staff", "nationalRole": "dual", "nation": "FRA"})
	await Flow.settle_club_meetings(app, self, check)
	check(reception().conservation(app.model) == 14, "Le moteur dit la durée de garde")
	var infos: Array = []
	for n in 9:
		await jour()
		infos = lettres().filter(func(m: Dictionary): return str(m.status) == "info")
		if infos.size() >= 3 and actualites().size() >= 3 and sorte("international_event").size() >= 2: break
	check(infos.size() >= 3 and actualites().size() >= 3 and sorte("international_event").size() >= 2,
		"Assez de courrier : %d lettres, %d actualités, %d de sélection" % [infos.size(), actualites().size(), sorte("international_event").size()])
	if not failures.is_empty(): return finish()
	# Deux avis de changement de date, tels que le moteur les montre (aucun match n'est déplacé pendant ces quelques jours).
	app.model.calendarMail = [avis(901, "Essai Clic"), avis(902, "Essai Avant")]
	var news := actualites()
	var nation := sorte("international_event")
	var partie := str(infos[-3].id)
	var clics := {"club": str(infos[-1].id), "sélection": str(nation[0].id), "actualité": str(news[0].id), "avis de date": "calendar-date-901"}
	var avant := {"club": str(infos[-2].id), "sélection": str(nation[1].id), "actualité": str(news[1].id), "avis de date": "calendar-date-902"}
	# Étoiles posées avant la mise à jour : dans la mémoire de l'écran seul, le moteur ne les connaît pas.
	app._navigate("Réception", false)
	await settle(10)
	for id: String in avant.values(): reception()._state(app).marks.get_or_add(id, {})["favorite"] = true
	reception().Memoire.enregistrer(app, reception()._messages(app, true))
	reception().Memoire.recevoir(app, "snapshot", true)
	for nom: String in clics:
		await cliquer(str(clics[nom]))
		check(reception().Memoire.etoilee(app, message(str(clics[nom]), true)), "Étoile au clic : " + nom)
	await relancer()
	check(bool(lettre(str(avant["club"])).get("etoile", false)), "Étoile d'avant connue du moteur dès la réouverture")
	for n in 20: await jour()
	await relancer()
	await Flow.settle_mandatory_actions(app, self, check)
	var dilemme: Control = load("res://ui/dilemme_fenetre.gd").ouvert(app)
	if dilemme != null: dilemme.fermer()
	app._navigate("Réception", false)
	await settle(10)
	var gardes: Array = clics.values() + avant.values()
	for table: Dictionary in [clics, avant]:
		for nom: String in table:
			var m := message(str(table[nom]))
			check(not m.is_empty(), "Vingt jours et un redémarrage plus tard, l'étoile garde : %s (%s)" % [nom, "clic" if table == clics else "avant"])
			check(not m.is_empty() and reception().Memoire.etoilee(app, m) and bool(reception()._state(app).marks.get(m.id, {}).get("favorite", false)), "et l'étoile se voit : " + nom)
	check(lettre(partie).is_empty(), "La lettre sans étoile est partie")
	var limite: String = reception()._shift(reception()._today(app), -14)
	var Reading: Script = load("res://ui/immersive08/reception_reading.gd")
	for m: Dictionary in reception()._messages(app):
		var quand: String = reception()._day(m)
		if quand.is_empty() or quand >= limite or str(m.id) in gardes or str(m.get("club_mail", {}).get("type", "")).begins_with("arrivee_"): continue
		check(Reading.status(m, app.model).key != "info", "Rien de plus de deux semaines : " + str(m.get("subject", m.id)) + " · " + quand)
	# Étoile retirée d'une copie : elle quitte la liste.
	await cliquer(str(avant["actualité"]))
	await settle(6)
	check(message(str(avant["actualité"])).is_empty(), "Étoile retirée : l'actualité ancienne part")
	# Lien vers une lettre partie (fiche, cloche, Bureau) : la Réception s'ouvre, avec un courrier à lire.
	reception()._state(app).recherche = "introuvable"
	reception().open_message(app, partie)
	await settle(10)
	check(app.route == "Réception", "Un lien mort ouvre la Réception")
	check(str(reception()._state(app).selected) != partie and not str(reception()._state(app).selected).is_empty(), "Un courrier présent est ouvert à la place")
	# Dernière ligne de la liste.
	var rows: Node = app.root_content.find_child("InboxMessageRows", true, false)
	var ligne := rows.get_child(rows.get_child_count() - 1) as Control
	check(ligne.name == "InboxConservation", "La durée est la dernière ligne de la liste")
	var scroll := app.root_content.find_child("InboxMessageScroll", true, false) as ScrollContainer
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await settle(6)
	for nom: String in ["InboxConservationDuree", "InboxConservationEtoile"]:
		var mot := app.root_content.find_child(nom, true, false) as Label
		check(mot != null, nom)
		if mot == null: continue
		var police := mot.get_theme_font("font")
		var corps := mot.get_theme_font_size("font_size")
		check(corps * mot.get_global_transform().get_scale().y >= 11.9, "%s à 12 px réels (%.1f)" % [nom, corps * mot.get_global_transform().get_scale().y])
		check(police.get_string_size(mot.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x <= mot.size.x + 1.0, nom + " tient en entier")
		check(scroll.get_global_rect().encloses(mot.get_global_rect()), nom + " se voit en bas de la liste")
	await capture("courrier-14-jours-%s" % parts[1])
	finish()

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_COURRIER_CAPTURE")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	await settle(15)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))
	var d := root.get_texture().get_image()
	d.get_region(Rect2i(int(d.get_width() * .13), int(d.get_height() * .42), int(d.get_width() * .3), int(d.get_height() * .5))).save_png(dossier.path_join(nom + "-detail.png"))

func finish() -> void:
	print("SEMAINES ", JSON.stringify({"checks": checks, "failures": failures}))
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
