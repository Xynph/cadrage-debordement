extends SceneTree
# Agenda du calendrier (choix de Léo du 01/12/2026), carrière Monde réelle : lignes du club japonais ; routage inchangé
# (Japon : agenda sous 1920 × 1080, Compétitions › Calendrier au-delà ; champ : Compétitions dès 1280 × 720), pastille du sélectionneur → petite fenêtre du bon match
# avec le score et la date du moteur, Échap ferme la fenêtre sans ouvrir le menu.
const Flow = preload("helpers/contextual_flow.gd")
const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)
	return ok

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func node(id: String) -> Control:
	return app.find_child(id, true, false) as Control

func shown(id: String) -> bool:
	var control := node(id)
	return control != null and not control.is_queued_for_deletion() and control.is_visible_in_tree()

func texts(parent: Node) -> Array:
	return parent.find_children("*", "Label", true, false).filter(func(l: Label): return l.is_visible_in_tree()).map(func(l: Label): return l.text)

func lines() -> Array:
	var list := node("CalendarScroll")
	if list == null: return []
	return list.find_children("AgendaLigne_*", "Button", true, false)

func click(button: Button) -> void:
	var parent := button.get_parent()
	while parent != null:
		if parent is ScrollContainer: (parent as ScrollContainer).ensure_control_visible(button)
		parent = parent.get_parent()
	await settle()
	var point := button.get_global_transform_with_canvas() * (button.size * .5)
	check(root.get_visible_rect().has_point(point), "Cible dans la fenêtre : " + str(button.name))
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

## Menu de la carrière : une fenêtre de dialogue visible.
func career_menu() -> bool:
	return app.find_children("*PauseMenu", "", true, false).any(func(w: Node): return w is Window and (w as Window).visible)

func escape() -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event)
		await process_frame
	await settle()

func long_date(iso: String) -> String:
	var parts := iso.left(10).split("-")
	return "%d %s %s" % [int(parts[2]), MOIS[int(parts[1]) - 1], parts[0]]

func career(payload: Dictionary) -> void:
	app._command("new_career", payload)
	await wait_idle()
	check(app.bridge.last_response_ok, "Carrière Monde créée : " + str(payload) + " " + str(app.last_error))
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()

func open_calendar(size: Vector2i) -> void:
	root.size = size
	await settle()
	app._navigate("Classements")
	await settle()
	app._navigate("Calendrier")
	await settle(12)

## Ferme la fenêtre ouverte à la touche Échap : la fenêtre disparaît, le menu de la carrière reste fermé.
func close_by_escape(label: String) -> void:
	await escape()
	check(not shown("AgendaFenetreCadre"), label + " : Échap ferme la petite fenêtre")
	check(not career_menu(), label + " : Échap n’ouvre pas le menu de la carrière")
	check(app.route == "Calendrier", label + " : on reste sur le calendrier")

func japan() -> void:
	await career({"mode": "world-champ", "club": 68})
	check(str(app.model.meta.get("leagueId", "")).begins_with("jlo"), "Le club 68 joue au Japon")
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await open_calendar(size)
		check(shown("CompetitionTitle") and lines().is_empty(), "Japon à %s : Compétitions › Calendrier" % size)
	for size: Vector2i in [Vector2i(1152, 648), Vector2i(1280, 720)]:
		await open_calendar(size)
		check(shown("CarnetCalendar") and shown("CalendarScroll") and node("CompetitionTitle") == null, "Japon à %s : le calendrier est l’agenda" % size)
	check(shown("CalendarJapanPreparation"), "Japon : lien vers le dossier de préparation")
	var fixtures: Array = app.model.get("calendar", [])
	var expected: Array = fixtures.map(func(f: Dictionary): return str(f.id))
	var seen: Array = lines().map(func(b: Button): return str(b.get_meta("fixture_id", "")))
	expected.sort()
	seen.sort()
	check(not expected.is_empty() and seen == expected, "Une ligne par rencontre du club (%d lignes, %d rencontres)" % [seen.size(), expected.size()])
	if lines().is_empty(): return
	var line: Button = lines().front()
	var id := str(line.get_meta("fixture_id", ""))
	var fixture: Dictionary = fixtures.filter(func(f: Dictionary): return str(f.id) == id).front()
	await click(line)
	if not check(shown("AgendaFenetreCadre"), "Une ligne ouvre la petite fenêtre du match"): return
	check(texts(node("AgendaFenetreCadre")).any(func(t: String): return t.contains(long_date(str(fixture.date)))), "La fenêtre porte la date du moteur : " + long_date(str(fixture.date)))
	await close_by_escape("Club")
	# Témoin : sans petite fenêtre, Échap ouvre bien le menu de la carrière.
	await escape()
	check(career_menu(), "Sans petite fenêtre, Échap ouvre le menu de la carrière")
	await escape()
	for window: Node in app.find_children("*PauseMenu", "", true, false): window.queue_free()
	await open_calendar(Vector2i(1280, 720))
	if not check(shown("CalendarJapanPreparation"), "Japon : le lien de préparation est l’à après réaffichage"): return
	await click(node("CalendarJapanPreparation"))
	check(app.route == "Préparation", "Le calendrier ouvre la préparation japonaise (route " + str(app.route) + ")")

