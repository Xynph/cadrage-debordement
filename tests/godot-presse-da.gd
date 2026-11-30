extends SceneTree
# Revue de presse (onglet de Compétitions après « Dans le monde », décision de Léo du 30/11/2026, accord de Léo via le directeur ;
# elle remplace l'écran Presse), carrière Monde réelle : aucun aplat doré hors Continuer (qui porte le seul), aucun bouton sans
# effet, tout est cliquable (article = petite fenêtre, journaliste = sa fiche), Échap ferme la petite fenêtre avant le menu,
# plus d'entrée Presse ni d'onglet Portraits, aucune pastille d'effet ni mot de tonalité rattaché à un article.
const Flow = preload("helpers/contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 6) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func finish() -> void:
	print("REVUE DE PRESSE : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func windows(node: Node) -> Array:
	var found: Array = []
	for child in node.get_children():
		if child is Window and child.visible and not child.is_queued_for_deletion(): found.append(child)
		found.append_array(windows(child))
	return found

func page() -> Control:
	return app.find_child("CarnetStandings", true, false) as Control

func visible_buttons() -> Array:
	var found: Array = []
	for button: Button in page().find_children("*", "Button", true, false):
		if button.is_visible_in_tree(): found.append(button)
	return found

func fill_of(button: Button, state: String) -> Color:
	var style := button.get_theme_stylebox(state) as StyleBoxFlat
	return style.bg_color if style != null else Color(0, 0, 0, 0)

## Charte finale : aucun aplat doré dans la page (Continuer, dans la coque, porte le seul) ; le texte doré reste permis ;
## aucun bouton visible sans effet.
func check_buttons(label: String) -> void:
	var aplats: Array[String] = []
	var morts: Array[String] = []
	for button: Button in visible_buttons():
		for state in ["normal", "hover", "pressed"]:
			var fond := fill_of(button, state)
			if fond.a > .05 and (fond.is_equal_approx(Charte.OR) or fond.is_equal_approx(Charte.OR_VIF)):
				aplats.append(str(button.name))
				break
		if not button.disabled and button.get_signal_connection_list("pressed").is_empty(): morts.append(str(button.name))
	check(aplats.is_empty(), label + " : aucun aplat doré dans la page, Continuer le porte seul " + str(aplats))
	check(morts.is_empty(), label + " : aucun bouton sans effet " + str(morts))

func click(button: Button) -> void:
	var nom := str(button.name)
	button.pressed.emit()
	await settle(8)
	check(windows(app).is_empty(), "Aucune fenêtre système après le clic sur " + nom)

func petite_fenetre(nom: String) -> Control:
	var f := app.find_child(nom, true, false) as Control
	return f if f != null and f.is_inside_tree() and not f.is_queued_for_deletion() else null

func fermer_petite_fenetre() -> bool:
	return load("res://ui/petite_fenetre.gd").fermer_derniere(app.get_tree())

## Contrôles de lisibilité : cibles d'au moins 24 px et textes d'au moins 11 px (720p compris).
func check_tailles(label: String) -> void:
	var trop_petits: Array[String] = []
	for button: Button in visible_buttons():
		var r := button.get_global_rect()
		if r.size.y < 24.0 or r.size.x < 24.0: trop_petits.append("%s %s" % [button.name, str(r.size)])
	check(trop_petits.is_empty(), label + " : cibles cliquables d'au moins 24 px " + str(trop_petits.slice(0, 4)))
	var mini := 99
	for etiquette: Label in page().find_children("*", "Label", true, false):
		if etiquette.is_visible_in_tree(): mini = mini if etiquette.get_theme_font_size("font_size") >= mini else etiquette.get_theme_font_size("font_size")
	check(mini >= 11, label + " : textes d'au moins 11 px (%d)" % mini)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()

	# Plus d'écran Presse : ni entrée dans le menu, ni onglet Portraits ; l'ancienne route ouvre l'onglet de Compétitions.
	check(app.find_child("Nav_Presse", true, false) == null, "Aucune entrée Presse dans le menu de gauche")
	app.management_ui.erase("revue")
	app._navigate("Presse")
	await settle(10)
	check(app.route == "Classements", "L'ancienne route Presse ouvre Compétitions (%s)" % app.route)
	check(page() != null and page().find_child("CompetitionRevue", true, false) != null, "L'onglet « Revue de presse » existe dans Compétitions")
	if page() == null: return finish()
	var monde := page().find_child("CompetitionMonde", true, false) as Control
	var revue := page().find_child("CompetitionRevue", true, false) as Control
	check(monde != null and revue != null and revue.position.x > monde.position.x, "« Revue de presse » vient après « Dans le monde »")
	check(page().find_child("RevuePapier", true, false) != null, "La feuille de journal est affichée")
	check(page().find_child("PressTabs", true, false) == null and page().find_child("PressCanvasTab2", true, false) == null and page().find_children("PressPerson_*", "Button", true, false).is_empty(), "Plus d'onglet Portraits ni de relations avec les journalistes")
	check_buttons("Journal")
	check_tailles("Journal 1080p")
	# Les noms de clubs de la feuille sont des liens (fiche du club) : même contrôle que l'ancien journal, sur la nouvelle page.
	var clubs: Array = []
	for bouton: Button in visible_buttons():
		if str(bouton.get_meta("entity_kind", "")) == "club": clubs.append(bouton)
	check(not clubs.is_empty(), "Les noms de clubs du journal sont des liens")
	if not clubs.is_empty():
		await click(clubs[0])
		check(app.route != "Classements", "Clic sur un club : on change d'écran (" + str(app.route) + ")")
		app._navigate("Presse")
		await settle(10)
	# Rien ne dit à quoi touche un article : ni mot de tonalité, ni pastille d'effet, ni relation.
	var interdits := ["Tendue", "Neutre", "Fraîche", "Relation", "Portraits", "Effet", "Direction +", "Médias +", "Pression +", "Supporters +"]
	for etiquette: Label in page().find_children("*", "Label", true, false):
		for mot: String in interdits: check(not etiquette.text.contains(mot), "Aucun mot d'effet ou de relation « %s » (%s)" % [mot, etiquette.text])
	check(page().find_children("*Confirm*", "Button", true, false).is_empty() and page().find_children("*Valider*", "Button", true, false).is_empty(), "Aucun bouton Confirmer ni Valider")

	# Un article : petite fenêtre ; Échap la ferme et laisse l'écran (pas de menu) ; la fiche du journaliste s'ouvre depuis la fenêtre.
	var une := page().find_child("RevueUne", true, false) as Button
	check(une != null, "La une est cliquable")
	if une != null:
		await click(une)
		check(petite_fenetre("RevueArticle") != null, "Le clic sur la une ouvre la petite fenêtre de l'article")
		var fenetre := petite_fenetre("RevueArticle")
		check(fenetre != null and fenetre.find_child("ArticleJournaliste", true, false) != null, "Le nom du journaliste est cliquable dans l'article")
		var suivant := fenetre.find_child("ArticleSuivant", true, false) as Button if fenetre != null else null
		if suivant != null:
			await click(suivant)
			check(petite_fenetre("RevueArticle") != null, "L'article suivant remplace la fenêtre")
		var nom := petite_fenetre("RevueArticle").find_child("ArticleJournaliste", true, false) as Button if petite_fenetre("RevueArticle") != null else null
		if nom != null:
			await click(nom)
			check(petite_fenetre("RevueJournaliste") != null, "Le nom du journaliste ouvre sa fiche")
			check(fermer_petite_fenetre(), "Échap ferme la fiche du journaliste")
			await settle(4)
			check(petite_fenetre("RevueJournaliste") == null, "La fiche est fermée")
		fermer_petite_fenetre()
		await settle(4)
		check(petite_fenetre("RevueArticle") == null and app.route == "Classements", "Échap ferme l'article sans quitter l'écran")
	# Signatures : chaque nom ouvre la fiche du journaliste.
	var signatures := page().find_children("RevueSignature_*", "Button", true, false)
	check(signatures.size() >= 2, "Les signatures sont cliquables (%d)" % signatures.size())
	if not signatures.is_empty():
		await click(signatures[0])
		check(petite_fenetre("RevueJournaliste") != null, "Une signature ouvre la fiche du journaliste")
		fermer_petite_fenetre()
		await settle(4)
	# Historique : archives par semaine, article cliquable.
	await click(page().find_child("RevueVueHistorique", true, false))
	check(page().find_child("RevueArchives", true, false) != null, "L'Historique affiche les archives du club")
	check_buttons("Historique")
	check_tailles("Historique 1080p")
	var archives := page().find_children("RevueArchive_*", "Button", true, false)
	if not archives.is_empty():
		await click(archives[0])
		check(petite_fenetre("RevueArticle") != null, "Un article des archives ouvre sa petite fenêtre")
		fermer_petite_fenetre()
		await settle(4)
	# Retour au Journal ; 1280 × 720 : même feuille, cibles de 24 px.
	await click(page().find_child("RevueVueJournal", true, false))
	root.size = Vector2i(1280, 720)
	await settle(10)
	# Fenêtre réduite sans reconstruction de la page : les cibles (onglets, pastilles, liens de l'en-tête) restent d'au moins 24 px.
	if page() != null: check_tailles("Journal 720p (fenêtre réduite)")
	app._navigate("Presse")
	await settle(10)
	check(page() != null and page().find_child("RevuePapier", true, false) != null, "1280x720 : la feuille de journal est affichée")
	if page() != null: check_tailles("Journal 720p")
	root.size = Vector2i(1920, 1080)
	await settle(10)
	app._navigate("Presse")
	await settle(10)
	check_tailles("Journal 1080p (retour)")
	app.management_ui.competition.tab = "league"
	finish()
