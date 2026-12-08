extends SceneTree
## Compétitions › Rivalités, « Tableau des duels » (08/12/2026) : liste, dossier, rencontres, dernier écho, onglets
## existants, aux trois tailles sans défilement ; puis aucune rencontre jouée et aucun duel.
## CD_RIVALITES_CAPTURES=<dossier> : captures rivalites-<vue>-<largeur>.png.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_RIVALITES_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 120000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.find_child(id, true, false) as Control
func all(pattern: String) -> Array: return app.find_children(pattern, "", true, false)
func press(id: String) -> bool:
	var control := found(id) as Button
	check(control != null and control.is_visible_in_tree() and not control.disabled, "Bouton présent · " + id)
	if control == null: return false
	control.pressed.emit()
	await settle(12)
	return true
func texts(root_node: Node) -> String:
	var out: Array = []
	if root_node == null: return ""
	for n: Node in root_node.find_children("*", "Label", true, false): out.append((n as Label).text)
	return " | ".join(out)
func pairs() -> Array: return app.model.clubLife.clubWorld.pairs

func rivalites(ui := {}) -> void:
	app._clear_dialogs()
	app.management_ui["rivalry"] = ui
	app._navigate("Rivalités")
	await settle(14)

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
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(20)
	await create_timer(1.2).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("rivalites-%s-%d.png" % [nom, image.get_width()]))

## Aucune page à faire défiler, et tout élément visible de l'écran tient dans la fenêtre.
func tient(contexte: String) -> void:
	check(app.body.get_combined_minimum_size().y <= app.body_scroll.size.y + 1.0, contexte + " : sans défilement (%d > %d)" % [app.body.get_combined_minimum_size().y, app.body_scroll.size.y])
	var page := found("CarnetMonde")
	check(page != null, contexte + " : page présente")
	if page == null: return
	var area: Rect2 = app.body_scroll.get_global_rect().grow(2)
	var dehors: Array = []
	for n: Node in page.find_children("*", "Control", true, false):
		var control := n as Control
		if not (control is Button or control is Label) or not control.is_visible_in_tree() or control.size.x <= 0: continue
		var parent := control.get_parent()
		var defile := false
		while parent != page:
			if parent is ScrollContainer: defile = true
			parent = parent.get_parent()
		if not defile and not area.encloses(control.get_global_rect()): dehors.append(str(control.name))
	check(dehors.is_empty(), contexte + " : rien hors de l'écran (%s)" % str(dehors.slice(0, 6)))

func liste(largeur: int) -> void:
	var contexte := "Liste %d" % largeur
	var rows := all("RivalryPair_*")
	check(rows.size() == mini(12, pairs().size()), contexte + " : douze duels par page (%d)" % rows.size())
	var ours: Array = pairs().filter(func(p: Dictionary): return app.model.club.id in [p.a, p.b])
	for i in mini(ours.size(), rows.size()):
		var key := str(rows[i].get_meta("pair_key", "")).split(":")
		check(str(int(app.model.club.id)) in key, contexte + " : notre club en tête, rang %d (%s)" % [i, str(key)])
	for id: String in ["RivalryTitle", "RivalrySubhead", "RivalryDuel", "RivalryMeetings", "RivalryLastEcho", "RivalryTab0", "RivalrySort", "RivalryDuelCount", "Section_Carrière", "CompetitionMonde", "CompetitionRevue", "RivalryHeroTileLien2"]:
		check(found(id) != null and found(id).is_visible_in_tree(), contexte + " : " + id)
	check((all("RivalryLevel").is_empty()) == (largeur < 1600), contexte + " : colonne « Duel » masquée à 1280 seulement (%d)" % all("RivalryLevel").size())
	var smallest := 99.0
	for n: Node in found("CarnetMonde").find_children("*", "Label", true, false):
		var l := n as Label
		if l.is_visible_in_tree() and not l.text.is_empty(): smallest = minf(smallest, l.get_theme_font_size("font_size") * l.get_global_transform().get_scale().x)
	check(smallest >= 11.0, contexte + " : aucun texte sous 11 px (%.1f)" % smallest)

