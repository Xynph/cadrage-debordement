extends SceneTree

const Flow = preload("helpers/contextual_flow.gd")
const UI = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Reperes = preload("res://ui/immersive08/reperes.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Palmares = preload("res://ui/immersive08/palmares_text.gd")
# Le groupe d'onglets et la texture du drapeau ont des identifiants distincts.
const ENGLAND_GROUP := "GB"
const BATH_CITY := "res://art/territories/30-city.png"

var app: Control
var failures: Array[String] = []
var checks := 0
var visible_pool_rows := {}

func _initialize() -> void:
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty():
		quit(2)
		return
	call_deferred("_run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		printerr("FAIL: ", description)

func settle() -> void:
	for i in range(3): await process_frame

func response(expected := true) -> void:
	var deadline := Time.get_ticks_msec() + 20000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	check(not app.waiting and app.bridge.last_response_ok == expected, "Réponse de " + app.last_command + " · " + app.last_error)
	await settle()

func text_present(node: Node, part: String) -> bool:
	if node == null: return false
	if node is Label and node.is_visible_in_tree() and part in node.text: return true
	return node.get_children().any(func(child: Node): return text_present(child, part))

func press(control: BaseButton) -> void:
	var available := control != null and control.is_visible_in_tree() and not control.disabled
	check(available, "Bouton accessible · " + str(control.name if control != null else "absent"))
	if available: control.pressed.emit()
	await settle()

func click_action(control: BaseButton) -> bool:
	var available := control != null and control.is_visible_in_tree() and not control.disabled
	check(available,"Action de création visible et active")
	if not available: return false
	var point := control.get_global_transform_with_canvas() * (control.size / 2.0)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion,true)
	await process_frame
	var hovered := root.gui_get_hovered_control()
	var hit := hovered != null and (hovered == control or control.is_ancestor_of(hovered))
	check(hit,"Gabi laisse le centre de l’action de création accessible")
	if not hit: return false
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	await settle()
	return true

func named(id: String) -> Node:
	return app.find_child(id, true, false)

func button(label: String) -> Button:
	for control in app.find_children("*", "Button", true, false):
		if control.text == label and control.is_visible_in_tree(): return control
	return null

func scroll_fits(id: String) -> bool:
	var scroll: ScrollContainer = named(id)
	if scroll == null: return false
	var bar := scroll.get_v_scroll_bar()
	return bar.max_value <= bar.page + 1

func creation_list_fits(clubs: Array, context: String) -> Array:
	var list := named("CreationClubsScroll") as ScrollContainer
	var grid := named("CreationClubGrid") as GridContainer
	if list == null or grid == null:
		check(false, "Liste présente · " + context)
		return []
	var bounds := list.get_global_rect().grow(1).intersection(root.get_visible_rect().grow(1))
	var ids: Array = []
	for item: Node in grid.get_children():
		var row := item as Button
		if row == null: continue
		var id := int(str(row.name).trim_prefix("CreationClub"))
		ids.append(id)
		check(row.is_visible_in_tree() and not row.disabled and row.focus_mode != Control.FOCUS_NONE
			and int(row.get_meta("club", {}).get("id", -1)) == id and bounds.encloses(row.get_global_rect()),
			"Ligne du club %d accessible · %s" % [id, context])
	var expected: Array = clubs.map(func(club: Dictionary): return int(club.id))
	expected.sort()
	ids.sort()
	check(grid.columns == 1 and grid.get_child_count() == expected.size() and ids == expected
		and named("CreationPagination") == null and scroll_fits("CreationClubsScroll"),
		"Liste exacte sans pagination ni défilement · %s · %s dans %s" % [context, grid.size, list.size])
	return ids

func creation_dossier_fits(context: String) -> void:
	var dossier := named("CreationDossier") as Control
	var facts := named("CreationClubFacts") as Control
	var action := named("CreationNext") as Button
	if dossier == null or facts == null or action == null:
		check(false, "Dossier, repères du club et action présents · " + context)
		return
	var viewport := root.get_visible_rect().grow(1)
	var bounds := dossier.get_global_rect().grow(1)
	var content_fits := viewport.encloses(dossier.get_global_rect()) and bounds.encloses(facts.get_global_rect()) and bounds.encloses(action.get_global_rect())
	check(content_fits and not action.disabled and facts.get_global_rect().end.y <= action.get_global_rect().position.y
		and scroll_fits("CreationDossierMore") and scroll_fits("EntryWorkspace"),
		"Dossier complet sans défilement · %s · dossier %s, repères %s, action %s, fenêtre %s" % [context, dossier.get_global_rect(), facts.get_global_rect(), action.get_global_rect(), viewport])

func competition_tab_fits(tab: Button) -> bool:
	if tab == null or tab.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
		return false
	var text_width := tab.get_theme_font("font").get_string_size(tab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tab.get_theme_font_size("font_size")).x
	var margin := tab.get_theme_stylebox("normal").get_minimum_size().x
	return tab.size.x + 1 >= text_width + margin and root.get_visible_rect().grow(1).encloses(tab.get_global_rect())

func country_connector_follows(group: String) -> bool:
	var connector := named("CreationCountryConnector") as Control
	var tabs := named("CreationCountries") as HBoxContainer
	var target := named("CreationCountry_" + group) as Button
	if connector == null or tabs == null or target == null or connector.get_parent() != target.get_parent():
		return false
	for node: Node in tabs.find_children("CreationCountry_*", "Button", true, false):
		var tab := node as Button
		var style := tab.get_theme_stylebox("normal") as StyleBoxFlat
		var active := tab == target
		if style == null or tab.button_pressed != active:
			return false
		if active and (not style.bg_color.is_equal_approx(Charte.IVOIRE) or tab.accessibility_description != "Sélectionné"):
			return false
		if not active and (not is_zero_approx(style.bg_color.a) or not tab.accessibility_description.is_empty()):
			return false
	return true

func check_creation_geometry() -> void:
	var groups := {"FR":["elite", "accession", "nationale"], ENGLAND_GROUP:["prem", "champ"], "JP":["jlo-d1", "jlo-d2"], "international":["urc", "srp"]}
	var initial_divisions := {"elite":14, "accession":16, "prem":10, "urc":16}
	var catalogue: Array = app.pack_manager.creation_catalogue()
	var expected: Array = catalogue.filter(func(club: Dictionary): return club.playable).map(func(club: Dictionary): return int(club.id))
	expected.sort()
	for resolution in [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(2560, 1440)]:
		root.size = resolution
		app._render()
		await settle()
		var seen: Array = []
		var initial_ids: Array = []
		for country: String in groups:
			await press(named("CreationCountry_" + country))
			for division: String in groups[country]:
				await press(named("CreationDivision_" + division))
				check(competition_tab_fits(named("CreationDivision_" + division)), "Nom de championnat entier · %s · %s" % [division, resolution])
				var clubs := catalogue.filter(func(club: Dictionary): return club.playable and club.division == division)
				var ids := creation_list_fits(clubs, "%s · %s" % [division, resolution])
				seen.append_array(ids)
				if initial_divisions.has(division):
					check(ids.size() == int(initial_divisions[division]), "Effectif du sélecteur · " + division)
					initial_ids.append_array(ids)
				if clubs.is_empty(): continue
				var witness := 30 if division == "prem" else int(clubs[0].id)
				await press(named("CreationClub%d" % witness))
				creation_dossier_fits("club %d · %s" % [witness, resolution])
				creation_list_fits(clubs, "club %d · %s" % [witness, resolution])
				if division == "prem":
					if resolution.y == 1440:
						check(text_present(named("CreationClubFacts"), "VILLE"), "La ville est indiquée dans le dossier à 1440p")
					else:
						check(named("CreationCity") == null and bath_city_photos(named("CreationDossier")).is_empty(),
							"La photo de la ville ne prend pas de place dans le dossier à %s" % resolution)
		seen.sort()
		check(seen == expected and seen.size() == 114 and not seen.has(56) and not seen.has(57), "Les 114 clubs jouables et aucun invité · %s" % resolution)
		check(initial_ids.size() == 56 and not initial_ids.has(56) and not initial_ids.has(57), "56 clubs des quatre championnats témoins · %s" % resolution)
	root.size = Vector2i(1280, 720)
	app._render()
	await settle()
	await press(named("CreationCountry_FR"))
	await press(named("CreationDivision_elite"))

func import_pack(path: String, expected := true) -> void:
	await press(named("PackImportZip"))
	check(app.pack_manager.picker.visible, "Sélecteur ZIP natif ouvert")
	app.pack_manager.picker.file_selected.emit(path)
	app.pack_manager.picker.hide()
	await response(expected)

func pack_choice(name: String) -> Button:
	for control: Node in app.find_children("*", "Button", true, false):
		var choice := control as Button
		if choice.text != "UTILISER CE PACK  →" or not choice.is_visible_in_tree(): continue
		var content := choice.get_parent().get_parent()
		if text_present(content, name): return choice
	return null

func install_and_select(path: String, name: String) -> void:
	await import_pack(path)
	await activate_inspected_pack(name)

func activate_inspected_pack(name: String) -> void:
	await press(button("INSTALLER CE PACK"))
	await response()
	await press(pack_choice(name))
	await response()

func check_foreign_pack(scope: String, compatible_count: int) -> void:
	var foreign_id := OS.get_environment("CD_WORLD_UI_FOREIGN_PACK_ID")
	var foreign_name := OS.get_environment("CD_WORLD_UI_FOREIGN_PACK_NAME")
	var from_profile: Array = app.model.packs.installed.filter(func(pack: Dictionary): return str(pack.id) == foreign_id)
	check(not foreign_id.is_empty() and not foreign_name.is_empty() and from_profile.size() == 1
		and str(from_profile[0].databaseId) != str(app.pack_manager.database(scope).id)
		and str(from_profile[0].name) == foreign_name, "Le profil contient le témoin d’une autre édition · " + scope)
	var available: Array = app.pack_manager.installed(scope)
	check(app.pack_manager.scope == scope and app.pack_manager.mode(scope) == "world-champ"
		and available.size() == compatible_count and available.all(func(pack: Dictionary): return str(pack.id) != foreign_id)
		and not text_present(app, foreign_name) and pack_choice(foreign_name) == null, "Le pack étranger installé est absent de la page Monde · " + scope)
	check(str(app.model.meta.legacyPackCreation) == foreign_id, "La préférence de l’autre édition est conservée · " + scope)

func check_active_base_does_not_send() -> void:
	var base := named("PackUseBase") as Button
	check(base != null and base.is_visible_in_tree() and app.pack_manager.selected_id() == "base", "Jeu de base déjà actif")
	if base == null:
		return
	var requests: int = app.bridge._next_id
	if not base.disabled:
		base.pressed.emit()
	await settle()
	check(app.bridge._next_id == requests and not app.waiting and app.pack_manager.selected_id() == "base", "Le jeu de base actif n’envoie pas une nouvelle commande")

func fully_visible(control: Control) -> bool:
	if control == null or not control.is_visible_in_tree() or control.size.x <= 0 or control.size.y <= 0:
		return false
	var rect := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
	var bounds := root.get_visible_rect()
	var ancestor := control.get_parent()
	while ancestor is Control:
		var parent := ancestor as Control
		if parent.clip_contents or parent is ScrollContainer:
			bounds = bounds.intersection(parent.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, parent.size))
		ancestor = parent.get_parent()
	return bounds.grow(1).encloses(rect)

