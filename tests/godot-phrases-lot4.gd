extends SceneTree
## « Phrases à retirer », lot Carrière, Presse, Rivalités, Compétitions, Calendrier : chaque tuile ou pastille créée à la place d'une phrase
## qui ressemble à un bouton en est un, change d'écran (jamais de petite fenêtre) ; les autres restent de simples affichages.
## Godot réel + worker réel, carrière Monde. Imprime une ligne PHRASES_LOT4 {checks, failures, destinations}.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var destinations: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func windows() -> Array:
	return app.find_children("*", "Window", true, false).filter(func(w: Node) -> bool: return (w as Window).visible)

func signature() -> String:
	var historique := int(app.navigation_controller.history.size()) if app.navigation_controller != null and "history" in app.navigation_controller else 0
	var rivalite: Dictionary = app.management_ui.get("rivalry", {}) if app.management_ui.get("rivalry") is Dictionary else {}
	return "%s|%s|%s|%s|%s|%s|%d" % [app.route, str(app.management_ui.get("immersive08_career_tab", "")), str(app.management_ui.get("revue", {}).get("vue", "")), str(rivalite.get("tab", "")), str(rivalite.get("only_club", "")), str(app.management_ui.get("international_section", "")), historique]

func ouvrir(ecran: String) -> void:
	match ecran:
		"carriere": app.management_ui["immersive08_career_tab"] = "summary"; app._navigate("Carrière")
		"carriere-plan": app.management_ui["immersive08_career_tab"] = "plan"; app._navigate("Carrière")
		"presse": app.management_ui["revue"] = {"vue": "journal", "page": 0, "filtre": "", "recherche": ""}; app._navigate("Presse")
		"rivalites": app.management_ui["rivalry"] = {"tab": 1}; app._navigate("Rivalités")
		"classements": app._navigate("Classements")
		"calendrier": app._navigate("Calendrier")
	await settle(10)

## Aucune phrase de consigne ni « (s) » ne revient sur ces écrans.
func sans_phrases(ecran: String, interdits: Array) -> void:
	await ouvrir(ecran)
	for etiquette in app.root_content.find_children("*", "Label", true, false):
		var texte := str((etiquette as Label).text)
		check(not texte.contains("(s)"), "%s : pas de « (s) » (%s)" % [ecran, texte])
		for phrase: String in interdits: check(not texte.contains(phrase), "%s : phrase retirée « %s » absente" % [ecran, phrase])

## Chaque nœud nommé selon `motif` : s'il est un bouton, il mène quelque part ; sinon c'est un affichage neutre (ni bouton, ni curseur main).
func parcourir(ecran: String, motifs: Array) -> void:
	for motif: String in motifs:
		await ouvrir(ecran)
		var noms: Array[String] = []
		for noeud in app.root_content.find_children(motif, "Control", true, false):
			if str(noeud.name) not in noms: noms.append(str(noeud.name))
		for nom in noms:
			await ouvrir(ecran)
			var noeud := app.root_content.find_child(nom, true, false) as Control
			if noeud == null: continue
			if noeud is Button:
				check(not (noeud as Button).disabled, "%s : actif" % nom)
				var avant := signature()
				(noeud as Button).pressed.emit()
				await settle(10)
				var apres := signature()
				check(avant != apres, "%s : mène quelque part (%s -> %s)" % [nom, avant, apres])
				check(windows().is_empty(), "%s : aucune fenêtre" % nom)
				destinations.append("%s [%s] -> %s" % [nom, ecran, apres])
			else:
				check(noeud.mouse_default_cursor_shape == Control.CURSOR_ARROW, "%s : affichage neutre, curseur ordinaire" % nom)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Carrière créée")
	await wait_engine()
	await Flow.settle_club_meetings(app, self, check)
	await parcourir("carriere", ["CareerMetricLien*", "CareerWeeks*", "CareerThin*"])
	await parcourir("presse", ["RevueVueHistorique"])
	await parcourir("rivalites", ["RivalryHeroTileLien*"])
	await parcourir("calendrier", ["InternationalAvailabilityOpen"])
	await sans_phrases("carriere", ["Une carrière à écrire", "seront consignés ici", "devis indicatifs"])
	await sans_phrases("carriere-plan", ["Masse salariale connue sur"])
	await sans_phrases("presse", ["Sous tension à partir de 50", "Après-match et conférences d"])
	await sans_phrases("rivalites", ["La mémoire des duels", "Les confrontations et les réactions"])
	await sans_phrases("classements", ["du plus récent au plus ancien", "du plus ancien au plus récent"])
	await sans_phrases("calendrier", ["Ce mois-ci", "Cette semaine ·", "Planning du club", "Aucun absent confirmé"])
	await ouvrir("carriere")
	check(app.root_content.find_child("Info_Mandat", true, false) != null, "Règle de la prise de poste derrière un « i »")
	print("PHRASES_LOT4 ", JSON.stringify({"checks": checks, "failures": failures, "destinations": destinations}))
	quit(0 if failures.is_empty() else 1)
