extends RefCounted
const FocusLater := preload("res://ui/focus_later.gd")
const G = preload("res://ui/carnet_skin.gd")
const Semantics = preload("res://ui/data_semantics.gd")
const CalendarIcons = preload("res://ui/immersive08/components.gd")
const CalendarProjection = preload("res://ui/immersive08/projection.gd")

static func competition_name(id: String, model: Dictionary = {}) -> String:
	var projected: Dictionary = model.get("meta", {}).get("competitionIdentities", {}).get(id, {})
	var fallback := "Championnat" if id.is_empty() else id
	return str(projected.get("name", {
		"elite":"Élite", "accession":"Accession", "prem":"Élite anglaise",
		"urc":"Ligue intercontinentale", "srp":"Ligue du Pacifique",
		"jlo-d1":"Élite japonaise", "jlo-d2":"Accession japonaise", "jlo-d1-d2":"Barrage Japon D1 / D2",
		"nationale":"Division fédérale", "champ":"Accession anglaise",
		"access-nationale":"Barrage Accession / Fédérale", "champions":"Coupe continentale Élite",
		"challenge":"Coupe continentale Accession", "access":"Barrage d’accession",
	}.get(id, fallback)))

static func phase_name(phase: String) -> String:
	return {"league":"Phase régulière","pool":"Phase de poules","barrage":"Barrage","elimination":"Match de barrage","promotion":"Barrage aller-retour","third-place":"Petite finale","r16":"Huitième de finale","quarter":"Quart de finale","semi":"Demi-finale","final":"Finale","access":"Barrage d’accession","ended":"Compétition terminée"}.get(phase, phase)

static func _calendar_date(iso: String) -> String:
	var parts := iso.split("-")
	return "%s/%s/%s" % [parts[2], parts[1], parts[0]] if parts.size() == 3 else iso

static func archive_titles(year: Dictionary) -> Array:
	var titles: Array = []
	var champions: Variant = year.get("champions", [])
	if champions is Array: titles.append_array(champions)
	elif champions is Dictionary:
		for id in champions:
			if champions[id] != null: titles.append({"leagueId":id,"clubId":champions[id]})
	for id in ["champions", "challenge"]:
		var champion: Variant = year.get("europe", {}).get(id, {}).get("champion")
		if champion != null: titles.append({"leagueId":id,"clubId":champion})
	return titles

# Resize only the standings presentation, keeping the live career and navigation.
class StandingsLayout extends HBoxContainer:
	var table_frame: Control
	var context: Control
	var scroll: ScrollContainer
	var list: VBoxContainer
	var total := 0
	var capacity := 6
	var redraw: Callable
	var pending := false
	func _ready() -> void:
		resized.connect(_schedule)
		scroll.resized.connect(_schedule)
		_schedule()
	func _schedule() -> void:
		if pending: return
		pending = true
		_adapt.call_deferred()
	func _adapt() -> void:
		pending = false
		if not is_inside_tree() or scroll.size.y <= 0: return
		var wide := size.x >= 1380
		context.visible = wide
		table_frame.custom_minimum_size.x = 1040 if wide else 0
		table_frame.size_flags_horizontal = Control.SIZE_FILL if wide else Control.SIZE_EXPAND_FILL
		var overhead := 36.0
		var stride := 36.0
		if list.get_child_count() >= 2:
			overhead = list.get_child(0).get_combined_minimum_size().y + list.get_child(1).get_combined_minimum_size().y + 6
		for child: Control in list.get_children().slice(2):
			stride = maxf(stride,child.get_combined_minimum_size().y + 3)
		var next_capacity := clampi(floori((scroll.size.y-overhead-4)/stride),1,maxi(1,total))
		if next_capacity != capacity:
			capacity = next_capacity
			redraw.call(capacity)

static func _page_turn(app:Control,id:String,state:Dictionary,page:int,button_index:int) -> void:
	state.page=page
	app._render()
	var content: Control = app.root_content
	# Le classement peut recalculer sa pagination après le montage.
	await app.get_tree().process_frame
	if not is_instance_valid(content) or not content.is_inside_tree(): return
	var row := content.find_child(id,true,false) as Control
	if row==null or not row.is_visible_in_tree(): return
	var target: Button = row.get_child(button_index)
	if target.disabled: target = row.get_child(2 if button_index==0 else 0)
	if not target.disabled: target.grab_focus()

