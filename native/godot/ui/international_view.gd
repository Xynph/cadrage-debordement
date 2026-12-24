extends RefCounted
const FocusLater := preload("res://ui/focus_later.gd")

const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const C = preload("res://ui/immersive08/components.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Sheet = preload("res://ui/national_sheet.gd")
const Availability = preload("res://ui/international_availability.gd")
const Visuel = preload("res://ui/selections_visuel.gd")
const PastillesClub = preload("res://ui/immersive08/pastilles_club.gd")
const SelVue = preload("res://ui/selections_vue.gd")
const Amicaux = preload("res://ui/amicaux.gd")
const Ferme = preload("res://ui/ferme.gd")

## Mise en page de la vue d'ensemble : "A" = cartes, puis [groupe + frise | calendrier], puis la liste des 24 sélections
## en pleine largeur dessous (la page défile) ; "B" = cartes, puis [groupe + frise + calendrier | liste défilante dans sa colonne].
const MISE_EN_PAGE := "B"

## Couleur franche de chaque compétition internationale (jamais de doré), lisible aussi par les pages Offres et
## Disponibilités : `International.couleur_competition(titre_ou_id)`. Clés cherchées dans le titre ou l'identifiant
## (minuscules, sans année, espaces et tirets confondus), de la plus précise à la plus générale.
const COULEURS_COMPETITIONS := {
	"world-rugby-nations-cup": Color("a88bd6"),
	"nations-championship": Color("4fb3a9"),
	"six-nations": Color("5b9bd5"),
	"rugby-championship": Color("7fbf7a"),
	"rugby-world-cup": Color("d98aa6"),
	"pacific-nations-cup": Color("8fa3b8"),
	"tournee": Color("e0a04a"),
	"lions": Color("d9634f"),
}
const COULEUR_COMPETITION_AUTRE := Color("8fa3b8")

static func couleur_competition(titre: String) -> Color:
	var cle := RegEx.create_from_string("[\\s_·]+").sub(titre.to_lower(), "-", true)
	for nom: String in COULEURS_COMPETITIONS:
		if cle.contains(nom): return COULEURS_COMPETITIONS[nom]
	return COULEUR_COMPETITION_AUTRE

const MONTHS_FR := ["janvier","février","mars","avril","mai","juin","juillet","août","septembre","octobre","novembre","décembre"]

# Date ISO (AAAA-MM-JJ) en français lisible ; toute autre valeur est rendue telle quelle.
static func french_date(iso: Variant) -> String:
	var parts := str(iso).split("-")
	if parts.size() != 3 or not parts[1].is_valid_int() or int(parts[1]) < 1 or int(parts[1]) > 12: return str(iso)
	var day := int(parts[2])
	return "%s %s %s" % ["1er" if day == 1 else str(day), MONTHS_FR[int(parts[1]) - 1], parts[0]]

static func _period(from: Variant, through: Variant) -> String:
	return "du %s au %s" % [french_date(from), french_date(through)]

## Sans club : sélectionneur seul, ou manager sans club ni sélection (« libre » : renvoyé par son conseil, renvoi-manager.cjs).
static func nation_only(model: Dictionary) -> bool:
	return model.get("international", {}).get("role") in ["nation", "libre"]

static func libre(model: Dictionary) -> bool:
	return model.get("international", {}).get("role") == "libre"

## Nom affiché à la place du club pour un manager sans club.
static func nom_poste(model: Dictionary) -> String:
	return "Sans club" if libre(model) else str(managed_team(model).get("name", "Sélection"))

static func navigation_allowed(model: Dictionary, route: String) -> bool:
	# Match dirigé en direct par le sélectionneur sans club (22/12/2026) : l'écran du match, ce jour-là seulement.
	if route == "Match" and Amicaux.selection(model.get("next")): return true
	return not nation_only(model) or route in ["Accueil", "Création", "Packs", "Réception", "Sélections", "Calendrier", "Carrière", "Recherche", "Réglages"]

static func managed_team(model: Dictionary) -> Dictionary:
	var international: Dictionary = model.get("international", {})
	for team: Dictionary in international.get("teams", []):
		if team.id == international.get("nation"): return team
	return {}

# A consultation target belongs to the UI session, never to the sporting role.
static func team_by_id(model: Dictionary, nation_id: String) -> Dictionary:
	var international: Variant = model.get("international")
	if not international is Dictionary: return {}
	for team: Dictionary in international.get("teams", []):
		if str(team.get("id", "")) == nation_id: return team
	return {}

static func open_target(app: Control, nation_id: String) -> bool:
	if not target_available(app, nation_id): return false
	var reading: Dictionary = app.management_ui.get("international", {})
	reading.navigation_id = nation_id
	Visuel.filtrer_nation(app, "")
	app.management_ui.international_cible = ""
	app.management_ui.international = reading
	return true

## Arrivée sur un onglet précis depuis une autre lecture (fiche nationale : édition, disponibilités d'une nation) :
## la fiche ouverte est quittée. Appelée par l'historique, après la mémoire de la page de départ.
static func preparer_lecture(app: Control, lecture: Dictionary) -> void:
	var etat: Dictionary = app.management_ui.get("international", {})
	etat.navigation_id = ""
	app.management_ui.international = etat
	app.management_ui.international_cible = ""
	app.management_ui.international_section = str(lecture.get("section", ""))
	if lecture.get("edition") is Dictionary:
		var selection: Dictionary = lecture.edition.duplicate()
		if lecture.get("depuis_agenda", false):
			for edition: Dictionary in app.model.get("international", {}).get("editions", []):
				if edition.id == selection.get("edition") and edition.get("tables", []).is_empty():
					selection.mode = 1
					break
		app.management_ui.international_editions = selection
	if lecture.get("section") == "availability":
		var nation := str(lecture.get("nation", ""))
		Visuel.filtrer_nation(app, nation)
		# La navigation qui suit garde ce filtre ; toutes les autres le retirent (main_navigation.forget_subpages).
		if not nation.is_empty(): app.management_ui.international_arrivee = true

static func target_available(app: Control, nation_id: String) -> bool:
	return not nation_id.is_empty() and not team_by_id(app.model, nation_id).is_empty()

static func _projected_reading(app: Control, content: Control, target: Dictionary, control_name: String, caption: String) -> Control:
	if not app.navigation_controller.entity_available(target): return content
	var destination := target.duplicate(true)
	# Preserve the original label's immersive styling before wrapping it in a
	# transparent reading control. Generic legacy buttons have larger margins.
	preload("res://ui/immersive08/legacy_style.gd").apply(content, app.accent)
	var link := Button.new()
	link.name = control_name
	link.set_meta("immersive_style_applied", true)
	var cible := float(maxi(25, C.px(C.reach(30))))
	link.custom_minimum_size = content.get_combined_minimum_size()
	link.custom_minimum_size.y = maxf(link.custom_minimum_size.y, cible)
	link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if content is Label: link.add_theme_font_size_override("font_size", content.get_theme_font_size("font_size"))
	link.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	link.add_theme_stylebox_override("focus", G.T.box(Color.TRANSPARENT, 2, G.GOLD))
	link.set_meta("entity_kind", str(destination.kind))
	link.set_meta("entity_id", str(destination.id))
	link.accessibility_name = "Consulter · " + caption
	link.tooltip_text = link.accessibility_name
	link.pressed.connect(func(): app.navigation_controller.open_entity(destination))
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	link.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.minimum_size_changed.connect(func():
		if is_instance_valid(link): link.custom_minimum_size.y = maxf(content.get_combined_minimum_size().y, cible))
	return link

static func _nation_details(app: Control, team: Dictionary) -> Control:
	return load("res://ui/selections_nation.gd").page(app, team)

static func nation_badge(team: Dictionary, width: int) -> Control:
	var code := str(team.get("flagCode", "")).to_lower()
	var path := "res://art/flags/%s.svg" % code
	if not code.replace("-", "").is_valid_identifier() or not ResourceLoader.exists(path):
		return C.icon("flag", width, C.GOLD)
	var badge := TextureRect.new()
	badge.texture = load(path)
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.custom_minimum_size = Vector2(width, width * .7)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return badge

static func current_fixture(model: Dictionary) -> Dictionary:
	var fixture: Variant = model.get("international", {}).get("currentManagedFixture")
	return fixture if fixture is Dictionary and fixture.has("id") and fixture.has("date") else {}

static func _editable_fixture(model: Dictionary) -> Dictionary:
	var current := current_fixture(model)
	if not current.is_empty(): return current
	var upcoming: Variant = model.get("international", {}).get("nextManagedFixture")
	return upcoming if upcoming is Dictionary and upcoming.has("id") else {}

## « Jouer » de la sélection (11/12/2026). Double poste : le match se joue avec les écrans du club (avant-match, direct,
## après-match) dès qu'il est la rencontre du jour ; avant, le club joue d'abord (bouton grisé, `jouer_permis`).
## Sélectionneur seul : de même (22/12/2026) ; carrières d'avant, simulation.
static func ouvrir_avant_match(app: Control) -> void:
	if Amicaux.selection(app.model.get("next")):
		app._navigate("Match")
	elif nation_only(app.model):
		jouer_au_staff(app)

## « Jouer » actif : feuille complète et, en double poste, le match de la sélection est la rencontre du jour.
static func jouer_permis(app: Control) -> bool:
	if app.waiting or Sheet.incomplete(international_de(app.model)): return false
	return nation_only(app.model) or Amicaux.selection(app.model.get("next"))

## Motif de « Jouer » grisé, en un mot écrit sur le bouton (jamais de bulle) :
## « Club » tant que le club n'a pas joué (jour double : le motif qu'on ne règle pas ici passe en premier), « Feuille » tant
## qu'elle est incomplète. Vide si « Jouer » est actif ou en attente du moteur.
static func jouer_motif(app: Control) -> String:
	if app.waiting: return ""
	if not nation_only(app.model) and not Amicaux.selection(app.model.get("next")): return "Club"
	return "Feuille" if Sheet.incomplete(international_de(app.model)) else ""

## Texte du bouton : « Jouer », suivi du motif quand il est grisé.
static func jouer_texte(app: Control, base := "Jouer") -> String:
	var motif := jouer_motif(app)
	return base if motif.is_empty() else base + " · " + motif

static func international_de(model: Dictionary) -> Dictionary:
	var valeur: Variant = model.get("international")
	return valeur if valeur is Dictionary else {}

## Match de la sélection simulé (« Le staff s'en charge », sélectionneur seul) : national_play_match.
static func jouer_au_staff(app: Control) -> void:
	var fixture := current_fixture(app.model)
	if fixture.is_empty(): return
	var payload := {"fixtureId":fixture.id, "fromDate":fixture.date}
	var international: Dictionary = app.model.international
	# Feuille gardée par le moteur (04/12/2026) : il joue la feuille enregistrée ; incomplète en « Je fais moi-même », rien ne part.
	if Sheet.incomplete(international): return
	var available := Sheet.slots(international)
	if not available.is_empty() and Sheet.feuille(international).is_empty():
		var draft := Sheet.draft_for(app, international, fixture, available)
		payload.lineup = draft.slice(0, Sheet.XV.size())
		payload.reserves = draft.slice(Sheet.XV.size())
	app._command("national_play_match", payload)

## Calendrier du sélectionneur sans club : la liste des matchs (choix de Léo du 07/12/2026).
static func calendar(app: Control) -> Control:
	return load("res://ui/agenda_calendrier.gd").nation(app)

static func _today(model: Dictionary) -> String:
	return str(model.get("meta", {}).get("calendarToday", model.get("calendarPlanning", {}).get("today", "")))

static func _team_names(international: Dictionary) -> Dictionary:
	var names := {}
	var extra: Variant = international.get("teamNames")
	if extra is Dictionary:
		for id: Variant in extra: names[id] = extra[id]
	for team: Dictionary in international.get("teams", []):
		names[team.id] = team.name
	return names

static func _fixture_name(fixture: Dictionary, names: Dictionary) -> String:
	var home: Variant = fixture.get("homeId")
	var away: Variant = fixture.get("awayId")
	var home_name: String = names.get(home, home) if home is String else "À déterminer"
	var away_name: String = names.get(away, away) if away is String else "À déterminer"
	return "%s – %s" % [home_name, away_name]

static func _add_play_button(app: Control, parent: Control, international: Dictionary, names: Dictionary) -> void:
	var fixture := current_fixture(app.model)
	if not fixture.is_empty():
		var play := G.button(jouer_texte(app, "Jouer · " + _fixture_name(fixture, names)), ouvrir_avant_match.bind(app), true)
		play.name = "NationalPlayMatch"
		# Le motif est déjà écrit sur le bouton (jouer_texte) : il garde son dessin.
		Ferme.si(play, not jouer_permis(app) and not app.waiting, "feuille" if jouer_motif(app) == "Feuille" else "club", "", Ferme.ECRAN)
		Ferme.occupe(play, app.waiting)
		parent.add_child(play)
	elif international.get("nextManagedFixture") is Dictionary:
		var next: Dictionary = international.nextManagedFixture
		parent.add_child(G.wrap("Prochain match · %s · %s" % [P.fixture_date(next), _fixture_name(next, names)]))

static func build(app: Control) -> Control:
	# Arrivée depuis un courrier (nation demandée) : on affiche toujours les onglets, jamais une fiche nation restée ouverte ;
	# en section Offres la nation demandée est mise en avant (une seule fois).
	var demande := str(app.management_ui.get("international_nation", ""))
	var offre_demandee := ""
	if not demande.is_empty():
		app.management_ui.international_nation = ""
		if str(app.management_ui.get("international_section", "")) == "offers": offre_demandee = demande
		app.management_ui.international_cible = offre_demandee
		var lecture: Dictionary = app.management_ui.get("international", {})
		lecture.navigation_id = ""
		app.management_ui.international = lecture
	var target := team_by_id(app.model, str(app.management_ui.get("international", {}).get("navigation_id", "")))
	if not target.is_empty(): return _nation_details(app, target)
	# Ni club ni sélection : pas de convocations, l'écran ouvre sur les sélections libres.
	if libre(app.model) and not str(app.management_ui.get("international_section", "")) in ["editions", "offers"]: app.management_ui.international_section = "offers"
	var page := G.v(10)
	page.name = "InternationalSelections"
	G.fill(page, true)
	var international: Dictionary = app.model.get("international", {})
	var names := _team_names(international)
	var role: String = international.get("role", "club")
	var tabs := TabContainer.new()
	tabs.name = "InternationalTabs"
	tabs.tabs_visible = false
	G.fill(tabs, true)
	var sections := ["callups", "editions", "offers", "availability"]
	var titres := ["Convocations", "Compétitions", "Offres", "Disponibilités"]
	# Sélectionneur sans club : pas d'onglets, chaque écran est une entrée du menu de gauche (menu_selection.gd).
	var menu: Script = load("res://ui/menu_selection.gd")
	var seul := nation_only(app.model)
	var aller := func(section: String):
		if seul: menu.ouvrir(app, section)
		else: tabs.current_tab = maxi(0, sections.find(section))
	tabs.add_child(SelVue.apercu(app, international, names, MISE_EN_PAGE, aller))
	tabs.add_child(_editions(app, international, names))
	tabs.add_child(Visuel.offres(app, international, role, offre_demandee))
	tabs.add_child(Visuel.disponibilites(app))
	var fixture := _editable_fixture(app.model)
	var available := Sheet.slots(international)
	if not fixture.is_empty() and not available.is_empty():
		sections.append("sheet")
		titres.append("Feuille de match")
		# Feuille de match : écran de composition du club pour la sélection (page dédiée, immersive08/tactics_nation.gd) ;
		# l'onglet ne porte rien ici, le choisir redessine l'écran sur cette page.
		var feuille := Control.new()
		feuille.name = "Feuille de match"
		tabs.add_child(feuille)
	tabs.current_tab = maxi(0, sections.find(app.management_ui.get("international_section", "")))
	var depart := maxi(0, sections.find(app.management_ui.get("international_section", "")))
	# Onglet affiché : le moteur réémet l'onglet de départ à l'entrée dans l'arbre, ce n'est pas un changement.
	var affiche: Array[int] = [depart]
	tabs.tab_changed.connect(func(index: int):
		Visuel._fermer_fenetre(app)
		if index != depart: app.management_ui.international_cible = ""
		app.management_ui.international_section = sections[index]
		if index != affiche[0] and is_instance_valid(app.navigation_controller): app.navigation_controller.noter_onglet()
		affiche[0] = index
		if sections[index] == "sheet":
			app._render.call_deferred()
			return
		# Un changement d'onglet retire le filtre de nation : la page Disponibilités, déjà construite, est refaite.
		if index != depart and Visuel.filtre_nation_actif(app):
			Visuel.filtrer_nation(app, "")
			_refaire_disponibilites(app, tabs))
	# En-tête : onglets en pastilles (le TabContainer garde son nom et son ordre, sa barre est cachée).
	if not seul:
		var pastilles := SelVue.pastilles_onglets(tabs, sections, titres)
		Visuel.marquer(pastilles)
		page.add_child(pastilles)
	_add_play_button(app, page, international, names)
	page.add_child(tabs)
	return page

## Remplace le contenu de l'onglet Disponibilités sans reconstruire l'écran (ni ajouter d'étape à l'historique).
static func _refaire_disponibilites(app: Control, tabs: TabContainer) -> void:
	var page := tabs.get_node_or_null("Disponibilités")
	if page == null: return
	var neuve := Visuel.disponibilites(app)
	for enfant: Node in page.get_children():
		page.remove_child(enfant)
		enfant.queue_free()
	for enfant: Node in neuve.get_children():
		neuve.remove_child(enfant)
		page.add_child(enfant)
	neuve.free()

static func _callups(app: Control, international: Dictionary, names: Dictionary) -> Control:
	var view := G.v()
	view.name = "Convocations"
	var squad: Array = app.model.get("squad", []) if app.model.get("squad") is Array else []
	for callup: Dictionary in international.get("callups", []):
		var list := G.panel(view)
		var caption := str(names.get(callup.nation, callup.nation))
		var heading := G.section(caption, _period(callup.from, callup.through))
		var title := heading.get_child(0) as Control
		heading.remove_child(title)
		var title_link := _projected_reading(app, title, {"kind":"nation", "id":str(callup.nation)}, "InternationalCallupNation_" + str(callup.nation).validate_node_name(), caption)
		heading.add_child(title_link)
		heading.move_child(title_link, 0)
		# Drapeau de la sélection devant son nom : la convocation se lit d'un coup d'œil.
		var top := G.h(12)
		list.add_child(top)
		top.add_child(nation_badge(team_by_id(app.model, str(callup.nation)), 46))
		G.fill(heading)
		top.add_child(heading)
		for player: Dictionary in callup.get("players", []):
			var identity := "%s · %s · %s ans" % [player.name, player.pos, G.n(player.age)]
			identity += " · Niveau " + G.rating_text(player)
			var row := G.h(10)
			list.add_child(row)
			var known: Dictionary = player
			for person: Variant in squad:
				if person is Dictionary and str(person.get("id", "")) == str(player.get("id", "")): known = person
			var face := G.portrait(posmod(str(player.get("id", player.name)).hash(), 32), 38, known)
			face.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(face)
			var reading := _projected_reading(app, G.wrap(identity, 15, G.INK), {"kind":"player", "id":str(player.get("id", ""))}, "InternationalCallupPlayer_" + str(player.get("id", "")).validate_node_name(), str(player.name))
			reading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			G.fill(reading)
			row.add_child(reading)
	if view.get_child_count() == 0:
		# Aucune phrase : une pastille d'état (coche + deux mots), cliquable vers les disponibilités.
		view.add_child(PastillesClub.pastille("Groupe au complet", PastillesClub.VERT, "check", "Aucun joueur du club convoqué cette semaine", 22, "InternationalCallupsNone", Availability.open.bind(app)))
	return view

static func _edition_year(edition: Dictionary) -> int:
	var year := str(edition.get("year", "")).to_int()
	if year > 0: return year
	var suffix := str(edition.get("id", "")).right(4)
	if suffix.is_valid_int(): return suffix.to_int()
	var fixtures: Array = edition.get("fixtures", [])
	return str(fixtures[0].get("date", "")).left(4).to_int() if not fixtures.is_empty() else 0

static func _edition_title(edition: Dictionary, year: int) -> String:
	var title: String = edition.get("name", edition.get("id", "Édition"))
	return title + " · " + str(year) if year > 0 and not title.contains(str(year)) else title

static func host_mail_edition(model: Dictionary, event: Dictionary) -> Dictionary:
	var id := str(event.get("id", ""))
	if event.get("kind") != "international_host" or id.get_slice("/", 0) not in ["host", "host-guide"]: return {}
	var edition_id := id.substr(id.find("/") + 1)
	var international: Dictionary = model.get("international", {})
	for edition: Dictionary in international.get("editions", []):
		if edition.get("id") == edition_id and not _host_data(edition).is_empty(): return edition
	for archive: Dictionary in international.get("archivedEditions", []):
		if archive.get("id") == edition_id and archive.get("hasHost", false): return archive
	return {}

static func host_mail_caption(edition: Dictionary) -> String:
	var year := _edition_year(edition)
	return "Voir l’accueil %d" % year if year > 0 else "Voir l’accueil"

static func open_host(app: Control, edition: Dictionary) -> void:
	app.navigation_controller.open_entity({"kind": "menu", "route": "Sélections", "section": "editions",
		"edition": {"year":_edition_year(edition), "edition":edition.id, "mode":2}})

static func _default_year(years: Array[int], today: String) -> int:
	var target := today.left(4).to_int()
	if target > 0:
		for year in years:
			if year >= target: return year
	return years.back()

static func _picker(parent: Node, id: String, caption: String, choices: Array, selected: int, action: Callable) -> void:
	parent.add_child(G.label(caption, 14, G.MUTED))
	var picker := OptionButton.new()
	picker.name = id
	picker.accessibility_name = caption
	for choice: Variant in choices: picker.add_item(str(choice))
	picker.select(selected)
	picker.item_selected.connect(action)
	parent.add_child(picker)

static func _refresh_editions(app: Control, id: String) -> void:
	app._render(false)
	var focus := app.find_child(id, true, false) as Control
	if focus != null: FocusLater.grab(focus)

static func _request_archived_edition(app: Control, view: Control, id: String, state: Dictionary) -> void:
	if not view.is_visible_in_tree() or app.route != "Sélections" or app.waiting: return
	if state.get("archive_request") == id and app.last_command == "national_edition" and not app.bridge.last_response_ok: return
	if app._command("national_edition", {"editionId": id}): state.archive_request = id

static func _editions(app: Control, international: Dictionary, names: Dictionary) -> Control:
	var view := G.v()
	view.name = "Compétitions"
	var years: Array[int] = []
	var grouped := {}
	var editions_and_archives: Array = international.get("editions", []) + international.get("archivedEditions", [])
	for edition: Dictionary in editions_and_archives:
		var year := _edition_year(edition)
		if not grouped.has(year):
			grouped[year] = []
			years.append(year)
		grouped[year].append(edition)
	if years.is_empty():
		view.add_child(G.wrap("Aucune édition internationale disponible."))
		return view
	years.sort()
	var state: Dictionary = app.management_ui.get("international_editions", {})
	app.management_ui.international_editions = state
	var year: int = int(state.get("year", -1))
	if not year in years: year = _default_year(years, _today(app.model))
	var editions: Array = grouped[year]
	var ids := editions.map(func(edition: Dictionary): return edition.id)
	var index := maxi(0, ids.find(state.get("edition", "")))
	var current: Dictionary = editions[index]
	var controls := G.h(12)
	view.add_child(controls)
	var year_labels := years.map(func(value: int): return str(value) if value > 0 else "Sans année")
	_picker(controls, "InternationalEditionYear", "Année", year_labels, years.find(year), func(selected: int):
		state.erase("archive_request")
		state.merge({"year":years[selected], "edition":"", "page":0, "pool":0}, true)
		_refresh_editions(app, "InternationalEditionYear"))
	var titles := editions.map(func(edition: Dictionary): return _edition_title(edition, year))
	_picker(controls, "InternationalEdition", "Édition", titles, index, func(selected: int):
		state.erase("archive_request")
		state.merge({"edition":ids[selected], "page":0, "pool":0}, true)
		_refresh_editions(app, "InternationalEdition"))
	if not current.has("fixtures"):
		var id := str(current.id)
		var detail: Dictionary = app.model.get("nationalEdition", {})
		if detail.get("id") != id:
			# Les autres onglets sont aussi construits à l'ouverture. Seul l'onglet visible lance la lecture.
			var request := func():
				if is_instance_valid(view): _request_archived_edition(app, view, id, state)
			view.ready.connect(func(): request.call_deferred())
			view.visibility_changed.connect(func(): request.call_deferred())
			return view
		current = detail
	var host := _host_data(current)
	var modes := ["Classement", "Rencontres"]
	if not host.is_empty(): modes.append("Accueil")
	# Sans club, Compétitions est une entrée du menu : elle s'ouvre sur les rencontres.
	var mode := int(state.get("mode", 1 if nation_only(app.model) else 0))
	if mode < 0 or mode >= modes.size(): mode = 0
	_picker(controls, "InternationalEditionMode", "Vue", modes, mode, func(selected: int):
		state.mode = selected
		_refresh_editions(app, "InternationalEditionMode"))
	# Rencontres : liste compacte groupée par journée et par tour (choix de Léo du 03/12/2026, proposition P1).
	if mode == 1:
		G.fill(view, true)
		load("res://ui/selections_rencontres.gd").vue(app, view, current, names, SelVue._sans_annee(_edition_title(current, year)) + " " + str(year))
		return view
	var list := G.panel(view)
	list.add_child(G.section(_edition_title(current, year)))
	match mode:
		0: _edition_standings(app, list, current.get("tables", []), names, state)
		2: _edition_host(list, host)
	return view

static func _host_data(edition: Dictionary) -> Dictionary:
	var host: Variant = edition.get("host")
	return host if host is Dictionary else {}

static func _host_text(data: Dictionary, key: String) -> String:
	var value: Variant = data.get(key)
	return value.strip_edges() if value is String else ""

static func _edition_host(parent: Control, host: Dictionary) -> void:
	var card := G.v(8)
	card.name = "InternationalHostDetails"
	parent.add_child(card)
	var countries: Variant = host.get("countries")
	var country_names := {}
	if countries is Array:
		for country: Dictionary in countries:
			var name := _host_text(country, "name")
			if name.is_empty(): continue
			country_names[country.get("id", name)] = name
			var capital := _host_text(country, "capital")
			card.add_child(G.section(name, "Capitale · " + capital if not capital.is_empty() else ""))
			var details: Variant = country.get("details")
			if details is Array:
				for detail: Variant in details:
					if detail is String and not detail.strip_edges().is_empty():
						card.add_child(G.wrap(detail, 15, G.INK))
	var final_country := _host_text(host, "finalCountry")
	var final_site: Array[String] = []
	for part: String in [_host_text(host, "stadium"), _host_text(host, "city"), str(country_names.get(final_country, final_country))]:
		if not part.is_empty(): final_site.append(part)
	if not final_site.is_empty():
		card.add_child(G.section("Finale", " · ".join(final_site)))
	for date_field: Array in [["opens", "Ouverture"], ["ends", "Clôture"], ["announcementDate", "Annonce"]]:
		var date := P.fixture_date({"date":_host_text(host, date_field[0])})
		if not date.is_empty(): card.add_child(G.wrap(date_field[1] + " · " + date, 15, G.INK))

static func _edition_standings(app: Control, list: Control, tables: Array, names: Dictionary, state: Dictionary) -> void:
	if tables.is_empty():
		list.add_child(G.wrap("Aucun classement pour cette édition."))
		return
	var pool := clampi(int(state.get("pool", 0)), 0, tables.size() - 1)
	if tables.size() > 1:
		var options := tables.map(func(table: Dictionary): return "Poule " + str(table.pool) if table.get("pool") != null else "Classement")
		var controls := G.h()
		list.add_child(controls)
		_picker(controls, "InternationalEditionPool", "Poule", options, pool, func(selected: int):
			state.pool = selected
			_refresh_editions(app, "InternationalEditionPool"))
	for row: Dictionary in tables[pool].get("rows", []):
		var team: String = row.get("teamId", "")
		var caption := "%s. %s · %s J · %s pts" % [G.n(row.rank), names.get(team, team), G.n(row.played), G.n(row.points)]
		list.add_child(_projected_reading(app, G.wrap(caption, 15, G.INK), {"kind":"nation", "id":team}, "InternationalStandingNation_" + team.validate_node_name(), str(names.get(team, team))))

static func _take(app: Control, nation: String, name: String, role: String) -> void:
	var detail := "Tu continueras à diriger ton club et prendras en charge cette sélection." if role == "dual" else "Ta carrière se poursuivra à la tête de cette sélection."
	app.confirm("Prendre en charge " + name, detail,
		func(): app._command("national_take_job", {"nation":nation, "role":role, "confirmed":true}))
