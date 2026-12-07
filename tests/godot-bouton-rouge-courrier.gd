extends SceneTree
## Parcours Réception dans une carrière Monde. Le reçu est relu après le redémarrage
## du worker puis dans une autre semaine. Seul le match international est une projection de test.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL · ", message)
	return ok

func attendre(etat: Callable, message: String, limite_ms := 30000) -> bool:
	var limite := Time.get_ticks_msec() + limite_ms
	while not etat.call() and Time.get_ticks_msec() < limite: await process_frame
	return check(etat.call(), message)

func demarrer() -> bool:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if not await attendre(func(): return not app.model.is_empty() and not app.waiting, "Connexion au worker", 120000): return false
	app.timer.stop()
	if is_instance_valid(app.coach):
		app.coach.speech.set_muted(true)
		app.coach.close()
	return true

func arreter() -> void:
	app.closing = true
	app.timer.stop()
	if is_instance_valid(app.coach): app.coach.destroy()
	if is_instance_valid(app.soundscape): app.soundscape.dispose()
	app.bridge.stop()
	await attendre(func(): return app.bridge.child_pid <= 0, "Worker libéré")
	app.queue_free()
	await attendre(func(): return not is_instance_valid(app), "Scène déchargée")

func visible(nom: String) -> Control:
	for controle: Control in app.find_children(nom, "Control", true, false):
		if controle.is_visible_in_tree() and not controle.is_queued_for_deletion(): return controle
	return null

func clic(nom: String) -> bool:
	var pret := func():
		var bouton := visible(nom) as BaseButton
		return bouton != null and not bouton.disabled
	if not await attendre(pret, "Bouton disponible · " + nom): return false
	(visible(nom) as BaseButton).pressed.emit()
	return true

func reception() -> Dictionary:
	return app.management_ui.get("reception", {})

func ligne(id: String) -> Button:
	for bouton: Button in app.body.find_children("*", "Button", true, false):
		if bouton.get_meta("message_id", "") == id and bouton.is_visible_in_tree() and not bouton.is_queued_for_deletion(): return bouton
	return null

func lettre(id: String, action: String) -> bool:
	return app.route == "Réception" and not app.contextual_director.active() and reception().get("selected") == id and ligne(id) != null and visible("InboxTitle") != null and visible(action) != null

func courrier_presse(id: String, libelle: String) -> bool:
	var action := visible("InboxOpenPressInvitation") as Button
	return lettre(id, "InboxOpenPressInvitation") and action.text == libelle and not action.disabled

func salle_par_courrier(id: String, panneau: String) -> bool:
	return (
		app.route == "Réception" and reception().get("selected") == id
		and app.get_meta("press_mail_origin", "") == id
		and app.contextual_director.kind == "press" and visible(panneau) != null
		and not app.root_content.is_visible_in_tree()
	)

func rouge() -> bool:
	if not check(app.primary_text() == "ACTION À FAIRE", "Le bouton affiche ACTION À FAIRE"): return false
	return await clic("ImmersiveContinue")

func presse() -> Dictionary:
	return app.model.clubLife.press

func rendez_vous() -> Dictionary:
	var scene: Variant = app.model.clubLife.clubMeetings.scene
	return scene if scene is Dictionary else {}

func archiver(id: String) -> bool:
	var bouton := visible("InboxToggleArchive") as Button
	if not check(bouton != null and bouton.text == "Archiver" and not bouton.tooltip_text.to_lower().contains("traité"), "Archiver ne promet pas de traiter le courrier obligatoire"): return false
	if not await clic("InboxToggleArchive"): return false
	return await attendre(func(): return reception().marks.get(id, {}).get("archived", false) and ligne(id) == null, "Courrier rangé et masqué dans la boîte principale")

func ouvrir_archives() -> bool:
	if not await attendre(func(): return visible("InboxSubject") != null, "Le menu Sujet est disponible"): return false
	var sujet := visible("InboxSubject") as OptionButton
	var archives := -1
	for index in sujet.item_count:
		if sujet.get_item_text(index).begins_with("Archives"): archives = index
	if not check(archives >= 0, "Le menu Sujet propose les Archives"): return false
	sujet.select(archives)
	sujet.item_selected.emit(archives)
	return true

