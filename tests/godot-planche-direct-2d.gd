extends SceneTree
const Colonne = preload("helpers/direct_colonne.gd")
## Planche « écran 2D du direct » (choix visuel ouvert, demande de Léo du 21/11/2026) : la variante
## CD_VARIANTE_VISUELLE (D1 « Plateau net », D2 « Portraits et escalier », D3 « Bord de terrain ») capturée en jeu,
## entre deux temps forts, aux tailles de CD_PLANCHE_TAILLES (2560 × 1440, référence de Léo, puis 1920 × 1080) ; contrôle que rien ne déborde et
## qu'un club du classement ouvre sa petite fenêtre. godot-planche-direct-2d.cjs prépare la carrière Monde.
var app: Control
var checks := 0
var failures: Array[String] = []
var dossier := OS.get_environment("CD_PLANCHE_DIRECT_2D")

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

func until(condition: Callable, limit_ms: int) -> bool:
	var deadline := Time.get_ticks_msec() + limit_ms
	while not condition.call() and Time.get_ticks_msec() < deadline: await process_frame
	return condition.call()

## Arrêt de jeu (carton, blessure…) : le moteur a arrêté le match et l'écran d'arrêt attend le joueur (depuis #1315, la
## graine 3 prend un carton dès la 5e minute). Le test fait comme lui : « Valider le choix » s'il y en a un, puis
## « Reprendre le match » (même aide que godot-match-direct-da). Rien tant que la pause d'arrêt n'est pas reçue.
func reprendre_arret() -> void:
	# Causerie de la mi-temps : passée comme celle d'avant-match (match joué au-delà de la pause, CD_PLANCHE_MINUTE).
	var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	if scene is Dictionary and not app.waiting: await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})
	var view := surface()
	if not is_instance_valid(view) or view.regie == null: return
	var regie: Node = view.regie
	if scene is Dictionary and not app.waiting and bool(app.model.live.get("paused", false)): await command("pause", {"paused": false})
	if regie.arret.is_empty() or app.waiting or not bool(app.model.live.get("paused", false)): return
	var reprendre: Button = regie.between.find_child("MatchBetweenStopResume", true, false) if is_instance_valid(regie.between) else null
	if reprendre == null or not reprendre.is_visible_in_tree() or reprendre.disabled: return
	reprendre.pressed.emit()
	await wait_command()

## Comme `until`, le match continuant de se jouer : un arrêt de jeu est repris comme le ferait le joueur.
func until_en_jouant(condition: Callable, limit_ms: int) -> bool:
	var deadline := Time.get_ticks_msec() + limit_ms
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await reprendre_arret()
		await process_frame
	return condition.call()

func capture(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

## Textes coupés ou contrôles hors de leur panneau / de l'écran dans l'écran 2D.
func debordements(between: Control) -> Array[String]:
	var trouves: Array[String] = []
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1.0)
	for n: Node in between.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 1.0: continue
		if c.get_parent() is ScrollContainer or c.find_parent("MatchBetweenMultiplexScroll") != null or c.find_parent("MatchBetweenFiguresScroll") != null: continue
		if not ecran.encloses(c.get_global_rect()): trouves.append("%s hors écran %s" % [c.name, str(c.get_global_rect())])
		if c is Label and (c as Label).clip_text == false and (c as Label).text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF:
			var l := c as Label
			var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			if largeur > l.size.x + 2.0: trouves.append("%s coupé (« %s »)" % [l.name, l.text])
	return trouves

func vue_2d(view: Control) -> bool:
	return is_instance_valid(view) and view.regie != null and view.regie.etat == view.regie.INTER and view.regie.between.is_visible_in_tree() and view.regie.between._journee_montree() and not view.regie.between.panneaux_direct.is_empty() and view.regie.between.panneaux_direct[0].is_visible_in_tree()

