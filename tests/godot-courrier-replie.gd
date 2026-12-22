extends SceneTree
## Courrier replié (19/12/2026) : les courriers « à savoir » sous leur onglet, carrière Monde world-champ.
## Contrôle : une seule ligne, rien de supprimé ni marqué lu, décisions en vue. Capture facultative
## de la mise en page (CD_COURRIER_CAPTURE = dossier, avec --windowed). Imprime une ligne REPLIE {checks, failures}.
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

func run() -> void:
	var taille := OS.get_environment("CD_COURRIER_TAILLE")
	var parts := (taille if not taille.is_empty() else "2560x1440").split("x")
	root.size = Vector2i(int(parts[0]), int(parts[1]))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	var jours := int(OS.get_environment("CD_COURRIER_JOURS")) if not OS.get_environment("CD_COURRIER_JOURS").is_empty() else 12
	for day in jours:
		if app.model.get("meta", {}).get("calendarCadence", {}).get("matchReady", false):
			if not await Flow.play_to_result(app, self, check): break
		else:
			await Flow.settle_mandatory_actions(app, self, check)
			await command("advance_day", {"fromDate": app.model.meta.calendarToday})
		await Flow.settle_club_meetings(app, self, check)
	app._reset_reception()
	app._navigate("Réception", false)
	await settle()
	await replis()
	finish()

func messages() -> Array: return reception()._messages(app)

func lignes() -> Array:
	return app.root_content.find_children("*", "Button", true, false).filter(func(node: Button): return node.has_meta("message_id") and node.is_visible_in_tree())

func ouvert_id() -> String: return str(reception()._state(app).selected)

func ids_visibles() -> Array:
	return lignes().map(func(node: Button): return str(node.get_meta("message_id")))

func rafraichir() -> void:
	var state: Dictionary = reception()._state(app)
	state.folder = 0
	state.category = "Tous"
	state.activity_filter = "all"
	app._render()
	await settle(10)

## États de la boîte pour les captures : on ne garde que `decisions` courriers à décider et `infos` informations du club
## dans l'état affiché (le moteur n'est pas touché). -1 : tout garder.
func reduire(decisions: int, infos: int) -> void:
	var boite: Array = app.model.clubLife.clubMail.mails
	var gardees := 0
	var gardes_infos := 0
	var restant: Array = []
	for mail: Dictionary in boite:
		if str(mail.get("classe", "")) == "decision":
			gardees += 1
			if decisions >= 0 and gardees > decisions: mail.status = "classe"; mail.classe = "savoir"; mail.reponses = []
			else: restant.append(mail); continue
		if str(mail.get("classe", "")) != "decision" or decisions >= 0 and gardees > decisions:
			gardes_infos += 1
			if infos >= 0 and gardes_infos > infos: continue
		restant.append(mail)
	app.model.clubLife.clubMail.mails = restant
	if decisions == 0:
		for invitation: Dictionary in app.model.get("clubLife", {}).get("sceneInvitations", {}).get("invitations", []):
			if invitation.get("status") == "pending": invitation.status = "expired"
		for invitation: Dictionary in app.model.get("clubLife", {}).get("press", {}).get("invitations", []):
			if invitation.get("status") == "pending": invitation.status = "expired"
		for notice: Dictionary in app.model.get("calendarMail", []):
			if notice.get("status") == "pending": notice.status = "expired"