func archiver_convocation(id: String) -> bool:
	app._show_press_inbox()
	if not await attendre(func(): return ligne(id) != null, "La convocation est présente dans la boîte"): return false
	ligne(id).pressed.emit()
	if not await attendre(func(): return courrier_presse(id, "Ouvrir la conférence"), "La convocation est affichée avant archivage"): return false
	if not await archiver(id): return false
	# Choix d'un autre courrier dans la boîte avant de rouvrir la convocation rangée.
	var autre: Button
	for bouton: Button in app.body.find_children("*", "Button", true, false):
		if bouton.has_meta("message_id") and bouton.get_meta("message_id") != id and bouton.is_visible_in_tree():
			autre = bouton
			break
	if not check(autre != null, "Un autre courrier est disponible"): return false
	var autre_id := str(autre.get_meta("message_id"))
	autre.pressed.emit()
	return await attendre(func(): return reception().get("selected") == autre_id and visible("InboxOpenPressInvitation") == null, "La lettre ordinaire est affichée")

func publiee(id: String, reunion: String) -> bool:
	return rendez_vous().get("id") == reunion and rendez_vous().get("completed", false) and presse().get("lastOutcome") is Dictionary and presse().lastOutcome.get("invitationId") == id

func presse_et_relecture() -> bool:
	if not await Flow.command_wait(app, self, check, "new_career", {"mode":"world-champ", "club":102, "start":"premiers-clubs"}): return false
	if not await Flow.reach_press_conference(app, self, check): return false
	if not check(rendez_vous().get("kind") == "press", "Rendez-vous de presse d'arrivée en cours"): return false
	var reunion := str(rendez_vous().id)
	var id := str(presse().conference.invitationId)
	var semaine := int(app.model.meta.week)
	var questions: Array = presse().conference.questions.duplicate(true)
	if not check(not id.is_empty() and not questions.is_empty(), "Invitation et questions réelles"): return false
	if not await archiver_convocation(id) or not await clic("ContextualOpenPress"): return false
	if not await attendre(func(): return salle_par_courrier(id, "PressQuestion"), "Le bandeau ouvre la salle par la convocation archivée"): return false
	# La salle en attente bloque la navigation. Reprendre le rendez-vous sans répondre pour essayer aussi le bouton rouge.
	if not await Flow.command_wait(app, self, check, "save"): return false
	await arreter()
	if not await demarrer(): return false
	if app.route == "Accueil" and not await clic("EntryResume"): return false
	if not check(rendez_vous().get("id") == reunion and not rendez_vous().get("completed", false), "Le rendez-vous attend toujours ses réponses après reprise"): return false
	# Les marques de la Réception survivent au redémarrage : la convocation est déjà rangée. On la rouvre depuis les Archives, puis on la range de nouveau.
	if not await attendre(func(): return reception().get("marks", {}).get(id, {}).get("archived", false), "La convocation reste rangée après la reprise"): return false
	app._show_press_inbox()
	if not await ouvrir_archives(): return false
	if not await attendre(func(): return ligne(id) != null, "La convocation rangée est présente dans les Archives"): return false
	ligne(id).pressed.emit()
	if not await attendre(func(): return reception().get("selected") == id and visible("InboxToggleArchive") != null and (visible("InboxToggleArchive") as Button).text == "Désarchiver", "La convocation rangée propose de la désarchiver"): return false
	if not await clic("InboxToggleArchive"): return false
	if not await attendre(func(): return not reception().marks.get(id, {}).get("archived", false), "La convocation est rouverte"): return false
	if not await archiver_convocation(id): return false
	app._navigate("Bureau")
	if not await rouge(): return false
	if not await attendre(func(): return salle_par_courrier(id, "PressQuestion"), "Le rouge ouvre la salle par la convocation archivée"): return false
	if not check(reception().get("folder") == 3 and reception().marks.get(id, {}).get("archived", false), "La convocation reste sélectionnée dans les Archives"): return false
	for question: Dictionary in questions:
		if not await clic("PressAnswer_%s_%s" % [question.id, question.answers[0].id]): return false
	if not await attendre(func(): return not app.waiting and publiee(id, reunion) and visible("PressReturn") != null, "Réponses publiées avant clôture", 300000): return false
	var historique := int(presse().history.size())
	var declaration := str(questions[0].answers[0].text)
	if not await Flow.command_wait(app, self, check, "save"): return false
	await arreter()
	if not await demarrer(): return false
	if not check(publiee(id, reunion), "Le worker rechargé conserve le rendez-vous publié et non clôturé"): return false
	if app.route == "Accueil" and not await clic("EntryResume"): return false
	app._navigate("Bureau")
	if not await rouge(): return false
	if not await attendre(func(): return salle_par_courrier(id, "PressOutcomeHeadline"), "Après rechargement, le rouge ouvre le compte rendu par la lettre publiée"): return false
	if not await clic("PressReturn"): return false
	if not await attendre(func(): return not app.waiting and rendez_vous().get("id") != reunion, "La clôture libère le rendez-vous", 300000): return false
	if not await Flow.play_to_result(app, self, check): return false
	if not await Flow.finish_match_week(app, self, check, semaine): return false
	if not check(int(presse().context.week) != int(presse().lastOutcome.context.week) and presse().lastOutcome.invitationId == id, "La semaine du dernier reçu diffère de la semaine courante"): return false
	app._navigate("Réception")
	# Elle est rangée depuis le début et la mémoire des marques la garde : on la retrouve dans les Archives.
	if not check(reception().get("marks", {}).get(id, {}).get("archived", false), "La convocation publiée reste rangée"): return false
	if not await ouvrir_archives(): return false
	if not await attendre(func(): return ligne(id) != null, "La convocation publiée est présente dans la boîte"): return false
	ligne(id).pressed.emit()
	if not await attendre(func(): return courrier_presse(id, "Consulter le compte rendu"), "Le courrier publié propose son compte rendu"): return false
	if not await clic("InboxOpenPressInvitation"): return false
	var semaine_recue := "semaine %d" % (int(presse().lastOutcome.context.week) + 1)
	var compte_rendu := func():
		var date_affichee := visible("PressSaisonTexte") as Label
		if date_affichee == null or not date_affichee.text.ends_with(semaine_recue): return false
		if visible("PressOutcomeHeadline") == null or visible("PressReturn") == null: return false
		var vue: Control = app.contextual_director.view
		return vue.find_children("*", "Label", true, false).any(func(label: Label): return label.is_visible_in_tree() and label.text == declaration)
	if not await attendre(compte_rendu, "Le bilan et la déclaration choisie sont lisibles une semaine plus tard"): return false
	if not await clic("PressReturn"): return false
	if not await attendre(func(): return not app.contextual_director.active() and app.route == "Réception", "Le compte rendu se referme sur le courrier"): return false
	return check(presse().history.size() == historique, "Relire ne republie aucune réponse")

