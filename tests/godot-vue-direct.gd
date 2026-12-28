extends SceneTree
## Vue du match au choix (décision de Léo, 28/12/2026) : « Complète » (défaut, écran ordinaire) ou « Grand terrain ».
## Choix au vestiaire de Gabi, dans les réglages et dans les réglages du match ; aucun contrôle de bascule sur l'écran du
## direct ; affichage seulement (aucune demande au moteur, modèle inchangé). Vraie carrière Monde préparée par le .cjs.
## CD_VUE_DIRECT_CAPTURES=<dossier> : captures du jeu rendu (bureau caché).
var app: Control
var checks := 0
var failures: Array[String] = []
var dossier := OS.get_environment("CD_VUE_DIRECT_DOSSIER")
var captures := OS.get_environment("CD_VUE_DIRECT_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("ECHEC : ", message)

func settle(frames: int = 12) -> void:
	for i in frames: await process_frame

func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	var deadline := Time.get_ticks_msec() + 90000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle(3)

func surface() -> Control:
	return app.contextual_director.view if app.contextual_director.active() and app.contextual_director.kind == "live" else null

func capture(nom: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(captures.path_join(nom + ".png"))

func tailler(taille: Vector2i) -> void:
	root.size = taille
	root.content_scale_size = taille
	DisplayServer.window_set_size(taille)
	await settle(40)

func clic(noeud: Control, nom: String) -> void:
	check(noeud != null and noeud.is_visible_in_tree(), "Commande à l'écran : " + nom)
	if noeud == null: return
	var point: Vector2 = noeud.get_global_transform_with_canvas() * (noeud.size / 2.0)
	for appui: bool in [true, false]:
		var evenement := InputEventMouseButton.new()
		evenement.button_index = MOUSE_BUTTON_LEFT
		evenement.pressed = appui
		evenement.position = point
		evenement.global_position = point
		root.push_input(evenement)
		await process_frame
	await settle()

func echap() -> void:
	for appui: bool in [true, false]:
		var evenement := InputEventKey.new()
		evenement.keycode = KEY_ESCAPE
		evenement.pressed = appui
		root.push_input(evenement)
		await process_frame
	await settle()

func choisir(valeur: String) -> void:
	check(app.user_preferences.set_value("vue_direct", valeur), "Réglage enregistré : " + valeur)
	await settle(30)

## Aucun contrôle de bascule posé sur l'écran du direct.
func sans_bascule(ecran: Control, quoi: String) -> void:
	for n: Node in ecran.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if not b.is_visible_in_tree(): continue
		var texte := str(b.get("text")).to_upper() if b.get("text") != null else ""
		check(not str(b.name).contains("MatchView") and not texte.contains("GRAND TERRAIN") and not texte.contains("COMPLÈTE") and not texte.begins_with("VUE"),
			"%s : aucune bascule sur l'écran du direct (%s « %s »)" % [quoi, b.name, texte])

## Contrôles visibles de la vue « grand terrain » hors de l'écran, ou textes sous 12 px.
func defauts(ecran: Control) -> Array[String]:
	var trouves: Array[String] = []
	var cadre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1.0)
	var page := ecran.find_child("MatchBetweenPage", false, false) as Control
	for n: Node in page.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 1.0: continue
		var defile := false
		var parent := c.get_parent()
		while parent != page:
			if parent is ScrollContainer: defile = true
			parent = parent.get_parent()
		if defile: continue
		if not cadre.encloses(c.get_global_rect()): trouves.append("%s hors écran %s" % [c.name, str(c.get_global_rect())])
		if (c is Label or c is Button) and c.get_theme_font_size("font_size") < 12: trouves.append("%s sous 12 px" % c.name)
	return trouves

func run() -> void:
	await tailler(Vector2i(1920, 1080))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await command("import", {"text": FileAccess.get_file_as_string(dossier.path_join("monde.json"))})
	check(str(app.user_preferences.data.get("vue_direct", "complete")) == "complete", "Par défaut : la vue ordinaire")
	await _vestiaire()
	await _parametres()
	await command("begin_match")
	var limite := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < limite and (surface() == null or surface().regie == null):
		var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		if scene is Dictionary and not app.waiting: await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})
		await settle(2)
	var view := surface()
	check(view != null and view.regie != null, "Le direct s'ouvre")
	if view == null or view.regie == null:
		finir()
		return
	if app.model.live.get("paused", false): await command("pause", {"paused": false})
	await _jouer(8)
	view = surface()
	if app.model.live.get("paused", false) == false: await command("pause", {"paused": true})
	await settle(40)
	var ecran: Control = view.regie.between
	check(ecran.is_visible_in_tree() and ecran.vue_c == null and ecran.find_child("MatchTerrainView", true, false) == null, "Vue ordinaire à l'ouverture")
	sans_bascule(view, "Vue ordinaire")
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]:
		await tailler(taille)
		await capture("direct-bascule-complete-%dx%d" % [taille.x, taille.y])
	await tailler(Vector2i(1920, 1080))

	# Bascule par le réglage : affichage seulement.
	var demandes: int = app.bridge.sent_commands.size()
	var avant := JSON.stringify(app.model)
	await choisir("terrain")
	check(ecran.vue_c != null and ecran.find_child("MatchTerrainView", true, false) != null, "Grand terrain posé")
	await choisir("complete")
	check(ecran.vue_c == null and ecran.find_child("MatchTerrainView", true, false) == null and ecran.terrain.find_child("MatchTerrainNames*", false, false) == null, "Retour à la vue ordinaire, sans reste")
	await choisir("terrain")
	check(app.bridge.sent_commands.size() == demandes, "Changer de vue n'envoie rien au moteur (%s)" % str(app.bridge.sent_commands.slice(demandes)))
	check(JSON.stringify(app.model) == avant, "Changer de vue laisse le match et la carrière identiques")

	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]:
		await tailler(taille)
		check(defauts(ecran).is_empty(), "%s : tout tient, 12 px au moins (%s)" % [str(taille), str(defauts(ecran).slice(0, 6))])
		if taille.x >= 1920:
			var part := _part_terrain(ecran)
			check(part >= 0.45, "%s : le terrain prend au moins 45 %% de l'écran (%.1f %%)" % [str(taille), part * 100.0])
		_noms(ecran, str(taille))
		await capture("direct-bascule-terrain-%dx%d" % [taille.x, taille.y])
	await tailler(Vector2i(1920, 1080))
	sans_bascule(view, "Grand terrain")
	_listes(ecran)
	check(ecran.adjoint_cadre.is_visible_in_tree(), "Gabi à l'écran")
	await _conseil(ecran)
	await _volets(ecran)

	# Clic sur un de nos joueurs : la même petite fenêtre que sur l'écran ordinaire.
	var camp := int(app.model.live.get("direct", {}).get("camp", 0))
	await clic(ecran.find_child("MatchTerrainRow%d_9" % camp, true, false) as Control, "ligne du 9")
	check(view.fenetre_ouverte(), "La fenêtre du joueur s'ouvre")
	await capture("direct-bascule-joueur")
	await echap()
	check(not view.fenetre_ouverte() and surface() != null, "Échap la ferme, on reste dans le match")

	# Le match continue dans la vue « grand terrain » : minutes, notes et arrêts de jeu.
	var minute := int(app.model.live.get("minute", 0))
	await command("pause", {"paused": false})
	await _jouer(minute + 6)
	check(int(app.model.live.get("minute", 0)) >= minute + 6 and ecran.vue_c != null, "Le match se joue dans cette vue")
	_listes(ecran)
	if not app.model.live.get("paused", false): await command("pause", {"paused": true})
	await settle(30)

	# Réglages ouverts pendant le match.
	view.ouvrir_reglages()
	await settle(30)
	await clic(view.find_child("MatchReglagesOngletAffichage", true, false) as Control, "onglet Affichage")
	await capture("direct-choix-match")
	await clic(view.find_child("PreferencesMatchView_0", true, false) as Control, "Complète (réglages du match)")
	check(str(app.user_preferences.data.get("vue_direct")) == "complete", "Réglages du match : Complète")
	await clic(view.find_child("PreferencesMatchView_1", true, false) as Control, "Grand terrain (réglages du match)")
	check(str(app.user_preferences.data.get("vue_direct")) == "terrain", "Réglages du match : Grand terrain")
	view.fermer_page()
	await settle(30)
	check(ecran.vue_c != null, "La vue suit le réglage du match")

	# Choix retenu d'un match à l'autre : relu du fichier.
	var relu: RefCounted = load("res://ui/user_preferences.gd").new()
	check(relu.load_profile(app.user_preferences._directory) and str(relu.data.get("vue_direct")) == "terrain", "Choix gardé sur disque")
	finir()