func whole_label(label: Label) -> bool:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return fully_visible(label) and width <= label.size.x + 1 and font.get_height(font_size) <= label.size.y + 1

func exact_art(image: TextureRect, asset: String) -> bool:
	if image == null or image.texture == null or not fully_visible(image):
		return false
	var texture := image.texture
	if texture is AtlasTexture:
		texture = (texture as AtlasTexture).atlas
	return texture != null and texture == UI.texture(asset)

func bath_city_photos(page: Node) -> Array:
	if page == null:
		return []
	return page.find_children("*", "TextureRect", true, false).filter(func(photo: TextureRect):
		var texture := photo.texture
		if texture is AtlasTexture:
			texture = (texture as AtlasTexture).atlas
		return texture != null and texture.resource_path == BATH_CITY)

func check_territory_photo() -> void:
	app._navigate("Club")
	await settle()
	await press(named("ClubTab_overview"))
	await press(named("ClubStadium"))
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(2560, 1440)]:
		root.size = resolution
		app._render()
		await settle()
		var city_photos := bath_city_photos(named("ClubTerritory"))
		var photo: TextureRect = city_photos[0] as TextureRect if city_photos.size() == 1 else null
		check(photo != null and photo.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED
			and (photo.get_parent() as Control).clip_contents and fully_visible(photo), "Territoire · photo de la ville de Bath, entière dans son cadre · %s" % resolution)
	root.size = Vector2i(1280, 720)
	app._render()
	await settle()

