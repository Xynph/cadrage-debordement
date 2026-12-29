extends SceneTree
## Match en 2D seulement, dans le vrai jeu (carrière Monde et réglages « 3D » préparés par godot-match-2d-seul.cjs).
const CHOIX_3D := "(?i)\\b3D\\b|cam[ée]ra|qualité de la scène|temps forts montrés|éclairage du stade|vue tv|vue contact|au contact"
var app: Control
var checks := 0
var failures: Array[String] = []
var dossier := OS.get_environment("CD_MATCH_2D_SEUL")
var motif := RegEx.create_from_string(CHOIX_3D)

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

func live() -> Dictionary:
	return app.model.get("live", {}) if app.model.get("live") is Dictionary else {}

func capture(nom: String) -> void:
	# Guide de Gabi mis de côté le temps de l'image : il assombrit la page tant que les premiers pas durent.
	var guidage: Control = app.get_node_or_null("GabiGuidage")
	if guidage != null:
		guidage.process_mode = Node.PROCESS_MODE_DISABLED
		guidage.visible = false
	await settle(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

func taille(t: Vector2i) -> void:
	root.size = t
	root.content_scale_size = t
	await settle(20)

## Aucune scène 3D ne peut se dessiner à l'écran (Léo, 10/12/2026 : « plus de décor 3D nulle part ») : toute fenêtre 3D
## affichée a son rendu 3D coupé. Gabi (personnage, pas un décor) n'est pas concerné.
func aucune_image_3d(cas: String) -> void:
	var trouvees: Array[String] = []
	for noeud: Node in root.find_children("*", "SubViewport", true, false):
		var fenetre := noeud as SubViewport
		var support := fenetre.get_parent() as CanvasItem
		if fenetre.disable_3d or str(fenetre.name) == "GabiPortraitViewport" or support == null or not support.is_visible_in_tree(): continue
		if not fenetre.find_children("*", "Camera3D", true, false).is_empty(): trouvees.append(str(fenetre.get_path()))
	check(trouvees.is_empty(), "%s : aucune scène 3D affichée %s" % [cas, str(trouvees.slice(0, 3))])

## Aucun texte ni infobulle visible ne propose ou ne mentionne le match 3D, où que ce soit à l'écran.
func aucun_choix_3d(cas: String) -> void:
	var trouves: Array[String] = []
	for noeud: Node in root.find_children("*", "Control", true, false):
		var c := noeud as Control
		if not c.is_visible_in_tree(): continue
		var textes: Array[String] = [c.tooltip_text]
		if c is Label: textes.append((c as Label).text)
		if c is Button: textes.append((c as Button).text)
		if c is OptionButton:
			for i in (c as OptionButton).item_count: textes.append((c as OptionButton).get_item_text(i))
		for texte: String in textes:
			if not texte.is_empty() and motif.search(texte) != null: trouves.append("%s « %s »" % [str(c.name), texte])
		for nom: String in ["PreferencesCamera", "PreferencesQuality", "PreferencesStadiumLighting", "MatchHighlightLevel", "MatchBetweenSettings", "MatchLevel", "MatchQuality"]:
			if str(c.name) == nom or str(c.name).begins_with(nom + "_"): trouves.append("commande " + str(c.name))
	check(trouves.is_empty(), "%s : aucun choix 3D visible %s" % [cas, str(trouves.slice(0, 6))])

## Match joué en déplacement (notre camp : 1). Comme au bandeau, l'équipe qui reçoit reste à gauche autour du terrain, et
## chaque club porte au bandeau la couleur de ses pions (retour testeur du 16/12/2026, référence Football Manager).
func ordre_du_bandeau(view: Control, between: Control) -> void:
	var terrain: Control = between.terrain
	check(terrain.camp == 1, "match en déplacement (camp %d)" % terrain.camp)
	check(between.compos_fm.size() == 2 and between.compos_fm[0].cote == 0 and between.compos_fm[1].cote == 1,
		"petits terrains dans l'ordre du bandeau")
	var marque_frise: String = between.domination.texte_repere({"kind": "try", "equipe": 1, "nom": "Essai Test", "horloge": "2′", "score": [0, 7]})
	check(marque_frise.ends_with("0-7"), "score des repères écrit comme au bandeau (%s)" % marque_frise)
	check(between.compos_fm.size() == 2 and between.compos_fm[1].teinte.is_equal_approx(terrain.couleurs[1]) and between.compos_fm[0].teinte.is_equal_approx(terrain.trait_maillot(0)), "chaque XV aux couleurs de ses pions, le nôtre à droite")
	check(between.compos_fm[0].is_visible_in_tree() and between.compos_fm[1].is_visible_in_tree() and between.compos_fm[0].get_global_rect().end.x < terrain.get_global_rect().position.x and between.compos_fm[1].get_global_rect().position.x > terrain.get_global_rect().end.x, "un XV de chaque côté du terrain, comme au bandeau (%s)" % str([between.compos_fm[0].is_visible_in_tree(), between.compos_fm[0].get_global_rect(), terrain.get_global_rect(), between.compos_fm[1].is_visible_in_tree(), between.compos_fm[1].get_global_rect()]))
	check(between.banc_cadre.get_global_rect().position.x > terrain.get_global_rect().end.x and between.banc_cadre.get_global_rect().position.y >= between.compos_fm[1].get_global_rect().end.y, "notre banc sous notre XV")
	for cote in 2:
		var repere := view.find_child("MatchClubJersey%d" % cote, true, false) as ColorRect
		check(repere != null and repere.is_visible_in_tree() and repere.color.is_equal_approx(terrain.trait_maillot(cote)),
			"bandeau : repère de maillot du club %d aux couleurs de ses pions" % cote)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = root.size
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	var p: RefCounted = app.user_preferences
	check(str(p.data.match_highlights) == "integral" and str(p.data.camera) == "action", "réglages 3D enregistrés relus au lancement")
	await command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_MATCH_2D_MONDE"))})

	# Écran Réglages : plus de caméra, de qualité de scène ni de stade ; rien ne défile aux trois tailles.
	app._navigate("Réglages")
	await settle(10)
	await wait_command()
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await taille(t)
		app._render(false)
		await wait_command()
		await settle(20)
		check(app.route == "Réglages" and app.root_content.find_child("ReglagesBandeImage", true, false) != null, "écran Réglages ouvert")
		for nom: String in ["PreferencesFullscreen", "PreferencesDisplayScreen", "PreferencesSalaryPeriod_weekly", "PreferencesMotion"]:
			var reglage := app.root_content.find_child(nom, true, false) as Control
			check(reglage != null and reglage.is_visible_in_tree() and app.body_scroll.get_global_rect().grow(2.0).encloses(reglage.get_global_rect()), "%d : %s dans la page" % [t.x, nom])
		var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
		check(not barre.visible and barre.max_value <= barre.page + 1.0, "%d : Réglages sans défilement" % t.x)
		aucun_choix_3d("Réglages %d" % t.x)
		await capture("reglages-%d" % t.x)

	# Formulaire à onglets (Accueil, hors coque) : les mêmes lignes ont disparu.
	var dialogue: Window = preload("res://ui/preferences_dialog.gd").open(app, p)
	await settle(12)
	check(dialogue != null, "formulaire de réglages ouvert")
	if dialogue != null:
		for nom: String in ["PreferencesCamera", "PreferencesQuality", "PreferencesStadiumLighting"]:
			var liste := dialogue.find_child(nom, true, false) as Control
			check(liste == null or not (liste.get_parent() as Control).visible, "formulaire : ligne %s retirée" % nom)
		for noeud: Node in dialogue.find_children("*", "Label", true, false):
			var texte := noeud as Label
			if texte.is_visible_in_tree(): check(motif.search(texte.text) == null, "formulaire : « %s »" % texte.text)
		dialogue.hide()
		dialogue.queue_free()
		await settle(4)

	# Avant-match.
	app._navigate("Match")
	await settle(20)
	await wait_command()
	aucun_choix_3d("avant-match")
	aucune_image_3d("avant-match")
	await capture("avant-match")
	# Fenêtre plus petite que l'écran riche : l'ancienne page de match, sans le stade 3D.
	await taille(Vector2i(1152, 648))
	app._render(false)
	await wait_command()
	await settle(20)
	var stade := root.find_child("MatchStadiumPhoto", true, false) as TextureRect
	check(stade != null and stade.is_visible_in_tree() and stade.texture != null, "petite fenêtre : photo du stade à la place de la scène 3D")
	aucune_image_3d("avant-match, petite fenêtre")
	await capture("avant-match-petite-fenetre")
	await taille(Vector2i(1920, 1080))
	app._render(false)
	await wait_command()
	await settle(20)

	# Coup d'envoi : le direct s'ouvre en 2D.
	await command("begin_match")
	var limite := Time.get_ticks_msec() + 120000
	var dites := {}
	while Time.get_ticks_msec() < limite and (surface() == null or surface().regie == null):
		var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		if scene is Dictionary and not app.waiting:
			var cle_scene := "%s/%s" % [str(scene.key), str(scene.phase)]
			var options: Array = scene.get("options", []) if scene.get("options") is Array else []
			if not dites.has(cle_scene) and options.size() > 0 and options[0] is Dictionary:
				dites[cle_scene] = true
				await command("match_talk_decide", {"key": scene.key, "phase": scene.phase, "choiceId": str(options[0].get("id", "")), "audience": "group", "playerIds": []})
				await command("match_talk_continue", {"key": scene.key, "phase": scene.phase})
			else: await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})
		await settle(2)
	var view := surface()
	check(view != null and view.regie != null, "le direct s'ouvre")
	if view == null or view.regie == null:
		finir()
		return
	if live().get("paused", false): await command("pause", {"paused": false})
	await settle(60)
	view = surface()
	var regie: Node = view.regie
	check(str(regie.niveau) == "aucun", "réglage « match complet » enregistré, match en 2D (niveau %s)" % str(regie.niveau))
	check(regie.between.is_visible_in_tree(), "terrain 2D à l'écran")
	check(view.get("_viewport").disable_3d, "en match : le rendu de la scène 3D est coupé")
	aucun_choix_3d("en match")
	aucune_image_3d("en match")
	await capture("match-2d")
	ordre_du_bandeau(view, regie.between)

	# Menu « Plus » : aucune caméra, la vitesse reste.
	var menu: PopupMenu = regie.between.plus.get_popup()
	menu.about_to_popup.emit()
	var entrees: Array[String] = []
	for i in menu.item_count: entrees.append(menu.get_item_text(i))
	check(entrees.size() >= 8 and entrees.all(func(t: String): return motif.search(t) == null), "menu Plus sans caméra : %s" % str(entrees))

	# Menu du match (Échap) puis Réglages.
	view.echap()
	await wait_command()
	view.ouvrir_reglages()
	await settle(20)
	check(view.find_child("PreferencesMotion", true, false) != null, "réglages du match ouverts")
	aucun_choix_3d("réglages du match")
	await capture("match-reglages")
	var affichage := view.find_child("MatchReglagesOngletAffichage", true, false) as Button
	if affichage == null:
		for bouton: Node in view.find_children("*", "Button", true, false):
			if (bouton as Button).text.strip_edges() == "Affichage": affichage = bouton
	check(affichage != null, "onglet Affichage des réglages du match")
	if affichage != null:
		affichage.pressed.emit()
		await settle(16)
		aucun_choix_3d("réglages du match, affichage")
		await capture("match-reglages-affichage")
	view.fermer_page()
	await settle(4)
	view.fermer_menu(true)
	await wait_command()

	# Déjà un échec : inutile de jouer la mi-temps.
	if not failures.is_empty():
		finir()
		return

	# Le match avance jusqu'après la mi-temps : jamais de temps fort ni de sortie en 3D, scène 3D jamais dessinée.
	Engine.time_scale = 16.0
	var images := 0
	var en_3d := 0
	var depart := Time.get_ticks_msec()
	while Time.get_ticks_msec() - depart < 300000 and (int(live().get("minute", 0)) < 46 or int(live().get("period", 1)) < 2) and not live().get("finished", false):
		var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		if scene is Dictionary and not app.waiting: await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})
		view = surface()
		if view != null and view.regie != null:
			regie = view.regie
			images += 1
			if regie.etat == regie.JEU or regie.etat == regie.SORTIE or view.get("_viewport").render_target_update_mode != SubViewport.UPDATE_DISABLED: en_3d += 1
			var reprendre := regie.between.find_child("MatchBetweenStopResume", true, false) as Button
			if not regie.arret.is_empty() and not app.waiting and bool(live().get("paused", false)) and reprendre != null and reprendre.is_visible_in_tree() and not reprendre.disabled:
				reprendre.pressed.emit()
				await wait_command()
			elif regie.arret.is_empty() and not app.waiting and bool(live().get("paused", false)) and not bool(live().get("atBreak", false)):
				await command("pause", {"paused": false})
			if bool(live().get("atBreak", false)) and not app.waiting and not app.model.get("clubLife", {}).get("matchTalks", {}).get("scene") is Dictionary:
				await command("pause", {"paused": false})
		await process_frame
	Engine.time_scale = 1.0
	check(int(live().get("minute", 0)) >= 46 and int(live().get("period", 1)) >= 2, "le match passe la mi-temps (minute %d, période %d)" % [int(live().get("minute", 0)), int(live().get("period", 1))])
	check(images > 30 and en_3d == 0, "aucune image en 3D (%d sur %d)" % [en_3d, images])
	view = surface()
	if view != null and view.regie != null:
		check(view.regie.suivi.all(func(e: Dictionary): return not str(e.get("evenement", "")) in ["temps_fort", "sortie"]), "ni temps fort ni sortie joués")
		await settle(40)
		await capture("match-2d-seconde-periode")
	print("MATCH_2D minute %d, score %s" % [int(live().get("minute", 0)), str(live().get("score", ""))])
	check(str(p.data.match_highlights) == "integral" and str(p.data.camera) == "action", "réglage enregistré inchangé")
	await consigne_apres_mi_temps()
	await sans_projection()
	finir()

