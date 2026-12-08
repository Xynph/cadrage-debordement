extends SceneTree
## Compétitions (08/12/2026), carrière Monde réelle, vrais clics de souris :
## 1. chaque entrée du menu de compétition (Classements, Phases finales) choisit la compétition ; rien dessous ne reçoit le clic ;
## 2. « Ta place » avec des noms de club longs puis courts : aucun texte sur un autre, rien hors de la carte, aux trois tailles ;
## 3. Classements en cours de saison : sans défilement, aux trois tailles.
const Flow = preload("helpers/contextual_flow.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_COMPET_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func found(id: String) -> Control: return app.find_child(id, true, false) as Control

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	root.size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.5).timeout
	await settle(6)
	app._render(false)
	await settle(16)

func capture(nom: String) -> void:
	if captures.is_empty(): return
	await settle(10)
	await create_timer(1.0).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("%s-%d.png" % [nom, image.get_width()]))

func mouse_click(button: Control) -> void:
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

func ouvrir(onglet: String, division: String) -> void:
	app._clear_dialogs()
	app.table_division = division
	app.management_ui.erase("competition_page")
	app._navigate("Classements")
	await settle(6)
	app.management_ui.competition.tab = onglet
	app._render(false)
	await settle(12)

func menus(largeur: int) -> void:
	var ids: Array = app.model.leagues.map(func(division: Dictionary): return str(division.id))
	var depart := str(app.model.meta.leagueId)
	for onglet: String in ["league", "playoffs"]:
		for id: String in ids:
			var cas := "%s %d, entrée « %s »" % [onglet, largeur, id]
			await ouvrir(onglet, depart)
			var menu := found("StandingsDivisionMenu")
			check(menu != null, cas + " : menu présent")
			if menu == null: return
			await mouse_click(menu)
			var entree := found("StandingsDivision_" + id)
			check(entree != null and entree.is_visible_in_tree(), cas + " : menu ouvert au clic")
			if entree == null: continue
			if onglet == "league" and id == ids[-1]: await capture("menu")
			await mouse_click(entree)
			check(app.route == "Classements" and str(app.table_division) == id, cas + " : la compétition est choisie (écran %s, compétition %s)" % [app.route, app.table_division])

## Rectangle réellement écrit d'un texte (la boîte d'un Label peut être bien plus large que son texte).
func ecrit(label: Label) -> Rect2:
	var rect := label.get_global_rect()
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var large := minf(rect.size.x, label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x)
		if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: rect.position.x += rect.size.x - large
		rect.size.x = large
	# La boîte d'une ligne dépasse les glyphes : on retire l'interlignage de la police, en haut et en bas.
	var marge := label.get_theme_font_size("font_size") * 0.18
	return rect.grow_individual(0, -marge, 0, -marge)

func ta_place(contexte: String) -> void:
	var carte := found("CompetitionPlace")
	check(carte != null and found("CompetitionGap_0") != null, contexte + " : carte « Ta place » et ses écarts")
	if carte == null: return
	var textes: Array = carte.find_children("*", "Label", true, false).filter(func(label: Label): return label.is_visible_in_tree() and not label.text.is_empty())
	var cadre := carte.get_global_rect().grow(1)
	for i in textes.size():
		var a: Label = textes[i]
		var boite: Rect2 = a.get_parent().get_global_rect().grow(1) if str(a.get_parent().name).begins_with("CompetitionGap_") else cadre
		check(boite.encloses(ecrit(a)), "%s : « %s » reste dans son cadre %s %s" % [contexte, a.text, ecrit(a), boite])
		for j in range(i + 1, textes.size()):
			var b: Label = textes[j]
			var commun := ecrit(a).intersection(ecrit(b))
			check(commun.size.x <= 1 or commun.size.y <= 1, "%s : « %s » chevauche « %s » %s" % [contexte, a.text, b.text, commun.size])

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
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
	if not captures.is_empty(): await taille(TAILLES[0])
	for v: Vector2i in [TAILLES[0], TAILLES[2]]:
		await taille(v)
		await menus(v.x)
	# Classement ouvert et noms : le club est 3e, entouré de noms longs, puis de noms courts.
	var depart := str(app.model.meta.leagueId)
	for noms: Array in [["longs", ["Montpellier Garrigues XV", "Clermont-Ferrand Volcans XV", "Bordeaux Estuaire Rugby"]], ["courts", ["Pau XV", "Agen XV", "Dax XV"]]]:
		for division: Dictionary in app.model.leagues:
			if str(division.id) != depart: continue
			var rows: Array = division.rows
			var moi := rows.filter(func(club: Dictionary): return club.id == app.model.club.id)
			var autres := rows.filter(func(club: Dictionary): return club.id != app.model.club.id)
			autres.insert(2, moi[0])
			for i in autres.size():
				var club: Dictionary = autres[i]
				club.merge({"rank": i + 1, "played": 10, "points": 60 - i * 12, "standingsOpen": true}, true)
				if club.id != app.model.club.id:
					var nom: String = noms[1][i % 3]
					club.name = nom
					if club.get("presentation") is Dictionary: club.presentation.name = nom
			division.rows = autres
		for v: Vector2i in TAILLES:
			await ouvrir("league", depart)
			await taille(v)
			ta_place("%d, noms %s" % [v.x, noms[0]])
			await capture("ta-place-" + noms[0])
	# Saison en cours (résultats, prochain match) : pas de barre de défilement, tableau de 14 comme de 16 clubs.
	for id: String in [depart, "accession", "urc"]:
		var division: Dictionary = app.model.leagues.filter(func(l: Dictionary): return str(l.id) == id)[0]
		for i in division.rows.size(): division.rows[i].merge({"rank": i + 1, "played": 10, "points": 60 - i, "standingsOpen": true}, true)
		app.model.history = []
		for i in 6: app.model.history.append({"competitionId": id, "pair": [division.rows[i].id, division.rows[i + 1].id], "score": [20, 10]})
		app.model.next = {"home": app.model.club, "away": division.rows[0], "label": "Journée 11"}
		for v: Vector2i in TAILLES:
			await ouvrir("league", id)
			await taille(v)
			var voulu: float = app.body.get_combined_minimum_size().y
			check(voulu <= app.body_scroll.size.y, "%d, %s (%d clubs) : sans défilement (%d > %d)" % [v.x, id, division.rows.size(), voulu, app.body_scroll.size.y])
			check(found("RecentResult_2") != null, "%d, %s : au moins trois derniers résultats" % [v.x, id])
			if v == TAILLES[0]: await capture("classements-" + id)
	print("COMPETITIONS_MENUS %d controles, %d echec(s)" % [checks, failures.size()])
	app.bridge.stop()
	quit(1 if not failures.is_empty() else 0)
