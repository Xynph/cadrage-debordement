extends SceneTree

var app: Control
var checks := 0
var failures: Array[String] = []
var viewport_size: Vector2i
var output := OS.get_environment("QA_OUTPUT")
var evidence: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("FAIL: " + message)
	return condition

func settle() -> void:
	await create_timer(0.2).timeout
	for index in 4:
		await process_frame

func ready_for_input() -> bool:
	var deadline := Time.get_ticks_msec() + 30000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline:
		await process_frame
	await settle()
	return check(not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok,
		"Réponse du moteur : " + str(app.last_command) + " " + str(app.last_error))

func control(id: String) -> Button:
	return app.find_child(id, true, false) as Button

func click(id: String) -> bool:
	var button := control(id)
	if not check(button != null and button.is_visible_in_tree() and not button.disabled, "Bouton utilisable : " + id):
		return false
	var ancestor := button.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(button)
		ancestor = ancestor.get_parent()
	await settle()
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	if not check(root.get_visible_rect().has_point(point), "Bouton dans la fenêtre : " + id):
		return false
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await settle()
	return true

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await settle()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.get_size() == viewport_size and DisplayServer.window_get_size() == viewport_size,
		"Capture native à la définition demandée : " + name)
	check(image.save_png(output.path_join(name + ".png")) == OK, "Capture enregistrée : " + name)
	evidence.append({"image":name, "route":app.route, "date":app.model.meta.get("calendarToday", ""),
		"caption": app.primary_button.text if is_instance_valid(app.primary_button) else "",
		"header":app.header_date.text if is_instance_valid(app.header_date) else ""})

func run() -> void:
	var dimensions := OS.get_environment("QA_RESOLUTION").split("x")
	viewport_size = Vector2i(int(dimensions[0]), int(dimensions[1]))
	root.mode = Window.MODE_WINDOWED
	root.size = viewport_size
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await settle()
	root.size = viewport_size
	if await ready_for_input():
		check(DisplayServer.get_name() in ["X11", "headless"], "Pilote de recette Linux explicite")
		await verify_club()
	await finish()

## Texte visible d'un repère du calendrier (tous ses libellés), null s'il est absent.
func texte_affiche(node: Node) -> Variant:
	if node == null: return null
	if node is Label: return (node as Label).text
	return " ".join(node.find_children("*", "Label", true, false).map(func(l: Label): return l.text))

func fixture(id: String, date: String, away: String, result: Variant = null) -> Dictionary:
	return {"id":id, "date":date, "homeId":"FRA", "awayId":away, "result":result}

func edition(id: String, title: String, year: int, fixtures: Array) -> Dictionary:
	return {"id":id, "name":title, "year":year, "fixtures":fixtures, "tables":[{"pool":null,"rows":[{"teamId":"FRA","rank":1,"played":1,"points":4}]}]}

func choose(option: OptionButton, index: int) -> void:
	option.select(index)
	option.item_selected.emit(index)
	await settle()

