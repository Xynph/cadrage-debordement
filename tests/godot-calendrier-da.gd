extends SceneTree
# Classements (variante 1 « Tableau et rendez-vous à droite », décision de Léo du 20/11/2026), carrière Monde réelle :
# tout ce qui ressemble à un lien en est un (club, rencontre, date, compétition, en-tête de colonne), aucune fenêtre ouverte
# système ouverte par un clic (la rencontre est une fenêtre ardoise posée sur la page, les archives une sous-page avec
# retour), au plus un aplat doré (Continuer le porte).
const Flow = preload("helpers/contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 6) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func finish() -> void:
	print("CALENDRIER DA : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func windows(node: Node) -> Array:
	var found: Array = []
	for child in node.get_children():
		if child is Window and child.visible and not child.is_queued_for_deletion(): found.append(child)
		found.append_array(windows(child))
	return found

func escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event, true)
	await settle()

func page() -> Control:
	return app.find_child("CarnetStandings", true, false) as Control

func fill_of(button: Button, state: String) -> Color:
	var style := button.get_theme_stylebox(state) as StyleBoxFlat
	return style.bg_color if style != null else Color(0, 0, 0, 0)

## Charte finale : au plus un aplat doré (fond de bouton) par page, Continuer (coque) portant le sien ; les boutons de la
## page sont des pilules (rayon >= 999) ; aucun bouton visible sans effet.
func check_buttons(label: String, racine: Node = null) -> void:
	var aplats := 0
	var morts: Array[String] = []
	for button: Button in (page() if racine == null else racine).find_children("*", "Button", true, false):
		if not button.is_visible_in_tree(): continue
		var dore := false
		for state in ["normal", "hover", "pressed"]:
			var fond := fill_of(button, state)
			if fond.a > .05 and (fond.is_equal_approx(Charte.OR) or fond.is_equal_approx(Charte.OR_VIF)): dore = true
		if dore: aplats += 1
		if not button.disabled and button.mouse_filter != Control.MOUSE_FILTER_IGNORE and button.get_signal_connection_list("pressed").is_empty(): morts.append(str(button.name))
	check(aplats == 0, label + " : aucun aplat doré dans la page, Continuer le porte seul (" + str(aplats) + ")")
	check(morts.is_empty(), label + " : aucun bouton sans effet " + str(morts))

## La fenêtre de la rencontre est posée sur l'application, au-dessus de la page.
func fenetre(nom: String) -> Node:
	return app.find_child(nom, true, false)

func click(button: Button) -> void:
	var nom := str(button.name)
	button.pressed.emit()
	await settle(10)
	check(windows(app).is_empty(), "Aucune fenêtre après le clic sur " + nom)

func touche(code: Key, ctrl := false, alt := false) -> void:
	for appuyee in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.ctrl_pressed = ctrl
		event.alt_pressed = alt
		event.pressed = appuyee
		root.push_input(event, true)
	await settle()

func dans_la_fenetre() -> bool:
	var cible := root.gui_get_focus_owner()
	var calque := fenetre("FenetreRencontrePage")
	return cible != null and calque != null and calque.is_ancestor_of(cible)

## Fenêtre ouverte depuis le Bureau et le Club : le clavier n'agit pas derrière et chaque fermeture rend le même écran.
func clavier_et_retour() -> void:
	var match_id := str(app.model.calendar[0].id)
	for route: String in ["Bureau", "Club"]:
		for geste: String in ["Échap", "croix", "clic à côté", "Alt+←"]:
			app._navigate(route)
			await settle(10)
			# Une requête du moteur encore en cours (machine lente) refuse l'ouverture : on attend la réponse, sans rien changer à ce qui est vérifié.
			await wait_idle()
			var cas := "Depuis %s, %s" % [route, geste]
			var page_avant: int = app.root_content.get_instance_id()
			check(app.navigation_controller.open_entity({"kind": "fixture", "id": match_id}), cas + " : la rencontre s'ouvre")
			await settle(10)
			check(app.route == route and fenetre("CompetitionFixtureDetails") != null, cas + " : la fenêtre se pose sur l'écran (" + app.route + ")")
			if geste == "Échap":
				var jour := str(app.model.meta.get("calendarToday", ""))
				await touche(KEY_J, true)
				check(not app.waiting and str(app.model.meta.get("calendarToday", "")) == jour, cas + " : Ctrl+J n'avance pas")
				await touche(KEY_K, true)
				check(dans_la_fenetre(), cas + " : Ctrl+K ne sort pas de la fenêtre")
				await touche(KEY_RIGHT, false, true)
				check(app.route == route and fenetre("CompetitionFixtureDetails") != null, cas + " : Alt+→ sans effet")
				for code: Key in [KEY_TAB, KEY_TAB, KEY_TAB, KEY_TAB, KEY_TAB, KEY_TAB, KEY_TAB, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_UP, KEY_RIGHT]:
					await touche(code)
					check(dans_la_fenetre(), cas + " : le focus reste dans la fenêtre (touche %d)" % code)
				await touche(KEY_ESCAPE)
			elif geste == "croix": await mouse_click(fenetre("CompetitionPageBack") as Button)
			elif geste == "Alt+←": await touche(KEY_LEFT, false, true)
			else:
				var clic := InputEventMouseButton.new()
				clic.button_index = MOUSE_BUTTON_LEFT
				clic.position = Vector2(8, 8)
				clic.pressed = true
				root.push_input(clic, true)
				await settle(10)
			check(app.route == route and fenetre("CompetitionFixtureDetails") == null and app.root_content.get_instance_id() == page_avant, cas + " : l'écran d'origine est intact (" + app.route + ")")

## Vrai clic de souris au centre du bouton.
func mouse_click(button: Button) -> void:
	check(button != null and button.is_visible_in_tree(), "Bouton à cliquer présent")
	if button == null: return
	var point := button.get_global_transform_with_canvas() * (button.size / 2.0)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)
	await settle(10)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	app._navigate("Classements")
	await settle(10)
	check(page() != null, "La page Classements est affichée (route " + str(app.route) + ")")
	if page() == null: return finish()

	# Tableau : chaque ligne ouvre la fiche du club ; un en-tête de colonne trie ; zones en mot et symbole.
	var rows := page().find_children("StandingsRow_*", "Button", true, false)
	check(rows.size() >= 6, "Le tableau liste les clubs (" + str(rows.size()) + ")")
	check(rows.all(func(row: Button): return row.get_meta("entity_kind", "") == "club"), "Chaque ligne est un lien vers la fiche du club")
	check(page().find_child("StandingsOwnMarker", true, false) != null and page().find_child("StandingsOwnTrait", true, false) != null, "Notre ligne : marqueur incliné et club-trait")
	var legend := page().find_child("StandingsZoneLegend", true, false)
	if legend != null: check(str(legend.get_meta("legend_text", "")) != "", "Légende des zones écrite (symbole et mot)")
	check(page().find_children("StandingsSort_*", "Button", true, false).size() >= 8, "Colonnes triables : un bouton par en-tête")
	var points := page().find_child("StandingsSort_points", true, false) as Button
	check(points != null, "Le tri par points est disponible")
	if points != null:
		# Des points croissants dans l'ordre du classement imposent l'ordre inverse au premier clic sur « Points ».
		var division: Dictionary = page().get("league")
		var classement: Array = division.get("rows", [])
		var anciens_points: Array = []
		var attendus: Array[int] = []
		for i in classement.size():
			var club: Dictionary = classement[i]
			anciens_points.append(club.points)
			club.points = i + 1
			attendus.push_front(int(club.id))
		await click(points)
		var ordered := page().find_children("StandingsRow_*", "Button", true, false)
		check(ordered.size() == rows.size(), "Le tri garde tous les clubs")
		ordered.sort_custom(func(a: Button, b: Button) -> bool: return a.get_global_rect().position.y < b.get_global_rect().position.y)
		var affiches: Array[int] = []
		for row: Button in ordered: affiches.append(int(row.get_meta("club_id", -1)))
		check(affiches == attendus, "Les lignes sont affichées par points décroissants (%s, attendu %s)" % [affiches, attendus])
		for i in classement.size(): classement[i].points = anciens_points[i]
		await click(page().find_child("StandingsSort_rank", true, false))
	# Colonne de droite : ta place, trois écarts, prochain rendez-vous, calendrier du club.
	check(page().find_child("CompetitionPlace", true, false) != null, "Carte « Ta place »")
	check(page().find_child("CompetitionNextFixture", true, false) != null, "Carte « Prochain rendez-vous »")
	check(page().find_child("CompetitionCalendarPreview", true, false) != null, "Carte « Calendrier du club »")
	for gap: Button in page().find_children("CompetitionGapLink_*", "Button", true, false):
		check(gap.get_meta("entity_kind", "") == "club", "Un écart ouvre la fiche du club")
	check(page().find_child("CompetitionPrepareMatch", true, false) != null or page().find_child("UpcomingOpponent", true, false) != null or page().find_child("CompetitionCalendarLink", true, false) != null, "Un rendez-vous ou son action est affiché")
	# Sélecteur de compétition : menu déroulant dans la page, jamais une fenêtre.
	var menu := page().find_child("StandingsDivisionMenu", true, false) as Button
	check(menu != null and page().find_children("StandingsDivision_*", "Button", true, false).size() >= 1, "Sélecteur de compétition (menu dans la page)")
	if menu != null:
		await click(menu)
		check((page().find_child("StandingsDivisionList", true, false) as Control).visible, "Le menu s'ouvre dans la page")
		await click(menu)
	check_buttons("Classement")

	# Une ligne du calendrier ouvre la rencontre (fenêtre avec fermeture) ; la croix revient au classement.
	var fixtures := page().find_children("CalendarFixture_*", "Button", true, false)
	check(not fixtures.is_empty(), "Le calendrier du club liste des rencontres")
	if not fixtures.is_empty():
		await click(fixtures[0])
		check(app.route == "Classements" and app.management_ui.get("competition_page", {}).get("kind", "") == "fixture", "La rencontre s'ouvre depuis Classements")
		check(page() != null and fenetre("CompetitionFixtureDetails") != null, "La fenêtre de la rencontre est affichée")
		# Gabarit du « Prochain rendez-vous » : deux plaques de clubs, chacune ouvre la fiche du club.
		for side in ["home", "away"]:
			var plate := fenetre("FixtureClub_" + side) as Button
			check(plate != null and plate.get_meta("entity_kind", "") == "club", "Rencontre : plaque du club (" + side + ") reliée à sa fiche")
		check_buttons("Rencontre", fenetre("CompetitionFixtureDetails"))
		# Règle unique d'Échap : la fenêtre se ferme, jamais le menu de la carrière par-dessus.
		await escape()
		check(app.route == "Classements" and not app.management_ui.has("competition_page") and page() != null and page().find_child("StandingsTableFrame", true, false) != null, "Échap sur la rencontre : le classement revient")
		var rouvrir := page().find_children("CalendarFixture_*", "Button", true, false) if page() != null else []
		if not app.management_ui.has("competition_page") and not rouvrir.is_empty(): await click(rouvrir[0])
		var retour := fenetre("CompetitionPageBack") as Button
		check(retour != null, "Croix de fermeture présente")
		if retour != null:
			await click(retour)
			check(not app.management_ui.has("competition_page") and fenetre("CompetitionFixtureDetails") == null and page().find_child("StandingsTableFrame", true, false) != null, "Croix : le classement revient")
	# Archives : sous-page aussi.
	# Une saison archivée (projection : les identifiants sont ceux des vrais clubs de la carrière) : le champion cité est un lien.
	var league_rows: Array = app.model.leagues[0].get("rows", [])
	var champion_id: Variant = league_rows[0].id if not league_rows.is_empty() else null
	check(champion_id != null, "Un club de la division sert de champion dans les archives")
	var saved_archives: Variant = app.model.get("archives")
	if champion_id != null: app.model.archives = {"seasons": [{"season": 1, "champions": [{"leagueId": str(app.model.leagues[0].id), "clubId": champion_id}]}]}
	var archives := page().find_child("OpenArchives", true, false) as Button
	check(archives != null, "Archives des saisons accessibles")
	if archives != null:
		await click(archives)
		check(page() != null and page().find_child("SeasonArchives", true, false) != null, "Les archives sont une page, pas une fenêtre")
		if champion_id != null:
			var champion_link := page().find_child("SeasonArchiveClub_" + str(int(champion_id)), true, false) as Button
			check(champion_link != null and champion_link.get_meta("entity_kind", "") == "club", "Archives : le champion ouvre la fiche de son club")
		check_buttons("Archives")
		var retour := page().find_child("CompetitionPageBack", true, false) as Button
		if retour != null: await click(retour)
	if saved_archives != null: app.model.archives = saved_archives
	else: app.model.erase("archives")
	# Libellés de phase : lus par type, jamais un nom de compétition figé dans le code.
	var canvas: GDScript = load("res://ui/immersive08/competition_canvas.gd")
	check(canvas._phase({"phase": "quarter", "competitionId": "jlo-d1"}) == "Quart de finale", "Phase finale : libellé du type de phase, sans nom de compétition figé")
	check(canvas._phase({"phase": "promotion", "competitionId": "jlo-d1-d2", "leg": 2}) == "Barrage aller-retour · Manche 2", "Barrage aller-retour : manche lue dans la rencontre")
	# Barrages japonais des archives : noms lus dans les identités de compétition, lignes omises sans nom publié.
	var archive_world: GDScript = load("res://ui/immersive08/world_archive.gd")
	var barrage := {"pair": {"upperId": 1, "lowerId": 2}, "legs": [{"pair": [1, 2], "score": [10, 5]}], "outcome": {"promoted": true, "upperNext": 1, "lowerNext": 2}}
	var identites: Variant = app.model.meta.get("competitionIdentities")
	app.model.meta.competitionIdentities = {}
	var sans_nom: Array = archive_world.japan_lines(app, barrage)
	check(sans_nom.size() == 1 and sans_nom[0].begins_with("Manche 1"), "Barrage japonais : sans nom publié, seules les manches sont écrites (%s)" % str(sans_nom))
	app.model.meta.competitionIdentities = {"jlo-d1-d2": {"name": "Nom A"}, "jlo-d1": {"name": "Nom B"}, "jlo-d2": {"name": "Nom C"}}
	var avec_noms: Array = archive_world.japan_lines(app, barrage)
	check(avec_noms.size() == 3 and avec_noms[0].begins_with("Nom A") and avec_noms[2].contains("Nom B") and avec_noms[2].contains("Nom C"), "Barrage japonais : les noms viennent des données de la compétition (%s)" % str(avec_noms))
	if identites != null: app.model.meta.competitionIdentities = identites
	else: app.model.meta.erase("competitionIdentities")
	# Calendrier (liste des rencontres ; la grille du mois est dans Entraînement › Mois depuis le 22/11/2026) : la même
	# rangée d'onglets que Classements, et le lien « Programme du mois ».
	app._navigate("Calendrier")
	await settle(10)
	check(app.find_child("CalendarShowMonth", true, false) != null, "Calendrier : lien vers le programme du mois")
	var to_standings := app.find_child("Section_Classements", true, false) as Button
	if to_standings != null:
		to_standings.pressed.emit()
		await settle(10)
		check(app.route == "Classements" and page() != null, "L'onglet Classements du Calendrier rouvre le classement")
	else:
		app._navigate("Classements")
		await settle(10)
	# Onglet « Dans le monde » ou « Revue de presse » resté en mémoire (arrivée de « Continuer ») : une rencontre ouverte
	# depuis le Calendrier rend le Calendrier, par Échap comme par la croix.
	# Rencontre ouverte par le premier cas, rouverte plus bas depuis « Dans le monde ».
	var connue := ""
	for onglet: String in ["monde", "revue"]:
		for geste: String in ["Échap", "Croix"]:
			var cas := "Onglet « %s » mémorisé, %s depuis une rencontre du Calendrier" % [onglet, geste]
			app.management_ui.competition.tab = onglet
			app._navigate("Calendrier")
			await settle(10)
			var lignes := app.find_children("CalendarFixture_*", "Button", true, false)
			check(not lignes.is_empty(), cas + " : le Calendrier liste des rencontres")
			if lignes.is_empty(): continue
			await click(lignes[0])
			check(app.management_ui.get("competition_page", {}).get("kind", "") == "fixture", cas + " : la rencontre s'ouvre")
			connue = str(app.management_ui.get("competition_page", {}).get("id", ""))
			if geste == "Échap": await escape()
			else: await mouse_click(fenetre("CompetitionPageBack") as Button)
			check(app.route == "Calendrier" and not app.management_ui.has("competition_page") and fenetre("CompetitionFixtureDetails") == null and not app.find_children("CalendarFixture_*", "Button", true, false).is_empty(), cas + " : le Calendrier revient (route " + app.route + ")")
	# Rencontre ouverte depuis « Dans le monde » (affiches et actualités) : le retour rend l'onglet d'origine.
	for geste: String in ["Échap", "Croix"]:
		app.management_ui.competition.tab = "monde"
		app._navigate("Classements")
		await settle(10)
		check(load("res://ui/immersive08/competition_canvas.gd").open_target(app, "fixture", connue), "Depuis « Dans le monde » : la rencontre s'ouvre (" + geste + ")")
		await settle(10)
		if geste == "Échap": await escape()
		else: await mouse_click(fenetre("CompetitionPageBack") as Button)
		check(not app.management_ui.has("competition_page") and app.management_ui.competition.tab == "monde" and page().find_child("StandingsTableFrame", true, false) == null, "Depuis « Dans le monde », " + geste + " : on revient à « Dans le monde »")
	app.management_ui.competition.tab = "league"
	app._navigate("Classements")
	await settle(10)
	# Un clic sur une ligne change d'écran (fiche du club), sans fenêtre.
	rows = page().find_children("StandingsRow_*", "Button", true, false)
	var autre: Button = null
	for row: Button in rows:
		if str(row.get_meta("club_id", "")) != str(app.model.club.id):
			autre = row
			break
	if autre != null:
		await click(autre)
		check(app.route != "Classements", "Un clic sur un club ouvre sa fiche (écran " + app.route + ")")
	await clavier_et_retour()
	finish()
