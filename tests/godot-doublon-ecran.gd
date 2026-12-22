extends SceneTree
## Semaine de doublon (maquette A choisie par Léo le 08/12/2026) dans le vrai jeu, carrière Monde importée :
## « ACTION À FAIRE » ouvre l'écran, terrain à trous, « Placer », cliqué-déposé, « Staff » lève l'arrêt, puis le retour
## de sélection (minutes, état, « Suivre le staff »). CD_DOUBLON_CAPTURES=<dossier> (+ CD_DOUBLON_TAILLE=LxH).
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Action = preload("res://ui/action_obligatoire.gd")
const Doublon = preload("res://ui/immersive08/doublon_page.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_DOUBLON_CAPTURES")
var taille := Vector2i(1920, 1080)

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 10) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 240000) -> void:
	await settle(2)
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.find_child(id, true, false) as Control
func souris(point: Vector2, down: Variant = null) -> void:
	if down == null:
		var move := InputEventMouseMotion.new(); move.position = point; move.global_position = point
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		move.relative = Vector2(24, 0)
		Input.parse_input_event(move)
	else:
		var event := InputEventMouseButton.new(); event.button_index = MOUSE_BUTTON_LEFT; event.pressed = down; event.position = point; event.global_position = point
		Input.parse_input_event(event)
	await process_frame
func click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new(); move.position = point; move.global_position = point
	Input.parse_input_event(move); await process_frame
	await souris(point, true)
	await souris(point, false)
	await settle()
func click_id(id: String) -> bool:
	var control := found(id)
	check(control != null and control.is_visible_in_tree(), "Présent et visible · " + id)
	if control == null: return false
	await click(control.get_global_rect().get_center())
	return true
func glisser(de: Control, vers: Control) -> void:
	var a := de.get_global_rect().position + Vector2(de.get_global_rect().size.x * .25, de.get_global_rect().size.y * .5)
	var b := vers.get_global_rect().get_center()
	var move := InputEventMouseMotion.new(); move.position = a; move.global_position = a
	Input.parse_input_event(move); await process_frame
	await souris(a, true)
	for i in range(1, 9): await souris(a.lerp(b, i / 8.0))
	await souris(b, false)
	await settle()

func appliquer_taille() -> void:
	var voulu := OS.get_environment("CD_DOUBLON_TAILLE").split("x")
	if voulu.size() == 2: taille = Vector2i(int(voulu[0]), int(voulu[1]))
	root.mode = Window.MODE_WINDOWED
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.borderless = true
	root.size = taille
	DisplayServer.window_set_size(taille)
	await create_timer(0.5).timeout

func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(30)
	await create_timer(1.5).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("%s-%d.png" % [nom, taille.x]))

func importer(variable: String) -> void:
	var export := OS.get_environment(variable)
	check(not export.is_empty() and app._command("import", {"text": FileAccess.get_file_as_string(export)}), "Carrière importée · " + variable)
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	# Un dilemme de gestion ouvert (#1935) couvre l'écran et avale les clics : choisi avant d'ouvrir la semaine de doublon.
	await ContextualFlow.settle_dilemme(app, self, check)
	app.coach.close()
	await settle()

## La page tient sans défilement.
func tient(nom: String) -> void:
	var defile: ScrollContainer = app.body_scroll
	var barre := defile.get_v_scroll_bar()
	check(barre.max_value <= barre.page + 1.0, "%s · sans défilement (%d pour %d)" % [nom, int(barre.max_value), int(barre.page)])

func occupant(slot: int) -> String:
	return str(Selection.occupant(app.model, slot).get("id", ""))

## Première place du XV encore vide ou tenue par un parti ; -1 sinon.
func premier_trou() -> Dictionary:
	var d := Doublon.donnees(app.model)
	var partis: Array = (d.get("absents", []) as Array).map(func(r: Dictionary): return str(r.id))
	for r: Dictionary in d.get("absents", []):
		if r.slot == null or int(r.slot) >= 15: continue
		var o := occupant(int(r.slot))
		if o.is_empty() or o in partis: return r
	return {}

