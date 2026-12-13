extends RefCounted
## Complement to the shared Analysis/Club replay: no setup, worker command or
## profile copy here. The caller owns one checkpoint, one baseline and timeout.
const Office = preload("res://ui/immersive08/office.gd")
const Agenda = preload("res://ui/immersive08/calendar_agenda.gd")

static func _closed(window: Variant) -> bool:
	return not is_instance_valid(window) or not window.visible

static func _next_fixture(model: Dictionary) -> Dictionary:
	var current: Variant = model.get("next")
	if current is Dictionary and not current.is_empty(): return current
	var announced := Office.P.next_nationale_fixture(model)
	return announced if not announced.is_empty() else Office.P.next_scheduled_fixture(model)

## Commandes envoyées au moteur depuis `requests` (valeur de bridge._next_id au départ).
static func sent_since(app: Control, requests: int) -> PackedStringArray:
	var count: int = int(app.bridge._next_id) - requests
	if count <= 0: return PackedStringArray()
	return app.bridge.sent_commands.slice(maxi(0, app.bridge.sent_commands.size() - count))

## Un lien de lecture ne peut demander au moteur que des lectures déclarées sans effet (READ_ONLY_COMMANDS,
## ex. la fiche d'un club) : aucune décision, aucune écriture.
static func reads_only(app: Control, requests: int) -> bool:
	var sent := sent_since(app, requests)
	if sent.size() != int(app.bridge._next_id) - requests: return false
	for command: String in sent:
		if not command in app.READ_ONLY_COMMANDS: return false
	return true

static func _unavailable(harness: SceneTree, id: String, reason: String) -> void:
	harness.visits.append({"name":id,"scope":"office","available":false,"reason":reason})

static func _back_from_dialog(harness: SceneTree, window: Window, label: String) -> bool:
	await harness.key(KEY_LEFT, true)
	var returned: bool = _closed(window) and not harness.nav._blocked()
	harness.check(_closed(window), "Bureau · Back masque ou libère le lecteur · " + label)
	harness.check(not harness.nav._blocked(), "Bureau · navigation disponible après Back · " + label)
	return returned

## Ligne d'une rencontre dans le bloc Calendrier du Bureau (aide accessible « Adversaire · jj/mm »).
static func _calendar_row(app: Control, fixture: Dictionary) -> Button:
	var iso := str(fixture.get("date", ""))
	if iso.length() < 10: return null
	var wanted: String = Office.G.club_name(Office.fixture_opponent(app.model, fixture)) + " · " + iso.substr(8, 2) + "/" + iso.substr(5, 2)
	for row: Button in app.root_content.find_children("OfficeCalendrier*", "Button", true, false):
		if row.is_visible_in_tree() and row.accessibility_name == wanted: return row
	return null