static func _paged(app:Control,parent:Node,id:String,total:int,capacity:int,state_id:String="") -> Vector2i:
	var key:=state_id if not state_id.is_empty() else id
	if not app.management_ui.get(key) is Dictionary:app.management_ui[key]={"page":0}
	var state:Dictionary=app.management_ui[key]
	var pages:=maxi(1,ceili(float(total)/capacity))
	state.page=clampi(int(state.page),0,pages-1)
	var row:=G.h(8)
	row.name=id
	parent.add_child(row)
	var previous:=G.reading_button(G.button("← Précédent",func():_page_turn(app,id,state,maxi(0,int(state.page)-1),0)),88)
	previous.disabled=int(state.page)==0
	row.add_child(previous)
	var caption:=G.label("Page %d / %d"%[int(state.page)+1,pages],12,G.MUTED)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	G.fill(caption);row.add_child(caption)
	var next:=G.reading_button(G.button("Suivant →",func():_page_turn(app,id,state,mini(pages-1,int(state.page)+1),2)),88)
	next.disabled=int(state.page)>=pages-1
	row.add_child(next)
	return Vector2i(int(state.page)*capacity,mini(total,(int(state.page)+1)*capacity))

static func office(app: Control) -> Control:
	return preload("res://ui/office_view.gd").build(app)

static func club(app: Control) -> Control:
	var page := G.v(10)
	page.name = "CarnetClub"
	G.fill(page, true)
	var tabs := TabContainer.new()
	tabs.name = "ClubTabs"
	tabs.theme = G.T.paper()
	tabs.custom_minimum_size.y = 420
	G.fill(tabs, true)
	page.add_child(tabs)
	var territory := _territory(app)
	territory.name = "ClubTerritory"
	tabs.add_child(territory)
	tabs.set_tab_title(0, "Territoire")
	var memory: Control = preload("res://ui/club_memory_view.gd").build(app)
	tabs.add_child(memory)
	tabs.set_tab_title(1, "Histoire")
	tabs.current_tab = clampi(int(app.management_ui.get("club_tab", 0)), 0, 1)
	tabs.tab_changed.connect(func(index: int): app.management_ui.club_tab = index)
	return page

static func territory_city_picture(club: Dictionary, dark: bool = true) -> Control:
	var picture := G.club_picture(club, "city", dark)
	var city: Variant = G.identity(club).get("city")
	if picture.get_meta("photo_kind") == "generated" and (not city is String or city.strip_edges().is_empty()):
		picture.free()
		return null
	return picture

static func _territory(app: Control) -> Control:
	var page := G.v(14)
	page.name = "ClubTerritory"
	G.fill(page, true)
	var c := G.identity(app.model.club)
	var photos := G.h(14)
	G.fill(photos, true)
	page.add_child(photos)
	for kind in ["city", "stadium"]:
		var photo: Dictionary = c.get("photos", {}).get(kind, {})
		var picture := territory_city_picture(app.model.club) if kind == "city" else G.club_picture(app.model.club, kind)
		if picture == null:
			var placeholder := G.panel(photos, 0.5)
			placeholder.add_child(G.label("LE TERRITOIRE", 14, G.MUTED))
			placeholder.add_child(G.wrap("Ville non renseignée", 22, G.INK))
			continue
		G.fill(picture, true, 1.2 if kind == "city" else 1.0)
		photos.add_child(picture)
		var content: VBoxContainer = picture.get_meta("content")
		content.add_child(G.label("LE TERRITOIRE" if kind == "city" else "LE STADE", 14, G.WHITE))
		var spacer := G.spacer()
		content.add_child(spacer)
		var supplied: Variant = c.get(kind)
		var place := str(supplied).strip_edges() if supplied != null else ""
		# Donnée absente : pas de titre inventé.
		if not place.is_empty():
			var title := G.wrap(place, 34, G.WHITE)
			title.add_theme_font_override("font", G.T.DISPLAY)
			title.add_theme_font_size_override("font_size", 24)
			content.add_child(title)
		var source: String = picture.get_meta("photo_kind")
		if source == "pack":
			var credit := G.wrap("Photo · " + str(photo.get("credit", "")), 12, G.WHITE)
			credit.name = "VenuePhotoCredit_" + kind
			credit.mouse_filter = Control.MOUSE_FILTER_STOP
			credit.tooltip_text = "Source : %s\nLicence : %s" % [photo.get("source", ""), photo.get("license", "")]
			content.add_child(credit)
		else:
			content.add_child(G.wrap("Crédit photo" if source == "archive" else "Vue du club", 12, G.WHITE))
		if kind == "stadium":
			content.move_child(spacer, content.get_child_count() - 1)
	var dossier := G.panel(page)
	var row := G.h(20)
	dossier.add_child(row)
	row.add_child(G.crest(c, 78))
	var text := G.v(6)
	G.fill(text)
	row.add_child(text)
	text.add_child(G.wrap(c.get("name", "Ton club"), 28, G.INK))
	text.add_child(G.wrap("Un territoire, une identité, une saison à écrire.", 16, G.accent_ink(app.accent)))
	text.add_child(G.wrap("Retrouve les repères du territoire et l’histoire du club.", 13))
	row.add_child(G.button("CRÉDITS & LICENCES", app._credits))
	return page