func commandes() -> void:
	await rivalites()
	var first := str(all("RivalryPair_*")[0].get_meta("pair_key"))
	await press("RivalryNext")
	check(int(app.management_ui.rivalry.page) == 1 and str(all("RivalryPair_*")[0].get_meta("pair_key")) != first, "Page suivante")
	await press("RivalryPrevious")
	await press("RivalrySort")
	check(app.management_ui.rivalry.sort == "games", "Tri par matchs")
	await press("RivalrySort")
	check(app.management_ui.rivalry.sort == "next", "Tri par prochaine affiche")
	await press("RivalrySort")
	await press("RivalryFilter0")
	var tensions: Array = all("RivalryPair_*").map(func(row: Node):
		var key: String = row.get_meta("pair_key")
		for p: Dictionary in pairs():
			if "%d:%d" % [int(p.a), int(p.b)] == key: return int(p.get("heat", p.tension))
		return -1)
	var sorted_desc := tensions.duplicate()
	sorted_desc.sort()
	sorted_desc.reverse()
	check(tensions == sorted_desc, "Tous les clubs : rangés par tension (%s)" % str(tensions))
	await press("RivalryHeroTileLien1")
	var ours: Array = pairs().filter(func(p: Dictionary): return app.model.club.id in [p.a, p.b])
	check(all("RivalryPair_*").size() == mini(12, ours.size()), "Chiffre « Duels du club » : nos seuls duels")
	var rows := all("RivalryPair_*")
	if rows.size() > 1:
		(rows[1] as Button).pressed.emit()
		await settle(12)
		check(app.management_ui.rivalry.selected_pair == rows[1].get_meta("pair_key") if is_instance_valid(rows[1]) else true, "Un clic choisit le duel")
	check(not all("RivalryMeetingScore*").is_empty(), "Rencontres du duel")
	# Date du prochain duel : notre affiche s'ouvre en fenêtre posée sur Rivalités (#1722).
	await rivalites({"sort": "next"})
	var date := found("RivalryRowNext0") as Button
	if date != null:
		date.pressed.emit()
		await settle(14)
		await wait_worker()
		check(app.route == "Rivalités" and found("FenetreRencontrePage") != null, "La date ouvre la rencontre (%s)" % app.route)
		load("res://ui/fenetre_rencontre.gd").retirer(app, "FenetreRencontrePage")
		await settle(4)
	await rivalites()
	var opponent := found("RivalryOpponent")
	if opponent != null:
		await press("RivalryOpponent")
		await wait_worker()
		check(app.route == app.Immersive.ClubSheet.ROUTE, "Dossier adverse : fiche du club (%s)" % app.route)
	await rivalites()
	for i in [1, 2, 3, 0]:
		await press("RivalryTab%d" % i)
		var id: String = ["RivalryPairs", "RivalryEchoes", "RivalryArchives", "RivalryWorldNotebook"][i]
		check(found(id) != null, "Onglet %d : %s" % [i, id])
		tient("Onglet %d" % i)
		if i > 0: await capture(["", "echos", "palmares", "carnet"][i])
	# Écho depuis le dossier : un duel dont l'écho est conservé.
	var events: Array = app.model.clubLife.clubWorld.events
	if not events.is_empty():
		var e: Dictionary = events[0]
		var key := "%d:%d" % [mini(int(e.a), int(e.b)), maxi(int(e.a), int(e.b))]
		await rivalites({"all_clubs": true})
		var rang := 0
		var ordre: Array = load("res://ui/immersive08/competition_rivalites.gd").listed(found("CarnetMonde"))
		for i in ordre.size():
			if "%d:%d" % [int(ordre[i].a), int(ordre[i].b)] == key: rang = i
		await rivalites({"all_clubs": true, "page": rang / 12, "selected_pair": key})
		if await press("RivalryReadEcho"):
			check(found("RivalryEchoDetail") != null, "Dernier écho : petite fenêtre")
	await rivalites()
	await press("Section_Classements")
	check(app.route == "Classements", "Onglet Classements")
	await rivalites()
	await press("CompetitionStats")
	check(app.route == "Classements" and app.management_ui.competition.tab == "stats", "Onglet Statistiques")
	app.management_ui.competition.tab = "league"