func depart() -> void:
	await importer("CD_DOUBLON_DEPART")
	var attente := Action.en_attente(app.model)
	check(attente.any(func(a: Dictionary): return a.type == "doublon"), "Départ : action obligatoire « doublon » (lu %s)" % str(attente))
	if attente.is_empty(): return
	Action.ouvrir(app, app.model)
	await settle(30)
	check(app.route == "Doublon" and found("DoublonPage") != null, "ACTION À FAIRE ouvre l'écran du doublon (route %s)" % app.route)
	var ariane := found("ImmersiveCrumb2") as Button
	check(ariane != null and ariane.text == "Doublon", "Fil d'Ariane « Doublon » (lu %s)" % (ariane.text if ariane != null else "?"))
	for id in ["DoublonTerrain", "DoublonAbsents", "DoublonCandidats", "DoublonAbsent0", "DoublonMode_staff", "DoublonMode_frais", "DoublonMode_jeunes", "DoublonPlace01", "DoublonPlace15"]:
		check(found(id) != null, "Présent · " + id)
	tient("Départ")
	await capture("depart")
	# Second appui, page déjà ouverte : le choix attendu s'allume (sinon l'appui semblait mort), sans rien envoyer.
	var envoi: int = app.bridge._next_id
	Action.ouvrir(app, app.model)
	await settle(6)
	var signe: Variant = app.get_node_or_null("SigneDecision")
	check(signe != null and is_instance_valid(signe.cible) and str(signe.cible.name).begins_with("DoublonMode_"), "Page du doublon déjà ouverte : le choix s'allume (%s)" % str(signe.cible.name if signe != null and is_instance_valid(signe.cible) else "aucun"))
	check(app.route == "Doublon" and app.bridge._next_id == envoi, "Second appui : même écran, aucune commande")
	# « Placer » : le premier candidat prend la place visée.
	var cible := premier_trou()
	if cible.is_empty():
		for r: Dictionary in Doublon.donnees(app.model).absents:
			if r.slot != null and int(r.slot) < 15: cible = r; break
	check(not cible.is_empty(), "Un absent au XV")
	if cible.is_empty(): return
	var slot := int(cible.slot)
	app.management_ui.doublon.cible = str(cible.id)
	app._render(false)
	await settle()
	var rang := found("DoublonCandidat0")
	check(rang != null, "Des candidats pour le n° %d" % (slot + 1))
	if rang == null: return
	var voulu := str(rang.get_meta("joueur"))
	await click_id("DoublonPlacer0")
	await wait_worker()
	check(occupant(slot) == voulu, "Placer : %s au n° %d (lu %s)" % [voulu, slot + 1, occupant(slot)])
	# Cliqué-déposé : un autre candidat glissé sur la même place.
	app.management_ui.doublon.cible = str(cible.id)
	app._render(false)
	await settle()
	rang = found("DoublonCandidat0")
	var place := found("DoublonPlace%02d" % (slot + 1))
	if rang != null and place != null:
		voulu = str(rang.get_meta("joueur"))
		await glisser(rang, place)
		await wait_worker()
		check(occupant(slot) == voulu, "Cliqué-déposé : %s au n° %d (lu %s)" % [voulu, slot + 1, occupant(slot)])
	await capture("depart-pose")
	await click_id("DoublonMode_staff")
	await wait_worker()
	check(premier_trou().is_empty(), "Staff : plus de trou au XV")
	check(range(15).all(func(k: int): return not occupant(k).is_empty()), "Staff : quinze joueurs au XV")
	# Le staff compose à des postes qui tiennent : jamais un avant derrière ni un trois-quarts devant.
	for k in 15:
		var poste := int(Selection.player(app.model, occupant(k)).get("primaryPosition", 0))
		check((k < 8) == (poste >= 1 and poste <= 8), "Staff : n° %d tenu par un %s" % [k + 1, "avant" if k < 8 else "trois-quarts"])
	check(not Action.en_attente(app.model).any(func(a: Dictionary): return a.type == "doublon"), "Staff : Continuer revient")
	check(app.route == "Doublon", "Le clic reste sur l'écran (route %s)" % app.route)
	await capture("depart-staff")

func retour() -> void:
	await importer("CD_DOUBLON_RETOUR")
	var d := Doublon.donnees(app.model)
	check(not (d.get("retours", []) as Array).is_empty(), "Retour : des internationaux rentrent")
	Doublon.open(app, "retour")
	await settle(30)
	check(app.route == "Doublon" and found("DoublonRetours") != null, "Écran du retour ouvert")
	var titre := found("DoublonTitre") as Label
	check(titre != null and titre.text == "RETOUR DE SÉLECTION", "Titre du retour")
	tient("Retour")
	await capture("retour")
	var garder := app.find_children("DoublonGarder*", "Button", true, false)
	if not garder.is_empty():
		var bouton := garder[0] as Button
		await click_id(str(bouton.name))
		await wait_worker()
		check(app.bridge.last_response_ok, "« Garder dans le groupe » accepté")
	# Un dilemme de gestion (#1935) a pu s'ouvrir depuis l'import : il couvre l'écran et avale le clic.
	await ContextualFlow.settle_dilemme(app, self, check)
	# Choisi, la fenêtre reste ouverte pendant la marge de revirement : le joueur la ferme (Échap) avant de revenir à la page.
	var dilemme_ouvert: Control = load("res://ui/dilemme_fenetre.gd").ouvert(app)
	if dilemme_ouvert != null: dilemme_ouvert.fermer()
	await settle(10)
	if found("DoublonSuivreStaff") != null:
		await click_id("DoublonSuivreStaff")
		await wait_worker()
		check((Doublon.donnees(app.model).retours as Array).all(func(r: Dictionary): return r.choix != null), "Suivre le staff : tout le monde est réparti")
		await capture("retour-staff")

func run() -> void:
	await appliquer_taille()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await appliquer_taille()
	await depart()
	await retour()
	print("DOUBLON ECRAN %d controles, %d echec(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