func replis() -> void:
	var Reading: Script = load("res://ui/immersive08/reception_reading.gd")
	var tous := messages()
	var savoir := tous.filter(func(message: Dictionary): return Reading.status(message, app.model).key == "info")
	var ids_savoir := savoir.map(func(message: Dictionary): return str(message.id))
	print("COURRIER total=", tous.size(), " savoir=", savoir.size(), " decisions=", tous.size() - savoir.size())
	check(savoir.size() >= 3, "Assez de courrier à savoir pour replier (%d)" % savoir.size())
	var lus_avant: Variant = reception()._state(app).marks.duplicate(true)
	await rafraichir()
	check(not ids_visibles().any(func(id: String): return id in ids_savoir), "« À décider » sans information")
	var onglet := app.root_content.find_child("InboxActivity_info", true, false) as Button
	var decider := app.root_content.find_child("InboxFolder0", true, false) as Button
	check(onglet != null and onglet.text.begins_with("À savoir %d" % savoir.size()) or onglet != null and onglet.text.begins_with("À savoir"), "Onglet « À savoir »")
	check(decider != null and decider.text.begins_with("À décider"), "Onglet « À décider »")
	check(app.root_content.find_child("InboxActivity_todo", true, false) == null, "Pas d'onglet « À faire » en double")
	check(onglet != null and decider != null and onglet.global_position.x > decider.global_position.x and onglet.global_position.x - decider.global_position.x < 2.0 * decider.size.x + 60.0, "« À savoir » tout près de « À décider »")
	check(ids_visibles().size() > 0 or tous.size() == savoir.size(), "Les décisions restent en vue")
	await capture("B-plein")
	var defilement := app.root_content.find_child("InboxMessageScroll", true, false) as ScrollContainer
	if defilement != null:
		defilement.scroll_vertical = 100000
		await capture("B-plein-defile")
	if onglet != null:
		onglet.pressed.emit()
		await settle(10)
		check(ids_visibles().any(func(id: String): return id in ids_savoir), "« À savoir » montre les informations")
		await capture("B-a-savoir")
		defilement = app.root_content.find_child("InboxMessageScroll", true, false) as ScrollContainer
		if defilement != null:
			defilement.scroll_vertical = 100000
			await capture("B-a-savoir-defile")
	check(reception()._state(app).marks == lus_avant, "Rien n'est marqué lu")
	check(messages().size() == tous.size(), "Rien n'est supprimé")
	# États normal et vide.
	var copie: Dictionary = app.model.clubLife.duplicate(true)
	for etat: Array in [["normal", 3, 8], ["vide", 0, 8]]:
		app.model.clubLife = copie.duplicate(true)
		reduire(int(etat[1]), int(etat[2]))
		# Réception ouverte à neuf : aucune lettre déjà choisie.
		reception()._state(app).selected = ""
		await rafraichir()
		if etat[0] == "vide":
			var lecture: Script = load("res://ui/immersive08/reception_reading.gd")
			var restes := messages().filter(func(message: Dictionary): return lecture.status(message, app.model).key != "info").map(func(message: Dictionary): return str(message.get("category", "")) + ":" + str(message.keys()))
			check(app.root_content.find_child("InboxAucuneDecision", true, false) != null, "Plus de décision : la coche verte " + str(restes))
			var mot := app.root_content.find_child("InboxAucuneDecisionMot", true, false) as Label
			check(mot != null and mot.text == "Plus rien à décider", "Plus de décision : un mot court sous la coche")
			check(ouvert_id().is_empty(), "Plus de décision : la lettre à droite reste vide (aucun courrier sans rapport)")
		await capture("B-%s" % etat[0])
	app.model.clubLife = copie
	await offre_a_decider()
	app.model.clubLife = copie
	await ligne_allegee()

## Offre de transfert reçue : à trancher (accepter, demander plus, refuser), donc dans « À décider », jamais dans « À savoir ».
func offre_a_decider() -> void:
	var Reading: Script = load("res://ui/immersive08/reception_reading.gd")
	reduire(2, 4)
	var offre: Dictionary = {}
	for mail: Dictionary in app.model.clubLife.clubMail.mails:
		if str(mail.get("classe", "")) == "decision": offre = mail.duplicate(true); break
	if offre.is_empty():
		check(false, "Un courrier de départ pour l'offre")
		return
	offre.id = "offre-test-grenoble"; offre.type = "offre_transfert"; offre.classe = "decision"; offre.status = "info"
	offre.sujet = "Offre de Grenoble Alpes XV pour Donal GANNON"
	offre.corps = "Coach, Grenoble Alpes XV propose 1,2 M€ pour Donal GANNON.\n\nL'offre tient 6 jours. Tu peux l'accepter, demander plus une fois, ou la refuser."
	offre.expediteur = "Le directeur sportif"
	offre.reponses = []
	app.model.clubLife.clubMail.mails.append(offre)
	reception()._state(app).selected = ""
	reception()._state(app).activity_filter = "all"
	await rafraichir()
	var message: Dictionary = messages().filter(func(m: Dictionary): return str(m.get("id", "")).ends_with("offre-test-grenoble")).front() if not messages().filter(func(m: Dictionary): return str(m.get("id", "")).ends_with("offre-test-grenoble")).is_empty() else {}
	check(not message.is_empty() and Reading.status(message, app.model).key != "info", "L'offre reçue est à décider, pas à savoir")
	check(ids_visibles().any(func(id: String): return id.ends_with("offre-test-grenoble")), "L'offre reçue figure dans « À décider »")
	await capture("offre-a-decider")

