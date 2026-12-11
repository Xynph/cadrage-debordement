extends SceneTree
## Échelle de Gabi (bulle flottante), des entretiens et de la causerie à 1280 × 720, 2560 × 1440 et 3840 × 2160, sur une
## vraie carrière Monde : rien ne bouge jusqu'à 2560 × 1440 (échelle 1) ; en 4K ces trois éléments grandissent de 1,5 comme la
## coque (ui/echelle_ecran.gd). Parties (CD_ECHELLE_PARTIES) : gabi, entretien, causerie (l'entretien est une scène obligatoire :
## la causerie se joue dans une autre exécution). Captures (hors CI, affichage réel) : CD_ECHELLE_CAPTURES=<dossier> et
## CD_ECHELLE_ETIQUETTE=<avant|apres>.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Panneau = preload("res://ui/conversation_panneau.gd")
const Echelle = preload("res://ui/echelle_ecran.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(3840, 2160)]
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message); printerr("FAIL: ", message)

func wait_model() -> void:
	var until := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	check(not app.waiting and not app.model.is_empty(), "Moteur réel disponible")

func settle() -> void:
	for i in 8: await process_frame
	var coach: Control = app.coach
	var until := Time.get_ticks_msec() + 2000
	while coach != null and coach._bulle_tween != null and coach._bulle_tween.is_running() and Time.get_ticks_msec() < until: await process_frame
	for i in 4: await process_frame

func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle()

func capture(id: String, t: Vector2i) -> void:
	var directory := OS.get_environment("CD_ECHELLE_CAPTURES")
	if directory.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(directory.path_join("%s-%s-%d.png" % [OS.get_environment("CD_ECHELLE_ETIQUETTE"), id, t.x]))
	print("CAPTURE ", id, " ", t, " ", image.get_size())

