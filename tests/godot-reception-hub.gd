extends SceneTree

var app: Control
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if condition: return
	failures += 1
	printerr("FAIL: ", message)

func settle() -> void:
	for frame in 6: await process_frame

func wait_worker() -> void:
	var deadline := Time.get_ticks_msec() + 25000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline:
		await process_frame
	await settle()
	check(not app.waiting and app.bridge.last_response_ok, "Réponse du moteur : " + app.last_command)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_worker()
	app._command("new_career", {"mode":"world-champ", "club":102}, "Bureau")
	await wait_worker()
	# Plus de conférence : le rendez-vous d'arrivée de la direction occupe l'écran ; réglé comme le joueur avant la Réception.
	for step in 6:
		var scene: Variant = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
		if not scene is Dictionary: break
		if not scene.get("completed", false) and scene.get("ackAllowed", false):
			app._command("club_meeting_ack", {"meetingId": scene.get("id")})
			await wait_worker()
			scene = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
		if scene is Dictionary and scene.get("completed", false):
			app._command("club_meeting_continue", {"meetingId": scene.get("id")})
			await wait_worker()
		else: break
	await settle()
	check(app.route == "Réception", "Une nouvelle carrière arrive en Réception")
	check(app.find_child("InboxOpenPressInvitation", true, false) == null, "Aucune conférence à ouvrir depuis la Réception")
	var selections_visible := app.find_child("Nav_Sélections", true, false) != null
	check(selections_visible == (app.model.get("international") is Dictionary),
		"Les sélections apparaissent lorsque le moteur les projette")
	app._navigate("Bureau")
	await settle()
	check(app.route == "Bureau", "Le Bureau reste consultable")
	app._navigate("Calendrier")
	var next: Dictionary = app.model.duplicate(true)
	next.international = {"mail":[]}
	app.last_command = "advance_day"
	app._receive_model(next)
	await settle()
	check(app.route == "Calendrier", "Un jour ordinaire laisse le joueur sur sa page")
	var mail := {"id":"callup:2026-08-19:FRA", "kind":"callup", "title":"Convocation française",
		"body":"Un joueur est appelé.", "date":"2026-08-19", "action":"international", "nation":"FRA"}
	next = next.duplicate(true)
	next.international.mail = [mail, mail.duplicate(true)]
	app._receive_model(next)
	await settle()
	check(app.route == "Réception", "Une nouvelle convocation ramène à la Réception")
	var rows: Array = app.Immersive.Reception._messages(app).filter(func(message: Dictionary):
		return message.get("international_event", {}).get("id") == mail.id)
	check(rows.size() == 1, "La convocation apparaît une seule fois")
	check(app.find_child("InboxOpenInternational", true, false) != null, "Le courrier de convocation propose son lien")
	check(app.primary_button.text == "CONTINUER" and not app.primary_button.disabled, "La convocation laisse l’avance disponible")
	var action := app.find_child("InboxOpenInternational", true, false) as Button
	if action != null: action.pressed.emit()
	await settle()
	check(app.route == "Sélections" and app.find_child("InternationalSelections", true, false) != null, "Le courrier ouvre l’écran des sélections")
	app._navigate("Calendrier")
	app._receive_model(next)
	await settle()
	check(app.route == "Calendrier", "Un courrier déjà reçu ne rouvre pas la Réception")
	var job := {"id":"job:FRA", "kind":"national_job", "title":"Poste disponible",
		"body":"La sélection recherche un entraîneur.", "date":"2026-08-20", "action":"national_job", "nation":"FRA"}
	next = next.duplicate(true)
	next.international.jobs = [{"nation":"FRA", "name":"France"}]
	next.international.mail.push_front(job)
	app._receive_model(next)
	await settle()
	rows = app.Immersive.Reception._messages(app).filter(func(message: Dictionary): return message.has("international_event"))
	check(rows.size() == 2 and rows[0].international_event.id == job.id, "Le courrier international le plus récent apparaît en premier")
	action = app.find_child("InboxOpenInternational", true, false) as Button
	if action != null: action.pressed.emit()
	await settle()
	var tabs := app.find_child("InternationalTabs", true, false) as TabContainer
	check(tabs != null and tabs.current_tab == 2 and tabs.get_tab_title(2) == "Offres", "Le courrier d’offre ouvre les offres")
	# Le choix du rôle est derrière l'action de la ligne du poste (accord de Léo via le directeur, 30/11) ; un poste « en place » n'en a pas.
	var poste := app.find_child("OffrePays_FRA", true, false) as Button
	if poste != null:
		poste.pressed.emit()
		await settle()
	check(app.find_child("NationalJobDual_FRA", true, false) != null, "L’offre expose la prise de poste mixte")
	var calque_offre := app.get_node_or_null("SelectionsPetiteFenetre")
	if calque_offre != null: calque_offre.queue_free()
	await settle()
	next = next.duplicate(true)
	next.international.role = "nation"
	next.international.nation = "FRA"
	next.international.teams = [{"id":"FRA", "name":"France", "flagCode":"fr"}, {"id":"IRE", "name":"Irlande", "flagCode":"ie"}]
	next.international.currentManagedFixture = {"id":"fixture:test", "date":"2026-08-17", "homeId":"FRA", "awayId":"IRE"}
	next.international.editions = [{"id":"tournament:test", "name":"Tournoi test", "fixtures":[next.international.currentManagedFixture]}]
	app._receive_model(next)
	await settle()
	check(app.find_child("Nav_Bureau", true, false) == null and app.find_child("Nav_Effectif", true, false) == null,
		"Une carrière de sélectionneur masque le club simulé")
	check(app.primary_button.text == "ACTION À FAIRE" and app.continue_block().is_empty(), "Le match international du jour pilote l’action principale (courrier obligatoire : bouton rouge « ACTION À FAIRE »)")
	app._navigate("Calendrier")
	await settle()
	check(app.find_child("InternationalCalendar", true, false) != null, "Le calendrier de sélection affiche les échéances internationales")
	app._navigate("Bureau")
	check(app.route == "Calendrier", "La navigation directe protège le club simulé")
	app._navigate("Création")
	await settle()
	var role := app.find_child("CreationChooseRole", true, false) as Button
	check(role != null, "L’atelier propose le choix de rôle si le moteur fournit des sélections")
	if role != null:
		role.pressed.emit()
		await settle()
		var dialog := app.get_node_or_null("CreationRoleDialog") as ConfirmationDialog
		var roles := app.find_child("CreationCareerRole", true, false) as OptionButton
		var nations := app.find_child("CreationCareerNation", true, false) as OptionButton
		check(dialog != null and roles != null and nations != null, "Le choix de rôle présente les nations disponibles")
		if dialog != null and roles != null and nations != null:
			roles.select(2)
			roles.item_selected.emit(2)
			nations.select(0)
			dialog.confirmed.emit()
			await settle()
			var start := app.find_child("CreationStart", true, false) as Button
			check(start != null and not start.disabled and start.text.contains("France"),
				"Le choix sélection seule permet de démarrer sans club")
			check(app.find_child("CreationNationalDossier", true, false) != null and app.find_child("CreationClubsScroll", true, false) == null,
				"La création de sélection affiche le mandat et retire la liste des clubs")
	print("Réception centrale : ", failures, " échec(s)")
	await app._close(0 if failures == 0 else 1)
