extends SceneTree
## Club › Direction › Stratégie, onglet Finances « Le bureau financier » (profil préparé par
## tests/godot-strategie-finances.cjs, vrai moteur).
var app: Control
var sortie := OS.get_environment("CD_BUREAU_FINANCIER_OUTPUT")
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
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func trouver(nom: String) -> Control:
	return app.body.find_child(nom, true, false) as Control

func ouvrir() -> void:
	app.management_ui.immersive08_strategy_tab = 0
	app._navigate("Stratégie")
	await poser(30)

func clic(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	await process_frame
	for appuye in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appuye
		root.push_input(e, true)
		await process_frame
	await poser(4)

func cliquer(nom: String) -> void:
	var bouton := trouver(nom) as BaseButton
	verifier(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, "commande disponible : " + nom)
	if bouton == null or bouton.disabled: return
	await clic(bouton.get_global_rect().get_center())

## La courbe lit la prévision de la saison quand le moteur la donne, sinon la seule fin prévue (repli).
## Renvoie la fin affichée.
func prevision(contexte: String) -> float:
	var finance: Dictionary = app.model.clubLife.clubStrategy.finance
	var saison: Variant = finance.get("previsionSaison")
	var courbe := trouver("StrategieCourbe")
	verifier(courbe != null and courbe.get("prevue") != null, "courbe et fin prévue présentes " + contexte)
	if courbe == null or courbe.get("prevue") == null: return 0.0
	var affichee := float(courbe.get("prevue"))
	var points: Array = courbe.get("futur")
	if saison is Dictionary:
		verifier(is_equal_approx(affichee, float(saison.fin)) and points.size() == (saison.semaines as Array).size(), "prévision de la saison lue %s : %s sur %d semaines" % [contexte, affichee, points.size()])
	else:
		verifier(is_equal_approx(affichee, float(finance.baseForecast)) and points.is_empty(), "repli sur la fin prévue %s : %s" % [contexte, affichee])
	print("PREVISION ", contexte, " : ", "saison" if saison is Dictionary else "repli", " fin=", affichee, " caisse=", app.model.finance.cash)
	return affichee

## Rien ne défile, tout tient dans la fenêtre, aucun texte coupé, aucune cible sous 24 px.
func mise_en_page(taille: Vector2i, prefixe := "strategie-finances") -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await ouvrir()
	var suffixe := " à %d" % taille.x
	var page := trouver("CarnetStrategie")
	verifier(page != null, "Stratégie rendue" + suffixe)
	if page == null: return
	var ecran := Rect2(Vector2.ZERO, Vector2(taille)).grow(1.0)
	var noeud: Node = trouver("StrategieBureau")
	while noeud != null and noeud != app:
		if noeud is ScrollContainer:
			var s := noeud as ScrollContainer
			verifier(not s.get_v_scroll_bar().visible and not s.get_h_scroll_bar().visible, "aucun défilement (%s)%s : %s / %s" % [s.name, suffixe, str(s.get_child(0).size), str(s.size)])
		noeud = noeud.get_parent()
	for nom in ["StrategieBandeau", "StrategiePartenaires", "StrategiePrevision", "StrategieReleve", "StrategieBatiments", "StrategieDirection", "StrategieFinancesCompletes", "StrategyTab_2"]:
		var c := trouver(nom)
		verifier(c != null and ecran.encloses(c.get_global_rect()), "%s dans la fenêtre%s : %s" % [nom, suffixe, str(c.get_global_rect()) if c != null else "absent"])
		if c == null: continue
		var decoupe: Node = c.get_parent()
		while decoupe != null and not (decoupe is Control and (decoupe as Control).clip_contents): decoupe = decoupe.get_parent()
		if decoupe != null: verifier((decoupe as Control).get_global_rect().grow(1.0).encloses(c.get_global_rect()), "%s entier dans sa zone%s : %s / %s" % [nom, suffixe, str(c.get_global_rect()), str((decoupe as Control).get_global_rect())])
	for l: Label in page.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		verifier(l.size.x + 1.0 >= voulu, "texte entier%s : « %s » (%d / %d)" % [suffixe, l.text, int(l.size.x), int(voulu)])
		verifier(not l.text.contains("▲") and not l.text.contains("▼"), "aucune flèche d'effet%s : « %s »" % [suffixe, l.text])
	# Chaque cible cliquable (bouton ou zone-lien) fait au moins 24 px affichés.
	var cibles := 0
	for c: Control in page.find_children("*", "Control", true, false):
		if not (c is BaseButton or c.has_meta("lien_destination")) or not c.is_visible_in_tree(): continue
		cibles += 1
		var cadre := c.get_global_rect().size
		verifier(minf(cadre.x, cadre.y) >= 24.0, "cible d'au moins 24 px%s : %s (%.1f × %.1f)" % [suffixe, c.name, cadre.x, cadre.y])
	verifier(cibles >= 20, "cibles mesurées%s : %d" % [suffixe, cibles])
	var investi := trouver("DirectionLien_Releve")
	verifier(investi != null and investi.get_global_rect().size.y >= 24.0, "« Investi » d'au moins 24 px" + suffixe)
	# Les cartes de la relève dessinent leur texte : il tient dans la carte.
	var regle := trouver("StrategieRegleReleve")
	verifier(regle != null and regle.size.x > 0 and regle.size.y > 0, "règle de la relève dessinée" + suffixe)
	var pastille := page.find_child("ClubDirectionFinance", true, false) as Control
	verifier(pastille != null and not pastille.is_visible_in_tree(), "pastille de trésorerie remplacée par le bandeau" + suffixe)
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		await poser(40)
		verifier(root.get_texture().get_image().save_png(sortie.path_join("%s-%d.png" % [prefixe, taille.x])) == OK, "capture" + suffixe)

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	for taille in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]: await mise_en_page(taille)
	# Chaque chiffre du bandeau et chaque lien ouvre son écran.
	for lien: Array in [["DirectionLien_Tresorerie", "Finances"], ["DirectionLien_Salaires", "Finances"], ["DirectionLien_Projection", "Finances"], ["DirectionLien_Semaines", "Calendrier"], ["StrategieVerdict", "Finances"], ["StrategieCourbe", "Finances"], ["DirectionLien_Releve", "Formation"], ["StrategieCentre", "Formation"], ["StrategieSoins", "Travail du club"], ["StrategieRecettes", "Finances"], ["StrategieFinancesCompletes", "Finances"], ["StrategieDevis", "Club"], ["StrategieConseil", "Club"]]:
		await ouvrir()
		var zone := trouver(lien[0])
		verifier(zone != null, "lien présent : " + str(lien[0]))
		if zone == null: continue
		await clic(zone.get_global_rect().get_center())
		verifier(app.route == lien[1], "%s ouvre %s (écran : %s)" % [lien[0], lien[1], app.route])
	# Liens vers les deux autres onglets ; la pastille de trésorerie y revient.
	for onglet: Array in [["StrategieJalons", 1], ["StrategieSupporters", 2]]:
		await ouvrir()
		await cliquer(onglet[0])
		var pages := trouver("StrategyPages")
		verifier(pages != null and (pages.get_child(onglet[1]) as Control).visible, "%s ouvre l'onglet %d" % [onglet[0], onglet[1]])
		var pastille := trouver("ClubDirectionFinance")
		verifier(pastille != null and pastille.is_visible_in_tree() and not trouver("StrategieFinancesCompletes").is_visible_in_tree(), "en-tête d'origine sur l'onglet %d" % onglet[1])
	# Relève : un clic sur la carte applique le montant.
	await ouvrir()
	var regle := trouver("StrategieRegleReleve")
	await clic(regle.get_global_rect().position + (regle.call("centre_cran", 1) as Vector2))
	await attendre_moteur()
	verifier(int(app.model.clubLife.clubStrategy.finance.academyInvestment) == 4000, "relève appliquée au clic : " + str(app.model.clubLife.clubStrategy.finance.academyInvestment))
	await ouvrir()
	verifier((trouver("club_academy_investment_4000") as Button).disabled, "montant actuel grisé")
	# Partenaire : « Signer » sur la ligne ouvre une petite fenêtre (Léo, 01/01/2027) ; avance encaissée une fois, à « Signer ».
	await ouvrir()
	var fin_avant := prevision("avant signature")
	var avant: float = app.model.finance.cash
	await cliquer("club_sponsor_sign_avance")
	await poser(10)
	var fenetre := app.find_child("PartenaireConfirmation", true, false) as ConfirmationDialog
	verifier(fenetre != null and fenetre.visible, "« Signer » sur la ligne ouvre la petite fenêtre")
	verifier(not app.waiting and app.model.finance.cash == avant, "rien d'encaissé avant « Signer » : %s -> %s" % [avant, app.model.finance.cash])
	if fenetre != null: fenetre.get_cancel_button().pressed.emit()
	await poser(10)
	await attendre_moteur()
	verifier(app.find_child("PartenaireConfirmation", true, false) == null, "« Annuler » ferme la fenêtre")
	verifier(app.model.finance.cash == avant, "rien d'encaissé après « Annuler » : %s -> %s" % [avant, app.model.finance.cash])
	await cliquer("club_sponsor_sign_avance")
	await poser(10)
	fenetre = app.find_child("PartenaireConfirmation", true, false) as ConfirmationDialog
	verifier(fenetre != null and fenetre.visible and app.model.finance.cash == avant, "la petite fenêtre revient, rien d'encaissé")
	if fenetre != null: fenetre.get_ok_button().pressed.emit()
	await attendre_moteur()
	verifier(app.model.finance.cash == avant + 120000, "signature confirmée : %s -> %s" % [avant, app.model.finance.cash])
	await ouvrir()
	verifier(trouver("club_sponsor_sign_avance") == null and (trouver("club_sponsor_sign_prudent") as Button).disabled, "une seule signature : les autres offres sont grisées")
	var fin_apres := prevision("après signature")
	if app.model.clubLife.clubStrategy.finance.get("previsionSaison") is Dictionary:
		verifier(fin_apres > fin_avant, "la signature remonte la prévision de la saison : %s -> %s" % [fin_avant, fin_apres])
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		await poser(40)
		root.get_texture().get_image().save_png(sortie.path_join("strategie-finances-apres-signature.png"))
	print("BUREAU_FINANCIER ", JSON.stringify({"controles": controles, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