func run() -> void:
	# CD_PLANCHE_JEU=1280x720 : le match se joue en petite fenêtre (rendu logiciel lent) avant les captures.
	var jeu := OS.get_environment("CD_PLANCHE_JEU")
	root.size = Vector2i(jeu.get_slice("x", 0).to_int(), jeu.get_slice("x", 1).to_int()) if not jeu.is_empty() else Vector2i(2560, 1440)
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
	# En jeu, entre deux temps forts (écran 2D), une fois la journée en direct calculée (après quelques minutes).
	var minute_voulue := int(OS.get_environment("CD_PLANCHE_MINUTE")) if OS.get_environment("CD_PLANCHE_MINUTE").is_valid_int() else 12
	await until_en_jouant(func(): return int(app.model.live.get("minute", 0)) >= minute_voulue, 600000 if minute_voulue < 40 else 1500000)
	check(await until_en_jouant(func(): return vue_2d(surface()) and surface().regie.arret.is_empty(), 240000), "Écran 2D du direct avec classement et multiplex")
	view = surface()
	if view == null:
		await finir()
		return
	# Au moins un fait de match affiché avant de figer (en ligne, rendu lent, la 12e minute peut n'en avoir aucun encore).
	if jeu.is_empty(): await until_en_jouant(func(): return view.regie.between.find_children("MatchBetweenEvent*", "PanelContainer", true, false).any(func(n: Node): return (n as Control).is_visible_in_tree() and str(n.name).substr(17).is_valid_int()) or view.regie.between.find_children("MatchBetweenHighlight*", "PanelContainer", true, false).any(func(n: Node): return (n as Control).is_visible_in_tree()), 400000)
	if view == null or view.regie == null:
		check(false, "Le direct est encore ouvert (%s, minute %s)" % [str(app.contextual_director.get("kind")), str(app.model.live.get("minute")) if app.model.get("live") is Dictionary else "match clos"])
		await finir()
		return
	if app.model.live.get("finished", false) == false and not app.model.live.get("paused", false): await command("pause", {"paused": true})
	await settle(30)
	var between: Control = view.regie.between
	var tailles: Array[Vector2i] = []
	# 1280 × 720 aussi (consigne de Léo du 07/12/2026) : bandeau, classement, multiplex et Mon XV entiers en petite fenêtre,
	# atteinte depuis 1920, depuis 2560 et en revenant de 1920 (la page doit tenir comme à un 1280 « froid »).
	for t: String in (OS.get_environment("CD_PLANCHE_TAILLES") if not OS.get_environment("CD_PLANCHE_TAILLES").is_empty() else "2560x1440,1920x1080,1280x720,2560x1440,1280x720,1920x1080,1280x720").split(","):
		tailles.append(Vector2i(t.get_slice("x", 0).to_int(), t.get_slice("x", 1).to_int()))
	for taille: Vector2i in tailles:
		root.size = taille
		root.content_scale_size = taille
		await settle(40)
		check(vue_2d(view), "%s : classement et multiplex à l'écran" % str(taille))
		check(Colonne.page_defauts(between).is_empty(), "%s : la page tient, Mon XV entier (%s)" % [str(taille), str(Colonne.page_defauts(between))])
		check(debordements(between).is_empty(), "%s : rien ne déborde : %s" % [str(taille), str(debordements(between).slice(0, 6))])
		var colonne := Colonne.defauts(between, taille)
		check(colonne.is_empty(), "%s : colonne de droite entière (%s)" % [str(taille), str(colonne.slice(0, 6))])
		# Le banc reste rempli après chaque changement de taille (l'écran reconstruit le recrée vide).
		check(between.banc.get_children().any(func(n: Node): return str(n.name).begins_with("MatchBetweenBench")), "%s : banc rempli" % str(taille))
		# Le terrain 2D dessiné tient dans sa tuile (jamais coupé à droite ni en bas).
		var scene_2d := between.find_child("MatchBetweenScene", true, false) as Control
		var pitch_2d := between.find_child("MatchBetweenPitch", true, false) as Control
		check(scene_2d != null and pitch_2d != null and scene_2d.get_global_rect().grow(1.0).encloses(pitch_2d.get_global_rect()),
			"%s : terrain 2D entier dans sa tuile (%s dans %s)" % [str(taille), str(pitch_2d.get_global_rect()) if pitch_2d != null else "?", str(scene_2d.get_global_rect()) if scene_2d != null else "?"])
		var lignes: int = between.classement_lignes.get_children().filter(func(n: Node): return str(n.name).begins_with("MatchBetweenLiveRow")).size()
		var attendu: int = (between.journee_vue.get("classement", []) as Array).size() if between.journee_vue is Dictionary else -1
		check(lignes == attendu and lignes >= 8, "%s : classement complet (%d lignes sur %d)" % [str(taille), lignes, attendu])
		var bas_tableau: float = between.classement_lignes.get_global_rect().end.y
		var bas_panneau: float = between.panneaux_direct[0].get_global_rect().end.y
		check(bas_tableau <= bas_panneau + 1.0, "%s : classement entier dans son panneau" % str(taille))
		check(not between.defile_xv.get_v_scroll_bar().visible, "%s : Mon XV sans ascenseur" % str(taille))
		# Multiplex et domination : chacun derrière son point, entier une fois montré ; puis retour au classement.
		for onglet: Array in [[1, between.panneaux_direct[1]], [2, between.domination]]:
			(between.find_child("MatchBetweenTabDot%d" % onglet[0], true, false) as Button).pressed.emit()
			await settle(6)
			var panneau := onglet[1] as Control
			check(panneau.is_visible_in_tree() and root.get_visible_rect().grow(1.0).encloses(panneau.get_global_rect()) and not between.panneaux_direct[0].is_visible_in_tree(), "%s : onglet %d montré seul, dans l'écran" % [str(taille), onglet[0]])
			if onglet[0] == 1: check(not between.multiplex_deborde(), "%s : multiplex entier" % str(taille))
			else: check(panneau.size.y >= 40.0, "%s : courbe de domination lisible (%.0f px)" % [str(taille), panneau.size.y])
			await capture("onglet-%d-%dx%d" % [onglet[0], taille.x, taille.y])
		(between.find_child("MatchBetweenTabDot0", true, false) as Button).pressed.emit()
		await settle(6)
		check(between.panneaux_direct[0].is_visible_in_tree(), "%s : retour au classement" % str(taille))
		# Commandes du haut (« Reprendre ») : la place gardée à la puce de touche suit sa largeur, le libellé reste entier.
		for bouton: Button in [view.play, view.indice_menu]:
			if not bouton.is_visible_in_tree(): continue
			var puce := bouton.get_node("Touche") as Control
			var style := bouton.get_theme_stylebox("normal")
			var gauche: bool = bouton.get_meta("puce_a_gauche", false)
			var reserve := style.get_margin(SIDE_LEFT if gauche else SIDE_RIGHT) - style.get_margin(SIDE_RIGHT if gauche else SIDE_LEFT)
			var texte_large := bouton.get_theme_font("font").get_string_size(bouton.text, HORIZONTAL_ALIGNMENT_LEFT, -1, bouton.get_theme_font_size("font_size")).x
			var libre := bouton.size.x - style.get_margin(SIDE_LEFT) - style.get_margin(SIDE_RIGHT)
			check(reserve >= puce.size.x and libre >= texte_large - 1.0 and bouton.get_global_rect().encloses(puce.get_global_rect()),
				"%s : « %s » entier à côté de sa touche (place %.0f pour une puce de %.0f, libellé %.0f dans %.0f, bouton %.0f)" % [str(taille), bouton.text, reserve, puce.size.x, texte_large, libre, bouton.size.x])
		var defile_chiffres := between.find_child("MatchBetweenFiguresScroll", true, false) as ScrollContainer
		check(defile_chiffres != null and not defile_chiffres.get_v_scroll_bar().visible, "%s : chiffres clés sans ascenseur" % str(taille))
		print("PLANCHE_DIRECT_2D %s : classement %d lignes, multiplex %d matchs" % [str(taille), lignes, between.multiplex_cartes.get_child_count()])
		await capture("direct-2d-%dx%d" % [taille.x, taille.y])
		# Les deux XV lisibles à toutes les tailles : ni nom, ni note, ni numéro l'un sur l'autre.
		var compos := Colonne.compos_defauts(between)
		check(compos.is_empty(), "%s : petits terrains sans recouvrement (%s)" % [str(taille), str(compos.slice(0, 4))])
		# Gabi au plus bavard, posé sur l'écran déjà à cette taille : la page tient à chaque image une fois la place rendue.
		Colonne.conseils_longs(between)
		await settle(12)
		check(Colonne.bulles(between) >= 1, "%s : conseils de Gabi à l'écran" % str(taille))
		for image in 20:
			var trop := Colonne.page_defauts(between)
			if not trop.is_empty():
				check(false, "%s : conseils longs, image %d : %s" % [str(taille), image, str(trop)])
				break
			await process_frame
		check(debordements(between).is_empty(), "%s : conseils longs, rien ne déborde : %s" % [str(taille), str(debordements(between).slice(0, 4))])
		await capture("direct-2d-conseils-%dx%d" % [taille.x, taille.y])
	if minute_voulue >= 40:
		await finir()
		return
	# Plein écran obligatoire : chaque type d'élément ouvre sa petite fenêtre par-dessus le match ; Échap la ferme et
	# l'on reste dans le direct (2560 × 1440, référence de Léo).
	root.size = Vector2i(2560, 1440)
	root.content_scale_size = root.size
	await settle(40)
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	var premier := func(racine: Node, motif: String, classe: String = "Control") -> Control:
		for n: Node in racine.find_children(motif, classe, true, false):
			if (n as Control).is_visible_in_tree(): return n
		return null
	# Le nom d'un joueur de Mon XV : en match, un clic ouvre sa carte joueur, sans petite fenêtre (règle de Léo du 25/11,
	# #1297) ; capture dédiée demandée par Léo.
	var Carte = load("res://ui/carte_joueur_survol.gd")
	var nom_joueur: Button = premier.call(between.xv, "MatchBetweenPlayerName_*", "Button")
	check(nom_joueur != null, "nom d'un joueur : présent à l'écran")
	if nom_joueur != null:
		nom_joueur.gui_input.emit(clic)
		await settle(12)
		check(Carte.actuelle(app) != null and not view.fenetre_ouverte(), "nom d'un joueur : sa carte joueur, sans petite fenêtre")
		await capture("direct-2d-carte-joueur-nom-2560")
		Carte.cacher(app)
		await settle(4)
	var carte: Button = premier.call(between.xv, "MatchBetweenPlayer1", "Button")
	# Carte de Mon XV : la fenêtre du joueur en match (idée 32 : mini-fiche, poste, rôle, consignes).
	await essayer("carte d'un joueur", "MatchMenuJoueur", "direct-2d-fenetre-joueur-carte-2560", func(): carte.pressed.emit(), carte != null, view)
	var banc: Button = premier.call(between.banc, "MatchBetweenBench16", "Button")
	await essayer("remplaçant du banc", "MatchFenetreJoueur", "", func(): banc.pressed.emit(), banc != null, view)
	var ligne: Control = premier.call(between.classement_lignes, "MatchBetweenLiveRow*", "PanelContainer")
	await essayer("ligne du classement", "MatchFenetreClub", "direct-2d-fenetre-club-2560", func(): ligne.gui_input.emit(clic), ligne != null, view)
	(between.find_child("MatchBetweenTabDot1", true, false) as Button).pressed.emit()
	await settle(6)
	var rencontre: Control = premier.call(between.multiplex_cartes, "MatchBetweenMultiplexMatch*", "PanelContainer")
	await essayer("carte du multiplex", "MatchFenetreMatch", "direct-2d-fenetre-match-2560", func(): rencontre.gui_input.emit(clic), rencontre != null, view)
	var stat: Button = premier.call(between, "MatchBetweenMirrorBar_possession", "Button")
	await essayer("ligne de chiffre", "MatchFenetreStat", "direct-2d-fenetre-stat-2560", func(): stat.pressed.emit(), stat != null, view)
	var fait: Control = premier.call(between, "MatchBetweenEvent*", "PanelContainer")
	if fait == null: fait = premier.call(between, "MatchBetweenHighlight*", "PanelContainer")
	await essayer("événement du match", "MatchFenetreFait", "direct-2d-fenetre-fait-2560", func(): fait.gui_input.emit(clic), fait != null, view)
	# Le bandeau du score est commun au temps fort 3D : une capture en plein temps fort (match relancé).
	if OS.get_environment("CD_PLANCHE_TEMPS_FORT") == "1":
		# La 3D est coupée dans le jeu (native/godot/match_3d.gd) : réactivée pour cette seule capture.
		OS.set_environment("CD_MATCH_3D", "1")
		view.regie.choisir_niveau("cles")
		if app.model.live.get("paused", false): await command("pause", {"paused": false})
		if await until(func(): return view.regie.etat == view.regie.JEU, 120000):
			await settle(20)
			await capture("direct-3d-temps-fort-2560")
	finir()