static func calendar(app: Control) -> Control:
	# TEMPORAIRE (captures des options de l'agenda du club) : CD_OPTION_AGENDA=A|B ; sans variable, page d'origine.
	var option := OS.get_environment("CD_OPTION_AGENDA")
	if option in ["A", "B"]: return load("res://ui/agenda_options.gd").club(app, option)
	var page := G.h(14)
	page.name = "CarnetCalendar"
	G.fill(page, true)
	var sheet := G.panel(page)
	G.chapter(sheet,"06","Les rendez-vous du club","Résultats et rencontres à venir · les phases finales se précisent au fil de la saison.",app.accent)
	var season := preload("res://ui/immersive08/season_preparation.gd")
	var meta: Dictionary = app.model.get("meta", {})
	var japan := season.is_japan(meta)
	var preparation := season.data(meta) if japan or meta.get("leagueId")=="srp" else {}
	if not preparation.is_empty():
		var summary := G.h(12)
		sheet.add_child(summary)
		summary.add_child(G.fill(G.wrap("Prochain match le " + _calendar_date(preparation.nextDate), 13, G.GOLD)))
		var prepare := G.reading_button(G.button("Ouvrir le dossier de préparation", func(): app.Immersive.open_preparation(app,0), true), 196)
		prepare.name = "CalendarJapanPreparation" if japan else "CalendarPacificPreparation"
		prepare.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		summary.add_child(prepare)
	var list := G.scroll(sheet)
	list.get_parent().name="CalendarScroll"
	var fixtures: Array = app.model.get("calendar", [])
	var international: bool = app.model.get("meta", {}).get("mode") == "world"
	var bounds:=_paged(app,sheet,"CalendarPagination",fixtures.size(),5)
	if fixtures.is_empty(): list.add_child(G.wrap("Aucune rencontre programmée pour le moment.", 16))
	for fixture in fixtures.slice(bounds.x,bounds.y):
		var tile := G.card(list, G.accent_ink(app.accent) if not fixture.get("played", false) and fixture.get("week", -1) == app.model.meta.get("week", -2) else G.LINE)
		tile.set_meta("fixture_id", fixture.get("id", ""))
		var row := G.h(12)
		row.custom_minimum_size.y = 36
		tile.add_child(row)
		var caption: String = fixture.get("label", "Semaine " + G.n(fixture.get("week", 0)))
		caption = {"barrage":"Barrage","semi":"Demi-finale","final":"Finale","access":"Barrage d’accession"}.get(caption,caption)
		var competition_id := str(fixture.get("competitionId", ""))
		var japanese := competition_id in ["jlo-d1", "jlo-d2", "jlo-d1-d2"]
		var fixture_title := ""
		if international:
			var details := G.v(1)
			details.custom_minimum_size.x = 174
			row.add_child(details)
			var competition := competition_name(competition_id, app.model)
			var date := G.label(_calendar_date(str(fixture.get("date", ""))), 13, G.GOLD)
			date.name = "CalendarFixtureDate"
			details.add_child(date)
			var phase := str(fixture.get("phase", ""))
			var stage := "J%d · %s" % [int(fixture.get("competitionRound", 0)) + 1, "Poules" if phase == "pool" else "Championnat"] if phase in ["league", "pool"] else phase_name(phase)
			if competition_id == "jlo-d1-d2":
				var leg: Variant = fixture.get("leg")
				if leg is int or leg is float: stage = "Manche %d" % int(leg)
			elif competition_id == "jlo-d1" and phase == "quarter":
				stage = "Barrage D1"
			fixture_title = competition + " · " + stage
			details.add_child(G.wrap(fixture_title, 12, G.INK))
			var venue := str(fixture.get("venue", ""))
			if not venue.is_empty(): details.add_child(G.wrap(venue, 11, G.MUTED))
		else:
			row.add_child(G.cell(caption, 132, G.MUTED))
		var location := CalendarProjection.fixture_location_kind(fixture, app.model.club.id)
		var marker := CalendarIcons.icon(CalendarIcons.fixture_location_icon(location),22,G.GOLD)
		marker.name = "CalendarLocation"
		marker.accessibility_name = {"home":"À domicile","away":"À l’extérieur","neutral":"Terrain neutre"}.get(location,"Terrain à confirmer")
		marker.tooltip_text = marker.accessibility_name
		marker.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(marker)
		var home: Dictionary = fixture.get("home", {})
		var away: Dictionary = fixture.get("away", {})
		row.add_child(G.crest(home, 36))
		row.add_child(G.cell(G.club_name(home), 128, G.INK, true))
		var score: Variant = fixture.get("score")
		var scores := G.cell("%s — %s" % [G.n(score[0]), G.n(score[1])] if score is Array else "à jouer", 85, G.GOLD)
		scores.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		scores.add_theme_font_size_override("font_size", 18)
		row.add_child(scores)
		var opponent := G.cell(G.club_name(away), 128, G.INK, true)
		opponent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(opponent)
		row.add_child(G.crest(away, 36))
		if japanese or (international and competition_id in ["champions", "challenge"]):
			var detail := G.reading_button(G.button("Détail", func(): _calendar_fixture_detail(app, fixture, fixture_title)), 72)
			detail.name = "CalendarFixtureOpen_" + str(fixture.id).replace(":", "_")
			detail.accessibility_name = "Détail · %s · %s – %s" % [_calendar_date(fixture.date), G.club_name(home), G.club_name(away)]
			detail.tooltip_text = detail.accessibility_name
			detail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(detail)
		var winner: Variant = fixture.get("winner")
		if international and score is Array and score[0] == score[1] and winner != null:
			tile.add_child(G.wrap("Qualifié après départage · " + G.club_name(home if home.get("id") == winner else away), 12, G.GOLD))
		list.add_child(G.separator())
	return page