## Affichage chargé (données d'affichage seulement) : cinq rencontres, derby brûlant, noms réels de la carrière.
func charge() -> void:
	var own: Variant = app.model.club.id
	for pair: Dictionary in pairs():
		if not own in [pair.a, pair.b]: continue
		var low := mini(int(pair.a), int(pair.b))
		pair.games = 9
		pair.winsA = 3
		pair.draws = 1
		pair.winsB = 5
		pair.tension = 82
		var high := maxi(int(pair.a), int(pair.b))
		pair.meetings = [[1, "2027-05-02", "champ:2027:league:13:0", 18, 24, high], [1, "2027-02-02", "champ:2027:league:2:0", 21, 21, null],
			[1, "2026-12-02", "champ:2027:semi:0:0", 16, 13, low], [1, "2026-11-02", "champions:2027:pool:3:0", 12, 30, high], [1, "2026-09-02", "champ:2027:league:5:0", 25, 19, low]]
		break

func pauvre(nom: String, attendu: Array) -> void:
	await rivalites()
	var vu := texts(found("CarnetMonde"))
	for mot: String in attendu: check(vu.contains(mot), "%s : « %s »" % [nom, mot])
	tient(nom)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	# Une erreur de script arrête la coroutine sans quitter : garde-fou plus court que le délai du lanceur.
	create_timer(420.0).timeout.connect(func():
		printerr("FAIL: parcours non terminé")
		quit(1))
	var scene: PackedScene = load("res://main.tscn")
	app = scene.instantiate()
	# Script du jeu qui ne compile pas : sortie immédiate, sans attendre le délai de la suite.
	if app.get_script() == null or not (app.get_script() as GDScript).can_instantiate():
		printerr("FAIL: le jeu ne compile pas")
		quit(1)
		return
	root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	await wait_worker()
	app.coach.close()
	if app.model.get("clubLife", {}).get("clubWorld", {}).get("pairs", []).is_empty():
		printerr("FAIL: carrière préparée non ouverte (route %s, %s)" % [app.route, str(app.model.keys())])
		quit(1)
		return
	await ContextualFlow.settle_club_meetings(app, self, check)
	await wait_worker()
	if not captures.is_empty():
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		await taille(TAILLES[0])
	for v: Vector2i in TAILLES:
		await taille(v)
		await rivalites()
		liste(v.x)
		tient("Liste %d" % v.x)
		await capture("liste")
	await commandes()
	var garde: Dictionary = app.model.duplicate(true)
	charge()
	for v: Vector2i in TAILLES:
		await taille(v)
		await rivalites()
		check(all("RivalryMeetingScore*").size() == 5, "Chargé %d : cinq rencontres" % v.x)
		tient("Chargé %d" % v.x)
		await capture("charge")
	app.model = garde
	# Carrière neuve : d'autres championnats ont parfois déjà joué, notre club pas encore.
	check(app._command("new_career", {"mode": "world-champ", "club": 29, "start": "veille"}), "Carrière neuve")
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	await wait_worker()
	app.coach.close()
	for v: Vector2i in TAILLES:
		await taille(v)
		await pauvre("Début %d" % v.x, ["Aucune rencontre jouée", "Aucun écho conservé"])
		var first := all("RivalryPair_*")
		check(not first.is_empty() and str(int(app.model.club.id)) in str(first[0].get_meta("pair_key")).split(":"), "Début : nos premières affiches en tête")
		await capture("debut")
	# Aucune rencontre jouée nulle part, puis aucun duel du tout.
	app.model.clubLife.clubWorld.pairs = []
	app.model.clubLife.clubWorld.events = []
	await pauvre("Aucun match joué", ["Aucun duel joué", "Aucune rencontre jouée"])
	await capture("aucun-match")
	app.model.calendar = []
	app.model.next = null
	await pauvre("Aucun duel", ["Aucun duel"])
	await capture("vide")
	print("RIVALITES %d controles, %d echec(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
