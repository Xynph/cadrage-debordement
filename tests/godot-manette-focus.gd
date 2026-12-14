extends SceneTree
# Manette dans le vrai jeu (carrière Monde) : un parcours par écran principal avec de vrais événements joypad.
# Croix ou stick sans focus -> un élément logique prend le focus (sans bouger tout de suite), on atteint le menu de
# gauche, la page et « Continuer » ; souris et clavier ne font pas apparaître le cadre.
const Flow = preload("helpers/contextual_flow.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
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

func attendre(secondes: float) -> void:
	await create_timer(secondes).timeout

## Éléments focalisables visibles dont le centre est à l'écran (zones défilantes : seulement la partie vue).
func a_l_ecran() -> Array[Control]:
	var liste: Array[Control] = []
	for c in app.root_content.find_children("*", "Control", true, false):
		var ctl := c as Control
		if ctl.focus_mode != Control.FOCUS_ALL or not ctl.is_visible_in_tree() or ctl.size.x < 4.0 or ctl.size.y < 4.0: continue
		var r: Rect2 = ctl.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, ctl.size)
		if not root.get_visible_rect().has_point(r.get_center()): continue
		var clippe := false
		var parent := ctl.get_parent()
		while parent != null:
			if parent is ScrollContainer:
				var rp: Rect2 = (parent as Control).get_global_transform_with_canvas() * Rect2(Vector2.ZERO, (parent as Control).size)
				if not rp.has_point(r.get_center()): clippe = true
			parent = parent.get_parent()
		if not clippe and r.size.x < root.size.x * .9: liste.append(ctl)
	return liste