func champ() -> void:
	await career({"mode": "world-champ", "club": 102})
	check(str(app.model.meta.get("leagueId", "")) == "champ", "Le club 102 joue en Championship")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await open_calendar(size)
		check(shown("CompetitionTitle") and lines().is_empty(), "Champ à %s : Compétitions › Calendrier" % size)
	await open_calendar(Vector2i(1152, 648))
	check(shown("CalendarScroll") and node("CompetitionTitle") == null and not lines().is_empty(), "Champ à 1152 × 648 : le calendrier est l’agenda")

func nation() -> void:
	root.size = Vector2i(1920, 1080)
	await career({"mode": "world-champ", "nationalRole": "nation", "nation": "FRA"})
	await open_calendar(Vector2i(1920, 1080))
	if not check(shown("InternationalCalendar"), "Sélectionneur sans club : liste des matchs"): return
	await liste_nation()
	var played: Array = []
	for edition: Dictionary in app.model.get("international", {}).get("editions", []):
		for fixture: Dictionary in edition.get("fixtures", []):
			if (fixture.get("homeId") == "FRA" or fixture.get("awayId") == "FRA") and fixture.get("result") is Dictionary:
				played.append(fixture)
	if not check(not played.is_empty(), "Le moteur publie des résultats de la sélection"): return
	for fixture: Dictionary in played:
		var id := str(fixture.id)
		var found: Array = node("InternationalCalendar").find_children("*", "Button", true, false).filter(func(b: Button): return str(b.get_meta("fixture_id", "")) == id)
		if not check(found.size() == 1, "Une pastille par match : " + id): continue
		await click(found.front())
		if not check(shown("AgendaFenetreCadre"), "La pastille ouvre la petite fenêtre : " + id): continue
		var score := "%d – %d" % [int(fixture.result.home), int(fixture.result.away)]
		var captions := texts(node("AgendaFenetreCadre"))
		# Le score est écrit en trois textes (chiffre, tiret, chiffre) dans le nœud RencontreScore.
		var ecrit := " ".join(texts(node("RencontreScore")))
		check(ecrit == score, "Score égal au moteur %s : %s %s" % [id, score, ecrit])
		check(captions.any(func(t: String): return t.contains(long_date(str(fixture.date)))), "Date égale au moteur %s : %s" % [id, long_date(str(fixture.date))])
		await close_by_escape(id)

## Choix A du 07/12/2026 : tous les matchs à la suite, repère du jour, prochain match, compétitions ; page fixe aux trois tailles.
func liste_nation() -> void:
	var ids: Array = []
	for edition: Dictionary in app.model.get("international", {}).get("editions", []):
		for fixture: Dictionary in edition.get("fixtures", []):
			if fixture.get("homeId") == "FRA" or fixture.get("awayId") == "FRA": ids.append(str(fixture.id))
	ids.sort()
	var dossier := OS.get_environment("CD_AGENDA_CAPTURES")
	if DisplayServer.get_name() == "headless": dossier = ""
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		DisplayServer.window_set_size(size)
		await open_calendar(size)
		var page := node("InternationalCalendar")
		if not check(page != null, "Liste du sélectionneur à %s" % size): continue
		var vus: Array = page.find_children("*", "Button", true, false).filter(func(b: Button): return b.has_meta("fixture_id")).map(func(b: Button): return str(b.get_meta("fixture_id")))
		vus.sort()
		check(vus == ids, "Une ligne par match de la sélection à %s (%d / %d)" % [size, vus.size(), ids.size()])
		for repere: String in ["AgendaAujourdhui", "AgendaProchainMatch", "AgendaCompetitions", "AgendaBilan"]:
			check(shown(repere), "%s visible à %s" % [repere, size])
		var vue := root.get_visible_rect().grow(1.0)
		for bloc: String in ["InternationalCalendar", "AgendaListeSelection", "AgendaCompetitions", "AgendaProchainMatch", "AgendaBilan"]:
			check(node(bloc) != null and vue.encloses(node(bloc).get_global_rect()), "%s tient dans la fenêtre %s : %s" % [bloc, size, str(node(bloc).get_global_rect()) if node(bloc) != null else "absent"])
		var competitions := node("AgendaCompetitionsDefile") as ScrollContainer
		check(competitions != null and (competitions.get_child(0) as Control).size.y <= competitions.size.y + 1.0, "Toutes les compétitions visibles sans défiler à %s" % size)
		if not dossier.is_empty():
			DirAccess.make_dir_recursive_absolute(dossier)
			await settle(20)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(dossier.path_join("calendrier-nation-%dx%d.png" % [size.x, size.y]))

func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await wait_idle()
	await japan()
	await champ()
	await nation()
	print("AGENDA CALENDRIER : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