func check_club_honours() -> void:
	check(app.navigation_controller.open_entity({"kind":"club", "id":"0"}), "Ouvrir la fiche du club témoin")
	await settle()
	await response()
	var detail := named("ClubSheetPalmaresDetail") as Label
	check(app.route == "Fiche club" and detail != null and detail.is_visible_in_tree()
		and text_present(detail, "25 titres") and text_present(detail, "6 titres")
		and text_present(named("ClubSheetIdentity"), "31 titres au palmarès"), "La fiche présente le palmarès complet du club témoin")
	for resolution in [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(2560, 1440)]:
		root.size = resolution
		app._render()
		await settle()
		detail = named("ClubSheetPalmaresDetail") as Label
		check(detail != null and root.get_visible_rect().grow(1).encloses(detail.get_global_rect()), "Le palmarès du club témoin tient dans la fiche · %s" % resolution)
	root.size = Vector2i(1280, 720)
	await settle()

func check_club_history() -> void:
	app._navigate("Club")
	await settle()
	await press(named("ClubTab_history"))
	var trophy := named("ClubHistoryTrophy0") as TextureRect
	check(exact_art(trophy, "trophee-coupe-haute") and text_present(named("ClubHistorySummary"), "31"), "Les 31 titres du club ont le visuel de trophée attendu")
	# Le même club et les cinq résultats du témoin historique, dans la projection lue par la frise.
	var original: Dictionary = app.model.club.get("palmares", {})
	var witness: Dictionary = original.duplicate(true)
	var recent: Array = witness.get("recent", [])
	check(recent.size() == 2 and recent[0].competition == "elite" and recent[1].competition == "champions", "Les deux titres historiques sont projetés pour le club témoin")
	recent.append_array([
		{"competition":"urc", "season":"2023-24", "text":"2e place"},
		{"competition":"challenge", "season":"2022-23", "text":"Finaliste"},
		{"competition":"accession", "season":"2009-10", "text":"Champion"},
		{"competition":"champ", "season":"2013-14", "text":"Demi-finaliste"},
		{"competition":"nationale", "season":"2008-09", "text":"3e place"},
	])
	recent.sort_custom(func(a: Dictionary, b: Dictionary):
		return str(a.competition) < str(b.competition) if a.season == b.season else str(a.season) > str(b.season))
	witness.recent = recent
	app.model.club = app.model.club.duplicate()
	app.model.club.palmares = witness
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(2560, 1440)]:
		root.size = resolution
		app._render()
		await settle()
		var current := named("ClubHistoryStep_2026-27") as Control
		var scroll := named("ClubMemoryScroll") as ScrollContainer
		var analysis := named("ClubHistoryNoMatchB") as Control
		if current == null or scroll == null or analysis == null:
			check(false, "Frise, zone de défilement et analyse accessibles · %s" % resolution)
			continue
		# Deux résultats portent le même millésime : Godot renomme le second nœud.
		var rows: Array = current.get_parent().get_children().filter(func(node: Node): return node != current and node.has_node("Bouton"))
		check(recent.size() >= 5 and rows.size() == recent.size() and scroll.scroll_vertical == 0 and scroll.scroll_horizontal == 0,
			"Les %d résultats exacts sont présents dès l’ouverture de la frise · %s" % [recent.size(), resolution])
		for idx in mini(rows.size(), recent.size()):
			var result: Dictionary = recent[recent.size() - 1 - idx]
			var row := rows[idx] as Control
			var labels: Array[Node] = row.find_children("*", "Label", true, false)
			var expected := [str(result.season), str(result.text), Palmares.competition(app.model, str(result.competition))]
			check(labels.map(func(label: Label): return label.text) == expected and labels.all(whole_label)
				and fully_visible(row) and row.get_global_rect().end.x <= analysis.get_global_rect().position.x + 1.0,
				"Résultat entier, sans défilement, avant l’analyse du jeu · %s · %s" % [str(expected), resolution])
	app.model.club.palmares = original
	root.size = Vector2i(1280, 720)
	app._render()
	await settle()