func run() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	app._command("new_career", {"club": 0, "mode": "world-champ"}); await wait_model()
	await ContextualFlow.settle_club_meetings(app, self, check)
	var coach: Control = app.coach
	var gabi := {}
	# Parties : CD_ECHELLE_PARTIES = gabi,entretien,causerie (l'entretien est obligatoire : la causerie se joue dans une autre exécution).
	var parties := OS.get_environment("CD_ECHELLE_PARTIES").split(",") if not OS.get_environment("CD_ECHELLE_PARTIES").is_empty() else PackedStringArray(["gabi", "entretien"])
	# 1. Gabi : bulle ouverte sur le Bureau puis sur l'Effectif.
	for t: Vector2i in (TAILLES if "gabi" in parties else []):
		await taille(t)
		for route: String in ["Bureau", "Effectif"]:
			if coach.expanded: coach.close()
			app._navigate(route); await settle()
			coach.fermer_bulle(); await settle()
			await capture("gabi-ferme-" + route.to_lower(), t)
			coach.toggle(); await settle()
			await capture("gabi-ouvert-" + route.to_lower(), t)
			print("GABI ", t, " ", route, " size=", coach.size, " echelle=", coach._echelle_noeud.scale, " pos=", coach.global_position)
			var attendu := 1.5 if t.x == 3840 else 1.0
			check(is_equal_approx(coach._echelle_noeud.scale.x, attendu), "Gabi %s %s : échelle %s attendue %s" % [t, route, coach._echelle_noeud.scale.x, attendu])
			check(coach.expanded and coach.size.x > 300.0, "Gabi %s %s : bulle ouverte" % [t, route])
			check(Rect2(Vector2.ZERO, Vector2(t)).grow(1.0).encloses(coach.get_global_rect()), "Gabi %s %s : bulle dans la fenêtre %s" % [t, route, coach.get_global_rect()])
			gabi[str(t.x) + route] = coach.size
			if coach.expanded: coach.close()
			coach.fermer_bulle(); await settle()
	if "gabi" in parties:
		for route: String in ["Bureau", "Effectif"]:
			var base: Vector2 = gabi["2560" + route]
			var grand: Vector2 = gabi["3840" + route]
			check(grand.distance_to(base * 1.5) < 1.5, "Gabi %s : 4K = 1440p × 1,5 (%s / %s)" % [route, grand, base])
			check((gabi["1280" + route] as Vector2).x <= base.x, "Gabi %s : 1280 pas plus large que 1440p" % route)
	# 2. Entretien avec un joueur (sujet réellement proposé par le moteur).
	if "entretien" in parties:
		await entretien()
	if "causerie" in parties:
		await causerie()
	check(Echelle.facteur(Vector2(1280, 720)) == 1.0 and Echelle.facteur(Vector2(2560, 1440)) == 1.0 and Echelle.facteur(Vector2(1920, 1080)) == 1.0, "Facteur : 1 jusqu'à 2560 × 1440")
	check(is_equal_approx(Echelle.facteur(Vector2(3840, 2160)), 1.5) and Echelle.facteur(Vector2(3440, 1440)) == 1.0, "Facteur : 1,5 en 4K, 1 en ultra-large 1440p")
	print("ECHELLE_4K ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	quit(1 if failures.size() > 0 else 0)

func entretien() -> void:
	app._navigate("Effectif"); await settle()
	var id := ""
	var sujet := ""
	for d: Variant in Panneau.donnees(app.model).get("discussions", []):
		if d is Dictionary and not str(d.get("sujet", "")).is_empty(): id = str(d.get("playerId", "")); sujet = str(d.sujet); break
	print("ENTRETIEN_SUJET ", id, " ", sujet)
	Panneau.parler(app, id, sujet)
	await wait_model(); await settle()
	check(Panneau.ouvert(app) != null and not Panneau.courante(app.model).is_empty(), "Panneau d'entretien ouvert sur une conversation")
	for t: Vector2i in TAILLES:
		await taille(t)
		await capture("entretien", t)
		var ecran: Variant = Panneau.ouvert(app)
		print("ENTRETIEN ", t, " ouvert=", ecran != null)
		check(ecran != null, "Entretien %s : calque ouvert" % t)
		if ecran == null: continue
		var attendu := 1.5 if t.x == 3840 else 1.0
		check(is_equal_approx(ecran.scale.x, attendu), "Entretien %s : échelle %s attendue %s" % [t, ecran.scale.x, attendu])
		check((ecran.size * ecran.scale).distance_to(Vector2(t)) < 1.5, "Entretien %s : le calque couvre la fenêtre (%s)" % [t, ecran.size * ecran.scale])
	app._clear_dialogs()

func causerie() -> void:
	var mesures := {}
	if await ContextualFlow.prepare_match_day(app, self, check):
		app._command("begin_match", {}); await wait_model(); await settle()
		for t: Vector2i in TAILLES:
			await taille(t)
			await capture("causerie", t)
			var vestiaire: Control = null
			for n: Node in app.find_children("*", "Control", true, false):
				if n.get_script() != null and str(n.get_script().resource_path).ends_with("ui/contextual/locker_view.gd"): vestiaire = n; break
			check(vestiaire != null, "Causerie %s : vestiaire affiché" % t)
			if vestiaire == null: continue
			mesures[t.x] = Vector2(vestiaire._k, vestiaire._s)
			print("CAUSERIE ", t, " k=", vestiaire._k, " s=", vestiaire._s)
			app._clear_dialogs()
		check(mesures.size() == 3, "Causerie : mesurée aux trois tailles")
		if mesures.size() == 3:
			var m1: Vector2 = mesures[1280]
			var m2: Vector2 = mesures[2560]
			var m4: Vector2 = mesures[3840]
			check(is_equal_approx(m1.x, 1.0) and absf(m1.y - 720.0 / 1080.0) < .001, "Causerie 1280 : mise à l'échelle inchangée (%s)" % m1)
			check(is_equal_approx(m2.x, 2.0) and absf(m2.y - 1440.0 / 1080.0) < .001, "Causerie 1440p : mise à l'échelle inchangée (%s)" % m2)
			check(absf(m4.x - m2.x * 1.5) < .001 and absf(m4.y - m2.y * 1.5) < .001, "Causerie 4K : 1,5 × 1440p (%s / %s)" % [m4, m2])