func _jouer(minute: int) -> void:
	var limite := Time.get_ticks_msec() + 300000
	while (int(app.model.live.get("minute", 0)) < minute or _arret_ouvert()) and Time.get_ticks_msec() < limite:
		var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		if scene is Dictionary and not app.waiting: await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})
		var view := surface()
		if view != null and view.regie != null and not view.regie.arret.is_empty() and not app.waiting and bool(app.model.live.get("paused", false)):
			var between: Control = view.regie.between
			var option: Button = between.arret_options.get_child(0) if between.arret_options.visible and between.arret_options.get_child_count() > 0 else null
			if option != null and not option.disabled: option.pressed.emit()
			await settle()
			if between.vue_c != null: check(between.arret_reprendre.is_visible_in_tree(), "Arrêt de jeu : son volet est ouvert")
			between.arret_reprendre.pressed.emit()
			await settle(20)
		await process_frame

func _arret_ouvert() -> bool:
	var view := surface()
	return view != null and view.regie != null and not view.regie.arret.is_empty()

func _listes(ecran: Control) -> void:
	var camp := int(app.model.live.get("direct", {}).get("camp", 0))
	var titre := ecran.find_child("MatchTerrainTitle%d" % camp, true, false) as Label
	check(titre != null and titre.text == "MON XV", "Mon XV du côté de notre camp (%d)" % camp)
	for k in 2:
		var noms := 0
		for poste in 15:
			var ligne := ecran.find_child("MatchTerrainRow%d_%d" % [k, poste + 1], true, false) as Button
			if ligne != null and k != camp: check(ligne.mouse_filter == Control.MOUSE_FILTER_IGNORE and ligne.focus_mode == Control.FOCUS_NONE, "XV adverse : ligne %d à lire seulement" % (poste + 1))
			if ligne != null and ligne.is_visible_in_tree() and not (ligne.find_child("Nom", true, false) as Label).text.is_empty(): noms += 1
		check(noms >= 13, "Camp %d : les noms des XV (%d)" % [k, noms])
	check(not ecran.terrain.centres_dessin.is_empty() and not ecran.vue_c.noms.noms.is_empty(), "Noms sous les pastilles")

