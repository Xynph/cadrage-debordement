extends SceneTree

const Flow = preload("helpers/contextual_flow.gd")
const Reception = preload("res://ui/immersive08/reception_canvas.gd")
const ClubMail = preload("res://ui/club_mail.gd")

var app: Control
var failures: Array[String] = []

func _initialize() -> void:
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
	return app.root_content.find_child(id, true, false) if is_instance_valid(app.root_content) else null

func guide_du_bureau() -> void:
	app._navigate("Bureau")
	await settle()
	var ouvrir := control("GabiPremiersPasOuvrir") as Button
	check(ouvrir != null, "Guide des premiers pas disponible au Bureau")
	if ouvrir == null: return
	ouvrir.pressed.emit()
	check(app.find_child("GabiPremiersPasFenetre", true, false) != null, "Le bouton Gabi ouvre Premiers pas")
	for appui: bool in [true, false]:
		var touche := InputEventKey.new()
		touche.keycode = KEY_2
		touche.physical_keycode = KEY_2
		touche.pressed = appui
		root.push_input(touche)
	await settle()
	check(app.route == "Réception" and control("InboxSubject") != null, "Le raccourci 2 ouvre la Réception")
	check(app.find_child("GabiPremiersPasFenetre", true, false) == null, "La fenêtre et le voile du Bureau disparaissent")

func archives() -> void:
	var sujets := control("InboxSubject") as OptionButton
	check(sujets != null, "Menu Sujet de la Réception")
	if sujets == null: return
	for index in sujets.item_count:
		if not sujets.get_item_text(index).begins_with("Archives"): continue
		sujets.select(index)
		sujets.item_selected.emit(index)
		await settle()
		return
	check(false, "Entrée Archives du menu Sujet")

func courrier_du_bureau() -> void:
	var international: Dictionary = app.model.get("international", {})
	var original: Array = international.get("mail", [])
	var edition := "edition-recette-bureau"
	var date := str(app.model.meta.calendarToday)
	var annonce := {"id":"host/" + edition, "kind":"international_host", "title":"Annonce de l’édition", "body":"Annonce du lieu.", "date":date}
	var guide := {"id":"host-guide/" + edition, "kind":"international_host", "title":"Dossier de l’édition", "body":"Dossier de la compétition.", "date":date}
	international.mail = [annonce, guide] + original
	app._navigate("Réception")
	await settle()
	await archives()
	var etat := Reception._state(app)
	check(etat.folder == 3, "Les archives sont ouvertes avant le détour par le Bureau")
	var fil := "host/" + edition
	etat.expanded_threads[fil] = false
	app._navigate("Bureau")
	await settle()
	var ordre := Reception.display_order(app)
	var ids := ["international:" + str(annonce.id), "international:" + str(guide.id)]
	var index := ordre.find_custom(func(message: Dictionary) -> bool: return message.id in ids)
	var ouvrir := control("OfficeJournalMessage%d" % (index + 1)) as Button if index >= 0 else null
	check(ouvrir != null, "Le courrier groupé est cliquable depuis le Bureau")
	if ouvrir != null:
		var id := str(ordre[index].id)
		ouvrir.pressed.emit()
		await settle()
		check(app.route == "Réception" and etat.folder == 0 and etat.selected == id, "La lettre exacte s’ouvre hors des archives")
		var liste := control("InboxMessageRows")
		var lignes := [] if liste == null else liste.get_children().map(func(row: Node): return row.get_meta("message_id", ""))
		check(ids.all(func(lettre: String) -> bool: return lettre in lignes), "Le fil replié se déplie et affiche les deux lettres dans la liste")
	international.mail = original

func reponse_unique() -> void:
	var mail: Dictionary = {}
	for jour in 4:
		for item: Dictionary in ClubMail.mails(app.model):
			if ClubMail.awaiting(app.model, item) and item.reponses.any(func(option: Dictionary) -> bool: return option.disponible):
				mail = item
		if not mail.is_empty() or jour == 3: break
		if not app._command("advance_day", {"fromDate":app.model.meta.calendarToday}) or not await wait_engine():
			check(false, "Journée avancée pour recevoir un courrier à réponse")
			return
		if not await Flow.settle_club_meetings(app, self, check): return
	check(not mail.is_empty(), "Un courrier réel attend une réponse")
	if mail.is_empty(): return
	var id := str(mail.id)
	var option: Dictionary = mail.reponses.filter(func(item: Dictionary) -> bool: return item.disponible)[0]
	app._reset_reception(id)
	app._navigate("Réception", false)
	await settle()
	var repondre := control("InboxClubMailReply_" + str(option.id)) as Button
	check(repondre != null and not repondre.disabled, "Tuile de réponse active")
	if repondre == null or repondre.disabled: return
	var sequence: int = app.bridge._next_id
	repondre.pressed.emit()
	check(app.waiting and ClubMail.answer(app.model, mail) == option.id, "Le premier clic part et inscrit la réponse anticipée")
	repondre.pressed.emit()
	check(app.queued_action.is_empty(), "Le second clic dans la même trame ne met rien en file")
	if not await wait_engine(): return
	check(app.bridge._next_id == sequence + 1, "Une seule commande a été envoyée au moteur")
	var recu: Dictionary = app.model.meta.get("clubMailReply", {})
	check(recu.get("id") == id and recu.get("choice") == option.id, "Le moteur confirme exactement la réponse choisie")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if await wait_engine():
		check(app._command("new_career", {"mode":"world-champ", "club":102, "start":"veille"}), "Création de la carrière Monde")
		if await wait_engine() and await Flow.settle_club_meetings(app, self, check):
			check(app.model.meta.get("mode") == "world", "Carrière Monde reçue du moteur")
			await guide_du_bureau()
			await courrier_du_bureau()
			await reponse_unique()
	print("BUREAU_RECEPTION_ROBUSTESSE ", JSON.stringify({"failures":failures}))
	await app._close(0 if failures.is_empty() else 1)
