extends SceneTree

const ContextualFlow = preload("helpers/contextual_flow.gd")
const Plan = preload("res://ui/immersive08/planificateur.gd")
const Recherche = preload("res://ui/immersive08/recherche_ciblee.gd")
const G = preload("res://ui/game_skin.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")

var app: Control
var controles := 0
var echecs := 0
var captures := OS.get_environment("CD_PLAN_RECHERCHE_CAPTURES")
var resolution := Vector2i(1920, 1080)

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs += 1
		printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func found(id: String) -> Control:
	return app.find_child(id, true, false) as Control

func texte(id: String) -> String:
	var noeud := found(id)
	var label := noeud.get_node_or_null(id + "Texte") as Label if noeud != null else null
	return label.text if label != null else ""

func click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	Input.parse_input_event(move)
	await process_frame
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		event.global_position = point
		Input.parse_input_event(event)
		await process_frame
	await settle()

func click_id(id: String) -> bool:
	var c := found(id)
	check(c != null and c.is_visible_in_tree(), "Contrôle visible · " + id)
	if c == null or not c.is_visible_in_tree(): return false
	await click(c.get_global_rect().get_center())
	return true

func capture(nom: String) -> void:
	if captures.is_empty(): return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and Vector2i(img.get_size()) == resolution, "Capture à la taille demandée · " + str(resolution))
	if img != null:
		check(img.save_png(captures.path_join("%s-%d.png" % [nom, root.size.x])) == OK, "Image enregistrée")

func cas(decalage: int, poste: int, numero: int, nom: String) -> void:
	app._navigate("Effectif")
	await settle()
	await click_id("RosterTab4")
	await click_id("PlanSaisonOuvrir%d" % decalage)
	var carte := found("PlanCarte_%d" % poste)
	check(carte != null, "Poste du Planificateur · " + nom)
	if carte == null: return
	var r := carte.get_global_rect()
	await click(r.position + Vector2(r.size.x * .62, minf(18.0, r.size.y * .1)))
	var choix := found("PlanListeTitre") as Label
	check(choix != null and choix.text == str(Plan.POSTES[poste].nom).to_upper(), "Poste choisi · " + nom)
	var avant: Dictionary = app.model.get("clubLife", {}).get("rechercheCiblee", {}).duplicate(true)
	var projection := Plan.projection(app.model, decalage)
	var ordre := Plan.ordre(projection, poste)
	var missions: int = app.bridge.sent_commands.count("scout_mission")
	await click_id("PlanRecruterOuvrir")
	# L'écran derrière la fenêtre lit la Base des joueurs (commande en lecture) : attendre sa réponse avant de comparer.
	for tour in 100:
		if not app.waiting: break
		await settle()
	check(not app.waiting and app.bridge.sent_commands.count("scout_mission") == missions and app.model.get("clubLife", {}).get("rechercheCiblee", {}) == avant, "Ouverture sans mission ni dépense")
	var modal := found(Recherche.NOM)
	check(modal != null and modal.is_visible_in_tree(), "Recherche ciblée ouverte en un clic · " + nom)
	if modal == null: return
	var etat := Recherche._etat(app)
	check(Recherche._numero(etat) == numero and etat.role == "", "Maillot exact et tous les rôles · " + nom)
	check(G.season_label(int(projection.saison)) in texte("RechercheBesoinSaison"), "Bonne saison de recrutement · " + nom)
	check(("%d/%d" % [Plan.profondeur(ordre), int(ordre.titulaires) * 2]) in texte("RechercheBesoinCouverture"), "Couverture calculée par le Planificateur")
	if decalage == 0:
		check("1 indisponible" in texte("RechercheBesoinAbsents"), "Absence connue distincte de la couverture")
	else:
		check(Plan.profondeur(ordre) < int(ordre.titulaires) * 2 and "Couverture projetée" in texte("RechercheBesoinCouverture"), "Poste court après les fins de contrat")
		check(found("RechercheBesoinAbsents") == null, "Absence actuelle non extrapolée")
	await capture(nom)
	await click_id(Recherche.NOM + "Fermer")

func run() -> void:
	var taille := OS.get_environment("CD_PLAN_RECHERCHE_TAILLE").split("x")
	if taille.size() == 2: resolution = Vector2i(int(taille[0]), int(taille[1]))
	root.size = resolution
	app = load("res://main.tscn").instantiate()
	if not captures.is_empty(): app.closing = true
	root.add_child(app)
	if not captures.is_empty():
		# Comme le tour des écrans filmés : conserver la taille d'essai au lieu de maximiser la fenêtre.
		for signal_fenetre: Signal in [root.size_changed, root.focus_entered]:
			if signal_fenetre.is_connected(app._keep_filled_display): signal_fenetre.disconnect(app._keep_filled_display)
		await process_frame
		app.closing = false
	app.coach.speech.set_muted(true)
	var limite := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < limite: await process_frame
	app.timer.stop()
	var export := OS.get_environment("CD_PLAN_RECHERCHE_EXPORT")
	check(app._command("import", {"text": FileAccess.get_file_as_string(export)}), "Carrière Monde importée")
	limite = Time.get_ticks_msec() + 120000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	check(not app.waiting and not app.model.get("squad", []).is_empty(), "Effectif chargé")
	await ContextualFlow.settle_club_meetings(app, self, check)
	app.coach.close()
	if not captures.is_empty():
		root.mode = Window.MODE_WINDOWED
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
		root.size = resolution
		DisplayServer.window_set_size(resolution)
		await settle(20)
	for p: Dictionary in app.model.get("squad", []):
		p.injury = 0
		p.suspension = 0
		if p.get("playerFacts") is Dictionary: p.playerFacts.onInternationalDuty = false
	var gauches: Array = app.model.get("squad", []).filter(func(p: Dictionary): return Plan.niveau_groupe(p, [1]) >= Familiarite.CONFIRME)
	check(not gauches.is_empty(), "Un pilier gauche qualifié dans cette carrière")
	if not gauches.is_empty():
		gauches[0].injury = 2
		gauches[0].suspension = 1
	await cas(0, 0, 1, "pilier-gauche-actuel")
	# Situation de recrutement : fins de contrat chez les pros, relève encore trop jeune.
	var saison := int(app.model.get("meta", {}).get("season", 1))
	for p: Dictionary in app.model.get("squad", []):
		if Plan.niveau_groupe(p, [3]) < Familiarite.CONFIRME: continue
		p.contractEnd = saison
		p.renewal = {}
	for p: Dictionary in app.model.get("decisions", {}).get("development", {}).get("academy", []):
		if Plan.niveau_groupe(p, [3]) >= Familiarite.CONFIRME: p.age = Plan.AGE_ESPOIR - 2
	await cas(1, 2, 3, "pilier-droit-prochain")
	# Le Recrutement s'ouvre sur la Base des joueurs : le tableau (et son entrée « Recherche ciblée ») est un cran plus loin.
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle()
	await click_id("RechercheCibleeOuvrir")
	check(found(Recherche.NOM) != null and found("RechercheBesoinSaison") == null, "Entrée habituelle sans contexte du Planificateur")
	var e := Recherche._etat(app)
	check(e.poste == -1 and e.role == "" and e.note_l == 4 and e.pot_l == -1 and e.age == 0 and e.indemnite == 2 and e.priorite == "standard", "Critères standards préservés")
	print("PLAN_RECHERCHE %d contrôles, %d échec" % [controles, echecs])
	quit(1 if echecs > 0 else 0)
