extends SceneTree
## Multiplex B (match_multiplex_b.gd) dans le vrai jeu, avec de vrais clics (événements souris poussés dans la fenêtre) :
## ouverture par le titre « Multiplex » de l'écran 2D et par le menu « Plus », trois tailles sans défilement ni coupe,
## petite fenêtre d'un club par-dessus, « Retour au terrain » et Échap. godot-multiplex-b.cjs prépare la carrière Monde.
var app: Control
var checks := 0
var failures: Array[String] = []
var dossier := OS.get_environment("CD_MULTIPLEX_B_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("ECHEC : ", message)

func settle(frames: int = 8) -> void:
	for i in frames: await process_frame

func wait_command(limit_ms: int = 60000) -> void:
	var deadline := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle(3)

func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	await wait_command()

func surface() -> Control:
	return app.contextual_director.view if app.contextual_director.active() and app.contextual_director.kind == "live" else null

func reprendre_arret() -> void:
	var view := surface()
	if not is_instance_valid(view) or view.regie == null: return
	var regie: Node = view.regie
	if regie.arret.is_empty() or app.waiting or not bool(app.model.live.get("paused", false)): return
	var reprendre: Button = regie.between.find_child("MatchBetweenStopResume", true, false) if is_instance_valid(regie.between) else null
	if reprendre == null or not reprendre.is_visible_in_tree() or reprendre.disabled: return
	reprendre.pressed.emit()
	await wait_command()

func until_en_jouant(condition: Callable, limit_ms: int) -> bool:
	var deadline := Time.get_ticks_msec() + limit_ms
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await reprendre_arret()
		await process_frame
	return condition.call()

func capture(nom: String) -> void:
	if dossier.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

## Vrai clic gauche au centre d'un contrôle : survol, appui, relâche poussés dans la fenêtre.
func cliquer(c: Control) -> void:
	var pos := c.get_global_rect().get_center()
	var bouge := InputEventMouseMotion.new()
	bouge.position = pos
	bouge.global_position = pos
	root.push_input(bouge)
	await settle(2)
	for presse: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = presse
		e.position = pos
		e.global_position = pos
		root.push_input(e)
		await settle(2)
	await settle(6)

func touche(code: Key) -> void:
	for presse: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = presse
		Input.parse_input_event(e)
		await settle(4)
	await settle(6)

## Contrôles hors de l'écran, textes coupés sans points de suspension, ascenseurs.
func debordements(ecran: Control) -> Array[String]:
	var trouves: Array[String] = []
	var cadre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1.0)
	for n: Node in ecran.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 1.0: continue
		if c is ScrollContainer: trouves.append("%s : défilement" % c.name)
		if not cadre.encloses(c.get_global_rect()): trouves.append("%s hors écran %s" % [c.name, str(c.get_global_rect())])
		if c is Label and (c as Label).text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF:
			var l := c as Label
			var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			if largeur > l.size.x + 2.0: trouves.append("%s coupé (« %s »)" % [l.name, l.text])
	# Rien ne dépasse de son panneau (courses, Ça tombe).
	for nom: String in ["MatchMultiplexBCourses", "MatchMultiplexBCaTombe"]:
		var bloc := ecran.find_child(nom, true, false) as Control
		if bloc == null: continue
		for n: Node in bloc.find_children("*", "Control", true, false):
			var c := n as Control
			if c.is_visible_in_tree() and c.size.y >= 1.0 and c.get_global_rect().end.y > bloc.get_global_rect().end.y + 1.0: trouves.append("%s dépasse de %s" % [c.name, nom])
	return trouves

func vue_2d(view: Control) -> bool:
	return view.regie != null and view.regie.etat == view.regie.INTER and view.regie.between.is_visible_in_tree() and view.regie.between.journee_vue is Dictionary

func multiplex(view: Control) -> Control:
	var b: Node = view.find_child("MatchMultiplexB", false, false)
	return b as Control if b != null and not b.is_queued_for_deletion() and (b as Control).visible else null

