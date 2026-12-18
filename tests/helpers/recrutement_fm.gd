extends SceneTree
## Socle des essais des onglets « façon FM » du Recrutement : carrière Monde neuve, clics réels à la souris, mesures de
## lisibilité (texte d'au moins 11 px, rien hors de la fenêtre, aucune bulle, un seul aplat doré) et captures.
const Flow = preload("contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")

var app: Control
var controles := 0
var echecs := 0
var captures := OS.get_environment("CD_RECRUTEMENT_FM_CAPTURES")
var resolution := Vector2i(1920, 1080)

func _initialize() -> void:
	run.call_deferred()

func scenario() -> void: pass
func marque() -> String: return "RECRUTEMENT_FM"

func check(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs += 1
		printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

## La Base des joueurs demande sa lecture juste après l'affichage : attendre la réponse avant de cliquer.
func attendre_lecture() -> void:
	for tour in 60:
		await settle(4)
		if not app.waiting and app.model.get("baseJoueurs") is Dictionary: break
	await wait_engine()

func node(id: String) -> Control:
	return app.root_content.find_child(id, true, false) as Control if is_instance_valid(app.root_content) else null

func nodes(motif: String) -> Array:
	if not is_instance_valid(app.root_content): return []
	return app.root_content.find_children(motif, "Control", true, false).filter(func(c: Control): return c.is_visible_in_tree() and not c.is_queued_for_deletion())

func page() -> Control:
	return node("CarnetMarket")

func textes(racine: Control) -> String:
	if racine == null: return ""
	var morceaux: Array[String] = []
	for l: Node in racine.find_children("*", "", true, false):
		if (l is Label or l is Button or l is RichTextLabel) and (l as Control).is_visible_in_tree(): morceaux.append(str(l.text))
	if racine is Label or racine is Button: morceaux.append(str(racine.get("text")))
	return "\n".join(morceaux)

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
	var c := node(id)
	check(c != null and c.is_visible_in_tree(), "Contrôle visible · " + id)
	if c == null or not c.is_visible_in_tree(): return false
	await click(c.get_global_rect().get_center())
	await wait_engine()
	return true

func touche(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await settle()

func capture(nom: String) -> void:
	if captures.is_empty(): return
	await create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and Vector2i(img.get_size()) == resolution, "Capture à la taille demandée · " + str(resolution))
	if img != null:
		check(img.save_png(captures.path_join("%s-%dx%d.png" % [nom, resolution.x, resolution.y])) == OK, "Image enregistrée · " + nom)

## Aucune carte ni pastille de la liste ne recouvre une autre (un même maillot peut empiéter sur ses propres pièces) :
## le nom de chaque contrôle finit par « _<maillot> ».
func _maillot(nom: String) -> String:
	return nom.get_slice("_", 1) if nom.contains("_") else nom

func sans_chevauchement(motifs: Array, nom: String) -> void:
	var pieces: Array = []
	for motif: String in motifs:
		for c: Control in nodes(motif): pieces.append([c.get_global_rect(), str(c.name)])
	var gens: Array = []
	for i in pieces.size():
		for j in range(i + 1, pieces.size()):
			if _maillot(str(pieces[i][1])) == _maillot(str(pieces[j][1])): continue
			var commun: Rect2 = (pieces[i][0] as Rect2).intersection(pieces[j][0])
			if commun.get_area() > 4.0: gens.append("%s / %s" % [pieces[i][1], pieces[j][1]])
	check(not pieces.is_empty() and gens.is_empty(), "Aucun recouvrement entre les pièces · %s (%d pièces) %s" % [nom, pieces.size(), str(gens.slice(0, 6))])

## Lisibilité de la page affichée. `hors` : contrôles (défilants) dont on ne vérifie pas le bas.
func lisible(nom: String) -> void:
	var racine := page()
	check(racine != null, nom + " : page présente")
	if racine == null: return
	var petits := []
	var bulles := []
	var dehors := []
	var dores := []
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size))
	# La page vit dans une zone défilante de la coque : rien de visible sans défiler ne doit passer sous son bord.
	var ancetre := racine.get_parent()
	while ancetre != null:
		if ancetre is ScrollContainer: fenetre = fenetre.intersection((ancetre as Control).get_global_rect())
		ancetre = ancetre.get_parent()
	for c: Node in racine.find_children("*", "Control", true, false):
		var k := c as Control
		if not k.is_visible_in_tree() or k.is_queued_for_deletion(): continue
		# Une bulle ne s'ouvre que sur un contrôle qui reçoit la souris.
		if not k.tooltip_text.is_empty() and k.mouse_filter != Control.MOUSE_FILTER_IGNORE: bulles.append("%s « %s »" % [k.name, k.tooltip_text])
		var defile := false
		var parent := k.get_parent()
		while parent != null and parent != racine:
			if parent is ScrollContainer: defile = true
			parent = parent.get_parent()
		if k is Label or k is Button or k is LineEdit:
			var px := k.get_theme_font_size("font_size") * k.get_global_transform().get_scale().y
			if (k is LineEdit or not str(k.get("text")).is_empty()) and px < 10.99: petits.append("%s %.1f" % [k.get("text"), px])
		if not defile and (k is Label or k is Button) and not fenetre.grow(1).encloses(k.get_global_rect()):
			dehors.append("%s %s" % [k.get("text"), str(k.get_global_rect())])
		var boite := k.get_theme_stylebox("normal" if k is Button else "panel") if (k is Button or k is Panel) else null
		if boite is StyleBoxFlat and (boite as StyleBoxFlat).bg_color.a > .5:
			var fond := (boite as StyleBoxFlat).bg_color
			for or_: Color in [Charte.OR, Charte.OR_VIF]:
				if absf(fond.r - or_.r) < .01 and absf(fond.g - or_.g) < .01 and absf(fond.b - or_.b) < .01: dores.append(str(k.name))
	check(petits.is_empty(), "%s : aucun texte sous 11 px %s" % [nom, str(petits.slice(0, 6))])
	check(bulles.is_empty(), "%s : aucune bulle au survol %s" % [nom, str(bulles.slice(0, 6))])
	check(dehors.is_empty(), "%s : rien hors de la fenêtre %s" % [nom, str(dehors.slice(0, 6))])
	check(dores.is_empty(), "%s : aucun aplat doré dans la page %s" % [nom, str(dores.slice(0, 6))])

func run() -> void:
	var taille := OS.get_environment("CD_RECRUTEMENT_FM_TAILLE").split("x")
	if taille.size() == 2: resolution = Vector2i(int(taille[0]), int(taille[1]))
	root.size = resolution
	app = load("res://main.tscn").instantiate()
	if not captures.is_empty(): app.closing = true
	root.add_child(app)
	if not captures.is_empty():
		for signal_fenetre: Signal in [root.size_changed, root.focus_entered]:
			if signal_fenetre.is_connected(app._keep_filled_display): signal_fenetre.disconnect(app._keep_filled_display)
		await process_frame
		app.closing = false
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var limite := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < limite: await process_frame
	app.timer.stop()
	if not captures.is_empty():
		root.mode = Window.MODE_WINDOWED
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
		root.size = resolution
		DisplayServer.window_set_size(resolution)
		await settle(20)
	check(app._command("new_career", {"mode": "world-champ", "club": 7}), "Carrière Monde créée")
	await wait_engine()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach):
		app.coach.close()
		app.coach.disable()
	await scenario()
	print("%s %d contrôles, %d échec" % [marque(), controles, echecs])
	quit(1 if echecs > 0 else 0)