## Ligne allégée (deux lignes : visage et expéditeur, objet dessous) : mêmes courriers, rien d'autre dans la liste.
func ligne_allegee() -> void:
	await rafraichir()
	var boutons := lignes()
	check(not boutons.is_empty(), "Des lignes sont affichées")
	check(app.root_content.find_children("InboxRowReply_*", "Button", true, false).is_empty(), "Plus de bouton de réponse dans la liste")
	check(app.root_content.find_children("InboxTodoTag", "", true, false).is_empty(), "Plus d'étiquette dans la liste")
	check(app.root_content.find_children("InboxService_*", "Button", true, false).filter(func(node: Button): return boutons.any(func(ligne: Button): return ligne.is_ancestor_of(node))).is_empty(), "Plus de pastille de famille dans une ligne")
	for label: Label in app.root_content.find_children("*", "Label", true, false):
		if label.name in ["InboxRowSender", "InboxRowSubject", "InboxRowHour"] and label.is_visible_in_tree():
			check(label.get_theme_font_size("font_size") >= 12, "Texte de ligne ≥ 12 px (" + label.text + ")")
			check(label.size.x + 1.0 >= label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x or label.name == "InboxRowSubject", "Expéditeur ou heure jamais coupé (" + label.text + ")")
	check(boutons.any(func(node: Button): return node.find_child("InboxRowUrgence", true, false) != null), "Une décision porte son icône d'urgence")
	await capture("ligne-plein")
	var liste := app.root_content.find_child("InboxMessageScroll", true, false) as ScrollContainer
	if liste != null:
		liste.scroll_vertical = 100000
		await capture("ligne-defile")
	# Un clic sur une ligne d'urgence l'ouvre dans le panneau de droite, avec la réponse attendue.
	await rafraichir()
	# Le courrier à décider tiré par la carrière n'attend pas toujours une réponse : une décision qui ouvre un écran (joker
	# médical, doublon…) n'a pas de bande de réponse. On vise donc une ligne d'urgence dont le courrier attend une réponse.
	var Messages: Script = load("res://ui/immersive08/reception_messages.gd")
	var cible := lignes().filter(func(node: Button): return node.find_child("InboxRowUrgence", true, false) != null)
	var attendent := cible.filter(func(node: Button):
		var trouves := messages().filter(func(m: Dictionary): return str(m.get("id", "")) == str(node.get_meta("message_id")))
		return not trouves.is_empty() and Messages.attend(app, trouves[0]))
	if not cible.is_empty():
		var choisie: Button = attendent[0] if not attendent.is_empty() else cible[0]
		var id := str(choisie.get_meta("message_id"))
		choisie.pressed.emit()
		await settle(10)
		check(ouvert_id() == id, "Un clic ouvre le courrier dans le panneau")
		if not attendent.is_empty():
			var delai := Time.get_ticks_msec() + 5000
			while app.root_content.find_child("InboxReplyBand", true, false) == null and Time.get_ticks_msec() < delai: await process_frame
			check(app.root_content.find_child("InboxReplyBand", true, false) != null, "La réponse attendue est dans le panneau de lecture")

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_COURRIER_CAPTURE")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	await settle(15)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

func finish() -> void:
	print("REPLIE ", JSON.stringify({"checks": checks, "failures": failures}))
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
