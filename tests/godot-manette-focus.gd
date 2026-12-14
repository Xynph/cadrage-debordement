extends SceneTree
# Manette dans le vrai jeu (carrière Monde) : un parcours par écran principal avec de vrais événements joypad.
# Croix ou stick sans focus -> un élément logique prend le focus (sans bouger tout de suite), on atteint le menu de
# gauche, la page et « Continuer » ; souris et clavier ne font pas apparaître le cadre.
const Flow = preload("helpers/contextual_flow.gd")
const ECRANS := ["Bureau", "Réception", "Effectif", "Recrutement", "Préparation"]
var app: Control
var manette: Node
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")
	create_timer(330.0).timeout.connect(func():
		printerr("FAIL: délai de 330 s dépassé")
		quit(1))

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 5) -> void:
	for frame in frames: await process_frame

func joy(index: int) -> void:
	for appui in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = index
		e.pressed = appui
		Input.parse_input_event(e)
		await process_frame
	await settle(2)

func stick(axe: int, valeur: float) -> void:
	for v in [valeur, 0.0]:
		var e := InputEventJoypadMotion.new()
		e.axis = axe
		e.axis_value = v
		Input.parse_input_event(e)
		await process_frame
	await settle(2)

func focus() -> Control:
	return app.get_viewport().gui_get_focus_owner()

func nom(c: Control) -> String:
	return "-" if c == null else str(c.name)

## Atteignables depuis `depart` avec le voisinage du moteur (celui des appuis de croix).
func atteignables(depart: Control) -> Array[Control]:
	var vus: Array[Control] = [depart]
	var file: Array[Control] = [depart]
	while not file.is_empty() and vus.size() < 800:
		var c: Control = file.pop_front()
		for cote in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
			var v: Control = c.find_valid_focus_neighbor(cote)
			if v != null and not vus.has(v):
				vus.append(v)
				file.append(v)
	return vus

## CD_MANETTE_FOCUS_CAPTURES=<dossier> et CD_MANETTE_FOCUS_SIZE=LxH : une capture par écran, focus visible (rendu fenêtré).
func capturer(nom_fichier: String) -> void:
	var dossier := OS.get_environment("CD_MANETTE_FOCUS_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom_fichier + ".png"))

func run() -> void:
	var dim := OS.get_environment("CD_MANETTE_FOCUS_SIZE").split("x")
	var taille := Vector2i(int(dim[0]), int(dim[1])) if dim.size() == 2 else Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	root.size = taille
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	until = Time.get_ticks_msec() + 240000
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	# Captures : sans Gabi, pour que sa flèche et ses bulles ne se confondent pas avec le focus.
	if not OS.get_environment("CD_MANETTE_FOCUS_CAPTURES").is_empty() and is_instance_valid(app.coach): app.coach.disable()
	await settle(3)
	manette = root.get_node_or_null("ManetteFocus")
	check(manette != null, "l'écoute du focus manette est installée")
	if manette == null: quit(1); return
	for ecran in ECRANS:
		app._navigate(ecran)
		await settle(8)
		if is_instance_valid(app.coach): app.coach.close()
		await settle(2)
		app.get_viewport().gui_release_focus()
		await settle(2)
		var route: String = app.route
		# Souris et clavier : rien ne prend le focus, aucun cadre.
		var m := InputEventMouseMotion.new()
		m.position = Vector2(300, 300)
		Input.parse_input_event(m)
		await settle(2)
		var clavier := InputEventKey.new()
		clavier.keycode = KEY_DOWN
		clavier.physical_keycode = KEY_DOWN
		for appui in [true, false]:
			clavier.pressed = appui
			Input.parse_input_event(clavier.duplicate())
			await process_frame
		await settle(2)
		check(focus() == null, "%s : ni souris ni clavier ne donnent le focus (%s)" % [ecran, nom(focus())])
		check(not manette.actif and not manette.cadre.visible, "%s : pas de cadre à la souris ni au clavier" % ecran)
		# Premier appui de croix bas : un élément prend le focus, sans bouger plus loin.
		await joy(JOY_BUTTON_DPAD_DOWN)
		var premier := focus()
		check(premier != null and premier.is_visible_in_tree() and app.root_content.is_ancestor_of(premier), "%s : croix bas donne le focus (%s)" % [ecran, nom(premier)])
		check(app.route == route, "%s : l'appui ne change pas d'écran" % ecran)
		if premier == null: continue
		await settle(3)
		if is_instance_valid(app.coach): app.coach.close()
		await settle(3)
		await capturer("%s-%dx%d" % [ecran.to_lower().replace("é", "e"), taille.x, taille.y])
		check(manette.cadre.visible or manette._a_son_cadre(premier), "%s : le focus se voit (cadre ou contour de la charte)" % ecran)
		check(manette.cadre.visible == false or manette.cadre.size.x >= premier.size.x, "%s : le cadre entoure l'élément" % ecran)
		# Circuler : un appui dans l'une des directions déplace le focus.
		var bouge := false
		for touche in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP]:
			await joy(touche)
			if focus() != premier:
				bouge = true
				break
		check(bouge, "%s : la croix déplace le focus" % ecran)
		# Partout : menu de gauche, page, « Continuer ».
		var ensemble := atteignables(focus())
		var vers_menu := false
		var vers_page := false
		for c in ensemble:
			if str(c.name).begins_with("Nav_"): vers_menu = true
			if is_instance_valid(app.body_scroll) and app.body_scroll.is_ancestor_of(c): vers_page = true
		check(vers_menu, "%s : le menu de gauche est atteignable (%d éléments)" % [ecran, ensemble.size()])
		check(vers_page, "%s : la page est atteignable" % ecran)
		if is_instance_valid(app.primary_button) and app.primary_button.is_visible_in_tree():
			check(ensemble.has(app.primary_button), "%s : « Continuer » est atteignable" % ecran)
		print("MANETTE ", ecran, " premier=", nom(premier), " atteignables=", ensemble.size())
		# Un contrôle sans cadre propre (pastille de catégorie du courrier) reçoit le cadre de la manette.
		if ecran == "Réception":
			var pastille := app.root_content.find_child("InboxCategoryPill", true, false) as Control
			check(pastille != null and pastille.focus_mode == Control.FOCUS_ALL, "Réception : les pastilles prennent le focus à la manette")
			if pastille != null:
				pastille.grab_focus()
				await settle(3)
				check(manette.cadre.visible and manette.cadre.size.x > pastille.size.x, "Réception : cadre de manette autour de la pastille")
				await capturer("reception-pastille-%dx%d" % [taille.x, taille.y])
		# Le premier geste de souris efface le cadre ; la croix le rend aussitôt.
		Input.parse_input_event(m)
		await settle(2)
		check(not manette.actif and not manette.cadre.visible, "%s : la souris efface le cadre" % ecran)
	# Stick gauche : même effet que la croix.
	app._navigate("Bureau")
	await settle(8)
	app.get_viewport().gui_release_focus()
	await settle(2)
	await stick(JOY_AXIS_LEFT_Y, 1.0)
	check(focus() != null, "le stick gauche donne le focus (%s)" % nom(focus()))
	# Après un changement d'écran (focus perdu), la croix redonne le focus près d'où l'on était.
	app._navigate("Effectif")
	await settle(8)
	app.get_viewport().gui_release_focus()
	await joy(JOY_BUTTON_DPAD_UP)
	check(focus() != null, "la croix redonne le focus après un changement d'écran (%s)" % nom(focus()))
	print("MANETTE : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