## Clic sur un élément : sa petite fenêtre `nom` s'ouvre par-dessus le match (capture), Échap la ferme, le direct reste.
func essayer(element: String, nom: String, fichier: String, action: Callable, present: bool, view: Control) -> void:
	check(present, "%s : présent à l'écran" % element)
	if not present: return
	action.call()
	await wait_command()
	await settle(12)
	var fenetre: Node = view.fenetre_hote.find_child(nom + "*", true, false) if view.fenetre_ouverte() else null
	check(view.fenetre_ouverte() and fenetre != null, "%s : sa petite fenêtre %s" % [element, nom])
	if not fichier.is_empty(): await capture(fichier)
	var echap := InputEventKey.new()
	echap.keycode = KEY_ESCAPE
	echap.physical_keycode = KEY_ESCAPE
	echap.pressed = true
	Input.parse_input_event(echap)
	await settle(4)
	var relache := echap.duplicate()
	relache.pressed = false
	Input.parse_input_event(relache)
	await settle(12)
	check(not view.fenetre_ouverte(), "%s : Échap ferme la fenêtre" % element)
	check(surface() == view and view.regie != null, "%s : on reste dans le direct" % element)

func finir() -> void:
	print("PLANCHE_DIRECT_2D %d controles, %d echec" % [checks, failures.size()])
	for f in failures: print("  - ", f)
	if is_instance_valid(app):
		app.closing = true
		app.bridge.stop()
	for i in 10: await process_frame
	quit(0 if failures.is_empty() else 1)
