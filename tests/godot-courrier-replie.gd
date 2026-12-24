extends SceneTree
## Réception sobre (Léo, 22/12/2026 : comme FM, « beaucoup moins de catégories »), carrière Monde world-champ.
## Contrôle : trois vues (Tous, Non lus, À traiter), recherche, archives ; aucun autre onglet ; états d'une ligne (non lu, lu,
## sélectionné) ; rien de supprimé ni marqué lu ; textes à 12 px réels. Capture facultative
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
	check(ids_visibles().any(func(id: String): return id in ids_savoir) and (tous.size() == savoir.size() or ids_visibles().any(func(id: String): return not id in ids_savoir)), "« Tous » montre décisions et informations")
	vues_seulement(tous, savoir)
	await capture("tous")
	await a_traiter(tous, ids_savoir)
	await rechercher(tous)
	check(reception()._state(app).marks == lus_avant, "Rien n'est marqué lu")
	check(messages().size() == tous.size(), "Rien n'est supprimé")
	await etats_de_ligne()
	await archives()
	reception()._state(app).marks = lus_avant.duplicate(true)
	await tailles()
	# États normal et vide.
	var copie: Dictionary = app.model.clubLife.duplicate(true)
	for etat: Array in [["normal", 3, 8], ["vide", 0, 8]]:
		app.model.clubLife = copie.duplicate(true)
		reduire(int(etat[1]), int(etat[2]))
		# Réception ouverte à neuf : aucune lettre déjà choisie.
		reception()._state(app).selected = ""
		await rafraichir()
		(app.root_content.find_child("InboxActivity_todo", true, false) as Button).pressed.emit()
		await settle(10)
		if etat[0] == "vide":
			var lecture: Script = load("res://ui/immersive08/reception_reading.gd")
			var restes := messages().filter(func(message: Dictionary): return lecture.status(message, app.model).key != "info").map(func(message: Dictionary): return str(message.get("category", "")) + ":" + str(message.keys()))
			check(app.root_content.find_child("InboxAucuneDecision", true, false) != null, "Plus de décision : la coche verte " + str(restes))
			var mot := app.root_content.find_child("InboxAucuneDecisionMot", true, false) as Label
			check(mot != null and mot.text == "Plus rien à traiter", "Plus de décision : un mot court sous la coche")
			check(ouvert_id().is_empty(), "Plus de décision : la lettre à droite reste vide (aucun courrier sans rapport)")
		await capture("a-traiter-%s" % etat[0])
	app.model.clubLife = copie
	await offre_a_decider()
	app.model.clubLife = copie
	await ligne_allegee()

## Trois vues, la recherche, les archives : rien d'autre au-dessus de la liste.
func vues_seulement(tous: Array, savoir: Array) -> void:
	for attendu: Array in [["InboxFolder0", "Tous"], ["InboxFolder1", "Non lus %d" % reception().unread(app)], ["InboxActivity_todo", "À traiter %d" % (tous.size() - savoir.size())]]:
		var vue := app.root_content.find_child(attendu[0], true, false) as Button
		check(vue != null and vue.text == attendu[1], "Vue « %s » (%s)" % [attendu[1], vue.text if vue != null else "absente"])
	for nom in ["InboxRechercheBouton", "InboxFolder3"]: check(app.root_content.find_child(nom, true, false) is Button, "Outil présent : " + nom)
	var restes: Array = app.root_content.find_children("InboxService_*", "", true, false) + app.root_content.find_children("InboxFolder2", "", true, false) + app.root_content.find_children("InboxActivity_*", "", true, false).filter(func(n: Node): return str(n.name) != "InboxActivity_todo")
	check(restes.is_empty(), "Aucune autre catégorie : " + str(restes))
	# La catégorie de chaque courrier se lit sur sa ligne.
	for ligne: Button in lignes():
		var message: Dictionary = tous.filter(func(m: Dictionary): return str(m.id) == str(ligne.get_meta("message_id")))[0]
		var mot := ligne.find_child("InboxRowTagLabel", true, false) as Label
		check(mot != null and mot.text == reception()._service(message), "Étiquette « %s » sur la ligne" % reception()._service(message))

