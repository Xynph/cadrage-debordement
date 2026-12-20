extends SceneTree

const Flow = preload("helpers/contextual_flow.gd")
const Reception = preload("res://ui/immersive08/reception_canvas.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const ClubCanvas = preload("res://ui/immersive08/club_canvas.gd")
const TAILLE := Vector2i(1280, 720)

var app: Control
var failures: Array[String] = []
var captures := ""

func _initialize() -> void:
	captures = OS.get_environment("CD_ECRANS_CHOIX_CAPTURES")
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle() -> void:
	for frame in 8: await process_frame

func wait_engine() -> bool:
	var deadline := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty() or not app.queued_action.is_empty()) and Time.get_ticks_msec() < deadline:
		await process_frame
	app.timer.stop()
	await settle()
	var ok: bool = not app.waiting and not app.model.is_empty() and app.queued_action.is_empty() and app.bridge.last_response_ok
	check(ok, "Réponse du moteur · " + str(app.last_error))
	return ok

func control(id: String) -> Node:
	return app.find_child(id, true, false)

func press(id: String) -> bool:
	var button := control(id) as Button
	check(button != null and not button.disabled, "Bouton actif : " + id)
	if button == null or button.disabled: return false
	button.pressed.emit()
	await settle()
	return true

## Même critères, mission en cours : un seul envoi, bouton désarmé dès le clic puis après la réponse.
func mission_unique() -> void:
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle()
	if not await press("RechercheCibleeOuvrir"): return
	if not await press("RecherchePosteChoisir_8"): return
	var envoyer := control("RechercheLancer") as Button
	check(envoyer != null and not envoyer.disabled, "Envoi possible pour une mission neuve")
	if envoyer == null or envoyer.disabled: return
	var envois: int = app.bridge.sent_commands.count("scout_mission")
	var erreur: String = app.last_error
	envoyer.pressed.emit()
	check(envoyer.disabled, "Envoi désarmé dès le premier clic, avant la réponse")
	envoyer.pressed.emit()
	check(app.queued_action.is_empty() and app.last_error == erreur, "Le second clic ne met rien en file et ne provoque aucun refus")
	if not await wait_engine(): return
	check(app.bridge.sent_commands.count("scout_mission") == envois + 1, "Double clic : une seule mission envoyée")
	envoyer = control("RechercheLancer") as Button
	check(envoyer != null and envoyer.disabled and envoyer.text == "Mission en cours", "Même mission en cours : envoi désarmé après la réponse")
	if envoyer == null: return
	envoyer.pressed.emit()
	await settle()
	if not await wait_engine(): return
	check(app.bridge.sent_commands.count("scout_mission") == envois + 1, "Un nouveau clic ne renvoie pas la même mission")
	if not await press("RecherchePrioriteChoisir_prioritaire"): return
	envoyer = control("RechercheLancer") as Button
	check(envoyer != null and not envoyer.disabled, "Critère changé : l'envoi est de nouveau possible")
	if not await press("RecherchePrioriteChoisir_standard"): return
	envoyer = control("RechercheLancer") as Button
	check(envoyer != null and envoyer.disabled, "Retour aux critères en cours : envoi désarmé")
	load("res://ui/immersive08/fenetre_visuelle.gd").fermer(app, "RechercheCibleeFenetre")
	await settle()

func lignes_du_courrier() -> Array:
	var rows := control("InboxMessageRows")
	if rows == null: return []
	return rows.get_children().filter(func(row: Node): return row.has_meta("message_id"))

func courrier_a_repondre() -> Dictionary:
	for jour in 4:
		for item: Dictionary in ClubMail.mails(app.model):
			if str(item.get("categorie", "")) != "meteo" and ClubMail.awaiting(app.model, item) and item.reponses.any(func(option: Dictionary) -> bool: return option.disponible):
				return item
		if jour == 3: break
		if not app._command("advance_day", {"fromDate":app.model.meta.calendarToday}) or not await wait_engine():
			check(false, "Journée avancée pour recevoir un courrier à réponse")
			break
		if not await Flow.settle_club_meetings(app, self, check): break
	return {}