## Part de l'écran prise par le rectangle de jeu (en-buts compris).
func _part_terrain(ecran: Control) -> float:
	var champ: Rect2 = ecran.terrain.get_global_transform() * ecran.terrain.champ()
	return champ.get_area() / ecran.get_viewport_rect().get_area()

## Chaque pastille a son nom, et aucune étiquette n'en recouvre une autre.
func _noms(ecran: Control, quoi: String) -> void:
	var cadres: Dictionary = ecran.vue_c.noms.cadres
	var sans: Array = ecran.terrain.centres_dessin.keys().filter(func(cle: String): return not cadres.has(cle))
	check(not cadres.is_empty() and sans.is_empty(), "%s : tous les joueurs ont leur nom (sans : %s)" % [quoi, str(sans)])
	var liste: Array = cadres.values()
	var croises := 0
	for i in liste.size():
		for j in range(i + 1, liste.size()):
			if (liste[i] as Rect2).intersects(liste[j]): croises += 1
	check(croises == 0, "%s : aucun nom sur un autre (%d)" % [quoi, croises])

## Quand Gabi propose une action, son bouton est à l'écran et cliquable dans la barre basse.
func _conseil(ecran: Control) -> void:
	var appliques: Array = []
	var live: Dictionary = app.model.live.duplicate(true)
	# Sans file d'arrêts : la consigne conseillée a son bouton sur la carte de Gabi.
	live.erase("pilotage")
	var direct: Dictionary = live.get("direct", {})
	ecran._remplir_adjoint({"attackReason": "Jouer au pied pour gagner du terrain.", "attackChanged": true, "canAct": true, "defenceAvailable": true},
		live, direct, func(_c: Variant): appliques.append(1))
	ecran.vue_c.gabi()
	await settle(20)
	var actions: Array = ecran.adjoint.find_children("MatchBetween*", "Button", true, false)
	check(not actions.is_empty(), "Gabi propose une action")
	if actions.is_empty(): return
	var bouton := actions[0] as Button
	check(bouton.is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(root.size)).encloses(bouton.get_global_rect()), "Son bouton est à l'écran")
	if not defauts(ecran).is_empty():
		for n: Node in ecran.adjoint_cadre.find_children("*", "Control", true, false):
			print("GABI ", n.get_class(), " ", n.name, " ", (n as Control).size, " min ", (n as Control).get_combined_minimum_size(), " ", str(n.get("text")).left(60))
	check(defauts(ecran).is_empty(), "Avec l'action de Gabi, tout tient (%s)" % str(defauts(ecran).slice(0, 6)))
	await capture("direct-bascule-conseil")
	if str(bouton.name) == "MatchBetweenApplyAdvice":
		await clic(bouton, "action de Gabi")
		check(appliques.size() == 1, "Son bouton répond au clic")

