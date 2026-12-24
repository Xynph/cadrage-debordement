extends SceneTree
# Compétitions › Calendrier, deux vues (choix « A et B ») : liste enrichie et ses boutons de ligne, bascule mémorisée, frise
# et calendrier du mois, jour cliqué → fiche du match, tenue à 1280 × 720 et 1920 × 1080. Carrière Monde réelle.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []
var checks := 0
var sortie := OS.get_environment("CD_CALENDRIER_VUES_SORTIE")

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

func wait_idle(limit_ms := 120000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func node(id: String) -> Control:
	for n: Node in app.find_children(id, "Control", true, false):
		if not n.is_queued_for_deletion() and (n as Control).is_visible_in_tree(): return n as Control
	return null

func nodes(motif: String) -> Array:
	return app.find_children(motif, "Button", true, false).filter(func(n: Button): return not n.is_queued_for_deletion() and n.is_visible_in_tree())

func press(id: String) -> bool:
	var button := node(id) as Button
	if not check(button != null and not button.disabled, "Bouton présent : " + id): return false
	button.pressed.emit()
	await settle(10)
	return true

## Vrai clic de souris : rien ne doit intercepter la case du jour.
func click(button: Control) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size * .5)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await settle(10)

func calendar() -> void:
	app._navigate("Bureau")
	await settle(4)
	app._navigate("Calendrier")
	await settle(12)

func resize(size: Vector2i) -> void:
	root.size = size
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(size)
	await settle(6)

func capture(nom: String) -> void:
	if DisplayServer.get_name() == "headless" or sortie.is_empty(): return
	DirAccess.make_dir_recursive_absolute(sortie)
	root.warp_mouse(Vector2(2, 2))
	await settle(30)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(sortie.path_join(nom))

func rencontres() -> Array:
	return load("res://ui/amicaux.gd").avec(app.model, app.model.get("calendar", []))

## Les blocs tiennent dans la fenêtre et la page ne défile pas.
func tient(blocs: Array, label: String) -> void:
	var vue := root.get_visible_rect().grow(1.0)
	for id: String in blocs:
		var bloc := node(id)
		check(bloc != null and vue.encloses(bloc.get_global_rect()), "%s : %s dans la fenêtre %s" % [label, id, str(bloc.get_global_rect()) if bloc != null else "absent"])
	var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
	check(barre.max_value <= barre.page + 2.0, "%s : la page ne défile pas (%d / %d)" % [label, int(barre.max_value), int(barre.page)])