static func _calendar_fixture_detail(app: Control, fixture: Dictionary, title: String) -> void:
	var style := preload("res://ui/immersive08/components.gd")
	var view := preload("res://ui/decision_views.gd").dialog(app, title, "CompetitionFixtureDetails", 760)
	var body: VBoxContainer = view[1]
	var home: Dictionary = fixture.get("home", {})
	var away: Dictionary = fixture.get("away", {})
	body.add_child(style.wrap("%s  —  %s" % [G.club_name(home), G.club_name(away)], 38, style.IVORY, true, 700))
	var date := _calendar_date(str(fixture.get("date", "")))
	if not date.is_empty(): body.add_child(style.wrap(date, 32, style.GOLD, true, 700))
	for note: String in japan_date_notes(fixture): body.add_child(style.wrap(note, 28, style.MUTED))
	var venue := str(fixture.get("venue", ""))
	if fixture.get("neutral", false) and venue != "Terrain neutre":
		venue = "Terrain neutre" if venue.is_empty() else "Terrain neutre · " + venue
	if not venue.is_empty(): body.add_child(style.wrap(venue, 30, style.IVORY))
	var score: Variant = fixture.get("score")
	if score is Array and score.size() == 2:
		body.add_child(style.wrap("Score · %s — %s" % [G.n(score[0]), G.n(score[1])], 36, style.IVORY, true, 700))
	else:
		var status := "Score non renseigné" if fixture.get("played", false) else "Match à jouer"
		body.add_child(style.wrap(status, 30, style.GOLD, true, 700))
	var winner: Variant = fixture.get("winner")
	if winner != null and winner in [home.get("id"), away.get("id")]:
		body.add_child(style.wrap("Vainqueur · " + G.club_name(home if home.get("id") == winner else away), 28, style.MUTED))
	app.ImmersiveDialogs.show_centered(view[0], Vector2i(760, 520))

static func japan_date_notes(fixture: Dictionary) -> Array[String]:
	var notes: Array[String] = []
	var source: String = {
		"published": "Date publiée",
		"simulation-earliest-option": "Date retenue parmi les options publiées",
		"simulation-window": "Date prévue dans la fenêtre publiée",
		"simulation-future-calendar": "Date prévue pour cette saison",
	}.get(fixture.get("dateSource", ""), "")
	if not source.is_empty(): notes.append(source)
	var window: Array = fixture.get("dateWindow", [])
	var options: Array = fixture.get("dateOptions", [])
	if window.size() == 2:
		notes.append("Fenêtre du %s au %s" % [_calendar_date(window[0]), _calendar_date(window[1])])
	elif options.size() > 1:
		notes.append("Dates possibles · " + " · ".join(options.map(_calendar_date)))
	return notes