func check_competitions() -> void:
	var urc: String = app.pack_manager.competition("urc", "career").name
	var champions: String = app.pack_manager.competition("champions", "career").name
	var challenge: String = app.pack_manager.competition("challenge", "career").name
	var prem: String = app.pack_manager.competition("prem", "career").name
	app._navigate("Calendrier")
	await settle()
	# Liste des rencontres ouverte d'emblée (le programme du mois est dans Entraînement › Mois depuis le 22/11/2026).
	check(named("CalendarShowMonth") != null, "Programme du mois accessible depuis le Calendrier")
	# Toute la saison sur une page qui défile (décision de Léo, 20/11/2026) : plus de pagination du calendrier.
	check(named("CalendarPaginationNext") == null, "Calendrier du club sans pagination")
	check(text_present(app, champions) and text_present(app, "Poules"), "Calendrier du club mêlant championnat et journées de coupe")
	var fixture: Dictionary = app.model.calendar[0]
	var row := named("AgendaLigne_" + str(fixture.id).validate_node_name()) as Button
	var date: Label = row.find_child("CalendarFixtureDate", true, false) as Label if row != null else null
	var parts: PackedStringArray = date.text.split(" ", false) if date != null else PackedStringArray()
	check(parts.size() == 3 and not parts[0].is_valid_int() and not parts[2].is_valid_int()
		and parts[1].is_valid_int() and int(parts[1]) == int(str(fixture.date).substr(8, 2)), "Jour, numéro et mois du calendrier mis en forme")
	var venue := str(fixture.get("venue", ""))
	await press(row)
	var match_detail := named("AgendaDetailMatch")
	check(match_detail != null and not venue.is_empty() and text_present(match_detail.get_parent(), venue), "Lieu de la rencontre issu du moteur dans le détail du calendrier")
	app._clear_dialogs()
	app._navigate("Classements")
	await settle()
	await press(named("StandingsDivisionMenu"))
	var competition_ids: Array = []
	for item: Node in app.find_children("StandingsDivision_*", "Button", true, false):
		if (item as Button).is_visible_in_tree(): competition_ids.append(str(item.name).trim_prefix("StandingsDivision_"))
	competition_ids.sort()
	check(competition_ids == ["accession", "challenge", "champ", "champions", "elite", "jlo-d1", "jlo-d2", "nationale", "prem", "srp", "urc"],
		"Les onze compétitions du Monde complet sont accessibles dans le sélecteur")
	for competition in [["champions",4],["challenge",3]]:
		var division := named("StandingsDivision_" + competition[0]) as Button
		if division != null and not division.is_visible_in_tree(): await press(named("StandingsDivisionMenu"))
		await press(named("StandingsDivision_" + competition[0]))
		var option: OptionButton = named("StandingsPoolChoice")
		check(option != null and option.item_count == competition[1], "Poules distinctes · " + competition[0])
		if option == null: continue
		var index := (option.selected + 1) % option.item_count
		option.select(index)
		option.item_selected.emit(index)
		for i in range(4): await settle()
		var league: Dictionary = app.model.leagues.filter(func(item: Dictionary): return item.id == competition[0])[0]
		var ids: Array = league.pools[index].rows.map(func(item: Dictionary): return item.id)
		# Classements ouvre son gabarit riche dès 1280 × 720 (lignes « StandingsRow_* » en boutons, tableau paginé
		# dans « StandingsTableFrame ») ; l'ancien tableau (PanelContainer, « StandingsScroll ») reste accepté.
		var rows: Array = app.find_children("StandingsRow_*", "Button", true, false)
		if rows.is_empty(): rows = app.find_children("StandingsRow_*", "PanelContainer", true, false)
		visible_pool_rows[competition[0]] = rows.size()
		check(not rows.is_empty() and rows.all(func(row: Node): return row.get_meta("club_id") in ids), "Le classement n’affiche que la poule choisie")
		var standings_scroll := named("StandingsScroll") as ScrollContainer
		if standings_scroll != null:
			var bar := standings_scroll.get_v_scroll_bar()
			check(scroll_fits("StandingsScroll"), "Classement paginé sans défilement vertical · %s · hauteur %.0f · contenu %.0f · page %.0f · lignes %d" % [competition[0], standings_scroll.size.y, bar.max_value, bar.page, rows.size()])
		else:
			var frame := named("StandingsTableFrame") as Control
			var framed: bool = frame != null and named("StandingsPagination") == null and rows.all(func(row: Control): return frame.get_global_rect().grow(1).encloses(row.get_global_rect()))
			check(framed, "Classement entier tenu dans son cadre · %s · lignes %d" % [competition[0], rows.size()])
	# Projection de palmarès. La simulation complète et l’archivage réels sont
	# vérifiés séparément dans world-worker-season.cjs.
	app.model.archives.seasons = [{"season":1,"champions":[{"leagueId":"urc","clubId":40}],"europe":{"champions":{"champion":30},"challenge":{"champion":31}}}]
	await press(named("OpenArchives"))
	var archive := named("SeasonArchives")
	check(archive != null and text_present(archive, "Champion " + urc) and text_present(archive, "Champion " + champions) and text_present(archive, "Champion " + challenge), "Le palmarès sépare les titres des trois compétitions témoins")
	app._clear_dialogs()
	app.model.clubLife.clubWorld.archives = [{"season":1,"champions":{"prem":30.0},"europe":{"challenge":{"champion":31.0}}}]
	app._navigate("Rivalités")
	await settle()
	await press(named("RivalryTab2"))
	var rivalry_archives := named("RivalryArchives")
	check(rivalry_archives != null and text_present(rivalry_archives, "SAISON 2026-2027") and text_present(rivalry_archives, prem + " · Bath témoin") and text_present(rivalry_archives, challenge + " ·") and not text_present(rivalry_archives, "Club 31"), "Le palmarès des rivalités distingue les titres et les identités des champions")
	app._navigate("Centre")
	await settle()
	var activation := button("ACTIVER LES PARCOURS")
	check(not text_present(app, "Les compétitions Espoirs ne sont pas encore disponibles") and activation != null and not activation.disabled
		and named("AcademyPreviewJuniorLock") == null and named("CentreJuniorFerme") == null and named("CentreVerrou") == null, "Centre mondial · activation offerte, aucun module fermé")
	# Centre en attente (1280 × 720) : bandeau illustré, chiffres et trois lignes de parcours.
	check(app.heading != null and app.heading.is_visible_in_tree() and not app.heading.text.strip_edges().is_empty(), "Centre · titre de la page visible")
	for id: String in ["CentreStatus", "CentreOfferDetection", "CentreOfferMentoring", "CentreOfferJunior", "CentreActivation"]:
		var block := named(id) as Control
		check(block != null and block.is_visible_in_tree(), "Centre · bloc visible " + id)
	var centre_hero := named("CentreHero")
	var banner: TextureRect = centre_hero.find_child("Art_academy_training", false, false) as TextureRect if centre_hero != null else null
	check(exact_art(banner, "academy-training"), "Centre · le bandeau utilise la photo d’entraînement attendue")
	var detection := named("CentreOfferDetection")
	var illustrations: Array[Node] = detection.find_children("*", "TextureRect", true, false) if detection != null else []
	var expected_icon := UI.icon_texture("search", Reperes.BLEU)
	check(expected_icon != null and illustrations.any(func(image: TextureRect): return image.texture == expected_icon and fully_visible(image)),
		"Centre · la ligne Détection conserve son pictogramme de recherche")
	check(named("CentreTuileEspoirs") != null and text_present(app, "Espoirs suivis"), "Centre · chiffre clé des Espoirs")
	var centre_void := body_void_ratio(named("ImmersiveCentre") as Control)
	check(centre_void <= .30, "Centre sans vide > 30 %% de la hauteur (%d %%)" % roundi(centre_void * 100))
	await press(named("CentreOpenAcademy") as BaseButton)
	check(app.route == "Formation", "Centre · « Consulter les Espoirs » ouvre Formation")