func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await wait_idle()
	app._command("new_career", {"mode": "world-champ", "club": 29, "start": "veille"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	await wait_idle()
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await resize(taille)
		var label := "%dx%d" % [taille.x, taille.y]
		DirAccess.remove_absolute(OS.get_environment("CD_GODOT_DATA_DIR").path_join("calendrier-vue.cfg"))
		app.management_ui.erase("competition")
		await calendar()
		await liste(label, taille)
		await mois(label, taille)
	# Toulouse (club 0) : deux compétitions, donc deux filtres nommés dans le bandeau.
	app._command("new_career", {"mode": "world-champ", "club": 0, "start": "veille"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	await wait_idle()
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await resize(taille)
		await absences("%dx%d" % [taille.x, taille.y])
	print("CALENDRIER DEUX VUES : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

## Trois joueurs en sélection et deux filtres de compétition : le lien des absences s'arrête avant le « ? ».
func absences(label: String) -> void:
	DirAccess.remove_absolute(OS.get_environment("CD_GODOT_DATA_DIR").path_join("calendrier-vue.cfg"))
	app.management_ui.erase("competition")
	await calendar()
	var international: Dictionary = app.model.get("international", {}).duplicate(true)
	var dispo: Dictionary = international.get("availability", {})
	dispo.merge({"clubManaged": true, "absentCount": 3, "nextReturn": "2026-12-28"}, true)
	international.availability = dispo
	app.model.international = international
	app._render(false)
	await settle(12)
	check(nodes("CalendarCompetitionFilter_*").size() == 2, "%s : deux filtres de compétition (%d)" % [label, nodes("CalendarCompetitionFilter_*").size()])
	var lien := node("InternationalAvailabilityOpen") as Button
	var aide := node("CalendarHelp")
	if not check(lien != null and aide != null, label + " : lien des absences et « ? » présents"): return
	check(not lien.get_global_rect().intersects(aide.get_global_rect()), "%s : le lien des absences %s ne passe pas sous le « ? » %s" % [label, str(lien.get_global_rect()), str(aide.get_global_rect())])
	var texte := lien.get_theme_font("font").get_string_size(lien.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lien.get_theme_font_size("font_size")).x
	check(texte <= lien.size.x, "%s : libellé « %s » entier (%d / %d)" % [label, lien.text, int(texte), int(lien.size.x)])
	await capture("absences-%d.png" % root.size.x)

func liste(label: String, taille: Vector2i) -> void:
	check(node("CalendarScroll") != null and node("CalendarMonth") == null, label + " : la liste est la vue de départ")
	check(node("CalendarView_liste") != null and node("CalendarView_liste").get_meta("selected", false), label + " : bascule sur Liste")
	var lignes := nodes("CalendarFixture_*")
	check(lignes.size() == rencontres().size(), "%s : une ligne par rencontre (%d / %d)" % [label, lignes.size(), rencontres().size()])
	tient(["CalendarScroll", "CompetitionPlace", "CompetitionNextFixture", "CalendarMiniMonth", "CalendarView_mois", "CalendarShowMonth", "CalendarHelp"], label + " liste")
	var cadre := node("CalendarScroll").get_global_rect().grow(1.0)
	for b: Button in nodes("CalendarDossier_*") + nodes("CalendarPrepare_*") + nodes("CalendarReview_*"):
		var r := b.get_global_rect()
		if r.position.x < cadre.position.x or r.end.x > cadre.end.x:
			check(false, "%s : bouton de ligne coupé %s %s" % [label, b.name, str(r)])
			break
	var stade := app.find_children("*", "Label", true, false).any(func(l: Label): return l.is_visible_in_tree() and l.text == "STADE")
	var petit := taille.x < 1920
	check(stade != petit, label + " : colonne Stade seulement en grande fenêtre")
	var mini := node("CalendarMiniMonth")
	var prochain := node("CompetitionNextFixture")
	if mini != null and prochain != null:
		check((mini.global_position.y < prochain.global_position.y) == petit, label + " : mini calendrier sous « Ta place » en petite fenêtre")
	await capture("liste-%d.png" % taille.x)
	# Filtres.
	await press("CalendarFilter_played")
	var joues: int = rencontres().filter(func(f: Dictionary): return f.get("played", false)).size()
	check(nodes("CalendarFixture_*").size() == joues, "%s : filtre Résultats (%d)" % [label, joues])
	await press("CalendarFilter_all")
	# Boutons de ligne : Préparer, Dossier.
	var preparer := nodes("CalendarPrepare_*")
	if check(preparer.size() == 1, label + " : un seul « Préparer », sur le prochain match"):
		(preparer[0] as Button).pressed.emit()
		await settle(12)
		check(app.route == "Préparation", label + " : « Préparer » ouvre la préparation (" + str(app.route) + ")")
	await calendar()
	var dossiers := nodes("CalendarDossier_*")
	if check(not dossiers.is_empty(), label + " : « Dossier » sur les lignes à jouer"):
		(dossiers[-1] as Button).pressed.emit()
		# Le retour de la préparation peut encore interroger le moteur : le clic est gardé, puis ouvert à la réponse.
		await wait_idle()
		await settle(12)
		check(app.route != "Calendrier", label + " : « Dossier » ouvre le club adverse (" + str(app.route) + ")")
	await calendar()

func mois(label: String, taille: Vector2i) -> void:
	await press("CalendarView_mois")
	check(node("CalendarMonth") != null and node("CalendarSeason") != null and node("CalendarScroll") == null, label + " : vue Mois")
	await calendar()
	check(node("CalendarMonth") != null, label + " : le choix de la vue est mémorisé")
	tient(["CalendarSeason", "CalendarMonthCard", "CalendarDayCard", "CompetitionNextFixture", "CompetitionPlace", "CalendarView_liste", "CalendarShowMonth", "CalendarMonthNext"], label + " mois")
	check(nodes("CalendarSeasonMatch_*").size() == rencontres().size(), label + " : une barre de frise par match")
	var seances: Array = app.model.get("calendarPlanning", {}).get("sessions", [])
	var titre := node("CalendarMonthTitle") as Label
	var affiche := ""
	for jour: Button in nodes("Jour_*"): affiche = str(jour.get_meta("date")).left(7)
	if seances.any(func(s: Dictionary): return str(s.get("date", "")).begins_with(affiche)):
		check(not app.find_children("Pastille_seance", "", true, false).is_empty(), label + " : les séances du programme sont sur les jours")
	await capture("mois-%d.png" % taille.x)
	# Clic réel sur un jour de match du mois affiché : sa fiche.
	var cible := {}
	for f: Dictionary in rencontres():
		if str(f.date).begins_with(affiche) and str(f.date) != str(node("CalendarDayCard").get_meta("date")): cible = f
	if cible.is_empty():
		await press("CalendarMonthNext")
		check(titre != node("CalendarMonthTitle"), label + " : mois suivant")
		for jour: Button in nodes("Jour_*"): affiche = str(jour.get_meta("date")).left(7)
		for f: Dictionary in rencontres():
			if str(f.date).begins_with(affiche): cible = f
	if not check(not cible.is_empty(), label + " : un match à cliquer"): return
	var jour := node("Jour_" + str(cible.date))
	if not check(jour != null, label + " : case du jour " + str(cible.date)): return
	await click(jour)
	var fiche := node("CalendarDayCard")
	check(fiche != null and str(fiche.get_meta("fixture_id", "")) == str(cible.id), "%s : le clic sur le %s montre sa fiche" % [label, cible.date])
	# Un jour sans match : séances ou « Libre », jamais de choix de séance.
	for autre: Button in nodes("Jour_*"):
		var date := str(autre.get_meta("date"))
		if rencontres().any(func(f: Dictionary): return str(f.date) == date): continue
		await click(autre)
		check(node("CalendarDayCard") != null and not node("CalendarDayCard").has_meta("fixture_id"), label + " : jour sans match")
		break
	await click(node("Jour_" + str(cible.date)))
	if await press("CalendarDayOpen"):
		check(app.management_ui.get("competition_page", {}).get("id", "") == str(cible.id), label + " : « Fiche du match » ouvre la rencontre")
	app.management_ui.erase("competition_page")
	await calendar()
	await press("CalendarView_liste")
	check(node("CalendarScroll") != null, label + " : retour à la liste")