func _volets(ecran: Control) -> void:
	var tiroir := ecran.find_child("MatchTerrainDrawer", true, false) as Control
	for cle: String in ["chiffres", "domination", "banc", "classement", "matchs", "evenements"]:
		await clic(ecran.find_child("MatchTerrainButton_" + cle, true, false) as Control, cle)
		var contenu := ecran.find_child("MatchTerrainDrawer_" + cle, true, false) as Control
		check(tiroir.is_visible_in_tree() and contenu.is_visible_in_tree() and contenu.get_combined_minimum_size().y > 0.0, "Volet ouvert : " + cle)
		check(defauts(ecran).is_empty(), "Volet %s : tout tient (%s)" % [cle, str(defauts(ecran).slice(0, 6))])
		await capture("direct-bascule-volet-" + cle)
		await echap()
		check(not tiroir.is_visible_in_tree() and surface() != null, "Échap ferme le volet, on reste dans le match : " + cle)

func _vestiaire() -> void:
	app.set_meta("gabi_vestiaire", true)
	app._navigate("Bureau"); await settle(20)
	app.coach.rencontre_au_vestiaire(); await settle(20)
	var scene := app.get_node_or_null("GabiVestiaire") as Control
	check(scene != null, "Gabi au vestiaire")
	if scene == null: return
	await clic(scene.find_child("GabiVestiaire_voyons", true, false) as Control, "réponse")
	for id: String in ["complete", "terrain"]:
		var carte := scene.find_child("GabiVestiaireVue_" + id, true, false) as Control
		check(carte != null and carte.is_visible_in_tree() and (carte.get_node("Image") as TextureRect).texture != null, "Vestiaire : image " + id)
	await settle(40)
	await capture("direct-choix-vestiaire")
	await clic(scene.find_child("GabiVestiaireVue_terrain", true, false) as Control, "image Grand terrain")
	check(app.get_node_or_null("GabiVestiaire") == null, "Un clic suffit")
	check(str(app.user_preferences.data.get("vue_direct")) == "terrain", "Vestiaire : choix enregistré")
	await choisir("complete")

func _parametres() -> void:
	app._navigate("Réglages"); await settle(30)
	var bouton := app.find_child("PreferencesMatchView_terrain", true, false) as Control
	await capture("direct-choix-parametres")
	await clic(bouton, "Grand terrain (Réglages)")
	check(str(app.user_preferences.data.get("vue_direct")) == "terrain", "Réglages : choix enregistré")
	await capture("direct-choix-parametres-choisi")
	await clic(app.find_child("PreferencesMatchView_complete", true, false) as Control, "Complète (Réglages)")
	check(str(app.user_preferences.data.get("vue_direct")) == "complete", "Réglages : retour à la vue ordinaire")
	var fenetre: AcceptDialog = app.preferences_window()
	await settle(20)
	var liste := fenetre.find_child("PreferencesMatchView", true, false) as OptionButton
	check(liste != null and liste.item_count == 2 and liste.selected == 0, "Fenêtre des paramètres : même réglage")
	fenetre.hide(); fenetre.queue_free()
	await settle()
	app._navigate("Bureau"); await settle(20)

func finir() -> void:
	print("VUE_DIRECT ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	app.bridge.stop()
	quit(1 if failures.size() > 0 else 0)
