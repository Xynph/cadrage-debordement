extends SceneTree
## Réglages « Commandes en images » dans le vrai jeu (profil préparé par tests/godot-reglages-images.cjs).
const PremiersPas = preload("res://guide/gabi_premiers_pas.gd")
var app: Control
var sortie := OS.get_environment("CD_REGLAGES_OUTPUT")
var echecs: Array[String] = []
var controles := 0

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	await poser(10)

func nomme(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control

func appuyer(nom: String) -> void:
	var bouton := nomme(nom) as Button
	verifier(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, nom + " : cliquable")
	if bouton == null or bouton.disabled: return
	bouton.pressed.emit()
	await poser(3)

func choisi(nom: String) -> bool:
	var bouton := nomme(nom)
	return bouton != null and bool(bouton.get_meta("choisi", false))

func taille(valeur: Vector2i) -> void:
	root.size = valeur
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(valeur)
	await create_timer(.3).timeout
	app._render(false)
	await attendre_moteur()
	await create_timer(.4).timeout

## Rien ne défile et rien ne sort de la zone de travail : chaque commande visible tient dans la fenêtre.
func page_entiere(cas: String) -> void:
	var zone: ScrollContainer = app.body_scroll
	var barre := zone.get_v_scroll_bar()
	verifier(not barre.visible and barre.max_value <= barre.page + 1.0, "%s : aucun défilement (%d pour %d)" % [cas, barre.max_value, barre.page])
	var cadre := zone.get_global_rect().grow(2.0)
	var page := nomme("PreferencesPage")
	if page == null: return
	for noeud: Node in page.find_children("*", "Control", true, false):
		var c := noeud as Control
		if not c.is_visible_in_tree() or not (c is Label or c is BaseButton or c is Range): continue
		var r := c.get_global_rect()
		verifier(cadre.encloses(r), "%s : %s hors de la page %s / %s" % [cas, str(c.name), r, cadre])
		if c is Label and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF:
			verifier(c.size.x + 1.0 >= c.get_combined_minimum_size().x, "%s : texte coupé « %s »" % [cas, (c as Label).text])
	continuer_rempli(cas)
	var entete := nomme("ReglagesEntete")
	if entete != null:
		for nom in ["PreferencesPack", "PreferencesReset"]:
			var b := nomme(nom)
			verifier(b != null and b.get_global_rect().end.x <= float(root.size.x), cas + " : " + nom + " dans la fenêtre")

## Son coupé : la bande Continuer reste seule sur sa rangée, son réglage réparti (pas une bande à moitié vide).
func continuer_rempli(cas: String) -> void:
	var bande := nomme("ReglagesBandeContinuer")
	var blessures := nomme("PreferencesContinueInjuries")
	if bande == null or blessures == null or nomme("ReglagesBandeSon").is_visible_in_tree(): return
	var cadre := bande.get_global_rect()
	verifier(blessures.get_global_rect().end.x >= cadre.position.x + cadre.size.x * 0.5, cas + " : Continuer répartie sur la bande (bord droit des réglages %d / %d)" % [blessures.get_global_rect().end.x, cadre.end.x])

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	app._navigate("Réglages"); await poser(10); await attendre_moteur()
	verifier(app.route == "Réglages" and nomme("PreferencesPage") != null, "écran Réglages ouvert")
	verifier(nomme("PreferencesTabs") == null, "plus d'onglets : tout sur une page")
	for bande in ["Son", "Continuer", "Image", "Monde", "Partie"]:
		verifier(nomme("ReglagesBande" + bande) != null, "bande " + bande)
	var p: RefCounted = app.user_preferences
	# Image : vignettes et pastilles.
	for choix: Array in [["PreferencesCamera_action", "camera", "action"], ["PreferencesCamera_tactical", "camera", "tactical"], ["PreferencesCamera_tv", "camera", "tv"],
		["PreferencesQuality_economy", "quality", "economy"], ["PreferencesQuality_detail", "quality", "detail"], ["PreferencesQuality_balanced", "quality", "balanced"],
		["PreferencesStadiumLighting_evening", "stadium", "evening"], ["PreferencesStadiumLighting_day", "stadium", "day"],
		["PreferencesContinueInjuries_effectif", "continue_injuries", "effectif"], ["PreferencesContinueInjuries_titulaires", "continue_injuries", "titulaires"],
		["PreferencesAutosave_jour", "autosave", "jour"], ["PreferencesAutosave_mois", "autosave", "mois"], ["PreferencesAutosave_semaine", "autosave", "semaine"]]:
		await appuyer(choix[0])
		verifier(str(p.data[choix[1]]) == choix[2] and choisi(choix[0]), "%s enregistré et allumé (%s)" % [choix[0], p.data[choix[1]]])
	for periode: String in ["monthly", "annual", "weekly"]:
		await appuyer("PreferencesSalaryPeriod_" + periode)
		await attendre_moteur()
		verifier(str(p.data.salary_period) == periode and choisi("PreferencesSalaryPeriod_" + periode), "salaires " + periode)
	var calme := nomme("PreferencesMotion") as CheckButton
	calme.button_pressed = true; await poser()
	var camera := nomme("PreferencesCamera_tv") as Button
	verifier(p.data.reduced_motion and camera.disabled, "mode calme : caméra différée")
	calme.button_pressed = false; await poser()
	verifier(not p.data.reduced_motion and not camera.disabled, "mode calme retiré")
	# Mode de fenêtre : un clic change la fenêtre (affichage graphique) et la pastille allumée suit le mode réel.
	var graphique := DisplayServer.get_name() != "headless"
	var mode_initial := root.mode
	for paire: Array in [["PreferencesFullscreen", Window.MODE_FULLSCREEN], ["PreferencesWindowed", Window.MODE_MAXIMIZED]]:
		await appuyer(paire[0])
		await create_timer(.3).timeout
		if graphique: verifier(root.mode == paire[1], "%s : mode appliqué (%d)" % [paire[0], root.mode])
		var entier: bool = root.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
		verifier(choisi("PreferencesFullscreen") == entier and choisi("PreferencesWindowed") != entier, paire[0] + " : pastille allumée")
	if graphique: root.mode = mode_initial
	await poser(3)
	# Écran de jeu : la liste déroulée est habillée, un choix s'enregistre.
	var liste := nomme("PreferencesDisplayScreen") as OptionButton
	verifier(liste != null and liste.item_count >= 1 and liste.get_item_text(0) == "Écran auto", "choix de l'écran de jeu")
	var menu := liste.get_popup()
	verifier(menu.has_theme_stylebox_override("panel") and menu.has_theme_icon_override("radio_checked") and menu.has_theme_icon_override("radio_unchecked"), "liste des écrans habillée")
	verifier(menu.get_theme_font_size("font_size") == liste.get_theme_font_size("font_size"), "liste à la taille du bouton")
	var choix_ecrans: Array = [1, 0] if liste.item_count > 1 else [0]
	for index: int in choix_ecrans:
		liste.select(index)
		liste.item_selected.emit(index)
		await poser(3)
		verifier(int(p.data.display_screen) == index - 1 and liste.selected == index, "écran %d enregistré (%s)" % [index, p.data.display_screen])
	var date := nomme("ReglagesSauvegardeDate") as Label
	verifier(date != null and date.is_visible_in_tree() and not date.text.is_empty(), "date de la dernière sauvegarde")
	# Son rendu (Léo, 20/12/2026) : la bande Son est à l'écran.
	verifier(nomme("ReglagesBandeSon").is_visible_in_tree(), "bande Son présente à l'écran")
	# Son : curseurs, rouge et « Muet » à zéro, sons de match.
	var general := nomme("PreferencesVolume") as VSlider
	general.value = 0; await poser()
	verifier(p.data.volume == 0 and nomme("ReglagesMuet").visible, "volume général à zéro : Muet")
	general.value = 60; await poser()
	verifier(p.data.volume == 60 and not nomme("ReglagesMuet").visible and (nomme("PreferencesVolumeValeur") as Label).text == "60 %", "volume général 60")
	var son: RefCounted = app.soundscape.preferences
	for paire: Array in [["PreferencesStadiumVolume", "stadium_volume"], ["PreferencesInterfaceVolume", "interface_volume"]]:
		var curseur := nomme(paire[0]) as VSlider
		curseur.value = 45; await poser()
		verifier(int(son.get_value(paire[1])) == 45, paire[0] + " enregistré")
	var musique_curseur := nomme("PreferencesMusicVolume") as VSlider
	musique_curseur.value = 55; await poser()
	verifier(int(son.get_value("music_volume")) == 55, "volume de la musique enregistré")
	var musique_case := nomme("PreferencesMusicOn") as CheckButton
	musique_case.button_pressed = false; await poser()
	verifier(not son.get_flag("music_on"), "musique décochée enregistrée")
	musique_case.button_pressed = true; await poser()
	verifier(son.get_flag("music_on"), "musique recochée enregistrée")
	var match_sons := nomme("PreferencesMatchSounds") as CheckButton
	var avant: bool = son.get_flag("match_sounds")
	match_sons.button_pressed = not avant; await poser()
	verifier(son.get_flag("match_sounds") != avant, "sons de match basculés")
	match_sons.button_pressed = avant; await poser()
	verifier(nomme("PreferencesPremiersPas") is CheckButton and nomme("PreferencesCoachHelp") is Button, "Gabi : premiers pas et aide")
	verifier(nomme("PreferencesGabiVoice") is CheckButton and (nomme("PreferencesGabiVoice") as CheckButton).tooltip_text == "", "Gabi : bascule Voix présente, sans bulle au survol")
	# « Je connais la maison » masque les premiers pas : un bouton des Réglages les ramène et mène au Bureau.
	var guide: RefCounted = app.coach.profile
	PremiersPas.masquer(guide)
	app._navigate("Bureau"); await poser(6)
	app._navigate("Réglages"); await poser(10); await attendre_moteur()
	verifier(str(PremiersPas.etat(guide.data).fin) == "masque", "premiers pas masqués")
	await appuyer("PreferencesRevoirPremiersPas")
	verifier(str(PremiersPas.etat(guide.data).fin).is_empty() and app.route == "Bureau", "Revoir les premiers pas : de nouveau actifs, retour au Bureau (%s)" % app.route)
	app._navigate("Réglages"); await poser(10); await attendre_moteur()
	verifier(nomme("PreferencesRevoirPremiersPas") == null or not nomme("PreferencesRevoirPremiersPas").is_visible_in_tree(), "bouton absent quand les premiers pas sont actifs")
	verifier(nomme("PreferencesShortcuts") != null and nomme("ReglagesTouches").get_child_count() == load("res://ui/raccourcis_clavier.gd").TABLE.size(), "tous les raccourcis de la table (la table est la référence, #1834 en a ajouté un)")
	var avec_bulle: Array[String] = []
	for rang: Node in nomme("ReglagesTouches").get_children():
		if rang is Control and not (rang as Control).tooltip_text.is_empty(): avec_bulle.append((rang as Control).tooltip_text)
	verifier(avec_bulle.is_empty(), "aucune bulle de survol sur la table des raccourcis %s" % str(avec_bulle))
	# Monde : une puce par championnat, le sien verrouillé, un clic suit un championnat dès la semaine suivante.
	var puces := nomme("ReglagesChampionnats").find_children("ReglagesLigue_*", "Button", true, false)
	verifier(puces.size() >= 9, "une puce par championnat (%d)" % puces.size())
	var mienne := nomme("ReglagesLigue_elite") as Button
	verifier(mienne != null and mienne.disabled and mienne.get_meta("detail"), "championnat du club verrouillé")
	await appuyer("ReglagesLigue_prem")
	await attendre_moteur()
	verifier(app.route == "Réglages" and bool(nomme("ReglagesLigue_prem").get_meta("detail")), "championnat passé en détail")
	await appuyer("ReglagesLigue_prem")
	await attendre_moteur()
	verifier(not bool(nomme("ReglagesLigue_prem").get_meta("detail")), "championnat revenu en consultation")
	verifier(nomme("PreferencesLeagueDetail") is Button and nomme("PreferencesLeagueSpeed") != null and nomme("ReglagesCadran") != null, "jauge et choix détaillé")
	# Conseil exigeant ou détente (renvoi du manager) : réglage de la carrière, un clic.
	verifier(choisi("PreferencesConseil_exigeant") and not choisi("PreferencesConseil_detente"), "conseil exigeant par défaut")
	for mode: String in ["detente", "exigeant"]:
		await appuyer("PreferencesConseil_" + mode)
		await attendre_moteur()
		verifier(choisi("PreferencesConseil_" + mode) and bool(app.model.clubLife.renvoiManager.detente) == (mode == "detente"), "conseil : " + mode)
	# Réinitialiser.
	await appuyer("PreferencesQuality_detail")
	await appuyer("PreferencesReset")
	await attendre_moteur()
	verifier(p.data.volume == 75 and p.data.quality == "balanced", "réinitialisation")
	# Trois tailles.
	for valeur: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(valeur)
		page_entiere("%dx%d" % [valeur.x, valeur.y])
		if DisplayServer.get_name() != "headless" and not sortie.is_empty():
			# Guide de Gabi mis de côté le temps de l'image : il assombrit la page tant que les premiers pas durent.
			var guidage: Control = app.get_node_or_null("GabiGuidage")
			if guidage != null:
				guidage.process_mode = Node.PROCESS_MODE_DISABLED
				guidage.visible = false
			await process_frame
			await RenderingServer.frame_post_draw
			verifier(root.get_texture().get_image().save_png(sortie.path_join("options-%d.png" % valeur.x)) == OK, "capture %d" % valeur.x)
			var deroulee := nomme("PreferencesDisplayScreen") as OptionButton
			deroulee.show_popup()
			await create_timer(.4).timeout
			await RenderingServer.frame_post_draw
			verifier(root.get_texture().get_image().save_png(sortie.path_join("options-liste-%d.png" % valeur.x)) == OK, "capture de la liste %d" % valeur.x)
			deroulee.get_popup().hide()
	print("REGLAGES ", JSON.stringify({"checks": controles, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