## Réponse depuis « À faire » : la vue reste, le courrier suivant de la file s'ouvre.
func file_a_faire() -> void:
	var mail: Dictionary = await courrier_a_repondre()
	check(not mail.is_empty(), "Un courrier réel attend une réponse")
	if mail.is_empty(): return
	var id := str(mail.id)
	# Second courrier à faire, posé sur une copie du modèle : la réponse du moteur le retire ensuite.
	var vie: Dictionary = app.model.clubLife.duplicate()
	var boite: Dictionary = vie.clubMail.duplicate(true)
	var copie: Dictionary = mail.duplicate(true)
	copie.id = "mail-999999"
	boite.mails.append(copie)
	vie.clubMail = boite
	app.model = app.model.duplicate()
	app.model.clubLife = vie
	app._reset_reception()
	app._navigate("Réception", false)
	app._render()
	await settle()
	# Les autres décisions sont archivées (marques d'écran) : la file se vide pour de bon à la réponse du moteur.
	for message: Dictionary in Reception._messages(app):
		if message.id not in [id, copie.id] and Reception.Reading.status(message, app.model).key == "todo":
			Reception._state(app).marks[message.id] = {"archived":true, "read":true}
	app._render()
	await settle()
	# Plus de pastille « À faire » (onglet « À décider ») : la file « À faire » du code se pose par l'état de la Réception.
	var vue: Dictionary = app.Immersive.Reception._state(app)
	vue.folder = 0
	vue.activity_filter = "todo"
	vue.selected = ""
	app._render()
	await settle()
	var rangees := lignes_du_courrier().filter(func(row: Node): return row.get_meta("message_id") == id)
	check(rangees.size() == 1, "Le courrier est dans la file « À faire »")
	if rangees.size() != 1: return
	(rangees[0] as Button).pressed.emit()
	await settle()
	var etat := Reception._state(app)
	var file := lignes_du_courrier().map(func(row: Node): return str(row.get_meta("message_id")))
	check(etat.activity_filter == "todo" and etat.selected == id and file.size() >= 2, "Courrier ouvert dans une file d'au moins deux")
	if file.size() < 2 or id not in file: return
	var attendu: String = file[(file.find(id) + 1) % file.size()]
	var options: Array = mail.reponses.filter(func(item: Dictionary) -> bool: return item.disponible)
	var directes := options.filter(func(item: Dictionary) -> bool: return not item.get("ouvrir", false))
	var option: Dictionary = directes[0] if not directes.is_empty() else options[0]
	var repondre := control("InboxClubMailReply_" + str(option.id)) as Button
	check(repondre != null and not repondre.disabled, "Tuile de réponse active")
	if repondre == null or repondre.disabled: return
	repondre.pressed.emit()
	check(etat.selected == attendu, "La réponse ouvre le courrier suivant de la file (%s, attendu %s)" % [etat.selected, attendu])
	await process_frame
	check(etat.activity_filter == "todo", "La réponse laisse la vue « À faire » avant le retour du moteur")
	if not await wait_engine(): return
	check(etat.activity_filter == "todo", "La vue « À faire » reste après le retour du moteur")
	if directes.is_empty(): return
	check(app.route == "Réception", "Une réponse sans écran à ouvrir reste à la Réception")
	var restantes := lignes_du_courrier().map(func(row: Node): return str(row.get_meta("message_id")))
	check(restantes.is_empty() and etat.selected == "", "File vidée : on reste sur la vue « À faire », sans courrier ouvert (%s)" % str(restantes))

func cadre(noeud: Control) -> Rect2:
	return noeud.get_global_transform() * Rect2(Vector2.ZERO, noeud.size)

func poser_absents(base: Dictionary, nombre: int) -> void:
	var effectif: Array = base.squad.duplicate(true)
	for i in effectif.size():
		effectif[i].injury = 1 + i % 6 if i < nombre else 0
		effectif[i].suspension = 0
		if effectif[i].get("playerFacts") is Dictionary: effectif[i].playerFacts.onInternationalDuty = false
	app.model = base.duplicate()
	app.model.squad = effectif
	app.management_ui[ClubCanvas.KEY] = "overview"
	app._navigate("Club", false)
	app._render()
	await settle()

## Absents du Club : jamais de défilement ; ceux qui ne tiennent pas sont comptés sur une ligne qui ouvre l'Effectif.
func absents_du_club() -> void:
	var base: Dictionary = app.model
	check(base.squad.size() >= 12, "Effectif suffisant")
	await poser_absents(base, 12)
	var panneau := control("ClubLocker") as Control
	var noms: Array = app.root_content.find_children("ClubAbsentName*", "Button", true, false)
	var reste := control("ClubAbsentMore") as Button
	check(panneau != null and panneau.find_children("*", "ScrollContainer", true, false).is_empty(), "Vestiaire sans liste défilante")
	if not captures.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(captures)
		var image := captures.path_join("club-12-absents-1280x720.png")
		check(root.get_texture().get_image().save_png(image) == OK, "Capture enregistrée")
		print("CAPTURE ", image)
	if panneau == null: return
	check(not noms.is_empty() and noms.size() < 12 and reste != null, "Les absents en trop sont comptés (%d affichés)" % noms.size())
	check(noms.all(func(nom: Control): return cadre(panneau).grow(1.0).encloses(cadre(nom))), "Les noms tiennent dans le panneau à 1280 × 720")
	check(reste != null and cadre(panneau).grow(1.0).encloses(cadre(reste)), "La ligne du reste tient dans le panneau")
	var suite := reste.find_children("*", "Label", true, false).map(func(label: Label): return label.text) if reste != null else []
	check(suite.has("+ %d autres absents" % (12 - noms.size())), "Le reste est chiffré %s" % str(suite))
	check(noms.all(func(nom: Control): return nom.focus_mode == Control.FOCUS_ALL), "Chaque nom est atteignable au clavier")
	if reste != null:
		reste.pressed.emit()
		await settle()
		check(app.route == "Effectif", "La ligne du reste ouvre l'Effectif (%s)" % app.route)
	await poser_absents(base, 3)
	check(app.root_content.find_children("ClubAbsentName*", "Button", true, false).size() == 3 and control("ClubAbsentMore") == null, "Trois absents : tous nommés")
	app.model = base

func run() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(TAILLE)
	root.size = TAILLE
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if await wait_engine():
		check(app._command("new_career", {"mode":"world-champ", "club":102, "start":"veille"}), "Création de la carrière Monde")
		if await wait_engine() and await Flow.settle_club_meetings(app, self, check):
			check(app.model.meta.get("mode") == "world", "Carrière Monde reçue du moteur")
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_size(TAILLE)
			root.size = TAILLE
			await settle()
			await absents_du_club()
			# En mode capture, seule la liste des absents est jouée.
			if captures.is_empty():
				await mission_unique()
				await file_a_faire()
	print("ECRANS_CHOIX_ROBUSTESSE ", JSON.stringify({"failures":failures}))
	await app._close(0 if failures.is_empty() else 1)
