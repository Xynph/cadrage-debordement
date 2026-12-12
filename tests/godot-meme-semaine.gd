extends SceneTree
## « Comme la semaine dernière » sur l'écran Composition, vrai jeu (carrière Monde importée) :
##  - premier tour (aucune semaine passée) : pas de bouton ;
##  - après une semaine jouée : bouton court (sans phrase ni bulle), à gauche du réglage de la feuille, dans l'écran,
##    sans recouvrir les onglets ni le réglage, au bureau 1280×720 comme en 1920×1080 ;
##  - un vrai clic remet la feuille de la semaine passée (celle que le moteur donne), sans confirmation ;
##  - bouton grisé quand la feuille n'est pas modifiable (match en direct).
## CD_MEME_CAPTURES=<dossier> (+ CD_MEME_TAILLE=LxH) : meme-semaine-<L>.png.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const K = preload("res://ui/immersive08/meme_semaine.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_MEME_CAPTURES")
var dossier := OS.get_environment("CD_MEME_DOSSIER")
var taille := Vector2i(1920, 1080)

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.find_child(id, true, false) as Control
func click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new(); move.position = point; move.global_position = point
	Input.parse_input_event(move); await process_frame
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new(); event.button_index = MOUSE_BUTTON_LEFT; event.pressed = down; event.position = point; event.global_position = point
		Input.parse_input_event(event); await process_frame
	await settle()

func redimensionner(t: Vector2i) -> void:
	taille = t
	root.mode = Window.MODE_WINDOWED
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.borderless = true
	root.size = t
	DisplayServer.window_set_size(t)
	await create_timer(0.5).timeout
	await settle(10)

func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	var loin := InputEventMouseMotion.new(); loin.position = Vector2(-50, -50); loin.global_position = loin.position
	Input.parse_input_event(loin)
	await settle(20)
	await create_timer(1.0).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("%s-%d.png" % [nom, taille.x]))

func charger(fichier: String) -> void:
	check(app._command("import", {"text": FileAccess.get_file_as_string(dossier.path_join(fichier))}), "Carrière importée · " + fichier)
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	app.coach.close()
	app._clear_dialogs()
	app._navigate("Composition")
	await settle(14)

func places() -> Array:
	var ids: Array = []
	for i in 23:
		var id: Variant = app.model.get("selection", {}).get("slots", [])[i].get("playerId")
		ids.append(id)
	return ids

func geometrie(bouton: Control, libelle: String) -> void:
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size))
	var r := bouton.get_global_rect()
	check(fenetre.encloses(r), "%s · bouton dans la fenêtre" % libelle)
	check(bouton.tooltip_text.is_empty(), "%s · aucune infobulle" % libelle)
	check(str((bouton as Button).text) == K.LIBELLE, "%s · libellé court" % libelle)
	var police: Font = bouton.get_theme_font("font")
	var besoin := police.get_string_size((bouton as Button).text, HORIZONTAL_ALIGNMENT_LEFT, -1, bouton.get_theme_font_size("font_size")).x
	check(r.size.x >= besoin, "%s · libellé entier (pas coupé)" % libelle)
	var mode := found("FeuilleMode")
	check(mode != null and r.end.x <= mode.get_global_rect().position.x, "%s · à gauche du réglage de la feuille" % libelle)
	var recouvre := false
	for onglet in app.find_children("TacticsTab*", "Button", true, false):
		if onglet.is_visible_in_tree() and onglet.get_global_rect().intersects(r): recouvre = true
	check(not recouvre, "%s · ne recouvre aucun onglet" % libelle)

func jeu() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var attendu: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dossier.path_join("attendu.json")))
	# Premier tour : rien à reprendre, pas de bouton.
	await charger("sans.json")
	check(found(K.ID) == null, "Premier tour : aucun bouton « Comme la semaine dernière »")
	# Après une semaine jouée.
	await charger("avec.json")
	var bouton := found(K.ID)
	check(bouton != null and bouton.is_visible_in_tree(), "Semaine passée connue : bouton présent")
	if bouton == null:
		return
	check(not (bouton as Button).disabled, "Bouton actif hors match")
	await geometrie(bouton, "1920")
	check(places() == attendu.decale, "Avant le clic : la feuille de cette semaine (différente de la semaine passée)")
	await capture("meme-semaine")
	# Un vrai clic : feuille de la semaine passée, aucune fenêtre de confirmation.
	await click(bouton.get_global_rect().get_center())
	await wait_worker()
	var ouvertes := 0
	for d in app.find_children("*", "Window", true, false): if d.visible: ouvertes += 1
	check(ouvertes == 0, "Aucune confirmation après le clic")
	check(places() == attendu.reprise, "Après le clic : la feuille de la semaine passée")
	var r: Dictionary = app.model.get("clubLife", {}).get("memeSemaine", {})
	check(bool(r.get("disponible", false)), "Le bouton reste disponible (un second clic ne change rien)")
	# Petite fenêtre.
	await redimensionner(Vector2i(1280, 720))
	app._navigate("Composition")
	await settle(14)
	bouton = found(K.ID)
	check(bouton != null, "1280×720 : bouton présent")
	if bouton != null:
		await geometrie(bouton, "1280")
		await capture("meme-semaine")
	# Second clic : rien ne change.
	await click(bouton.get_global_rect().get_center())
	await wait_worker()
	check(places() == attendu.reprise, "Second clic : feuille inchangée")
	# Match en direct : bouton grisé (feuille non modifiable).
	app.model["live"] = {"finished": false}
	check(not K.possible(app), "Pendant un match : reprise impossible")

func run() -> void:
	var t := OS.get_environment("CD_MEME_TAILLE").split("x")
	if t.size() == 2: taille = Vector2i(int(t[0]), int(t[1]))
	if not captures.is_empty():
		root.mode = Window.MODE_WINDOWED
		root.borderless = true
		DisplayServer.window_set_size(taille)
	root.size = taille
	if not dossier.is_empty(): await jeu()
	print("MEME-SEMAINE %d controles, %d echec" % [checks, failures.size()])
	quit(1 if failures.size() > 0 else 0)