static func _standings_rows(app: Control, list: VBoxContainer, rows: Array, bounds: Vector2i) -> void:
	var header := G.h(12)
	list.add_child(header)
	for pair in [["RG",36],["CLUB",220],["MJ",40],["V",36],["N",36],["D",36],["DIFF.",66],["PTS",52],["FORME",136]]:
		header.add_child(G.cell(pair[0],pair[1],G.MUTED,pair[0] == "CLUB"))
	list.add_child(G.separator())
	for club: Dictionary in rows.slice(bounds.x,bounds.y):
		var frame := PanelContainer.new()
		frame.name = "StandingsRow_" + str(club.id)
		frame.custom_minimum_size.y = 32
		frame.set_meta("club_id",club.id)
		var own: bool = club.id == app.model.club.id
		var style := G.T.box(Color(app.accent,.10) if own else Color.TRANSPARENT, 2)
		if own:
			style.border_color = G.accent_ink(app.accent)
			style.border_width_bottom = 2
		style.content_margin_left = 0
		style.content_margin_right = 0
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		frame.add_theme_stylebox_override("panel", style)
		list.add_child(frame)
		var row := G.h(12)
		frame.add_child(row)
		row.add_child(G.cell(Semantics.count_text(club.get("rank")),36,G.accent_ink(app.accent) if own else G.MUTED))
		row.add_child(club_cell(app, club, 220))
		row.add_child(G.cell(Semantics.count_text(club.get("played")),40,G.MUTED))
		for pair in [["won","V"],["drawn","N"],["lost","D"]]:
			var badge := Semantics.count_badge(club.get(pair[0]), pair[1], 36)
			badge.name = "StandingCount_" + pair[0]
			row.add_child(badge)
		row.add_child(G.cell(Semantics.difference_text(club.get("pf"),club.get("pa")),66))
		var points := G.cell(Semantics.number_text(club.get("points")),52,G.GOLD)
		points.add_theme_font_size_override("font_size",19)
		row.add_child(points)
		var form := Semantics.recent_form(club.get("form"))
		form.custom_minimum_size.x = 136
		row.add_child(form)

## Nom de club cliquable des tableaux en petite fenêtre (fiche du club ; le vôtre : écran Club).
static func club_cell(app: Control, club: Dictionary, width: int) -> Control:
	var cell := G.cell(G.club_name(club), width, G.INK, true)
	var Link = load("res://ui/entity_link.gd")
	var target := {"kind":"club", "id":str(club.get("id", ""))}
	if not is_instance_valid(app.navigation_controller) or not app.navigation_controller.entity_available(target): return cell
	var button := Button.new()
	button.name = "StandingsClubLink"
	button.flat = true
	button.text = cell.text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.custom_minimum_size.x = width
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", cell.get_theme_font("font"))
	button.add_theme_font_size_override("font_size", cell.get_theme_font_size("font_size"))
	button.add_theme_color_override("font_color", G.INK)
	button.add_theme_color_override("font_hover_color", G.GOLD)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxEmpty.new()
		button.add_theme_stylebox_override(state, style)
	cell.free()
	Link.bind(button, app, target, G.club_name(club))
	return button

static func _standings_context(app: Control, page: Control) -> Control:
	var content := G.panel(page)
	var frame: Control = content.get_parent()
	frame.name = "StandingsContext"
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var club: Dictionary = app.model.club
	var meta: Dictionary = app.model.get("meta", {})
	var division := ""
	for league: Dictionary in app.model.get("leagues",[]):
		if meta.get("mode") == "world" and league.id != meta.get("leagueId"): continue
		for row: Dictionary in league.get("rows",[]):
			if row.id == app.model.club.id:
				club = row
				division = str(league.get("name",""))
	content.add_child(G.label("NOTRE CLUB",12,G.MUTED))
	var identity := G.h(10)
	content.add_child(identity)
	identity.add_child(G.crest(app.model.club,48))
	var name := G.wrap(G.club_name(app.model.club),22,G.INK)
	name.name = "StandingsContextClubName"
	G.fill(name)
	identity.add_child(name)
	if not division.is_empty():content.add_child(G.wrap(division,12))
	content.add_child(G.separator())
	var facts := GridContainer.new()
	facts.columns = 2
	facts.add_theme_constant_override("h_separation",16)
	facts.add_theme_constant_override("v_separation",16)
	content.add_child(facts)
	for pair in [["rank","Rang"],["points","Points"],["played","Matchs joués"],["pf","Points marqués"],["pa","Points encaissés"]]:
		var value := Semantics.number_text(club.get(pair[0])) if pair[0]=="points" else Semantics.count_text(club.get(pair[0]))
		facts.add_child(G.metric(value,pair[1]))
	content.add_child(G.separator())
	content.add_child(G.label("BILAN DU CHAMPIONNAT",12,G.MUTED))
	var record := G.h(10)
	content.add_child(record)
	for pair in [["won","V"],["drawn","N"],["lost","D"]]:
		var result := G.v(3)
		record.add_child(result)
		result.add_child(Semantics.count_badge(club.get(pair[0]),pair[1],44))
		result.add_child(G.label(Semantics.RESULTS[pair[1]].plural,12,G.MUTED))
	content.add_child(G.label("Forme · championnat · ancien → récent",12,G.MUTED))
	content.add_child(Semantics.recent_form(club.get("form")))
	content.add_child(G.wrap("Chiffres du classement actuel. — : donnée ou résultat non renseigné.",12))
	return frame