## Part de la hauteur visible laissée vide sous le dernier élément peint d'une page
## (conteneurs de mise en page exclus : ils s'étirent sans rien dessiner ; les panneaux comptent).
func body_void_ratio(page: Control) -> float:
	if page == null or not is_instance_valid(app.body_scroll): return 1.0
	var viewport: Rect2 = app.body_scroll.get_global_rect()
	var bottom: float = viewport.position.y
	for node: Node in page.find_children("*", "Control", true, false):
		var control := node as Control
		if (control is Container and not control is PanelContainer) or not control.is_visible_in_tree() or control.size.y <= 0: continue
		bottom = maxf(bottom, control.get_global_rect().end.y)
	return maxf(0.0, viewport.end.y - bottom) / maxf(1.0, viewport.size.y)

func finish() -> void:
	app.bridge.stop()
	var deadline := Time.get_ticks_msec() + 4000
	while app.bridge.child_pid > 0 and Time.get_ticks_msec() < deadline: await process_frame
	check(app.bridge.child_pid <= 0, "Moteur de test arrêté")
	root.remove_child(app)
	app.queue_free()
	await settle()
	print("WORLD_NATIVE_UI_CHECKS ", JSON.stringify({"checks":checks,"failures":failures,"display":DisplayServer.get_name(),"visible_pool_rows":visible_pool_rows}))
	quit(0 if failures.is_empty() else 1)