func run() -> void:
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = root.size
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await command("import", {"text": FileAccess.get_file_as_string(dossier.path_join("monde.json"))})
	await command("begin_match")
	var limite := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < limite and (surface() == null or surface().regie == null):
		var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		if scene is Dictionary and not app.waiting: await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})
		await settle(2)
	var view := surface()
	check(view != null and view.regie != null, "Le direct en temps forts s'ouvre")
	if view == null or view.regie == null:
		finir()
		return
	if app.model.live.get("paused", false): await command("pause", {"paused": false})
	# Assez de match pour que les autres terrains aient marqué (essais, points, bonus).
	var minute_voulue := int(OS.get_environment("CD_MULTIPLEX_B_MINUTE")) if OS.get_environment("CD_MULTIPLEX_B_MINUTE").is_valid_int() else 30
	await until_en_jouant(func(): return int(app.model.live.get("minute", 0)) >= minute_voulue, 600000)
	check(await until_en_jouant(func(): return vue_2d(view) and view.regie.arret.is_empty(), 240000), "Écran 2D du direct avec la journée en direct")
	if app.model.live.get("finished", false) == false and not app.model.live.get("paused", false): await command("pause", {"paused": true})
	await settle(20)
	var between: Control = view.regie.between
	var j: Dictionary = between.journee_vue
	check((j.get("faits", []) as Array).size() > 0, "le fil daté de la journée a des faits (%d)" % (j.get("faits", []) as Array).size())
	check(int(j.get("numero", 0)) >= 1, "numéro de journée (%s)" % str(j.get("numero")))
	print("MULTIPLEX_B journee J%d derniere=%s, %d matchs, %d faits, classement %d" % [int(j.get("numero", 0)), str(j.get("derniere")), (j.get("matchs", []) as Array).size(), (j.get("faits", []) as Array).size(), (j.get("classement", []) as Array).size()])
	# 1. Vrai clic sur le titre « Multiplex » de l'écran 2D.
	# Le multiplex est derrière le deuxième point, à côté du terrain (disposition F, 29/12).
	await cliquer(between.find_child("MatchBetweenTabDot1", true, false) as Control)
	var titre := between.find_child("MatchBetweenMultiplexTitle", true, false) as Control
	check(titre != null and titre.is_visible_in_tree(), "titre « Multiplex » cliquable à l'écran")
	if titre != null and titre.is_visible_in_tree(): await cliquer(titre)
	check(multiplex(view) != null, "clic sur « Multiplex » : le multiplex B s'ouvre")
	if multiplex(view) == null: between.ouvrir_multiplex()
	await settle(10)
	for t: String in ["2560x1440", "1920x1080", "1280x720"]:
		var taille := Vector2i(t.get_slice("x", 0).to_int(), t.get_slice("x", 1).to_int())
		root.size = taille
		root.content_scale_size = taille
		await settle(40)
		var b := multiplex(view)
		check(b != null, "%s : multiplex B toujours ouvert" % t)
		if b == null: continue
		var trop := debordements(b)
		check(trop.is_empty(), "%s : ni défilement ni coupe : %s" % [t, str(trop.slice(0, 6))])
		var courses := b.find_children("MatchMultiplexBCourse*", "PanelContainer", true, false)
		var lignes := b.find_children("MatchMultiplexBLigne_*", "PanelContainer", true, false)
		var faits := b.find_children("MatchMultiplexBFait*", "PanelContainer", true, false)
		check(courses.size() >= 2, "%s : courses par enjeu (%d)" % [t, courses.size()])
		check(lignes.any(func(n: Node): return n.get_meta("club_id", -1) == int(app.model.club.id)), "%s : notre club dans une course" % t)
		check(faits.size() >= 1, "%s : « Ça tombe » rempli (%d)" % [t, faits.size()])
		check(b.find_children("MatchMultiplexBLimite", "Control", true, false).size() >= 2, "%s : limites de zone tracées" % t)
		var retour := b.find_child("MatchMultiplexBRetour", true, false) as Control
		check(retour != null and retour.is_visible_in_tree(), "%s : « Retour au terrain » à l'écran" % t)
		var titres: Array = b.find_children("MatchMultiplexBCourseTitre", "Label", true, false).map(func(n: Node): return (n as Label).text)
		print("MULTIPLEX_B %s : %d courses %s, %d lignes, %d faits" % [t, courses.size(), str(titres), lignes.size(), faits.size()])
		await capture("multiplex-b-%s" % t)
	# 2. Une ligne : la petite fenêtre du club par-dessus ; Échap la ferme, le multiplex reste.
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = root.size
	await settle(40)
	var b2 := multiplex(view)
	var ligne: Control = null
	if b2 != null:
		for n: Node in b2.find_children("MatchMultiplexBLigne_*", "PanelContainer", true, false):
			if (n as Control).is_visible_in_tree() and (n as Control).has_meta("club_id"):
				ligne = n
				break
	check(ligne != null, "une ligne de club cliquable")
	if ligne != null:
		await cliquer(ligne)
		await wait_command()
		await settle(10)
		check(view.fenetre_ouverte(), "clic sur une ligne : la petite fenêtre du club")
		await capture("multiplex-b-fenetre-club-1920x1080")
		await touche(KEY_ESCAPE)
		check(not view.fenetre_ouverte(), "Échap ferme la fenêtre du club")
		check(multiplex(view) != null, "le multiplex reste ouvert sous la fenêtre fermée")
	# 3. « Retour au terrain » (vrai clic) : retour à l'écran 2D du match.
	var retour2: Control = multiplex(view).find_child("MatchMultiplexBRetour", true, false) if multiplex(view) != null else null
	check(retour2 != null, "« Retour au terrain » présent")
	if retour2 != null: await cliquer(retour2)
	await settle(10)
	check(multiplex(view) == null and surface() == view and between.is_visible_in_tree(), "« Retour au terrain » : retour au match")
	# 4. Menu « Plus » → « Autres matchs et classement en direct », puis Échap.
	var plus := view.find_child("MatchBetweenMore", true, false) as MenuButton
	check(plus != null, "menu « Plus »")
	if plus != null:
		await cliquer(plus)
		var menu := plus.get_popup()
		check(menu.visible and not menu.is_item_disabled(3), "« Autres matchs et classement en direct » proposé")
		menu.id_pressed.emit(3)
		menu.hide()
		await settle(12)
		check(multiplex(view) != null, "menu « Plus » : le multiplex B s'ouvre")
		await touche(KEY_ESCAPE)
		check(multiplex(view) == null and surface() == view, "Échap : retour au match")
	# 5. Le match reprend : le multiplex suit le direct puis se ferme seul au prochain temps fort 3D.
	between.ouvrir_multiplex()
	await settle(6)
	await command("pause", {"paused": false})
	var suivi := await until_en_jouant(func(): return multiplex(view) == null or int((between.journee_vue as Dictionary).get("minute", 0)) > int(j.get("minute", 0)), 240000)
	check(suivi, "le multiplex suit le match qui reprend")
	finir()

func finir() -> void:
	print("MULTIPLEX_B %d controles, %d echec" % [checks, failures.size()])
	for f in failures: print("  - ", f)
	if is_instance_valid(app):
		app.closing = true
		app.bridge.stop()
	for i in 10: await process_frame
	quit(0 if failures.is_empty() else 1)