static func tables(app: Control) -> Control:
	var page := StandingsLayout.new()
	page.add_theme_constant_override("separation",14)
	page.name = "CarnetStandings"
	G.fill(page, true)
	var sheet := G.panel(page)
	page.table_frame = sheet.get_parent()
	page.table_frame.name = "StandingsTableFrame"
	var leagues: Array = app.model.get("leagues", [])
	if leagues.is_empty(): leagues = [{"id":"elite","name":"Championnat historique","rows":app.model.get("league", [])}]
	var international: bool = app.model.get("meta", {}).get("mode") == "world"
	var toolbar: HBoxContainer
	if international:
		sheet.add_theme_constant_override("separation", 5)
		toolbar = G.h(10)
		sheet.add_child(toolbar)
		G.chapter(toolbar,"07","Les classements","",app.accent)
		G.fill(toolbar.get_child(0))
	else:
		G.chapter(sheet,"07","La course du championnat","Le classement de ta carrière, dans l’ordre de la compétition.",app.accent)
	var archives:=G.button("ARCHIVES DES SAISONS",func():season_archives(app))
	archives.name="OpenArchives"
	if not international: sheet.add_child(archives)
	var tabs := G.h(10)
	sheet.add_child(tabs)
	var abbreviations: Dictionary = app.model.get("meta", {}).get("competitionIdentities", {})
	for league: Dictionary in leagues:
		var label := str(league.get("name", league.id))
		var short := str(abbreviations.get(league.id, {}).get("shortName", label.to_upper())) if international else label.to_upper()
		var id := "StandingsDivision_" + str(league.id)
		var b := G.button(short, func():
			app.table_division = league.id
			app._render()
			preload("res://ui/immersive08/club_ui.gd").focus(app,id))
		b.name = id
		if international: G.reading_button(b, 82)
		b.tooltip_text = label
		G.fill(b)
		if app.table_division == league.id: G.selected(b,app.accent)
		tabs.add_child(b)
	var chosen: Dictionary = leagues[0]
	for league: Dictionary in leagues:
		if league.id == app.table_division: chosen = league
	var rows: Array = chosen.get("rows", [])
	var pagination_key := "standings_" + str(chosen.id)
	var pools: Array = chosen.get("pools", [])
	if international and not pools.is_empty():
		var pool_key := "standings_pool_" + str(chosen.id)
		var initial_pool := 0
		for i in range(pools.size()):
			if pools[i].rows.any(func(club: Dictionary): return club.id == app.model.club.id):
				initial_pool = i
				break
		var selected_pool := clampi(int(app.management_ui.get(pool_key, initial_pool)), 0, pools.size()-1)
		var pool_choice := OptionButton.new()
		pool_choice.name = "StandingsPoolChoice"
		G.reading_button(pool_choice, 104)
		for pool: Dictionary in pools: pool_choice.add_item(str(pool.label))
		pool_choice.select(selected_pool)
		pool_choice.item_selected.connect(func(index: int):
			app.management_ui[pool_key] = index
			app._render()
			preload("res://ui/immersive08/club_ui.gd").focus(app,"StandingsPoolChoice"))
		toolbar.add_child(pool_choice)
		toolbar.add_child(G.label(phase_name(str(chosen.get("phase", "pool"))), 12, G.MUTED))
		rows = pools[selected_pool].rows
		pagination_key += "_poule_" + str(pools[selected_pool].id)
	if international: toolbar.add_child(G.reading_button(archives, 144))
	for pair in [["champion","CHAMPION"],["finalist","FINALISTE"]]:
		if chosen.get(pair[0]) is Dictionary:
			sheet.add_child(G.label(pair[1] + "  /  " + G.club_name(chosen[pair[0]]),18,G.GOLD))
	var list := G.scroll(sheet)
	page.list = list
	page.scroll = list.get_parent()
	page.scroll.name="StandingsScroll"
	page.total = rows.size()
	list.add_theme_constant_override("separation",3)
	var pager := G.v(0)
	sheet.add_child(pager)
	page.redraw = func(capacity: int):
		var focus := app.get_viewport().gui_get_focus_owner()
		var focus_index := focus.get_index() if focus != null and pager.is_ancestor_of(focus) else -1
		for node in list.get_children():list.remove_child(node);node.queue_free()
		for node in pager.get_children():pager.remove_child(node);node.queue_free()
		var bounds := _paged(app,pager,"StandingsPagination",rows.size(),capacity,pagination_key)
		pager.visible = rows.size()>capacity
		_standings_rows(app,list,rows,bounds)
		if focus_index in [0,2]:
			var target: Button = pager.get_child(0).get_child(focus_index)
			if target.disabled:target=pager.get_child(0).get_child(2 if focus_index==0 else 0)
			if not target.disabled:FocusLater.grab(target)
	page.redraw.call(page.capacity)
	if international:
		var legend := G.h(10)
		sheet.add_child(legend)
		legend.add_child(Semantics.legend())
		legend.add_child(G.label("MJ : matchs joués · DIFF. : différence de points · — : non renseigné", 11, G.MUTED))
	else:
		sheet.add_child(Semantics.legend(false))
		sheet.add_child(G.wrap("MJ : matchs joués · DIFF. : points marqués moins encaissés · Forme : 6 derniers résultats de championnat, du plus ancien au plus récent · — : non renseigné",12))
	page.context = _standings_context(app,page)
	page.context.hide()
	return page