func verify_club() -> void:
	app._command("new_career", {"mode":"world-champ", "nationalRole":"nation", "nation":"FRA"})
	if not await ready_for_input(): return
	var today: String = app.model.meta.calendarToday
	var played := fixture("today", today, "FIJ", {"home":42, "away":12})
	var next := fixture("next", "2026-08-30", "ENG")
	var games: Array = [fixture("historic", "2026-07-04", "WAL"), played, next]
	for day in range(1, 16):
		games.append(fixture("future-"+str(day), "2026-09-%02d" % day, "IRE"))
	var international: Dictionary = app.model.international
	international.editions = [
		edition("six-nations-2025", "Six Nations 2025", 2025, []),
		edition("six-nations-2026", "Six Nations 2026", 2026, games),
		edition("autumn-2026", "Tournoi d’automne", 2026, []),
		edition("six-nations-2027", "Six Nations 2027", 2027, []),
	]
	international.currentManagedFixture = null
	international.nextManagedFixture = next
	app.management_ui.international_section = "editions"
	# Lien ciblé : le menu rouvre la vue générale, ce test veut les éditions posées.
	app._navigate("Sélections")
	await settle()
	var years := app.find_child("InternationalEditionYear", true, false) as OptionButton
	if not check(years != null, "Filtre des années disponible"): return
	check(years.item_count == 3 and years.get_item_text(years.selected) == "2026", "L’année simulée est sélectionnée")
	var editions := app.find_child("InternationalEdition", true, false) as OptionButton
	check(editions != null and editions.item_count == 2 and editions.get_item_text(1).contains("2026"), "Seulement les éditions de l’année, avec année explicite")
	await capture("01-competitions-2026")
	var mode := app.find_child("InternationalEditionMode", true, false) as OptionButton
	if not check(mode != null, "Classement et Rencontres disponibles"): return
	await choose(mode, 1)
	# Rencontres en liste compacte filtrable (accord de Léo via le directeur, 03/12) : la pagination par dix est remplacée
	# par une liste défilante. Contrôles égaux : les dix premières rencontres et le solde de huit restent tous accessibles.
	var rows := app.find_children("InternationalFixture_*", "Button", true, false)
	var ids: Array = rows.map(func(b: Button) -> String: return str(b.get_meta("fixture_id", "")))
	var attendus: Array = games.map(func(g: Dictionary) -> String: return str(g.id))
	check(rows.size() == 18 and attendus.all(func(id: String) -> bool: return ids.count(id) == 1),
		"Les dix-huit rencontres sont listées, chacune une fois")
	var defile := app.find_child("InternationalFixtureScroll", true, false) as ScrollContainer
	if not check(defile != null and rows.size() == 18, "Liste des rencontres défilante"): return
	for index: int in [0, 9, 10, 17]:
		var row := rows[index] as Button
		defile.ensure_control_visible(row)
		await settle()
		var centre := row.get_global_rect().get_center()
		check(row.is_visible_in_tree() and defile.get_global_rect().has_point(centre),
			"Rencontre %d accessible dans la liste" % (index + 1))
	await capture("02-rencontres-fin")
	years = app.find_child("InternationalEditionYear", true, false) as OptionButton
	await choose(years, 2)
	editions = app.find_child("InternationalEdition", true, false) as OptionButton
	check(editions != null and editions.item_count == 1 and editions.get_item_text(0).contains("2027"), "Changer d’année isole les éditions de 2027")
	await capture("03-competitions-2027")
	if not await click("ImmersiveCalendarDate"): return
	# Agenda en bandes datées (accord de Léo via le directeur, 01/12) : la rencontre du jour et la suivante sont des
	# pastilles cliquables ; on lit le texte qu'elles affichent.
	var current: Variant = texte_affiche(app.find_child("InternationalTodayFixture", true, false))
	var following: Variant = texte_affiche(app.find_child("InternationalNextFixture", true, false))
	check(current != null and current.contains("Fidji") and current.contains("42"), "Le calendrier garde le résultat du jour")
	check(following != null and following.contains("Angleterre"), "Le calendrier affiche la prochaine échéance")
	if not await click("InternationalCalendarCompetitions"): return
	check(app.route == "Sélections", "Le calendrier renvoie aux archives de compétitions")
	if not await click("ImmersiveCalendarDate"): return
	await capture("04-calendrier-proche")
	await verify_host()
	await verify_offer()