func a_traiter(tous: Array, ids_savoir: Array) -> void:
	(app.root_content.find_child("InboxActivity_todo", true, false) as Button).pressed.emit()
	await settle(10)
	var vus := ids_visibles()
	check(not vus.any(func(id: String): return id in ids_savoir), "« À traiter » sans information")
	check(tous.all(func(m: Dictionary): return str(m.id) in ids_savoir or str(m.id) in vus), "« À traiter » montre tout ce qui attend une réponse")
	await rafraichir()

## La recherche filtre la liste à la frappe, sans perdre le focus ; Échap la ferme.
func rechercher(tous: Array) -> void:
	(app.root_content.find_child("InboxRechercheBouton", true, false) as Button).pressed.emit()
	await settle(10)
	var champ := app.root_content.find_child("InboxRecherche", true, false) as LineEdit
	check(champ != null and champ.has_focus(), "Recherche ouverte, prête à écrire")
	if champ == null: return
	var service: String = reception()._service(tous[0])
	champ.text = service
	champ.text_changed.emit(service)
	await settle(6)
	check(champ.has_focus(), "Le champ garde le focus pendant la frappe")
	var trouves := lignes()
	check(not trouves.is_empty() and trouves.size() <= tous.size(), "La recherche « %s » trouve %d courriers" % [service, trouves.size()])
	check(tous.filter(func(m: Dictionary): return reception()._service(m) == service).all(func(m: Dictionary): return trouves.any(func(l: Button): return str(l.get_meta("message_id")) == str(m.id))), "Tous les courriers « %s » sont trouvés" % service)
	champ.text = "zzzz"
	champ.text_changed.emit("zzzz")
	await settle(6)
	check(lignes().is_empty() and app.root_content.find_child("InboxAucunMessage", true, false) != null, "Aucun résultat : « Aucun courrier »")
	var echap := InputEventKey.new()
	echap.keycode = KEY_ESCAPE
	echap.pressed = true
	root.push_input(echap)
	await settle(10)
	check(app.route == "Réception" and app.root_content.find_child("InboxRecherche", true, false) == null and not lignes().is_empty(), "Échap ferme la recherche et rend la liste")
	await rafraichir()

## Non lu : gras clair et point ; lu : grisé ; sélectionné : fond distinct et liseré, sur une seule ligne.
func etats_de_ligne() -> void:
	await rafraichir()
	var etat: Dictionary = reception()._state(app)
	var autres := lignes().filter(func(l: Button): return str(l.get_meta("message_id")) != str(etat.selected))
	check(autres.size() >= 2, "Deux lignes à comparer")
	var lu := str(autres[0].get_meta("message_id"))
	var non_lu := str(autres[1].get_meta("message_id"))
	etat.marks[lu] = {"read": true}
	etat.marks.erase(non_lu)
	app._render()
	await settle(10)
	var l := lignes().filter(func(n: Button): return str(n.get_meta("message_id")) == lu)[0] as Button
	var n := lignes().filter(func(b: Button): return str(b.get_meta("message_id")) == non_lu)[0] as Button
	var objet_l := l.find_child("InboxRowSubject", true, false) as Label
	var objet_n := n.find_child("InboxRowSubject", true, false) as Label
	check(n.find_child("UnreadDot", true, false) != null and l.find_child("UnreadDot", true, false) == null, "Point sur le non lu seulement")
	check(objet_n.get_theme_color("font_color").get_luminance() > objet_l.get_theme_color("font_color").get_luminance() + .15, "Objet lu grisé, non lu clair")
	check(objet_n.get_theme_font("font") != objet_l.get_theme_font("font"), "Objet non lu en gras")
	check((n.find_child("InboxRowSender", true, false) as Label).get_theme_font_size("font_size") < objet_n.get_theme_font_size("font_size"), "Expéditeur plus petit que l'objet")
	var choisies := lignes().filter(func(b: Button): return b.find_child("InboxRowSelected", true, false) != null)
	check(choisies.size() == 1 and str(choisies[0].get_meta("message_id")) == str(etat.selected), "Un seul liseré, sur le courrier ouvert")
	if choisies.size() == 1: check((choisies[0].get_theme_stylebox("normal") as StyleBoxFlat).bg_color != (n.get_theme_stylebox("normal") as StyleBoxFlat).bg_color, "Fond distinct sur le courrier ouvert")
	await capture("etats")