func _run() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_size = root.size
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 20000
	while app.model.is_empty() and Time.get_ticks_msec() < deadline: await process_frame
	if app.model.is_empty():
		printerr("Moteur Godot indisponible · ", app.last_error)
		quit(1)
		return
	app.timer.stop()
	await press(named("EntryNewCareer"))
	var start := named("CreationNext") as Button
	check(named("CreationCompetitionSummary") != null and named("CreationClubTitle") == null and start != null and start.disabled, "La création présente le championnat avant le choix d’un club")
	check(named("CreationPagination") == null and app.find_children("CreationClub*", "Button", true, false).size() == 14, "Toute l’Élite est présente dans une seule liste")
	check(text_present(app, "26 matchs par club") and text_present(app, "Le 13e dispute un barrage"), "Le résumé décrit le format et le barrage simulés")
	var catalogue: Array = app.pack_manager.creation_catalogue()
	creation_list_fits(catalogue.filter(func(club: Dictionary): return club.playable and club.division == "elite"), "Élite · 1280 × 720")
	await press(named("CreationClub0"))
	start = named("CreationNext") as Button
	check(named("CreationClubTitle") != null and named("CreationCompetitionSummary") == null and start != null and not start.disabled, "Choisir un club révèle sa fiche et active la prise de poste")
	var cash := named("CreationCash") as Control
	check(named("CreationStadium") != null and text_present(app, "STADE DES BRIQUES ROSES") and cash != null
		and text_present(cash, "TRÉSORERIE") and "Trésorerie de départ" in cash.tooltip_text
		and "Trésorerie de départ simulée" not in cash.tooltip_text, "La fiche présente le stade et la trésorerie de départ")
	creation_dossier_fits("club 0 · 1280 × 720")
	var roster_summary := named("CreationRosterSummary")
	check(roster_summary != null and text_present(roster_summary, "NIVEAU") and text_present(roster_summary, "sur 14")
		and not text_present(roster_summary, "avants") and not text_present(roster_summary, "trois-quarts"), "Le dossier donne le niveau et le rang du club, sans mêler les compteurs de joueurs")
	var club_row := named("CreationClub0") as Button
	var level := str(Notation.palier_groupe(catalogue[0].startingRoster.average).texte)
	check(club_row != null and club_row.tooltip_text.is_empty() and club_row.accessibility_name == str(catalogue[0].name)
		and not level.is_empty() and text_present(club_row, level) and level in club_row.accessibility_description
		and "club choisi" in club_row.accessibility_description, "La ligne expose le nom, le palier affiché et la sélection au lecteur d’écran")
	check(app.pack_manager.mode("creation") == "world-champ" and app.model.meta.champCatalogue.size() == 116, "La création ouvre directement le Monde complet")
	check(named("CreationEditionRow") == null and named("CreationMode_common") == null, "Les éditions intermédiaires sont absentes du parcours normal")
	check(app.model.meta.champDatabase.playerCount == 5878 and app.model.meta.champCatalogue.filter(func(c: Dictionary): return c.playable).size() == 114, "5 878 joueurs et 114 clubs jouables")
	await check_creation_geometry()
	for group: String in ["FR", ENGLAND_GROUP, "JP"]:
		var country := named("CreationCountry_" + group) as Button
		check(country != null and country.is_visible_in_tree() and country.icon != null
			and (group != ENGLAND_GROUP or country.icon.resource_path == "res://art/flags/gb-eng.svg"), "Drapeau visible · " + group)
	check(named("CreationDivision_nationale") != null and named("CreationDivision_prem") == null and named("CreationDivision_urc") == null, "France ne montre que ses divisions")
	check(text_present(named("CreationBanner"), "CHAMPIONNAT · FRANCE"), "Le dossier du championnat nomme le pays actif")
	check(country_connector_follows("FR"), "Le repère et la pilule active désignent la France")
	await press(named("CreationCountry_" + ENGLAND_GROUP))
	check(named("CreationDivision_prem") != null and named("CreationDivision_champ") != null and named("CreationDivision_urc") == null, "Angleterre montre PREM et Champ")
	check(text_present(named("CreationBanner"), "CHAMPIONNAT · ANGLETERRE") and not text_present(named("CreationBanner"), "CHAMPIONNAT · FRANCE"), "Le dossier du championnat suit l’Angleterre")
	check(country_connector_follows(ENGLAND_GROUP), "Le repère et la pilule active suivent l’Angleterre")
	await press(named("CreationCountry_JP"))
	check(named("CreationDivision_jlo-d1") != null and named("CreationDivision_jlo-d2") != null and named("CreationDivision_champ") == null, "Japon montre ses deux divisions")
	check(text_present(named("CreationBanner"), "CHAMPIONNAT · JAPON"), "Le dossier du championnat suit le Japon")
	await press(named("CreationCountry_international"))
	check(named("CreationDivision_srp") != null and named("CreationDivision_urc") != null and named("CreationDivision_prem") == null, "URC et Pacifique sont sous International")
	check(text_present(named("CreationBanner"), "CHAMPIONNAT · INTERNATIONAL"), "Les compétitions internationales forment leur propre groupe")
	check(text_present(app, "114 clubs jouables"), "Le total mondial reste visible après filtrage")
	await press(named("CreationCountry_FR"))
	check(named("CreationCompetitionSummary") != null and (named("CreationNext") as Button).disabled, "Changer de championnat demande un nouveau choix explicite")
	await press(named("CreationClub0"))
	if app.waiting: await response()
	var manage := named("CreationManagePacks") as Button
	check(manage != null and manage.text == "Identités et packs" and manage.tooltip_text == "Pack actif : Jeu de base"
		and app.pack_manager.selected_id("creation") == "base", "Le jeu de base est la présentation initiale")
	check(named("CreationPackChoice") == null, "Les packs se gèrent depuis la page Identités et packs")
	await press(manage)
	check(text_present(app, "NOUVELLE CARRIÈRE") and app.pack_manager.mode() == "world-champ", "Le Monde complet est l’édition active dans les packs de création")
	check_foreign_pack("creation", 0)
	await check_active_base_does_not_send()
	await press(named("PackImportZip"))
	check(app.route == "Packs" and app.pack_manager.picker.visible and "*.zip" in str(app.pack_manager.picker.filters), "Importer ouvre le sélecteur d’archives ZIP")
	app.pack_manager.picker.get_cancel_button().pressed.emit()
	await settle()
	check(app.route == "Packs" and not app.pack_manager.picker.visible and app.pack_manager.preview().is_empty()
		and app.pack_manager.selected_id("creation") == "base", "Annuler l’import laisse les packs et la création en l’état")
	await import_pack(OS.get_environment("CD_WORLD_UI_CHAMP_PACK"))
	check(app.route == "Packs" and not app.pack_manager.preview().is_empty(), "Le ZIP sélectionné est analysé pour le Monde complet")
	await activate_inspected_pack("Identités Monde complet test")
	var champ_pack: String = app.pack_manager.selected_id("creation")
	check(champ_pack.begins_with("champ-ui-"), "Le pack Monde complet est choisi pour la création")
	await press(named("PackBack"))
	check(text_present(named("CreationClubTitle"), "CLUB MONDE COMPLET TÉMOIN"), "Le pack activé apparaît dans le catalogue commun")
	for league in [["elite", "Élite témoin"], ["accession", "Accession témoin"], ["nationale", "Nationale témoin"]]:
		var league_tab := named("CreationDivision_" + league[0]) as Button
		check(league_tab != null and league[1] in league_tab.text and league_tab.icon != null, "Nom court et logo du pack dans l’onglet · " + league[0])
		await press(league_tab)
		check("Championnat " + league[1] in named("CreationSubtitle").text, "Le titre affiche le nom complet du pack · " + league[0])
	await press(named("CreationManagePacks"))
	await press(named("PackUseBase"))
	await response()
	await press(named("PackBack"))
	var base_tab := named("CreationDivision_elite") as Button
	check(base_tab != null and "témoin" not in base_tab.text and base_tab.icon == null, "Le jeu de base retrouve son identité après désactivation du pack")
	check(app.pack_manager.mode("creation") == "world-champ", "Désactiver le pack conserve le catalogue du Monde complet")
	await press(named("CreationCountry_" + ENGLAND_GROUP))
	await press(named("CreationDivision_prem"))
	await press(named("CreationManagePacks"))
	await import_pack(OS.get_environment("CD_WORLD_UI_INCOMPATIBLE_PACK"), false)
	check(app.pack_manager.preview().is_empty() and button("INSTALLER CE PACK") == null
		and "base de données incompatible" in app.last_error, "Un ZIP d’une autre base ne peut pas être installé")
	check(app.pack_manager.selected_id("creation") == "base" and app.pack_manager.installed("creation").size() == 1, "Le refus ne change ni la préférence ni les packs installés")
	check_foreign_pack("creation", 1)
	app._clear_dialogs()
	await install_and_select(OS.get_environment("CD_WORLD_UI_BATH_PACK"), "Identités Bath test")
	var bath_pack: String = app.pack_manager.selected_id("creation")
	check(bath_pack.begins_with("world-ui-bath-") and bath_pack != champ_pack and app.pack_manager.selected_id("career") == "base", "La préférence de création choisit Bath sans changer une identité de carrière")
	await press(named("PackBack"))
	await press(named("CreationClub30"))
	if app.waiting: await response()
	check(text_present(named("CreationClubTitle"), "BATH TÉMOIN"), "Identité Monde appliquée avant création")
	await press(named("CreationNext"))
	if app.waiting: await response()
	check(is_instance_valid(app.coach),"Guide présent dans le formulaire")
	if is_instance_valid(app.coach):
		app.coach.open_help()
		await settle()
		check(app.coach.expanded,"Aide de création ouverte pendant le test au clic")
	if not await click_action(named("CreationStart")):
		await finish()
		return
	await response()
	check(app.model.meta.mode == "world" and app.model.meta.edition == "world-champ" and int(app.model.club.id) == 30
		and app.model.club.name == "Bath témoin" and app.model.packs.career == bath_pack, "Carrière Monde complet de PREM créée avec son pack")
	await Flow.settle_club_meetings(app, self, check)
	await check_competitions()
	await check_territory_photo()
	await check_club_honours()
	app.pack_manager.open("career")
	await settle()
	check(text_present(app, "CARRIÈRE EN COURS") and app.pack_manager.mode() == "world-champ"
		and app.pack_manager.installed("career").size() == 2, "Les packs compatibles sont proposés dans le contexte de la carrière Monde complet")
	check_foreign_pack("career", 2)
	await press(named("PackUseBase"))
	await response()
	check(app.model.packs.career == "base" and app.pack_manager.selected_id("creation") == bath_pack, "Changer le pack de la carrière conserve la préférence de création")
	await check_active_base_does_not_send()
	await press(pack_choice("Identités Bath test"))
	await response()
	check(app.model.club.name == "Bath témoin" and app.model.packs.career == bath_pack, "L’identité de carrière Monde peut être réappliquée")
	# Depuis l’Accueil, « Nouvelle carrière » ouvre un nouvel emplacement.
	# Garder l’emplacement ouvert pour exercer l’annulation du remplacement.
	app._navigate("Création")
	await settle()
	var back_to_clubs := named("CreationBackToClubs") as Button
	if back_to_clubs != null: await press(back_to_clubs)
	if app.waiting: await response()
	await press(named("CreationManagePacks"))
	check(not text_present(app, "Identités incompatibles test") and text_present(app, "Identités Bath test"), "Seuls les packs compatibles sont proposés à la création avec une carrière ouverte")
	check_foreign_pack("creation", 2)
	await press(pack_choice("Identités Monde complet test"))
	await response()
	check(app.pack_manager.selected_id("creation") == champ_pack and app.model.packs.career == bath_pack
		and app.model.club.name == "Bath témoin", "Changer le pack de création conserve l’identité de la carrière ouverte")
	check_foreign_pack("creation", 2)
	await press(named("PackBack"))
	await press(named("CreationCountry_FR"))
	await press(named("CreationDivision_elite"))
	await press(named("CreationClub0"))
	if app.waiting: await response()
	check(text_present(named("CreationClubTitle"), "CLUB MONDE COMPLET TÉMOIN") and named("CreationDivision_prem") == null, "Le nouveau choix retrouve le club et son identité dans la division française du Monde")
	await press(named("CreationNext"))
	if app.waiting: await response()
	var options := named("CreationOptionsClub")
	check(options != null and text_present(options, "Stade des Briques Roses") and text_present(options, "1907"), "Les options du club récapitulent son stade et sa fondation")
	await press(named("CreationStart"))
	await press(button("ANNULER"))
	check(app.model.meta.edition == "world-champ" and int(app.model.club.id) == 30 and app.model.packs.career == bath_pack, "Annuler conserve la carrière ouverte et son pack")
	await press(named("CreationStart"))
	await press(button("CONFIRMER"))
	await response()
	check(app.model.meta.mode == "world" and app.model.meta.edition == "world-champ" and int(app.model.club.id) == 0
		and app.model.club.name == "Club Monde complet témoin" and app.model.packs.career == champ_pack
		and str(app.model.meta.legacyPackCreation) == OS.get_environment("CD_WORLD_UI_FOREIGN_PACK_ID"), "La carrière Monde créée après confirmation prend son pack et garde la préférence de l’autre édition")
	await Flow.settle_club_meetings(app, self, check)
	await check_club_history()
	await finish()