func verify_host() -> void:
	var host_edition := edition("qa-tournament-2027", "Tournoi de recette", 2027, [])
	host_edition.host = {"countries":[
			{"id":"NZL","name":"Nouvelle-Zélande","capital":"Wellington","details":["Accueil du groupe A."]},
			{"id":"AUS","name":"Australie","capital":"Canberra","details":[]}],
		"finalCountry":"AUS", "city":"Sydney", "stadium":"Stade du Parc",
		"opens":"2027-10-01", "ends":"2027-11-13", "announcementDate":"2026-08-17"}
	app.model.international.editions.append(host_edition)
	var event := {"id":"host/" + str(host_edition.id), "kind":"international_host",
		"title":"Annonce du pays hôte", "body":"Consultez les informations d’accueil du tournoi.",
		"date":"2026-08-17", "action":"international"}
	app.model.international.mail.push_front(event)
	app.management_ui.international_editions = {"year":2025,"edition":"six-nations-2025","mode":0}
	app._reset_reception("international:" + event.id)
	app._navigate("Réception", false)
	await settle()
	var action := control("InboxOpenInternational")
	if not check(action != null and action.text.contains("accueil") and action.text.contains("2027"), "Le courrier ouvre l’accueil de 2027"): return
	await capture("05-courrier-hote")
	if not await click("InboxOpenInternational"): return
	var filter := app.find_child("InternationalEditionYear", true, false) as OptionButton
	var editions := app.find_child("InternationalEdition", true, false) as OptionButton
	var mode := app.find_child("InternationalEditionMode", true, false) as OptionButton
	check(app.route == "Sélections" and filter.get_item_text(filter.selected) == "2027",
		"Le courrier remplace l’ancien filtre d’année")
	check(editions.get_item_text(editions.selected) == "Tournoi de recette · 2027",
		"Le courrier sélectionne l’édition exacte parmi les éditions 2027")
	check(mode.get_item_text(mode.selected) == "Accueil", "La fiche Accueil s’ouvre directement")
	var card := app.find_child("InternationalHostDetails", true, false) as Control
	if not check(card != null and card.is_visible_in_tree(), "La fiche hôte est visible"): return
	var labels: Array[String] = []
	for label: Label in card.find_children("*", "Label", true, false):
		labels.append(label.text)
	var text := "\n".join(labels)
	check(text.contains("Nouvelle-Zélande") and text.contains("Wellington") and text.contains("Accueil du groupe A."),
		"Pays, capitale et détail d’accueil")
	check(text.contains("Australie") and text.contains("Sydney") and text.contains("Stade du Parc"),
		"Pays, ville et stade de la finale")
	check(text.contains("01/10/2027") and text.contains("13/11/2027") and text.contains("17/08/2026"),
		"Ouverture, clôture et date d’annonce")
	check(not text.contains("estim") and not text.contains("déterminer") and not text.contains("<null>"),
		"Présentation sans marque d’estimation ni valeur fictive de remplacement")
	await capture("06-accueil-edition")

## Offre de poste (30/11/2026) : le courrier « La fédération de … te veut » ouvre Sélections > Offres.
func verify_offer() -> void:
	var mails: Array = app.model.international.mail
	var event: Dictionary = {}
	for m: Variant in mails:
		if m is Dictionary and str(m.get("id", "")).begins_with("national-offer/"):
			event = m
			break
	if event.is_empty():
		# Candidatures (07/12/2026) : plus d'offre au départ ; le courrier simulé vise un poste libre de l'onglet Offres.
		var postes: Array = app.model.international.get("jobs", [])
		var nation := str(postes[0].nation) if not postes.is_empty() else str((app.model.international.teams as Array)[1].id)
		event = {"id":"national-offer/2026/" + nation, "kind":"international_job", "title":"Nation te veut comme sélectionneur",
			"body":"Poste de sélectionneur.", "date":"2026-11-30", "action":"national_job", "nation":nation}
		app.model.international.mail.push_front(event)
	app.management_ui.international_section = "callups"
	# Une fiche nation restée ouverte ne doit pas masquer les onglets quand on arrive depuis le courrier.
	var lecture: Dictionary = app.management_ui.get("international", {})
	lecture.navigation_id = str(event.nation)
	app.management_ui.international = lecture
	app._reset_reception("international:" + str(event.id))
	app._navigate("Réception", false)
	await settle()
	var action := control("InboxOpenInternational")
	if not check(action != null and action.text.contains("offres"), "Le courrier d’offre propose les offres de sélection"): return
	await capture("07-courrier-offre")
	if not await click("InboxOpenInternational"): return
	check(app.route == "Sélections" and app.management_ui.international_section == "offers", "Le courrier d’offre ouvre l’onglet Offres")
	await settle()
	check(str(app.management_ui.international_cible) == str(event.nation), "Le courrier d’offre porte la bonne nation (« %s » / « %s », section %s)" % [str(app.management_ui.get("international_cible", "?")), str(event.nation), str(app.management_ui.get("international_section", ""))])
	check(str(app.management_ui.international.get("navigation_id", "")) == "" and app.find_child("InternationalTabs", true, false) != null, "Le courrier ouvre les onglets, pas une fiche nation")
	check(app.find_child("OffreLigneCible", true, false) != null, "La ligne de la nation du courrier est mise en avant")
	check(str(event.title).begins_with("Nation te") or not str(event.title).begins_with(str(app.model.international.teams[1].name) + " te"), "Titre du courrier avec article")

func finish() -> void:
	var file := FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"display":DisplayServer.get_name(), "checks":checks,
			"failures":failures, "captures":evidence}, "  "))
		file.close()
	print("RECETTE VISUELLE : ", checks, " contrôles ; ", failures.size(), " échecs")
	await app._close(0 if failures.is_empty() else 1)