## Chemin du joueur : après la mi-temps, une consigne « Express » part au moteur.
func consigne_apres_mi_temps() -> void:
	await wait_command()
	if not live().get("paused", false): await command("pause", {"paused": true})
	await settle(20)
	var view := surface()
	var express: Node = view.regie.between.get_node_or_null("MatchExpress") if view != null and view.regie != null else null
	check(express != null and express.bouton.is_visible_in_tree(), "« Express » dans la bande après la mi-temps")
	if express == null: return
	app.bridge.sent_commands.clear()
	express.choisir("bonus")
	var fin := Time.get_ticks_msec() + 60000
	while is_instance_valid(express) and not express._memoire().envois.is_empty() and Time.get_ticks_msec() < fin: await process_frame
	check(is_instance_valid(express) and "set_consignes" in app.bridge.sent_commands and express._memoire().envois.is_empty() and express.allumee() == "bonus",
		"après la mi-temps, la consigne express part au moteur (%s)" % str(app.last_error))

## Projection du direct indisponible : l'écran 2D reste, jamais de repli sur la scène 3D.
func sans_projection() -> void:
	await wait_command()
	var view := surface()
	if view == null or view.regie == null:
		check(false, "direct à l'écran pour le repli")
		return
	var sans: Dictionary = live().duplicate()
	sans.erase("direct")
	sans["directError"] = "projection coupée (contrôle)"
	var modele: Dictionary = app.model.duplicate()
	modele["live"] = sans
	view.update_frame(modele)
	await settle(10)
	check(view.regie.between.is_visible_in_tree() and view.get("_viewport").render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"sans projection du direct : l'écran 2D reste")
	view.update_frame(app.model)
	await settle(4)

func finir() -> void:
	print("MATCH_2D fin : %d contrôles, %d échec(s)" % [checks, failures.size()])
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