## Archiver retire de « Tous » ; le classeur le retrouve et permet de le ressortir.
func archives() -> void:
	var id := ouvert_id()
	(app.root_content.find_child("InboxToggleArchive", true, false) as Button).pressed.emit()
	await settle(10)
	check(not id in ids_visibles(), "Archivé : hors de « Tous »")
	(app.root_content.find_child("InboxFolder3", true, false) as Button).pressed.emit()
	await settle(10)
	check(id in ids_visibles(), "Archives : le courrier s'y retrouve")
	(app.root_content.find_child("InboxToggleArchive", true, false) as Button).pressed.emit()
	await settle(10)
	await rafraichir()
	check(id in ids_visibles(), "Désarchivé : de retour dans « Tous »")

## 12 px réels et rien de coupé dans la barre et la liste, aux trois tailles.
func tailles() -> void:
	var avant := root.size
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = t
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
		await settle(12)
		await rafraichir()
		var liste := app.root_content.find_child("InboxMessages", true, false) as Control
		var echelle := liste.get_global_transform_with_canvas().get_scale().y
		var petits: Array[String] = []
		var coupes: Array[String] = []
		for texte: Control in liste.find_children("*", "Label", true, false) + liste.find_children("*", "Button", true, false):
			if not texte.is_visible_in_tree() or str(texte.get("text")).is_empty(): continue
			var corps := texte.get_theme_font_size("font_size")
			if corps * echelle < 11.95: petits.append("%s %.2f" % [texte.get("text"), corps * echelle])
			if texte is Label:
				var label := texte as Label
				if label.autowrap_mode != TextServer.AUTOWRAP_OFF: 
					if label.get_line_count() > 2 or label.size.y + 1.0 < label.get_theme_font("font").get_height(corps) * label.get_line_count(): coupes.append(label.text)
				elif label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x > label.size.x + 1.0: coupes.append(label.text)
		check(petits.is_empty(), "%d : textes de la liste ≥ 12 px réels %s" % [t.x, petits.slice(0, 5)])
		check(coupes.is_empty(), "%d : aucun texte coupé dans la liste %s" % [t.x, coupes.slice(0, 5)])
		await capture("tous-%dx%d" % [t.x, t.y])
	root.size = avant
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(avant)
	await settle(12)

## Offre de transfert reçue : à trancher (accepter, demander plus, refuser), donc dans « À traiter ».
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
	await rafraichir()
	(app.root_content.find_child("InboxActivity_todo", true, false) as Button).pressed.emit()
	await settle(10)
	var message: Dictionary = messages().filter(func(m: Dictionary): return str(m.get("id", "")).ends_with("offre-test-grenoble")).front() if not messages().filter(func(m: Dictionary): return str(m.get("id", "")).ends_with("offre-test-grenoble")).is_empty() else {}
	check(not message.is_empty() and Reading.status(message, app.model).key != "info", "L'offre reçue est à décider, pas à savoir")
	check(ids_visibles().any(func(id: String): return id.ends_with("offre-test-grenoble")), "L'offre reçue figure dans « À traiter »")
	await capture("offre-a-decider")

## Ligne allégée (deux lignes : visage et expéditeur, objet dessous) : mêmes courriers, rien d'autre dans la liste.
func ligne_allegee() -> void:
	await rafraichir()
	var boutons := lignes()
	check(not boutons.is_empty(), "Des lignes sont affichées")
	check(app.root_content.find_children("InboxRowReply_*", "Button", true, false).is_empty(), "Plus de bouton de réponse dans la liste")
	check(app.root_content.find_children("InboxTodoTag", "", true, false).is_empty(), "Plus d'étiquette dans la liste")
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