func selection_archivee() -> bool:
	# Projection ciblée, comme godot-reception-hub.gd. L'interface archive elle-même le courrier.
	var projection: Dictionary = app.model.duplicate(true)
	var jour := str(projection.meta.calendarToday)
	var rencontre := {"id":"courrier-test", "date":jour, "homeId":"FRA", "awayId":"IRE"}
	var match_id := "match-day/" + str(rencontre.id)
	var mail := {"id":match_id, "kind":"international_match_day", "date":jour, "title":"Match de sélection du jour", "body":"La rencontre attend sa feuille.", "action":"international", "nation":"FRA"}
	projection.international.role = "nation"
	projection.international.nation = "FRA"
	projection.international.currentManagedFixture = rencontre
	projection.international.mail = [mail, {"id":"autre", "kind":"callup", "date":jour, "title":"Autre convocation", "body":"Le groupe est annoncé.", "action":"international", "nation":"FRA"}]
	app._receive_model(projection)
	# Le parcours de presse a laissé la Réception sur les Archives. La projection ne remettait la boîte principale que
	# par hasard (dernière commande = avance) ; un rendez-vous du club réglé en fin de semaine change cette commande.
	# Le manager passe par le menu, qui ouvre toujours la vue générale (règle du 05/12/2026).
	app._navigate_menu("Réception")
	var id := "international:" + match_id
	if not await attendre(func(): return ligne(id) != null, "Le courrier du match est présent"): return false
	ligne(id).pressed.emit()
	if not await attendre(func(): return lettre(id, "InboxOpenInternational"), "La lettre de match est affichée"): return false
	if not await archiver(id): return false
	app._navigate("Réglages")
	if not await rouge(): return false
	if not await attendre(func(): return lettre(id, "InboxOpenInternational"), "Le rouge rouvre la lettre de match archivée"): return false
	return check(reception().marks.get(id, {}).get("archived", false) and app.primary_text() == "ACTION À FAIRE", "La lettre reste archivée et le match reste à traiter")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	if await demarrer():
		check(await presse_et_relecture(), "Parcours de presse terminé")
		if failures.is_empty(): check(await selection_archivee(), "Parcours du match archivé terminé")
	if is_instance_valid(app): await arreter()
	if failures.is_empty(): print("Bouton rouge et courrier Godot · %d contrôles réussis" % checks)
	quit(0 if failures.is_empty() else 1)
