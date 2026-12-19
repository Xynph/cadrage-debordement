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
		await rafraichir()
		if etat[0] == "vide":
			var lecture: Script = load("res://ui/immersive08/reception_reading.gd")
			var restes := messages().filter(func(message: Dictionary): return lecture.status(message, app.model).key != "info").map(func(message: Dictionary): return str(message.get("category", "")) + ":" + str(message.keys()))
			check(app.root_content.find_child("InboxAucuneDecision", true, false) != null, "Plus de décision : la coche verte " + str(restes))
		await capture("B-%s" % etat[0])
	app.model.clubLife = copie
	await densites(ids_savoir)

## Densités de ligne (A très épurée, B intermédiaire, C actuelle allégée ; vide = actuelle) : mêmes courriers, ligne plus légère.
func densites(ids_savoir: Array) -> void:
	for densite: String in ["", "A", "B", "C"]:
		var nom := "actuelle" if densite.is_empty() else "densite-" + densite
		OS.set_environment("CD_COURRIER_DENSITE", densite)
		await rafraichir()
		var boutons := lignes()
		check(not boutons.is_empty(), nom + " : des lignes sont affichées")
		if not densite.is_empty():
			check(boutons.all(func(node: Button): return str(node.get_meta("densite", "")) == densite), nom + " : toutes les lignes ont la densité")
			check(app.root_content.find_children("InboxRowReply_*", "Button", true, false).is_empty(), nom + " : plus de bouton de réponse dans la liste")
			check(app.root_content.find_children("InboxTodoTag", "", true, false).is_empty(), nom + " : plus d'étiquette dans la liste")
			for label: Label in app.root_content.find_children("*", "Label", true, false):
				if label.name in ["InboxRowSender", "InboxRowSubject", "InboxRowHour"] and label.is_visible_in_tree():
					check(label.get_theme_font_size("font_size") >= 12, nom + " : texte de ligne ≥ 12 px (" + label.text + ")")
		var avec_decision := boutons.any(func(node: Button): return node.find_child("InboxRowUrgence", true, false) != null)
		if not densite.is_empty(): check(avec_decision, nom + " : une décision porte son icône d'urgence")
		await capture(nom + "-plein")
		var liste := app.root_content.find_child("InboxMessageScroll", true, false) as ScrollContainer
		if liste != null:
			liste.scroll_vertical = 100000
			await capture(nom + "-defile")
		var onglet := app.root_content.find_child("InboxActivity_info", true, false) as Button
		if onglet != null:
			onglet.pressed.emit()
			await settle(10)
			await capture(nom + "-a-savoir")
		# Un clic sur une ligne l'ouvre dans le panneau de droite, avec la réponse et la famille.
		await rafraichir()
		var cible := lignes().filter(func(node: Button): return node.find_child("InboxRowUrgence", true, false) != null or densite.is_empty())
		if not cible.is_empty():
			var ligne := cible[0] as Button
			var id := str(ligne.get_meta("message_id"))
			ligne.pressed.emit()
			await settle(10)
			check(ouvert_id() == id, nom + " : un clic ouvre le courrier dans le panneau")
			if not densite.is_empty(): check(app.root_content.find_child("InboxReplyBand", true, false) != null, nom + " : la réponse attendue est dans le panneau de lecture")
		# États normal (3 décisions, 8 informations) et vide (aucune décision) de cette densité.
		var copie: Dictionary = app.model.clubLife.duplicate(true)
		for etat: Array in [["normal", 3, 8], ["vide", 0, 8]]:
			app.model.clubLife = copie.duplicate(true)
			reduire(int(etat[1]), int(etat[2]))
			await rafraichir()
			await capture("%s-%s" % [nom, etat[0]])
		app.model.clubLife = copie
	OS.set_environment("CD_COURRIER_DENSITE", "")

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