static func run(harness: SceneTree, expected_fixture: String) -> void:
	var app: Control = harness.app
	# Do not hide an upstream Back failure by switching the route behind a modal.
	if harness.nav._blocked():
		harness.check(false, "Bureau · le scope attend un vrai retour hors du lecteur précédent")
		return
	var requests: int = app.bridge._next_id
	app._navigate("Bureau")
	await harness.settle()
	harness.check(app.route == "Bureau" and harness.found("ImmersiveOffice") != null, "Bureau · vraie page du client reçue")
	await harness.capture("bureau-liens-reels-2560")
	var fixture := _next_fixture(app.model)
	var opponent := Office.fixture_opponent(app.model, fixture)
	# Bureau C2 (08/12/2026) : le bloc « Prochain adversaire » porte un lien vers le club (aucun pour un amical).
	if not fixture.is_empty() and not opponent.is_empty() and str(fixture.get("competitionId", "")) != "amical":
		var source: Button = harness.found("OfficeOpponentFileAction") as Button
		harness.check(source != null and source.accessibility_name == Office.G.club_name(opponent), "Bureau · prochain adversaire publié lié au bon club")
		if source == null: return
		await harness.reveal(source)
		var before_scroll: int = app.body_scroll.scroll_vertical
		var source_name := str(source.name)
		await harness.activate(source, true)
		# Fiche du club (page « Fiche club », lecture moteur `club_sheet`), 14/11/2026.
		var until := Time.get_ticks_msec() + 30000
		while (app.waiting or harness.found("ClubSheetLoading") != null) and Time.get_ticks_msec() < until: await harness.process_frame
		await harness.settle()
		harness.check(app.route == "Fiche club" and int(app.management_ui.get("club_sheet", {}).get("id", -1)) == int(opponent.id) and harness.found("FicheClub") != null, "Bureau · clic réel vers la fiche du club adverse du prochain match")
		await harness.key(KEY_LEFT, true)
		harness.check(not harness.nav._blocked(), "Bureau · navigation disponible après Back · prochain adversaire")
		source = harness.found(source_name) as Button
		harness.check(app.route == "Bureau" and source != null and source.is_visible_in_tree() and source.has_focus() and app.body_scroll.scroll_vertical == before_scroll, "Bureau · retour exact au prochain adversaire, focus et défilement")
	else:
		_unavailable(harness, "OfficeNextOpponent", "Aucune fixture annoncée avec adversaire du club géré dans ce checkpoint")
	if Agenda.valid_date(fixture.get("date")):
		# La date en lien est la ligne de la rencontre dans le bloc Calendrier ; le jour ouvert est contrôlé plus bas.
		var date_link := _calendar_row(app, fixture)
		harness.check(date_link != null, "Bureau · date publiée liée à sa ligne de calendrier")
		if date_link == null: return
		var date_name := str(date_link.name)
		await harness.reveal(date_link)
		var before_scroll: int = app.body_scroll.scroll_vertical
		await harness.activate(date_link)
		# #1778 : le programme est le calendrier d’entraînement (onglet 0, deux semaines), ouvert sur le mois et le jour entouré.
		var programme: Dictionary = app.management_ui.get("immersive_training", {})
		harness.check(app.route == "Préparation" and int(programme.get("tab", -1)) == 0 and str(programme.get("mois", "")) == str(fixture.date).substr(0, 7) and str(programme.get("cal_jour", "")) == str(fixture.date), "Bureau · Entrée ouvre le programme du mois au jour annoncé")
		await harness.key(KEY_LEFT, true)
		date_link = harness.found(date_name) as Button
		harness.check(app.route == "Bureau" and date_link != null and date_link.has_focus() and app.body_scroll.scroll_vertical == before_scroll, "Bureau · Back de calendrier conserve date source, focus et scroll")
	else:
		_unavailable(harness, "OfficeCalendrier", "Aucune date ISO publiée pour la prochaine rencontre ; semaine seule laissée en texte")
	# Les alertes physiques sont les lignes du bloc Infirmerie (indisponibles puis fatigués).
	var id := "OfficeInfirmerie1"
	var alert: Button = harness.found(id) as Button
	if alert != null:
		var nom := alert.accessibility_name.get_slice(" · ", 0)
		var concernes: Array = app.model.get("squad", []).filter(func(candidate: Dictionary): return str(candidate.get("name", "")) == nom).map(func(candidate: Dictionary): return str(candidate.id))
		harness.check(not concernes.is_empty(), "Bureau · vraie alerte physique publiée liée à un joueur de l'effectif")
		await harness.reveal(alert)
		var before_scroll: int = app.body_scroll.scroll_vertical
		await harness.activate(alert, true)
		harness.check(app.route == "Effectif" and app.selected_player in concernes and app.get_meta("immersive08_full_player", false), "Bureau · clic sur alerte ouvre la bonne fiche complète")
		await harness.key(KEY_LEFT, true)
		alert = harness.found(id) as Button
		harness.check(app.route == "Bureau" and alert != null and alert.has_focus() and app.body_scroll.scroll_vertical == before_scroll, "Bureau · retour à l'alerte exacte et à sa lecture")
	else:
		_unavailable(harness, "OfficeInfirmerie", "Aucun joueur à surveiller publié dans le checkpoint ; aucun faux cas de fatigue fabriqué")
	var played: Array = app.model.get("calendar", []).filter(func(candidate: Dictionary):
		return candidate.get("played", false) and str(candidate.get("id", "")) == expected_fixture)
	# Le bloc Calendrier montre les deux derniers résultats : la ligne de la rencontre ouvre sa page.
	var score: Button = _calendar_row(app, played[0]) if played.size() == 1 else null
	if score != null and not Office.score_reading_target(app, played[0]).is_empty():
		var score_id := str(score.name)
		await harness.reveal(score)
		var before_scroll: int = app.body_scroll.scroll_vertical
		await harness.activate(score)
		var detail: Control = harness.found("CompetitionFixtureDetails") as Control
		harness.check(detail != null and str(detail.get_meta("entity_id", "")) == expected_fixture, "Bureau · score ouvre la page de la rencontre concordante")
		if detail == null: return
		await harness.key(KEY_LEFT, true)
		score = harness.found(score_id) as Button
		harness.check(app.route == "Bureau" and score != null and score.is_visible_in_tree() and app.body_scroll.scroll_vertical == before_scroll, "Bureau · retour exact au score et à son défilement")
	else:
		_unavailable(harness, "OfficeCalendrier", "La rencontre attendue n'est pas un résultat de calendrier unique et concordant parmi les deux derniers du Bureau")
	harness.check(reads_only(app, requests), "Bureau · aucune requête worker par les liens hors lectures déclarées, sans action primaire ni préparation supplémentaire " + str(sent_since(app, requests)))
