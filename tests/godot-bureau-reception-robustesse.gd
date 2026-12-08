extends SceneTree

const Flow = preload("helpers/contextual_flow.gd")
const Reception = preload("res://ui/immersive08/reception_canvas.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const BureauSocle = preload("res://ui/immersive08/office_bureau_socle.gd")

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
	# Petite fenêtre ouverte : 1 à 9 restent muets (règle de #1603) ; Échap la ferme, puis 2 ouvre la Réception.
	await touche(KEY_2)
	check(app.route == "Bureau" and app.find_child("GabiPremiersPasFenetre", true, false) != null, "Sous Premiers pas, le raccourci 2 reste muet")
	await touche(KEY_ESCAPE)
	check(app.find_child("GabiPremiersPasFenetre", true, false) == null, "Échap ferme la fenêtre et le voile du Bureau")
	await touche(KEY_2)
	check(app.route == "Réception" and control("InboxSubject") != null, "Le raccourci 2 ouvre la Réception")
	# Quitter le Bureau fenêtre ouverte (menu de gauche, hors du voile) : la fenêtre et le voile disparaissent.
	app._navigate("Bureau")
	await settle()
	(control("GabiPremiersPasOuvrir") as Button).pressed.emit()
	check(app.find_child("GabiPremiersPasFenetre", true, false) != null, "Premiers pas rouvert au Bureau")
	app._navigate("Réception")
	await settle()
	check(app.route == "Réception" and control("InboxSubject") != null, "Le menu ouvre la Réception sous Premiers pas")
	check(app.find_child("GabiPremiersPasFenetre", true, false) == null, "La fenêtre et le voile du Bureau disparaissent")

func touche(code: Key) -> void:
	for appui: bool in [true, false]:
		var evenement := InputEventKey.new()
		evenement.keycode = code
		evenement.physical_keycode = code
		evenement.pressed = appui
		root.push_input(evenement)
	await settle()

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
	# Bureau C2 : les lettres à répondre passent devant ; les rangs sont ceux de la liste du Bureau.
	var ordre: Array = BureauSocle.messages_essentiels(app).liste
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

func courrier_favori_regroupe() -> void:
	var modele: Dictionary = app.model
	var reception := Reception._state(app)
	var marques: Dictionary = {}
	for message: Dictionary in Reception._messages(app):
		marques[message.id] = {"archived":true}
	var ancien := "Homme du match : la distinction du premier match."
	var recent := "Homme du match : la distinction du deuxième match."
	var milieu := "Agenda du club : une séance est prévue."
	var id_ancien := ancien.sha256_text() + "-1"
	var id_recent := recent.sha256_text() + "-1"
	var id_milieu := milieu.sha256_text() + "-1"
	marques[id_ancien] = {"favorite":true}
	marques[id_recent] = {"favorite":true}
	app.model = modele.duplicate()
	app.model.messages = [recent, milieu, ancien]
	app.model.erase("messageParts")
	app.management_ui.reception = {"folder":2, "category":"Tous", "selected":"", "oldest_first":false, "marks":marques, "scroll":0}
	var etat := Reception._state(app)
	app._navigate("Réception", false)
	await settle()
	var liste := control("InboxMessageRows")
	var lignes := [] if liste == null else liste.get_children().filter(func(ligne: Node) -> bool: return ligne.has_meta("message_id"))
	check(etat.folder == 2 and etat.selected == id_recent and lignes.size() == 1, "Favoris réunit les deux lettres sur une ligne, avec la plus récente par défaut")
	app._navigate("Bureau")
	await settle()
	var ids := Reception.display_order(app).map(func(message: Dictionary) -> String: return str(message.id))
	check(ids == [id_recent, id_milieu, id_ancien], "Au Bureau, le courrier non favori sépare les deux lettres")
	var rang := (BureauSocle.messages_essentiels(app).liste as Array).map(func(message: Dictionary) -> String: return str(message.id)).find(id_ancien)
	var ouvrir := control("OfficeJournalMessage%d" % (rang + 1)) as Button if rang >= 0 else null
	check(ouvrir != null, "La lettre favorite la plus ancienne est cliquable depuis le Bureau")
	if ouvrir != null:
		ouvrir.pressed.emit()
		await settle()
		check(app.route == "Réception" and etat.folder == 2 and etat.selected == id_ancien, "Le clic ouvre l’identifiant exact dans Favoris")
		app._render()
		await settle()
		var texte := control("InboxMessageText") as RichTextLabel
		check(texte != null and "distinction du premier match" in texte.get_parsed_text(), "La lettre ancienne reste affichée après reconstruction de la Réception")
		liste = control("InboxMessageRows")
		lignes = [] if liste == null else liste.get_children().filter(func(ligne: Node) -> bool: return ligne.has_meta("message_id"))
		check(lignes.size() == 1, "Les deux lettres restent regroupées après l’ouverture de la plus ancienne")
	app.model = modele
	app.management_ui.reception = reception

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
			await courrier_favori_regroupe()
			await reponse_unique()
	print("BUREAU_RECEPTION_ROBUSTESSE ", JSON.stringify({"failures":failures}))
	await app._close(0 if failures.is_empty() else 1)