static func _archive_club(app:Control,id:Variant) -> String:
	for league:Dictionary in app.model.get("leagues",[]):
		for club:Dictionary in league.get("rows",[]):
			if club.id==id:return G.club_name(club)
	for club:Dictionary in app.catalogue:
		if club.id==id:return G.club_name(club)
	return "Club #"+str(id)

## Archives des saisons : une sous-page de l'écran Classements (plus de petite fenêtre), avec retour et historique.
static func season_archives(app:Control) -> void:
	app.Immersive.Competition.open_archives(app)

## Contenu de la sous-page (competition_canvas.gd) : champions, montées et descentes de chaque saison archivée.
static func archives_content(app:Control, height:int = 360) -> Control:
	var content:=G.v(10)
	content.name="SeasonArchives"
	var japanese: bool = app.model.get("meta",{}).get("edition") == "world-japan"
	var notice := "Le carnet conserve le rang de phase régulière."
	if japanese: notice = "Rangs de phase régulière et scores des barrages japonais conservés."
	content.add_child(G.wrap("15 dernières saisons terminées.\n"+notice,12,G.MUTED))
	var seasons:Array=app.model.get("archives",{}).get("seasons",[]).duplicate()
	seasons.reverse()
	var jump: OptionButton
	if seasons.size() > 1:
		var navigation := G.h(10)
		content.add_child(navigation)
		navigation.add_child(G.label("Aller à la saison", 14, G.INK, true))
		jump = OptionButton.new()
		jump.name = "SeasonArchivesJump"
		jump.accessibility_name = "Aller à la saison"
		jump.allow_reselect = true
		jump.custom_minimum_size.x = 180
		jump.add_item("Début des archives")
		for year: Dictionary in seasons:
			jump.add_item("Saison " + G.season_label(year.season))
		navigation.add_child(jump)
	var list := G.scroll(content)
	var scroll := list.get_parent() as ScrollContainer
	scroll.custom_minimum_size.y = height
	var headings: Array[Control] = []
	var international: bool = app.model.get("meta", {}).get("mode") == "world"
	var world = load("res://ui/immersive08/world_archive.gd")
	var nationale = load("res://ui/immersive08/nationale_archive.gd")
	if seasons.is_empty():
		var empty := "Aucune saison archivée. Le championnat français alimente ce carnet au passage à la saison suivante. Les archives de la ligue historique à 14 ne sont pas présentées ici."
		if international: empty = "Aucune saison archivée. Les championnats et les coupes d’Europe alimentent ce carnet au passage à la saison suivante."
		if japanese: empty = "Aucune saison archivée. Les manches des barrages japonais sont conservées au passage à la saison suivante."
		list.add_child(G.wrap(empty,16))
	for year:Dictionary in seasons:
		var heading := G.section("SAISON " + G.season_label(year.season))
		heading.name = "SeasonArchiveHeading_" + G.n(year.season)
		list.add_child(heading)
		headings.append(heading)
		for winner:Dictionary in archive_titles(year):
			list.add_child(G.wrap("Champion %s : %s"%[competition_name(winner.leagueId, app.model),_archive_club(app,winner.clubId)],17,G.INK))
		var standings: Dictionary = year.get("standings",{})
		var divisions: Array = standings.keys() if international else ["elite","accession"]
		for league_id in divisions:
			var ranks: Array = standings.get(league_id,[])
			var position:=ranks.find(app.model.club.id)
			if position>=0:list.add_child(G.wrap("Ton club actuel · %s · rang %d / %d en phase régulière"%[competition_name(league_id, app.model),position+1,ranks.size()],14,G.accent_ink(app.accent)))
		var barrages: Array = world.japan_barrages(year)
		if not barrages.is_empty(): list.add_child(G.section("MOUVEMENTS FRANÇAIS"))
		for pair in [["promoted","Montée(s) vers " + competition_name("elite", app.model)],["relegated","Descente(s) en " + competition_name("accession", app.model)]]:
			var names:Array[String]=[]
			for id in year.get("movement",{}).get(pair[0],[]):names.append(_archive_club(app,id))
			list.add_child(G.wrap(pair[1]+" · "+(", ".join(names) if not names.is_empty() else "aucune"),14,G.MUTED))
		var nationale_lines: Array[String] = nationale.lines(app, year)
		if not nationale_lines.is_empty():
			list.add_child(G.section((competition_name("nationale", app.model) + " et " + competition_name("accession", app.model)).to_upper()))
			for line: String in nationale_lines: list.add_child(G.wrap(line,16,G.INK))
		if not barrages.is_empty():
			list.add_child(G.section("BARRAGES DU JAPON"))
			for barrage: Dictionary in barrages:
				for line: String in world.japan_lines(app,barrage): list.add_child(G.wrap(line,16,G.INK))
		list.add_child(G.separator())
	if jump != null:
		jump.item_selected.connect(func(index: int):
			scroll.scroll_vertical = 0 if index == 0 else int(headings[index - 1].position.y))
	return content