## Atteignables depuis `depart` avec le voisinage des appuis de croix (celui du jeu, ou celui du moteur à défaut).
func atteignables(depart: Control) -> Array[Control]:
	var vus: Array[Control] = [depart]
	var file: Array[Control] = [depart]
	while not file.is_empty() and vus.size() < 1500:
		var c: Control = file.pop_front()
		for cote in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
			var v: Control = c.find_valid_focus_neighbor(cote)
			if manette.has_method("voisin"): v = manette.voisin(c, [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT][[SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM, SIDE_LEFT].find(cote)])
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
		# Premier appui de croix bas : l'élément logique prend le focus, sans bouger plus loin.
		var attendu: Control = manette._choisir()
		await joy(JOY_BUTTON_DPAD_DOWN)
		var premier := focus()
		check(premier == attendu, "%s : le premier appui donne le focus à l'élément logique, sans le déplacer (%s au lieu de %s)" % [ecran, nom(premier), nom(attendu)])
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
		# Partout : menu de gauche, page, « Continuer », et chaque élément visible de l'écran.
		await attendre(.6)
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
		var absents: Array[String] = []
		for c in a_l_ecran():
			if not ensemble.has(c): absents.append(nom(c))
		check(absents.is_empty(), "%s : tout ce qui se voit est atteignable, %d absent(s) : %s" % [ecran, absents.size(), str(absents.slice(0, 8))])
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
	# Réception : l'écran se reconstruit (A sur une pastille, « Tout marquer lu ») ; les pastilles gardent le focus possible.
	app._navigate("Réception")
	await settle(8)
	app.get_viewport().gui_release_focus()
	await joy(JOY_BUTTON_DPAD_DOWN)
	var pastille := app.root_content.find_child("InboxCategoryPill", true, false) as Control
	pastille.grab_focus()
	await joy(JOY_BUTTON_A)
	app._navigate("Réception")
	await settle(8)
	await attendre(.7)
	var sans_focus: Array[String] = []
	for p in app.root_content.find_children("InboxCategoryPill", "Button", true, false):
		if (p as Control).is_visible_in_tree() and (p as Control).focus_mode != Control.FOCUS_ALL: sans_focus.append(nom(p))
	check(sans_focus.is_empty(), "Réception reconstruite : toutes les pastilles prennent le focus (%d sans)" % sans_focus.size())
	# Calendrier : la liste défile avec le focus, la fin de la saison s'atteint sans repasser par le menu.
	app._navigate("Calendrier")
	await settle(8)
	if is_instance_valid(app.coach): app.coach.close()
	app.get_viewport().gui_release_focus()
	await joy(JOY_BUTTON_DPAD_DOWN)
	var visites: Array[Control] = []
	var menu_atteint := false
	var sc_max := 0.0
	for _i in 160:
		await joy(JOY_BUTTON_DPAD_DOWN)
		var f := focus()
		if f != null:
			if not visites.has(f): visites.append(f)
			if str(f.name).begins_with("Nav_"): menu_atteint = true
		for sc in app.root_content.find_children("*", "ScrollContainer", true, false):
			var cont := sc as ScrollContainer
			sc_max = maxf(sc_max, float(cont.scroll_vertical))
	var plus_bas := 0.0
	for c in visites:
		plus_bas = maxf(plus_bas, (c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)).get_center().y)
	print("MANETTE Calendrier visités=", visites.size(), " menu_atteint=", menu_atteint, " défilement max=", sc_max, " plus bas=", plus_bas)
	check(not menu_atteint, "Calendrier : « bas » ne saute pas au menu de gauche")
	# Toute la saison s'atteint : aussi les éléments plus bas que l'écran, dans la liste qui défile.
	app._navigate("Calendrier")
	await settle(8)
	if is_instance_valid(app.coach): app.coach.close()
	app.get_viewport().gui_release_focus()
	await joy(JOY_BUTTON_DPAD_DOWN)
	await attendre(.7)
	var contenu: Node = app.root_content.find_child("CareerContent", true, false)
	var tout: Array[Control] = []
	for c in contenu.find_children("*", "Control", true, false):
		var ctl := c as Control
		if ctl.focus_mode == Control.FOCUS_ALL and ctl.is_visible_in_tree() and ctl.size.x >= 4.0 and ctl.size.y >= 4.0 and ctl.size.x < root.size.x * .9: tout.append(ctl)
	var ens_cal := atteignables(focus())
	var hors: Array[String] = []
	for c in tout:
		if not ens_cal.has(c): hors.append(nom(c))
	check(hors.is_empty(), "Calendrier : tout est atteignable, y compris sous l'écran (%d sur %d hors d'atteinte : %s)" % [hors.size(), tout.size(), str(hors.slice(0, 6))])
	check(sc_max > 0.0, "Calendrier : la liste défile avec le focus (%d)" % int(sc_max))
	# Fenêtre à voile (légende du Calendrier) : le focus reste dans la fenêtre, le voile ne se visite pas.
	var aide := app.root_content.find_child("CalendarHelp", true, false) as Button
	check(aide != null, "Calendrier : bouton de la légende")
	if aide != null:
		app._navigate("Calendrier")
		await settle(8)
		aide = app.root_content.find_child("CalendarHelp", true, false) as Button
		aide.pressed.emit()
		await settle(6)
		var calque := PetiteFenetre.ouverte(self)
		check(calque != null, "la légende est ouverte")
		app.get_viewport().gui_release_focus()
		await joy(JOY_BUTTON_DPAD_DOWN)
		await attendre(.5)
		var dedans := true
		for touche in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]:
			await joy(touche)
			var f := focus()
			if f == null or calque == null or not (calque.is_ancestor_of(f)): dedans = false
		check(dedans, "légende ouverte : le focus reste dans la fenêtre (%s)" % nom(focus()))
		var voile := calque.find_child("CalendarHelpWindowVoile", true, false) as Control if calque != null else null
		check(voile != null and voile.focus_mode == Control.FOCUS_NONE, "légende ouverte : le voile ne prend pas le focus")
		await joy(JOY_BUTTON_B)
		await settle(6)
		check(PetiteFenetre.ouverte(self) == null, "légende : B la ferme")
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
