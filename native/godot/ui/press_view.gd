extends RefCounted
const G = preload("res://ui/carnet_skin.gd")
const People = preload("res://ui/press_people_view.gd")

static func build(app: Control) -> Control:
	var page := G.v(12)
	page.name = "CarnetPresse"
	G.fill(page, true)
	var data: Dictionary = app.model.get("clubLife", {}).get("press", {})
	if data.is_empty():
		page.add_child(G.wrap("Le journal sera disponible après création d’une carrière.", 18))
		return page
	var paper := G.panel(page)
	G.fill(paper.get_parent(), true)
	G.fill(paper, true)
	G.chapter(paper, "18", "Troisième Mi-Temps", "Journal · saison %s · semaine %d" % [G.season_label(data.context.season), int(data.context.week) + 1], app.accent)
	var metrics: Dictionary = data.metrics
	var indicators := G.h(20)
	paper.add_child(indicators)
	for item in [["Moral", metrics.morale], ["Direction", metrics.trust], ["Médias", metrics.mediaTrust], ["Supporters", metrics.fanTrust], ["Pression", metrics.boardPressure]]:
		G.gauge(indicators, item[0], float(item[1]), 100, G.GOLD if item[0] == "Pression" else G.GOOD)
	var tabs := TabContainer.new()
	tabs.name = "PressTabs"
	tabs.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	tabs.add_theme_stylebox_override("tab_selected", G.T.box(G.PAPER, 2, G.LINE))
	tabs.add_theme_stylebox_override("tab_unselected", G.T.box(Color("e5dccb"), 2, G.LINE))
	tabs.add_theme_color_override("font_selected_color", G.INK)
	tabs.add_theme_color_override("font_unselected_color", G.MUTED)
	G.fill(tabs, true)
	paper.add_child(tabs)
	tabs.add_child(_journal(app, data))
	tabs.add_child(_history(app, data))
	tabs.add_child(People.build(app, data))
	tabs.current_tab = clampi(int(app.management_ui.get("press_tab", 0)), 0, 2)
	tabs.tab_changed.connect(func(index: int): app.management_ui.press_tab = index)
	return page

static func _club(app: Control, id: Variant) -> String:
	for division: Dictionary in app.model.get("leagues", []):
		for row: Dictionary in division.get("rows", []):
			if int(row.id) == int(id): return G.club_name(row)
	return "Club %s" % id

static func _journal(app: Control, data: Dictionary) -> Control:
	var tab := G.v(12)
	tab.name = "Journal"
	var divisions: Array = data.journal.divisions
	var chooser := OptionButton.new()
	chooser.name = "PressDivision"
	chooser.custom_minimum_size.y = 44
	var competition_names := {}
	for league: Dictionary in app.model.get("leagues", []):
		competition_names[league.id] = str(league.get("name", league.id))
	for division: Dictionary in divisions:
		chooser.add_item(str(division.get("label", competition_names.get(division.id, "Championnat"))))
	tab.add_child(chooser)
	var list := G.scroll(tab)
	var redraw := func(index: int):
		for child in list.get_children(): list.remove_child(child); child.queue_free()
		if divisions.is_empty(): list.add_child(G.wrap("Aucun fait sportif enregistré.", 13)); return
		var division: Dictionary = divisions[index]
		var columns := G.h(20)
		list.add_child(columns)
		var news := G.v(14)
		G.fill(news)
		columns.add_child(news)
		var ranking := G.v(10)
		G.fill(ranking)
		columns.add_child(ranking)
		G.photo_note(news, app.model.club, "Le journal de ta carrière", "Les faits du terrain", "stadium", 170)
		news.add_child(G.section("Les résultats conservés"))
		if division.results.is_empty(): news.add_child(G.wrap("Aucun résultat enregistré dans cette division. Le premier coup d’envoi ouvrira le journal.", 12))
		for result: Dictionary in division.results:
			news.add_child(G.wrap("%s   %d – %d   %s" % [_club(app, result.clubIds[0]), result.score[0], result.score[1], _club(app, result.clubIds[1])], 15, G.INK))
			var phase: String = {"league":"championnat", "barrage":"barrage", "semi":"demi-finale", "final":"finale", "access":"barrage d’accession"}.get(str(result.phase), "compétition")
			news.add_child(G.label("Saison %s · semaine %d · %s" % [G.season_label(result.season), int(result.week) + 1, phase], 12, G.MUTED))
			news.add_child(G.separator())
		ranking.add_child(G.section("Le classement actuel"))
		for standing: Dictionary in division.standings:
			var row := G.h(14)
			ranking.add_child(row)
			row.add_child(G.cell("%02d" % standing.rank, 38, G.GOLD))
			row.add_child(G.cell(_club(app, standing.clubId), 130, G.INK, true))
			row.add_child(G.cell("%d J" % standing.played, 35, G.MUTED))
			row.add_child(G.cell("%d pts" % standing.points, 48, G.INK))
			ranking.add_child(G.separator())
		if not division.injuries.is_empty():
			list.add_child(G.separator())
			list.add_child(G.section("Indisponibilités enregistrées"))
		for injury: Dictionary in division.injuries:
			var identity := str(injury.get("playerName", injury.playerId))
			for player: Dictionary in app.model.get("squad", []):
				if player.id == injury.playerId: identity = player.name
			list.add_child(G.wrap("%s · %s · %d sem." % [identity, _club(app, injury.clubId), injury.weeks], 12))
	chooser.item_selected.connect(redraw)
	var initial := 0
	for index in divisions.size():
		if divisions[index].id == app.model.meta.get("leagueId", "historical"):
			initial = index
			break
	if not divisions.is_empty(): chooser.select(initial)
	redraw.call(initial)
	return tab

static func _history(app: Control, data: Dictionary) -> Control:
	var tab := G.v(12)
	tab.name = "Historique"
	var list := G.scroll(tab)
	if data.history.is_empty(): list.add_child(G.wrap("Aucune déclaration archivée.", 13))
	var rows: Array = data.history.duplicate()
	rows.reverse()
	for row: Dictionary in rows:
		list.add_child(G.label("Saison %s · semaine %d%s" % [G.season_label(row.season), int(row.week) + 1, " · " + _club(app, row.club) if row.has("club") else ""], 12, G.GOLD))
		if row.has("journalist"):
			list.add_child(G.wrap("%s · %s" % [row.journalist.name, row.journalist.outlet], 12, G.GOLD))
		else:
			list.add_child(G.wrap("Identité du journaliste non conservée.", 12))
		list.add_child(G.wrap(row.question if row.question != null else "Question d’origine non conservée.", 13, G.INK))
		list.add_child(G.wrap(row.answer if row.answer != null else "Texte de la réponse non conservé · choix enregistré : " + str(row.answerId), 12))
		list.add_child(G.separator())
	return tab