static func finance(app: Control) -> Control:
	var page := G.h(14)
	page.name = "CarnetFinance"
	G.fill(page,true)
	var info: Dictionary = app.model.get("finance", {})
	var journal := G.panel(page,1.65)
	G.chapter(journal,"08","Le journal des flux","Les opérations réellement enregistrées dans ta carrière",app.accent)
	var columns := G.h()
	journal.add_child(columns)
	columns.add_child(G.cell("OPÉRATION",180,G.MUTED,true))
	columns.add_child(G.cell("MONTANT",140,G.MUTED))
	var list := G.scroll(journal)
	list.get_parent().name="FinanceScroll"
	var ledger: Array = info.get("ledger",app.model.get("ledger",[]))
	var bounds:=_paged(app,journal,"FinancePagination",ledger.size(),6)
	if ledger.is_empty():
		var empty := G.card(list, G.GOLD)
		empty.add_child(G.label("La première écriture reste à venir", 29, G.INK, true))
		empty.add_child(G.wrap("Le journal s’ouvrira avec les premières opérations : une journée jouée ou une décision financière.",17))
		empty.add_child(G.button("EXAMINER LES ENGAGEMENTS DU CLUB →", func(): app._navigate("Stratégie")))
	for entry in ledger.slice(bounds.x,bounds.y):
		var line := G.h(12)
		line.custom_minimum_size.y=32
		list.add_child(line)
		line.add_child(G.cell(entry.get("title","Opération"),180,G.INK,true))
		line.add_child(G.cell(G.euros(entry.get("amount",0)),140,G.GOOD if float(entry.get("amount",0)) >= 0 else G.ALERT))
		list.add_child(G.separator())
	var side := G.panel(page,.85)
	var notes := G.scroll(side)
	G.photo_note(notes, app.model.club, "Gestion du club", "Les moyens du projet", "stadium", 96)
	notes.add_child(G.section("Les moyens du projet"))
	notes.add_child(G.metric(G.euros(info.get("cash", app.model.club.get("cash",0))),"Trésorerie disponible",G.GOLD))
	notes.add_child(G.separator())
	var wage := 0.0
	for p in app.model.get("squad", []): wage += float(p.get("salary",0))
	notes.add_child(G.metric(G.salary_amount(info.get("wage",wage)),"Salaires "+G.salary_period()))
	var recorded_income := 0.0
	var recorded_expense := 0.0
	for entry: Dictionary in ledger:
		var amount := float(entry.get("amount", 0))
		if amount >= 0: recorded_income += amount
		else: recorded_expense -= amount
	if not ledger.is_empty():
		notes.add_child(G.separator())
		notes.add_child(G.label("ÉCRITURES DU JOURNAL · TOUTES LES PAGES", 12, G.GOLD))
		notes.add_child(G.wrap("Entrées " + G.euros(recorded_income) + "\nSorties " + G.euros(recorded_expense), 16, G.INK))
		G.gauge(notes, "Part des sorties dans les flux visibles (%)", 100 * recorded_expense / maxf(1, recorded_income + recorded_expense), 100, G.ALERT)
		notes.add_child(G.wrap("Journal partiel : ces flux ne constituent pas un bilan de saison.", 12))
	notes.add_child(G.separator())
	var financial_calendar:=str(info.get("notice","")).replace("Montants fictifs. ","").replace(" Monde fermé sans Nationale.","")
	if not financial_calendar.is_empty():notes.add_child(G.wrap(financial_calendar,14))
	side.add_child(G.button("VOIR LES CONTRATS  →",func():app._navigate("Effectif")))
	return page
