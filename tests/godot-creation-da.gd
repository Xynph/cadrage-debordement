extends SceneTree
## Création de carrière, étape « 1 Club » (DA du 19/11/2026 ; liste à lignes, option A choisie par Léo le 01/12/2026),
## Godot réel + worker réel, carrière Monde :
## - barre haute (← Accueil, fil 1 Club › 2 Carrière, Personnalisation, emplacement de Gabi), titre, pays, championnats ;
## - liste à lignes (Niveau, Trésorerie, conseil) triable et filtrable, panneau du club choisi (rangs, conseil, président) ;
## - l'or n'est porté que par l'action principale « Continuer avec … » (seule exception hors coque) ;
## - tout ce qui a l'air cliquable agit (sélection, tri, onglet, lien, écran suivant) ; aucune petite fenêtre ;
## - 1280 × 720 : toute la division reste visible, l'action reste dans la fenêtre, la page ne défile pas.
## - niveau du club en palier écrit (notation façon FM), jamais la note moyenne chiffrée ;
## - clic maintenu ou bref pendant l'estimation de la vitesse : jamais perdu, agit une seule fois, étoiles remplies ;
## - option « Qualités des joueurs » : Précises par défaut, un clic choisit « En fourchette », sauvegardée dans la carrière
##   créée (qualités de nos joueurs en fourchette sur la fiche).
## Imprime une ligne CREATION_DA {checks, failures}. Captures (rendu graphique) : CD_CREATION_DA_CAPTURES=<dossier>.
const Charte = preload("res://ui/charte.gd")
const Entry = preload("res://ui/entry_screens.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Flow = preload("helpers/contextual_flow.gd")
const LeagueDetail = preload("res://ui/league_detail_view.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_CREATION_DA_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	var calm := 0
	while calm < 20 and Time.get_ticks_msec() < until:
		calm = 0 if app.waiting or not app.queued_action.is_empty() else calm + 1
		await process_frame
	app.timer.stop()
	await settle()

func node(name: String) -> Control:
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null

func press(name: String) -> void:
	var button := node(name) as BaseButton
	check(button != null and button.is_visible_in_tree() and not button.disabled, "Commande utilisable · " + name)
	if button == null or button.disabled: return
	button.pressed.emit()
	await settle()
	await wait_engine()

## Vraie touche Échap (appui puis relâchement), comme au clavier.
func echap() -> void:
	for appui in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = appui
		root.push_input(event, true)
		await process_frame
	await settle()
	await wait_engine()

func souris(position: Vector2, appui: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = appui
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if appui else 0
	event.position = position
	event.global_position = position
	root.push_input(event, true)

func glisser(position: Vector2, tenu: bool) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if tenu else 0
	event.position = position
	event.global_position = position
	root.push_input(event, true)

## Vraie souris sur `name` pendant que le moteur estime la vitesse (étoiles encore vides). L'envoi et l'appui ont lieu
## dans la même image : la réponse arrive forcément après l'appui, quelle que soit la durée de la mesure.
## "tenu" : relâché après la réponse ; "glisse" : relâché hors du bouton ; "bref" : relâché avant la réponse.
func clic_pendant_estimation(name: String, geste: String) -> void:
	# Copie : le modèle affiché est aussi la base des réponses partielles du pont, qu'il ne faut pas retoucher.
	app.model = app.model.duplicate(true)
	app.model.get("meta", {}).erase("leagueBenchmark")
	app.management_ui.erase(LeagueDetail.CACHE)
	app.management_ui[LeagueDetail.REQUESTED] = true
	app._render(false)
	await settle()
	var button := node(name) as BaseButton
	check(button != null and button.is_visible_in_tree() and not button.disabled, "Commande utilisable · " + name)
	if button == null or button.disabled: return
	var etoiles := node("LeagueDetailStars")
	check(etoiles != null and int(etoiles.get_meta("stars", -1)) == 0, "Étoiles vides avant l'estimation · " + geste)
	var coups := [0]
	button.pressed.connect(func() -> void: coups[0] += 1)
	var centre := button.get_global_rect().get_center()
	glisser(centre, false)
	check(app._command("league_benchmark", LeagueDetail.machine()), "Estimation demandée · " + geste)
	souris(centre, true)
	if geste == "bref": souris(centre, false)
	var until := Time.get_ticks_msec() + 120000
	while app.waiting and app.last_command == "league_benchmark" and Time.get_ticks_msec() < until: await process_frame
	for frame in 3: await process_frame
	if geste == "tenu": souris(centre, false)
	elif geste == "glisse":
		glisser(Vector2(2, 2), true)
		souris(Vector2(2, 2), false)
	for frame in 3: await process_frame
	check(coups[0] == (0 if geste == "glisse" else 1), "Clic %s pendant l'estimation sur %s : %d action(s)" % [geste, name, coups[0]])
	await wait_engine()
	# La carrière créée a quitté la création : la page restée sous la scène du club ne compte plus.
	if app.route == "Création" and node("LeagueDetailStars") != null: check(int(node("LeagueDetailStars").get_meta("stars", 0)) > 0, "Étoiles remplies après l'estimation · " + geste)

## Vraie souris sur « Continuer avec … » pendant l'arrivée de l'aperçu du club (demandé par la page elle-même) :
## "tenu" : relâché après la réponse ; "glisse" : relâché hors du bouton ; "bref" : relâché avant la réponse.
## Le clic agit une seule fois (l'étape 2 s'ouvre), jamais perdu parce que la réponse a reconstruit le bouton.
func clic_pendant_apercu(geste: String) -> void:
	var Kit = load("res://ui/creation_options/kit.gd")
	app.management_ui.erase(Entry.CREATION_STEP)
	app._render(false)
	await settle()
	await wait_engine()
	var bouton := node("CreationNext") as BaseButton
	check(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, "Commande utilisable · CreationNext (aperçu, %s)" % geste)
	if bouton == null or bouton.disabled: return
	var club := int(app.management_ui.get(Entry.CREATION_SELECTION, -1))
	var centre := bouton.get_global_rect().get_center()
	app.management_ui.erase(Kit.PREVIEW_CACHE)
	app.management_ui.erase(Kit.PREVIEW_REQUESTED)
	app.management_ui.erase(Kit.PREVIEW_FAILED)
	app.model = app.model.duplicate(true)
	app.model.get("meta", {}).erase("clubPreview")
	app.last_command = ""
	# La page vient d'être construite et mise en page : la demande part à la fin de l'image, l'appui est déjà posé.
	Kit.request_preview(app, club)
	glisser(centre, false)
	souris(centre, true)
	if geste == "bref": souris(centre, false)
	var until := Time.get_ticks_msec() + 120000
	while not (app.last_command == "club_preview" and not app.waiting) and Time.get_ticks_msec() < until: await process_frame
	for frame in 3: await process_frame
	check(geste == "bref" or app.last_command == "club_preview", "Aperçu du club reçu · " + geste)
	if geste == "tenu": souris(centre, false)
	elif geste == "glisse":
		glisser(Vector2(2, 2), true)
		souris(Vector2(2, 2), false)
	for frame in 3: await process_frame
	var ouverte := str(app.management_ui.get(Entry.CREATION_STEP, "")) == "carriere"
	check(ouverte == (geste != "glisse"), "Clic %s pendant l'aperçu sur CreationNext : étape 2 %s (club %d)" % [geste, "ouverte" if ouverte else "fermée", club])
	await wait_engine()
	check(geste != "tenu" or str(app.management_ui.get(Entry.CREATION_STEP, "")) == "carriere", "Clic tenu : l'étape 2 reste ouverte après la réponse")

## Défis de départ (start_challenges) demandés par la page pendant un clic tenu sur « Continuer avec … » : leur réponse
## ne reconstruit pas la page sous la souris, le clic agit une seule fois au relâchement (l'étape 2 s'ouvre).
func clic_tenu_pendant_defis() -> void:
	var Defis = load("res://ui/creation_options/defis.gd")
	app.management_ui.erase(Entry.CREATION_STEP)
	app._render(false)
	await settle()
	await wait_engine()
	var bouton := node("CreationNext") as BaseButton
	check(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, "Commande utilisable · CreationNext (défis, tenu)")
	if bouton == null or bouton.disabled: return
	var coups := [0]
	bouton.pressed.connect(func() -> void: coups[0] += 1)
	var centre := bouton.get_global_rect().get_center()
	app.management_ui.erase(Defis.CACHE)
	app.management_ui.erase(Defis.DEMANDE)
	app.model = app.model.duplicate(true)
	app.model.get("meta", {}).erase("startChallenges")
	app.last_command = ""
	Defis.demander(app)
	glisser(centre, false)
	souris(centre, true)
	var until := Time.get_ticks_msec() + 120000
	while not (app.last_command == "start_challenges" and not app.waiting) and Time.get_ticks_msec() < until: await process_frame
	for frame in 3: await process_frame
	check(app.last_command == "start_challenges", "Défis de départ reçus pendant l'appui")
	check(is_instance_valid(bouton) and bouton.is_inside_tree(), "Clic tenu : le bouton n'est pas reconstruit par la réponse des défis")
	souris(centre, false)
	for frame in 3: await process_frame
	check(coups[0] == 1, "Clic tenu pendant les défis de départ : %d action(s)" % coups[0])
	check(str(app.management_ui.get(Entry.CREATION_STEP, "")) == "carriere", "Clic tenu pendant les défis : l'étape 2 s'ouvre")
	await wait_engine()

## L'aperçu d'un club arrive pendant l'appui, puis on change de club avant le relâchement : l'aperçu de l'ancien club
## n'est jamais affiché pour le nouveau.
func changer_de_club_pendant_apercu() -> void:
	var Kit = load("res://ui/creation_options/kit.gd")
	app.management_ui.erase(Entry.CREATION_STEP)
	app._render(false)
	await settle()
	await wait_engine()
	var bouton := node("CreationNext") as BaseButton
	if bouton == null or bouton.disabled:
		check(false, "Commande utilisable · CreationNext (changement de club)")
		return
	var ancien := int(app.management_ui.get(Entry.CREATION_SELECTION, -1))
	var nouveau := -1
	for candidat: Dictionary in app.pack_manager.creation_catalogue():
		if int(candidat.id) != ancien: nouveau = int(candidat.id); break
	check(nouveau != -1, "Un second club existe pour le changement")
	var centre := bouton.get_global_rect().get_center()
	app.management_ui.erase(Kit.PREVIEW_CACHE)
	app.management_ui.erase(Kit.PREVIEW_REQUESTED)
	app.management_ui.erase(Kit.PREVIEW_FAILED)
	app.model = app.model.duplicate(true)
	app.model.get("meta", {}).erase("clubPreview")
	app.last_command = ""
	Kit.request_preview(app, ancien)
	glisser(centre, false)
	souris(centre, true)
	var until := Time.get_ticks_msec() + 120000
	while not (app.last_command == "club_preview" and not app.waiting) and Time.get_ticks_msec() < until: await process_frame
	for frame in 3: await process_frame
	check(is_instance_valid(bouton) and bouton.is_inside_tree(), "Changement de club : le bouton tenu n'est pas reconstruit par l'aperçu de l'ancien club")
	var coups := [0]
	if is_instance_valid(bouton): bouton.pressed.connect(func() -> void: coups[0] += 1)
	app.management_ui[Entry.CREATION_SELECTION] = nouveau
	souris(centre, false)
	for frame in 3: await process_frame
	check(coups[0] == 1, "Changement de club pendant l'appui : le clic agit une fois (%d)" % coups[0])
	var affiche: Dictionary = Kit.preview(app, nouveau)
	check(affiche.is_empty() or int(affiche.get("club", -1)) == nouveau, "Changement de club pendant l'appui : aperçu du nouveau club, jamais de l'ancien (%d)" % int(affiche.get("club", -1)))
	var meta: Variant = app.model.get("meta", {})
	var vivant: Variant = meta.get("clubPreview") if meta is Dictionary else null
	check(not (vivant is Dictionary) or int(vivant.get("club", -1)) != ancien or Kit.preview(app, nouveau).is_empty(), "Changement de club : l'aperçu de l'ancien club ne passe pas pour celui du nouveau")
	check(int(app.management_ui.get(Entry.CREATION_SELECTION, -1)) == nouveau, "Changement de club : le nouveau club reste choisi")
	await wait_engine()
	check(int(app.management_ui.get(Entry.CREATION_SELECTION, -1)) == nouveau, "Changement de club : le nouveau club reste choisi après la réponse")
	check(Kit.preview(app, nouveau).is_empty() or int(Kit.preview(app, nouveau).get("club", -1)) == nouveau, "Changement de club : aperçu affiché cohérent après la réponse")

func etape_carriere() -> bool:
	return app.route == "Création" and app.find_child("CreationCareerOptions", true, false) != null

func etape_club() -> bool:
	return app.route == "Création" and node("CreationClubGrid") != null and app.find_child("CreationCareerOptions", true, false) == null

## Les deux entrées de création empruntent la même page et restent dans la portée nouvelle carrière.
func ouvrir_personnalisation(etape: String) -> void:
	var lien := node("CreationManagePacks") as Button
	check(lien != null and lien.text == "Personnalisation", etape + " : lien « Personnalisation »")
	await press("CreationManagePacks")
	var tabs := node("PreferencesTabs") as TabContainer
	check(app.route == "Création" and node("AccueilSousPage_parametres") != null and tabs != null and node("PackBack") == null,
		etape + " : page commune des Paramètres, sans atelier autonome")
	check(tabs != null and tabs.get_tab_title(tabs.current_tab) == "Personnalisation" and node("PackImportZip") != null,
		etape + " : bon onglet et action d’import disponibles")
	check(app.pack_manager.accueil_scope() == "creation" and app.pack_manager.accueil_packs_visible(),
		etape + " : l’import cible la nouvelle carrière")
	var retour := node("AccueilRetour") as Button
	check(retour != null and retour.text == "← " + etape, etape + " : le bouton nomme l’étape de retour")

func personnalisation_club() -> void:
	var search := node("CreationSearch") as LineEdit
	var club := int(app.management_ui.get(Entry.CREATION_SELECTION, -1))
	var division: String = app.club_division
	var carte := node("CreationClub%d" % club)
	check(carte != null and search != null, "Club : une sélection et un champ de recherche à conserver")
	if carte == null or search == null: return
	search.text = str(carte.accessibility_name).left(4)
	search.text_changed.emit(search.text)
	await settle()
	search.grab_focus()
	search.caret_column = 3
	search.select(0, 2)
	var texte := search.text
	var curseur := search.caret_column
	var avant := cards().map(func(c: Control) -> Array: return [str(c.name), c.visible])
	for clavier in [false, true]:
		await ouvrir_personnalisation("Club")
		if clavier: await echap()
		else: await press("AccueilRetour")
		search = node("CreationSearch") as LineEdit
		check(etape_club() and int(app.management_ui.get(Entry.CREATION_SELECTION, -1)) == club and app.club_division == division,
			"Club : étape, sélection et championnat conservés")
		check(cards().map(func(c: Control) -> Array: return [str(c.name), c.visible]) == avant and node("CreationPagination") == null,
			"Club : mêmes lignes, même ordre et même filtrage")
		check(search != null and search.text == texte and search.has_focus() and search.caret_column == curseur
			and search.get_selection_from_column() == 0 and search.get_selection_to_column() == 2,
			"Club : recherche, focus, curseur et sélection restaurés")
		if not etape_club(): return
	search.text = ""
	search.text_changed.emit(search.text)

func personnalisation_carriere() -> void:
	await press("CreationQualites_fourchette")
	await press("CreationLeaguePreset_own")
	var club := int(app.management_ui.get(Entry.CREATION_SELECTION, -1))
	var detail: Array = app.management_ui.get(LeagueDetail.SELECTION, []).duplicate()
	var options := node("CreationQualites_fourchette") as Button
	var defile := node("CreationCareerOptionsScroll") as ScrollContainer
	check(options != null and defile != null and not detail.is_empty(), "Carrière : options saisies et zone de défilement")
	if options == null or defile == null: return
	options.grab_focus()
	await process_frame
	defile.scroll_vertical = 96
	app.entry_scroll.scroll_vertical = 12
	var position := defile.scroll_vertical
	var position_page: int = app.entry_scroll.scroll_vertical
	check(position_page > 0, "Carrière : défilement de la page non nul avant le retour")
	for clavier in [false, true]:
		await ouvrir_personnalisation("Carrière")
		if clavier: await echap()
		else: await press("AccueilRetour")
		options = node("CreationQualites_fourchette") as Button
		defile = node("CreationCareerOptionsScroll") as ScrollContainer
		check(etape_carriere() and int(app.management_ui.get(Entry.CREATION_SELECTION, -1)) == club, "Carrière : étape et club conservés")
		check(app.management_ui.get("creation_qualites") == "fourchette" and app.management_ui.get(LeagueDetail.SELECTION) == detail
			and options != null and options.button_pressed, "Carrière : qualités et championnats suivis conservés et affichés")
		check(options != null and options.has_focus() and defile != null and defile.scroll_vertical == position
			and app.entry_scroll.scroll_vertical == position_page,
			"Carrière : focus et défilement restaurés")
		if not etape_carriere(): return
	# Même projection Monde, avec le club choisi devenu indisponible après la visite.
	await ouvrir_personnalisation("Carrière")
	if node("AccueilRetour") == null: return
	var catalogue: Array = app.model.meta.champCatalogue
	app.model.meta.champCatalogue = catalogue.filter(func(c: Dictionary) -> bool: return int(c.id) != club)
	await press("AccueilRetour")
	check(etape_club() and not app.management_ui.has(Entry.CREATION_SELECTION) and app.last_error.is_empty(),
		"Carrière : un club devenu indisponible ramène au choix du club, sans erreur")
	app.model.meta.champCatalogue = catalogue
	app._render()
	await settle()

## Échap à la création : petite fenêtre d'abord, puis étape 2 vers l'étape 1 (club gardé).
func echap_creation() -> void:
	await personnalisation_club()
	var club := int(app.management_ui.get(Entry.CREATION_SELECTION, -1))
	await press("CreationStepCareer")
	check(etape_carriere(), "Étape 2 ouverte avant Échap")
	var calque := Control.new()
	app.add_child(calque)
	load("res://ui/petite_fenetre.gd").enregistrer(calque)
	await echap()
	check(etape_carriere() and not is_instance_valid(calque), "Échap ferme d'abord la petite fenêtre, sans quitter l'étape 2")
	await echap()
	check(etape_club(), "Échap à l'étape 2 : retour à l'étape 1 (" + app.route + ")")
	check(int(app.management_ui.get(Entry.CREATION_SELECTION, -1)) == club, "Échap à l'étape 2 : le club choisi est gardé")
	if app.route != "Création":
		app._navigate("Création")
		await settle()

## « Sélection seule » : un seul écran, un seul Échap mène à l'Accueil, même avec une étape 2 restée en mémoire.
func echap_selection_seule() -> void:
	Entry.begin_creation(app)
	await settle()
	await wait_engine()
	check(node("CreationCareerRole") != null, "Menu du rôle présent")
	app.management_ui["creation_role"] = "nation"
	app.management_ui[Entry.CREATION_STEP] = "carriere"
	app._render()
	await settle()
	await wait_engine()
	check(node("CreationBackToClubs") == null, "Sélection seule : écran unique")
	# Page à la charte (27/12/2026) : une ligne par sélection, un clic la choisit, le bouton du dossier la nomme.
	var equipes: Array = app.model.get("international", {}).get("teams", [])
	var grille := node("CreationNationGrid")
	check(grille != null and grille.get_child_count() == equipes.size() and not equipes.is_empty(), "Sélection seule : une ligne par sélection (%d)" % equipes.size())
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1.0)
	for nation: String in ["FRA", "JPN"]:
		var ligne := node("CreationNation_" + nation) as Button
		check(ligne != null and not ligne.disabled, "Sélection seule : ligne " + nation)
		if ligne == null: continue
		ligne.pressed.emit()
		await settle()
		await wait_engine()
		var equipe: Dictionary = equipes.filter(func(t: Dictionary) -> bool: return t.id == nation).front()
		var lancer := node("CreationStart") as Button
		check(str(app.management_ui.get("creation_nation", "")) == nation and lancer != null and not lancer.disabled and lancer.text.contains(str(equipe.name)), "Sélection seule : %s choisie d'un clic" % equipe.name)
		check(lancer != null and ecran.encloses(lancer.get_global_rect()), "Sélection seule : bouton de départ entier à l'écran")
	check(node("CreationVaryCurrent") is CheckBox and node("CreationStepCareer") == null, "Sélection seule : niveau de départ réglable, dernière étape du fil")
	await echap()
	check(app.route == "Accueil", "Sélection seule : Échap mène à l'Accueil (" + app.route + ")")

func shot(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	await settle()
	check(root.get_texture().get_image().save_png(capture_dir.path_join(name + ".png")) == OK, "Capture " + name)

func windows() -> Array:
	return app.find_children("*", "Window", true, false).filter(func(w: Node) -> bool: return (w as Window).visible and not w is PopupMenu)

func close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < .01 and absf(a.g - b.g) < .01 and absf(a.b - b.b) < .01

func gold_on(control: Control) -> bool:
	var tones: Array[Color] = []
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		if control.has_theme_color_override(key): tones.append(control.get_theme_color(key))
	for key in ["normal", "hover", "pressed", "focus", "disabled", "panel"]:
		if control.has_theme_stylebox_override(key):
			var box := control.get_theme_stylebox(key) as StyleBoxFlat
			if box != null: tones.append_array([box.bg_color, box.border_color])
	for tone in tones:
		for reference: Color in [Charte.OR, Charte.OR_VIF]:
			if close(tone, reference) and tone.a > .05: return true
	return false

func cards() -> Array:
	var grid := node("CreationClubGrid") as GridContainer
	return grid.get_children() if grid != null else []

func cash(card: Node) -> float:
	var club: Dictionary = {}
	var id := int(str(card.name).trim_prefix("CreationClub"))
	for candidate: Dictionary in app.pack_manager.creation_catalogue():
		if int(candidate.id) == id: club = candidate
	return float(club.get("cashMillions", 0))

func division_fits(context: String) -> void:
	var scroll := node("CreationClubsScroll") as ScrollContainer
	check(scroll != null and scroll.size.y >= 200, "Grille de clubs à hauteur utile · " + context)
	if scroll == null: return
	for card: Control in cards():
		check(scroll.get_global_rect().grow(1).encloses(card.get_global_rect()), "Carte %s visible sans défilement · %s" % [card.name, context])
	var start := node("CreationNext")
	check(start != null and root.get_visible_rect().grow(1).encloses(start.get_global_rect()), "Action principale dans la fenêtre · " + context)
	check(app.entry_scroll == null or not (app.entry_scroll as ScrollContainer).get_v_scroll_bar().visible, "La page ne défile pas · " + context)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(not app.model.is_empty(), "Application et catalogue réels prêts")
	Entry.begin_creation(app)
	await settle()
	await wait_engine()
	# --- Cadre : barre haute, titre, pays, championnats ---
	for id in ["CreationTopbar", "CreationBackHome", "CreationSteps", "CreationManagePacks", "CreationGabiSlot", "CreationTitle", "CreationSearch", "CreationCountries", "CreationDivisions", "CreationClubGrid", "CreationDossier", "CreationNext", "CreationFooter"]:
		check(node(id) != null, "Élément présent · " + id)
	check(node("CreationTitle") != null and (node("CreationTitle") as Label).text == "CHOISIR SON CLUB", "Titre « Choisir son club » en capitales")
	check(node("CreationBaseIdentity") == null and node("CreationImportReality") == null, "Le fichier se choisit dans Personnalisation, pas dans la barre")
	check(node("CreationCompetitionSummary") != null and node("CreationClubTitle") == null, "Le championnat est présenté avant le choix d’un club")
	var start := node("CreationNext") as Button
	check(start != null and start.disabled and "Choisis un club" in start.text, "L’action principale dit pourquoi elle est inactive")
	check(node("CreationDefis") != null, "Défis de départ sur une ligne de liens")
	var grid := node("CreationClubGrid") as GridContainer
	# Accord de Léo via le directeur, 01/12 : liste à lignes façon Effectif (option A) au lieu de la grille de cartes.
	check(grid != null and grid.columns == 1 and grid.get_child_count() >= 8, "Liste à lignes : une colonne, une ligne par club")
	check(node("CreationPagination") == null, "Toute la division dans une seule grille")
	division_fits("1920×1080, sans club")
	await shot("02-creation-1920-championnat")
	# --- Tri : Trésorerie ---
	await press("CreationSort_tresorerie")
	var ordered := cards()
	var sorted_ok := ordered.size() >= 2
	for index in range(1, ordered.size()):
		if cash(ordered[index - 1]) < cash(ordered[index]): sorted_ok = false
	check(sorted_ok, "Le tri Trésorerie range les cartes de la plus riche à la plus modeste")
	check((node("CreationSort_tresorerie") as Button).button_pressed and "▾" in (node("CreationSort_tresorerie") as Button).text, "Le tri actif est marqué par un état et un symbole")
	await press("CreationSort_niveau")
	# --- Recherche (filtre en place) ---
	var first: Button = cards()[0]
	var name_text := str(first.accessibility_name)
	var search := node("CreationSearch") as LineEdit
	search.text = name_text.substr(0, 5)
	search.text_changed.emit(search.text)
	await settle()
	var query := name_text.substr(0, 5).to_lower()
	check(first.visible and cards().all(func(card: Control) -> bool: return not card.visible or str(card.get_meta("recherche", "")).to_lower().contains(query)), "La recherche ne garde que les clubs qui correspondent")
	search.text = "zzzzqx"
	search.text_changed.emit(search.text)
	await settle()
	check(node("CreationSearchEmpty").visible and cards().all(func(card: Control) -> bool: return not card.visible), "Recherche vide : « Aucun club ne correspond »")
	await press("CreationSearchClear")
	check(cards().all(func(card: Control) -> bool: return card.visible) and (node("CreationSearch") as LineEdit).text.is_empty(), "« Effacer la recherche » rend toute la division")
	# --- Choix d'un club ---
	var chosen_id := int(str((cards()[1] as Node).name).trim_prefix("CreationClub"))
	await press("CreationClub%d" % chosen_id)
	check(int(app.management_ui.get(Entry.CREATION_SELECTION, -1)) == chosen_id, "Un clic sur une carte choisit le club")
	check(node("CreationClubTitle") != null and node("CreationRosterSummary") != null and node("CreationStadium") != null, "Le panneau présente le club choisi (bandeau du stade, niveau et rang)")
	var summary := node("CreationRosterSummary")
	check(summary != null and summary.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return " sur " in l.text), "Le niveau porte son rang dans la division")
	# Notation façon FM : le niveau du club est un palier écrit, jamais une note moyenne chiffrée.
	var valeur_niveau := summary.find_child("Valeur", true, false) as Label if summary != null else null
	check(valeur_niveau != null and valeur_niveau.text in Notation.PALIERS and not valeur_niveau.text.replace(",", ".").is_valid_float(), "Niveau du club en palier écrit : " + (valeur_niveau.text if valeur_niveau != null else "absent"))
	# Six noms (décision de Léo, 03/12) : le club est jugé sur son XV, jamais sur la moyenne de tout l'effectif.
	var roster_choisi: Dictionary = load("res://ui/creation_options/kit.gd").club_by_id(app, chosen_id).get("startingRoster", {})
	check(roster_choisi.get("xv") != null and valeur_niveau != null and valeur_niveau.text == str(Notation.palier_groupe(roster_choisi.get("xv")).texte), "Niveau du club jugé sur son XV (%s)" % str(roster_choisi.get("xv")))
	for borne: Array in [[56.9, "Amateur"], [57.0, "Semi-pro"], [69.0, "Professionnel"], [77.5, "Haut niveau"], [84.5, "Élite"], [88.0, "Classe mondiale"]]:
		check(str(Notation.palier_groupe(borne[0]).texte) == borne[1], "Palier à %.1f : %s" % borne)
	check(str(Notation.palier_groupe(1267.0 / 15.0).texte) == "Élite", "Un XV à 1267 points porte le même nom à la création et à l'Effectif")
	var hesitant := Notation.palier({"niveau": 68.9, "largeur": 12.0})
	check(str(hesitant.texte) == "Semi-pro" and int(hesitant.bas) == int(hesitant.haut), "Staff incertain : un seul nom, celui de l'estimation centrale (%s)" % str(hesitant.texte))
	check(not app.root_content.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.begins_with("Entre ")), "Jamais « Entre … et … » à la création")
	check(not app.root_content.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.to_lower() == "note moyenne"), "Plus de « note moyenne » à la création")
	# Cartes du vestiaire (le cadre, le meilleur, la pépite) : note et potentiel en lettre du staff, jamais en chiffre.
	for figure: Node in app.root_content.find_children("CreationFigure_*", "Control", true, false):
		var lettre_carte := str(figure.get_meta("lettre", ""))
		check(lettre_carte != "" and not lettre_carte.is_valid_int(), "Carte du vestiaire : %s en lettre (%s)" % [figure.name, lettre_carte])
	var chosen_card := node("CreationClub%d" % chosen_id)
	check(chosen_card != null and chosen_card.find_child("CreationCardChosen", true, false) != null and chosen_card.find_child("CreationCardMarker", true, false) != null, "La carte choisie porte « ✓ Choisi » et un marqueur incliné (pas la couleur seule)")
	start = node("CreationNext") as Button
	check(start != null and not start.disabled and start.text.begins_with("CONTINUER AVEC"), "« Continuer avec … » s’active")
	# Un chiffre du panneau agit : Trésorerie trie la grille.
	var cash_figure := node("CreationCash")
	if cash_figure != null:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		cash_figure.gui_input.emit(click)
		await settle()
		check(str(app.management_ui.get("creation_tri", "")) == "tresorerie" and (node("CreationSort_tresorerie") as Button).button_pressed, "Le chiffre Trésorerie du panneau trie la grille")
		await press("CreationSort_niveau")
	start = node("CreationNext") as Button
	# --- L'or n'est porté que par l'action principale ---
	var golden: Array[String] = []
	for control: Control in app.root_content.find_children("*", "Control", true, false):
		if control.name != "CreationNext" and gold_on(control): golden.append(str(control.name))
	check(golden.is_empty(), "Aucun or hors de l’action principale : " + ", ".join(golden))
	check(gold_on(start), "L’action principale est en or (seule exception hors coque)")
	# --- Liens du panneau : format, rivalités ---
	var format := node("CreationFormatLink") as Button
	if format != null:
		await press("CreationFormatLink")
		# Accord de Léo via le directeur, 01/12 : plus de mot d'accueil en phrase ; la ligne « Président » le remplace.
		check(node("CreationFormat") != null and node("CreationPresidentWordShort") == null, "« Format de la division et enjeux » s’ouvre en place")
		await press("CreationFormatLink")
		check(node("CreationPresidentWordShort") != null, "Le lien de retour rend la ligne du président")
	await wait_engine()
	var rival: Array = app.root_content.find_children("CreationRivalLink_*", "Button", true, false)
	if not rival.is_empty():
		var rival_id := int(str(rival[0].name).trim_prefix("CreationRivalLink_"))
		await press(str(rival[0].name))
		check(int(app.management_ui.get(Entry.CREATION_SELECTION, -1)) == rival_id and node("CreationClub%d" % rival_id) != null, "Un rival se choisit d’un clic (sa division s’ouvre)")
		if node("CreationClub%d" % chosen_id) != null: await press("CreationClub%d" % chosen_id)
	check(windows().is_empty(), "Aucune petite fenêtre ouverte par la page")
	await shot("02-creation-1920")
	# --- Pays et championnats ---
	var countries: Array = app.root_content.find_children("CreationCountry_*", "Button", true, false)
	for country: Button in countries:
		if country.button_pressed: continue
		var id := str(country.name)
		await press(id)
		check((node(id) as Button).button_pressed and node("CreationCompetitionSummary") != null, "L’onglet pays ouvre son premier championnat · " + id)
		break
	var leagues: Array = app.root_content.find_children("CreationDivision_*", "Button", true, false)
	for league: Button in leagues:
		if league.button_pressed: continue
		var id := str(league.name)
		await press(id)
		check((node(id) as Button).button_pressed and cards().size() > 0, "L’onglet championnat change la grille · " + id)
		break
	if node("CreationCountry_FR") != null and not (node("CreationCountry_FR") as Button).button_pressed: await press("CreationCountry_FR")
	# --- Rôle : menus déroulants, pas de fenêtre ---
	var role := node("CreationCareerRole") as OptionButton
	if role != null:
		check(not role.get_parent() is Window, "Le rôle se choisit dans un menu déroulant de la page")
	# --- Défis de départ : un lien choisit club et défi ---
	var defi: Array = app.root_content.find_children("CreationDefi_*", "Button", true, false)
	if not defi.is_empty():
		await press(str(defi[0].name))
		check(int(app.management_ui.get(Entry.CREATION_SELECTION, -1)) >= 0 and not (node("CreationNext") as Button).disabled, "Un défi de départ choisit son club")
	# --- 1280 × 720 ---
	root.size = Vector2i(1280, 720)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await create_timer(.3).timeout
	await settle(12)
	division_fits("1280×720")
	for card: Control in cards():
		for label: Label in card.find_children("*", "Label", true, false):
			if label.is_visible_in_tree():
				check(card.get_global_rect().grow(1).encloses(label.get_global_rect()), "Le texte « %s » tient dans sa carte à 1280×720" % label.text.left(30))
				check(label.get_theme_font_size("font_size") >= 12, "Corps ≥ 12 px à 1280×720 · " + label.text.left(30))
	await shot("02-creation-1280")
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await create_timer(.3).timeout
	await settle(12)
	# --- Barre haute : Personnalisation, étape suivante, Accueil ---
	if node("CreationNext") != null and (node("CreationNext") as Button).disabled and not cards().is_empty():
		await press(str(cards()[0].name))
	# L'aller-retour de Personnalisation se joue quel que soit l'état du bouton principal, comme avant.
	await ouvrir_personnalisation("Club")
	await press("AccueilRetour")
	check(app.route == "Création", "Retour de Personnalisation vers la création")
	var suivant := node("CreationNext") as Button
	check(suivant != null and not suivant.disabled, "« 2 Carrière » reste accessible après le redimensionnement")
	if node("CreationNext") != null and not (node("CreationNext") as Button).disabled:
		await echap_creation()
		await press("CreationStepCareer")
		check(app.find_child("CreationCareerOptions", true, false) != null, "« 2 Carrière » ouvre les options de carrière")
		await wait_engine()
		var rail_texts: Array = app.root_content.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
		check(rail_texts.has("1  Identité") and rail_texts.has("2  Visage") and rail_texts.has("3  Parcours") and rail_texts.has("4  Personnage") and rail_texts.has("5  Club") and rail_texts.has("6  Carrière") and not rail_texts.has("01  Fichier"), "Le fil de la création devient « 1 Identité › 2 Visage › 3 Parcours › 4 Personnage › 5 Club › 6 Carrière »")
		# La page a un minimum de 720 px : une fenêtre plus basse garantit un défilement à restaurer.
		root.size = Vector2i(1280, 700)
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
		await settle()
		await wait_engine()
		await personnalisation_carriere()
		root.size = Vector2i(1920, 1080)
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
		await settle()
	await press("CreationBackHome")
	check(app.route == "Accueil", "« ← Accueil » revient à l’accueil")
	check(windows().is_empty(), "Aucune petite fenêtre en fin de parcours")
	await echap_selection_seule()
	await qualites_en_fourchette()
	await echap_avec_carriere()
	await dossier_club_monde()
	print("CREATION_DA ", JSON.stringify({"checks": checks, "failures": failures}))
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)

func dossier_club_monde() -> void:
	check(app._has_career() and str(app.model.get("meta", {}).get("edition", "")) == "world-champ",
		"Le dossier est vérifié depuis une carrière Monde chargée")
	Entry.begin_creation(app)
	await wait_engine()
	await press("CreationCountry_FR")
	await press("CreationDivision_elite")
	await press("CreationClub0")
	localisation_dossier("Ville", "Toulouse")
	await press("CreationCountry_JP")
	await press("CreationDivision_jlo-d1")
	await press("CreationClub68")
	localisation_dossier("Région", "Kantō, Japon")
	await press("CreationCountry_FR")
	await press("CreationDivision_nationale")
	await press("CreationClub88")
	localisation_dossier("Région", "Sud-Ouest, France")
	await press("CreationCountry_GB")
	await press("CreationDivision_prem")
	var apercu := await choisir_bath_dossier()
	var fiche: Dictionary = {}
	for club: Dictionary in app.pack_manager.creation_catalogue():
		if int(club.id) == 30:
			fiche = club.get("startingRoster", {})
			break
	if DisplayServer.get_name() != "headless":
		# Comme la capture de référence, fixer la fenêtre de recette aux dimensions demandées.
		var maximiser := Callable(app, "_keep_filled_display")
		if root.size_changed.is_connected(maximiser): root.size_changed.disconnect(maximiser)
		if root.focus_entered.is_connected(maximiser): root.focus_entered.disconnect(maximiser)
		root.mode = Window.MODE_WINDOWED
		root.position = Vector2i.ZERO
	for resolution: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1440, 900), Vector2i(1280, 720)]:
		root.size = resolution
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(resolution)
		app._render()
		await settle(12)
		localisation_dossier("Pays", "Royaume-Uni")
		apercu_bath_affiche(apercu, resolution)
		rangs_dossier(fiche, resolution)
		var liste := node("CreationPalmaresListe")
		var bouton := node("CreationPalmaresBouton") as Button
		var photo := node("CreationPhotoVille")
		if resolution.y == 720:
			check(visible_dossier(bouton) and not bouton.disabled and not visible_dossier(liste) and not visible_dossier(photo),
				"1280×720 : bouton Palmarès sans liste ni photo")
		else:
			check(palmares_club30_visible(liste) and not visible_dossier(bouton) and photo_dossier_entiere(photo),
				"%s : lignes de palmarès et photo de ville visibles ensemble" % resolution)
		geometrie_dossier(resolution, bouton if resolution.y == 720 else liste, photo if resolution.y != 720 else null)
		await shot("dossier-monde-%dx%d" % [resolution.x, resolution.y])
		if resolution.y == 900: await dossier_donnees_absentes()
	await fenetre_palmares()
	await dossiers_charges()
	await repli_sans_figer()

## Les dossiers les plus chargés (défi, saison passée, palmarès long) tiennent aussi, palmarès en lignes au-dessus de 720p.
func dossiers_charges() -> void:
	# Le dernier geste du palmarès a quitté le choix du club : repartir de la création.
	Entry.begin_creation(app)
	await wait_engine()
	await press("CreationCountry_FR")
	await press("CreationDivision_elite")
	var defis: Array = app.root_content.find_children("CreationDefi_*", "Button", true, false)
	var catalogue: Array = app.pack_manager.creation_catalogue()
	var toulon := catalogue.find_custom(func(club: Dictionary) -> bool: return str(club.get("name", "")).begins_with("Toulon "))
	check(not defis.is_empty() and toulon >= 0, "Défis de départ et Toulon présents pour les dossiers chargés")
	if defis.is_empty() or toulon < 0: return
	for cas: Array in [["defi", str(defis[0].name)], ["toulon", "CreationClub%d" % int(catalogue[toulon].id)]]:
		for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]:
			root.size = resolution
			if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(resolution)
			# Un second clic sur un défi le désélectionne : repartir sans défi à chaque taille.
			app.management_ui.erase("creation_challenge")
			app._render()
			await settle(12)
			await press(cas[1])
			await wait_engine()
			await settle(12)
			var liste := node("CreationPalmaresListe")
			var palmares: Control = liste if visible_dossier(liste) else node("CreationPalmaresBouton")
			var photo := node("CreationPhotoVille")
			if resolution.y > 720:
				check(visible_dossier(liste), "Dossier chargé %s · %s : palmarès en lignes" % [cas[0], resolution])
			if cas[0] == "defi":
				check(app.root_content.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.ends_with("(défi)")),
					"Dossier chargé défi · %s : le défi reste choisi" % resolution)
			geometrie_dossier(resolution, palmares, photo if visible_dossier(photo) else null)
			await shot("dossier-charge-%s-%dx%d" % [cas[0], resolution.x, resolution.y])

## Photo à son plancher et place toujours insuffisante : le palmarès doit se replier. Largeur 408 : 408 × 0,18 + 1
## n’est pas exact en simple précision.
func repli_sans_figer() -> void:
	var Dossier = load("res://ui/immersive08/creation_dossier_club.gd")
	var lower := ScrollContainer.new()
	var more := VBoxContainer.new()
	var banner := Control.new()
	for i in 3: banner.add_child(Control.new())
	var photo := Control.new()
	photo.name = "CreationPhotoVille"
	photo.custom_minimum_size.y = 200.0
	var liste := Control.new()
	liste.name = "CreationPalmaresListe"
	liste.custom_minimum_size.y = 400.0
	var bouton := Button.new()
	bouton.name = "CreationPalmaresBouton"
	bouton.visible = false
	for enfant: Control in [photo, liste, bouton]: more.add_child(enfant)
	for noeud: Control in [lower, more, banner]: root.add_child(noeud)
	lower.size = Vector2(408, 100)
	more.size = Vector2(408, 10)
	await settle(4)
	for passe in 6:
		Dossier.ajuster(lower, more, banner, null)
		await settle(2)
	check(is_equal_approx(photo.size.x, 408.0) and not liste.visible and bouton.visible,
		"Photo au plancher et place insuffisante : le palmarès se replie (photo %s)" % photo.custom_minimum_size.y)
	for noeud: Control in [lower, more, banner]: noeud.queue_free()
	await settle(2)

func choisir_bath_dossier() -> Dictionary:
	var Kit = preload("res://ui/creation_options/kit.gd")
	var bouton := node("CreationClub30") as BaseButton
	check(visible_dossier(bouton) and not bouton.disabled, "Commande utilisable · CreationClub30")
	if bouton == null or bouton.disabled: return {}
	bouton.pressed.emit()
	await settle()
	# Même échéance et même stabilisation moteur que press(), avec l'état de l'aperçu du club en plus.
	var echeance := Time.get_ticks_msec() + 120000
	var calme := 0
	while Time.get_ticks_msec() < echeance:
		calme = 0 if app.waiting or not app.queued_action.is_empty() else calme + 1
		if calme >= 20 and Kit.preview_state(app, 30) != "pending": break
		await process_frame
	app.timer.stop()
	await settle()
	var apercu: Dictionary = Kit.preview(app, 30)
	check(calme >= 20 and Kit.preview_state(app, 30) == "ready" and int(apercu.get("club", -1)) == 30,
		"Aperçu Monde de Bath reçu avant les contrôles du dossier")
	return apercu

func apercu_bath_affiche(apercu: Dictionary, resolution: Vector2i) -> void:
	var Kit = preload("res://ui/creation_options/kit.gd")
	var president: Variant = apercu.get("president")
	var nom := str(president.get("name", "")).strip_edges() if president is Dictionary else ""
	var etiquette := node("CreationPresidentName") as Label
	check(not nom.is_empty() and nom != "—" and visible_dossier(etiquette) and etiquette.text == nom,
		"%s · le président de Bath porte le nom de l’aperçu moteur" % resolution)
	var bloc := node("CreationRivalsShort")
	var rivaux: Array = apercu.get("rivals", [])
	var visibles := visible_dossier(bloc) and rivaux.size() >= 2
	if visibles:
		for rival: Dictionary in rivaux.slice(0, 4):
			var id := int(rival.get("id", -1))
			var attendu := Kit.club_name(app, id, str(rival.get("name", "")))
			visibles = visibles and not attendu.is_empty() and bloc.find_children("*", "Control", true, false).any(func(repere: Control) -> bool:
				return visible_dossier(repere) and (repere is Button or repere is Label) and repere.get("text") == attendu)
	check(visibles, "%s · noms des rivaux de Bath visibles dans le dossier" % resolution)
	var filtre := node("Filtre_Creation_rivaux") as Button
	check(visible_dossier(filtre) and not filtre.disabled and filtre.text == "Rivaux  2",
		"%s · filtre Rivaux 2 visible et utilisable pour Bath" % resolution)

func visible_dossier(element: Control) -> bool:
	return element != null and element.is_visible_in_tree() and element.size.x > 0 and element.size.y > 0

func palmares_club30_visible(element: Control) -> bool:
	if not visible_dossier(element): return false
	var resultats := element.find_child("CreationHonours", true, false) as Control
	if not visible_dossier(resultats) or resultats.get_child_count() != 3: return false
	var titre_2025 := false
	for index in resultats.get_child_count():
		var panneau := resultats.get_child(index) as PanelContainer
		if not visible_dossier(panneau) or not panneau.has_theme_stylebox_override("panel") or panneau.get_child_count() != 1: return false
		var fond := panneau.get_theme_stylebox("panel") as StyleBoxFlat
		if fond == null or not close(fond.bg_color, Charte.PANNEAU_2 if index % 2 == 0 else Charte.PANNEAU_3) or is_zero_approx(fond.bg_color.a): return false
		var ligne := panneau.get_child(0) as HBoxContainer
		if not visible_dossier(ligne) or ligne.get_child_count() != 3: return false
		var trophee := ligne.get_child(0) as TextureRect
		var competition := ligne.get_child(1) as Label
		var bilan := ligne.get_child(2) as Label
		if not visible_dossier(trophee) or not visible_dossier(competition) or not visible_dossier(bilan): return false
		if trophee.texture == null or competition.text.is_empty() or bilan.text.is_empty(): return false
		if trophee.get_global_rect().end.x > competition.get_global_rect().position.x or competition.get_global_rect().end.x > bilan.get_global_rect().position.x: return false
		if bilan.horizontal_alignment != HORIZONTAL_ALIGNMENT_RIGHT or not is_equal_approx(bilan.get_global_rect().end.x, ligne.get_global_rect().end.x): return false
		titre_2025 = titre_2025 or bilan.text == "7 titres · 2025"
	return titre_2025

func photo_dossier_entiere(photo: Control) -> bool:
	if not visible_dossier(photo) or not bool(photo.get_meta("has_photo", false)) or photo.get_child_count() == 0: return false
	var image := photo.get_child(0) as TextureRect
	var rivaux := node("CreationRivalsShort")
	var format := node("CreationFormatLink")
	var gabi := node("CreationGabiAdvice")
	if not visible_dossier(image) or not visible_dossier(rivaux) or not visible_dossier(format) or not visible_dossier(gabi): return false
	var cadre := photo.get_global_rect()
	return image.texture != null and image.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED and cadre.grow(1).encloses(image.get_global_rect()) \
		and cadre.size.y >= maxf(64.0, cadre.size.x * .18) and rivaux.get_global_rect().end.y <= cadre.position.y \
		and cadre.end.y <= format.get_global_rect().position.y and format.get_global_rect().end.y <= gabi.get_global_rect().position.y

func localisation_dossier(intitule: String, lieu: String) -> void:
	var libelle := node("CreationLocalisation") as Label
	var valeur: Label = null
	if libelle != null and libelle.get_index() + 1 < libelle.get_parent().get_child_count():
		valeur = libelle.get_parent().get_child(libelle.get_index() + 1) as Label
	check(visible_dossier(libelle) and visible_dossier(valeur) and libelle.text.to_lower() == intitule.to_lower() and valeur.text == lieu,
		"Localisation du club · %s %s" % [intitule, lieu])

func rangs_dossier(fiche: Dictionary, resolution: Vector2i) -> void:
	var table := node("CreationComparison") as GridContainer
	var suite := node("CreationNext") as Button
	var structure := visible_dossier(table) and visible_dossier(suite) and table.columns == 3 and table.get_child_count() == 9 \
		and suite.get_global_rect().end.y <= table.get_global_rect().position.y
	check(structure, "%s · deux colonnes de rangs sous Continuer" % resolution)
	for group: Array in [["Atout", "strengthDetail", "Atout actuel", "strengths", Charte.CONDITION, 3], ["Marge", "weaknessDetail", "Marge de progression", "needs", Charte.INTENSIF, 6]]:
		var detail: Dictionary = fiche.get(group[1], {})
		var intitule := table.get_child(int(group[5])) as Control if structure else null
		var poste := str(fiche.get(group[3], "")).strip_edges()
		var libelles: Array = []
		if visible_dossier(intitule):
			for titre: Label in intitule.find_children("*", "Label", false, false):
				if visible_dossier(titre): libelles.append(titre.text)
		check(group[2] in libelles and not poste.is_empty() and poste in libelles, "%s · intitulé et poste du repère %s" % [resolution, group[2]])
		for role: Array in [["Titulaires", "Titulaires", "starters", 1], ["Remplacants", "Remplaçants", "reserves", 2]]:
			var label := node("CreationRang%s%s" % [group[0], role[0]]) as Label
			var colonne := int(role[3])
			var entete := table.get_child(colonne) as Label if structure else null
			var pastille := table.get_child(int(group[5]) + colonne) as PanelContainer if structure else null
			var fond := pastille.get_theme_stylebox("panel") as StyleBoxFlat if visible_dossier(pastille) and pastille.has_theme_stylebox_override("panel") else null
			var teinte: Color = group[4]
			var alignee: bool = visible_dossier(entete) and entete.text == role[1] and visible_dossier(pastille) \
				and visible_dossier(label) and pastille.is_ancestor_of(label) \
				and absf(entete.get_global_rect().get_center().x - pastille.get_global_rect().get_center().x) <= 1.0
			var line: Dictionary = detail.get(role[2], {})
			var rank := int(line.get("rank", 0))
			var total := int(detail.get("clubs", 0))
			var ordinal := "%d%s" % [rank, "er" if rank == 1 else "e"]
			var egalite := " ex æquo" if bool(line.get("tied", false)) else ""
			var texte := "%s%s / %d clubs" % [ordinal, egalite, total]
			check(alignee and rank > 0 and total >= rank and label.text == texte and fond != null \
				and fond.bg_color.a > 0.0 and close(fond.bg_color, Charte.PANNEAU_3.lerp(teinte, .2)),
				"%s · %s · %s · %s" % [resolution, group[0], role[1], texte])

func geometrie_dossier(resolution: Vector2i, palmares: Control, photo: Control) -> void:
	var dossier := node("CreationDossier")
	var suite := node("CreationNext") as Button
	var bas := node("CreationDossierMore") as ScrollContainer
	var page := app.entry_scroll as ScrollContainer
	var fiche_tient := visible_dossier(dossier) and visible_dossier(suite) and visible_dossier(palmares)
	if fiche_tient:
		var cadre := dossier.get_global_rect().grow(1)
		fiche_tient = root.size == resolution and root.get_visible_rect().grow(1).encloses(cadre.grow(-1)) and cadre.encloses(suite.get_global_rect())
		if bas != null:
			var cadre_bas := bas.get_global_rect().grow(1)
			fiche_tient = fiche_tient and cadre_bas.encloses(palmares.get_global_rect())
			if photo != null:
				fiche_tient = fiche_tient and bas.is_ancestor_of(photo) and cadre_bas.encloses(photo.get_global_rect())
		for enfant: Control in dossier.find_children("*", "Control", true, false):
			if enfant.is_visible_in_tree() and (enfant is Label or enfant is BaseButton or enfant == palmares or enfant == photo):
				var rectangle := enfant.get_global_rect()
				fiche_tient = fiche_tient and cadre.encloses(rectangle)
				if bas != null and bas.is_ancestor_of(enfant):
					fiche_tient = fiche_tient and bas.get_global_rect().grow(1).encloses(rectangle)
	check(fiche_tient and not suite.disabled and (bas == null or not bas.get_v_scroll_bar().visible) and (page == null or not page.get_v_scroll_bar().visible),
		"Dossier, palmarès et Continuer en entier, sans défilement · %s" % resolution)

func dossier_donnees_absentes() -> void:
	var catalogue: Array = app.pack_manager.creation_catalogue()
	var index := catalogue.find_custom(func(club: Dictionary) -> bool: return int(club.id) == 30)
	if index < 0:
		check(false, "Club témoin du dossier sans données présent dans le Monde")
		return
	var affiches := visible_dossier(node("CreationComparison")) and palmares_club30_visible(node("CreationPalmaresListe")) and visible_dossier(node("CreationPhotoVille"))
	var original: Dictionary = catalogue[index]
	var incomplet := original.duplicate(true)
	incomplet.erase("history")
	incomplet.erase("startingRoster")
	# L’identifiant du club reste celui de l’aperçu moteur. Seul l’identifiant d’image sort de l’atlas.
	var identite: Dictionary = incomplet.get("presentation", incomplet)
	identite = identite.duplicate()
	identite["id"] = 10000
	identite.erase("photos")
	identite.erase("licensedTerritoryArchive")
	incomplet["presentation"] = identite
	catalogue[index] = incomplet
	app._render()
	await settle()
	var suite := node("CreationNext") as Button
	var bas := node("CreationDossierMore") as ScrollContainer
	check(affiches and node("CreationComparison") == null and node("CreationPalmaresListe") == null
		and node("CreationPalmaresBouton") == null and node("CreationPhotoVille") == null
		and visible_dossier(suite) and not suite.disabled and (bas == null or not bas.get_v_scroll_bar().visible),
		"Sans données : les trois blocs disparaissent et Continuer reste utilisable")
	catalogue[index] = original
	app._render()
	await settle()

func clic_dossier(position: Vector2) -> void:
	souris(position, true)
	await process_frame
	souris(position, false)
	await settle()

func fenetre_palmares() -> void:
	for geste: String in ["✕", "Échap", "clic à côté", "changement de club", "changement d’écran"]:
		var bouton := node("CreationPalmaresBouton") as Button
		if visible_dossier(bouton): await clic_dossier(bouton.get_global_rect().get_center())
		var fenetre := app.find_child("CreationPalmaresFenetre", true, false) as Control
		var fermer := fenetre.find_child("CreationPalmaresFermer", true, false) as Button if fenetre != null else null
		check(palmares_club30_visible(fenetre) and visible_dossier(fermer), "Le bouton ouvre le palmarès avant « %s »" % geste)
		if not visible_dossier(fenetre) or not visible_dossier(fermer): continue
		match geste:
			"✕": await clic_dossier(fermer.get_global_rect().get_center())
			"Échap": await echap()
			"clic à côté": await clic_dossier(Vector2(4, 4))
			"changement de club": await press("CreationClub31")
			"changement d’écran": await press("CreationNext")
		var fermee := not is_instance_valid(fenetre) and app.find_child("CreationPalmaresFenetre", true, false) == null
		if geste == "changement d’écran":
			check(fermee and etape_carriere(), "Le palmarès se ferme en quittant le choix du club")
		elif geste == "changement de club":
			check(fermee and etape_club() and int(app.management_ui.get(Entry.CREATION_SELECTION, -1)) == 31,
				"Le palmarès se ferme quand le club change")
			await choisir_bath_dossier()
		else:
			check(fermee and etape_club() and root.gui_get_focus_owner() == bouton, "« %s » ferme le palmarès et rend le focus au bouton" % geste)

## Une carrière déjà chargée ne change rien à la création : Échap à l'étape 2 revient à l'étape 1.
func echap_avec_carriere() -> void:
	Entry.begin_creation(app)
	await settle()
	await wait_engine()
	var premiere := cards()[0] as Button if not cards().is_empty() else null
	check(premiere != null and app._has_career(), "Création rouverte avec une carrière chargée")
	if premiere == null: return
	await ouvrir_personnalisation("Club")
	await echap()
	check(etape_club() and app._has_career(), "Depuis Club avec une carrière existante, Échap ramène à la création")
	premiere = cards()[0] as Button if not cards().is_empty() else null
	if premiere == null: return
	await press(str(premiere.name))
	for geste in ["tenu", "glisse", "bref"]: await clic_pendant_apercu(geste)
	await clic_tenu_pendant_defis()
	await changer_de_club_pendant_apercu()
	app.management_ui.erase(Entry.CREATION_STEP)
	app._render(false)
	await settle()
	await press("CreationNext")
	await echap()
	check(etape_club() and app.find_child("ImmersivePauseMenu", true, false) == null, "Carrière chargée, étape 2 : Échap revient à l'étape 1, sans menu de pause")
	# Carrière chargée : « Prendre les rênes » demande confirmation ; la fenêtre s'ouvre une fois et reste.
	await press("CreationNext")
	for geste in ["tenu", "bref"]:
		await clic_pendant_estimation("CreationStart", geste)
		check(windows().size() == 1, "Confirmation de remplacement ouverte une seule fois · clic %s (%d)" % [geste, windows().size()])
		app._clear_dialogs()
		await settle()

## Option de nouvelle carrière « Qualités des joueurs » (notation façon FM, 24/11) : deux pilules sur l'écran des options,
## « Précises » par défaut ; un clic sur « En fourchette tant que pas observé » choisit et valide (aucun bouton Confirmer) ;
## la carrière créée garde l'option : nos joueurs, pas encore suivis, montrent leurs qualités en fourchette sur la fiche.
func qualites_en_fourchette() -> void:
	Entry.begin_creation(app)
	await settle()
	await wait_engine()
	var premiere := cards()[0] as Button if not cards().is_empty() else null
	check(premiere != null, "Une carte de club pour la création")
	if premiere == null: return
	await press(str(premiere.name))
	await press("CreationNext")
	check(node("CreationQualitesSection") != null and node("CreationQualites_precises") != null and node("CreationQualites_fourchette") != null, "Option « Qualités des joueurs » : deux pilules")
	check(str(app.management_ui.get("creation_qualites", "precises")) == "precises", "« Précises » par défaut")
	await press("CreationQualites_fourchette")
	check(str(app.management_ui.get("creation_qualites", "")) == "fourchette", "Un clic choisit « En fourchette tant que pas observé »")
	check(node("CreationQualites_fourchette") != null and node("CreationStart") != null, "L’option reste à l’écran, sans bouton Confirmer")
	await shot("creation-qualites-fourchette")
	await clic_pendant_estimation("CreationQualites_fourchette", "glisse")
	await clic_pendant_estimation("CreationQualites_fourchette", "bref")
	await clic_pendant_estimation("CreationStart", "tenu")
	await wait_engine()
	var squad: Array = app.model.get("squad", [])
	check(not squad.is_empty() and squad.all(func(p: Dictionary) -> bool: return p.get("attributesV2Range") is Dictionary and (p.attributesV2Range as Dictionary).size() == 36), "Carrière créée en fourchette : qualités de nos joueurs en fourchette (%d joueurs)" % squad.size())
	if squad.is_empty(): return
	await Flow.settle_club_meetings(app, self, check)
	var joueur: Dictionary = squad[0]
	app.selected_player = str(joueur.id)
	app.set_meta("immersive08_full_player", true)
	app._navigate("Effectif")
	await settle()
	app.selected_player = str(joueur.id)
	app.set_meta("immersive08_full_player", true)
	app._render()
	await settle(12)
	var cellules: Array = app.find_children("PlayerDetailedAttribute_*", "Label", true, false)
	var en_plage := cellules.filter(func(l: Label) -> bool: return bool(l.get_meta("fourchette", false)) and l.text.count("-") == 1)
	check(cellules.size() == 36 and en_plage.size() == 36, "Fiche : les 36 qualités en fourchette (%d / %d)" % [en_plage.size(), cellules.size()])
	var qualites_role: Array = app.find_children("PlayerRoleQuality_*", "Label", true, false)
	check(not qualites_role.is_empty() and qualites_role.all(func(l: Label) -> bool: return l.text.count("-") == 1 and not l.text.is_valid_float()), "Fiche : qualités du rôle en fourchette aussi (%d)" % qualites_role.size())
	var forts: Array = app.find_children("PlayerStrength_*", "Label", true, false)
	check(not forts.is_empty() and forts.all(func(l: Label) -> bool: return l.text.count("-") == 1), "Fiche : points forts en fourchette")
	await shot("fiche-qualites-fourchette")
	# Tout ce qui est calculé à partir des qualités part de la fourchette (vérificateur, 24/11) : qualités reçues = milieu
	# de chaque fourchette (radar, entraînement, Niveau au rôle), notes au poste et au rôle en UNE lettre, l'estimation du
	# staff tirée de ces qualités reçues (décision de Léo du 04/12/2026 « une seule note », accord du directeur : plus de
	# lettre double), ni relevé ni flèches de progression (vraies valeurs au dixième).
	var plages: Dictionary = joueur.get("attributesV2Range", {})
	var valeurs: Dictionary = joueur.get("attributesV2", {})
	check(not plages.is_empty() and plages.keys().all(func(k: String) -> bool: return is_equal_approx(float(valeurs.get(k, -1)), (float(plages[k].min) + float(plages[k].max)) / 2.0)), "Qualités reçues par l’écran = milieu des fourchettes, jamais la vraie valeur")
	var notes_role: Array = app.find_children("PlayerRoleNote_*", "", true, false)
	# Estimation du staff recalculée ici à partir des seules données reçues (Niveau au rôle calculé sur le milieu des
	# fourchettes, erreur fixe du staff pour ce joueur), sans passer par la règle d'affichage.
	var N = preload("res://ui/notation_staff.gd")
	var graine := str(app.model.get("club", {}).get("id", "")) + "|" + str(joueur.get("id", "")) + "|n"
	var estimee := func(base: float) -> String: return N.texte_lettre(N.indice(base + N.erreur(app.model) * N._empreinte(graine), N.reference_effectif(app.model)))
	var roles_recus: Dictionary = joueur.get("niveauCalcule", {}).get("roles", {}) if joueur.get("niveauCalcule") is Dictionary else {}
	var une_lettre := func(n: Node) -> bool:
		var l := str(n.get_meta("lettre", ""))
		var id := str(n.name).trim_prefix("PlayerRoleNote_")
		return l != "" and l in N.LETTRES and not l.contains("/") and not l.contains("?") and roles_recus.has(id) and l == estimee.call(float(roles_recus[id]))
	check(not notes_role.is_empty() and notes_role.all(une_lettre), "Fiche : Niveau au rôle en une seule lettre, l'estimation du staff sur les qualités reçues (%s)" % str(notes_role.map(func(n: Node): return n.get_meta("lettre", ""))))
	check(app.find_children("Fleche_*", "", true, false).is_empty() and joueur.get("fleches") == null, "Fiche : aucune flèche de progression tant que les qualités sont en fourchette")
	var Notation = preload("res://ui/notation_staff.gd")
	var principal: int = int((joueur.get("primaryPositions", [0]) as Array)[0]) if joueur.get("primaryPositions") is Array and not (joueur.primaryPositions as Array).is_empty() else 0
	if principal > 0:
		var montree: String = Notation.texte_note(Notation.lettre_poste(app.model, joueur, principal, true))
		var recue: Variant = (joueur.get("positionRatings", {}) as Dictionary).get(str(principal)) if joueur.get("positionRatings") is Dictionary else null
		var attendue: String = estimee.call(float(recue) + N.decalage_poste(joueur)) if recue is float or recue is int else "(note au poste non reçue)"
		check(montree != "" and montree in N.LETTRES and not montree.contains("/") and not montree.contains("?") and montree == attendue, "Note au poste principal : une seule lettre, l'estimation du staff sur les qualités reçues (%s, attendue %s)" % [montree, attendue])
	# Développement › Progression et radar du comparateur : qualités en fourchette, jamais le milieu écrit comme un chiffre
	# sûr (2e revue du vérificateur, 25/11).
	app.management_ui.immersive_player_tab = 4
	app._render()
	await settle(12)
	var notes_prog: Array = app.find_children("ProgressionNote_*", "Label", true, false)
	check(notes_prog.size() == 36 and notes_prog.all(func(l: Label) -> bool: return bool(l.get_meta("fourchette", false)) and l.text.count("-") == 1), "Progression : les 36 qualités en fourchette (%d)" % notes_prog.size())
	await shot("progression-fourchette")
	app.management_ui.immersive_player_tab = 0
	if squad.size() >= 2:
		app.management_ui.compare = [str(squad[0].id), str(squad[1].id)]
		app._navigate("Effectif")
		await settle()
		load("res://ui/immersive08/comparateur_canvas.gd").ouvrir(app)
		await settle(12)
		var axes_r: Array = app.find_children("RadarAxe*Valeur*", "Label", true, false)
		check(not axes_r.is_empty() and axes_r.all(func(l: Label) -> bool: return bool(l.get_meta("fourchette", false)) and l.text.contains("-")), "Radar du comparateur : axes en fourchette (%s)" % str(axes_r.map(func(l: Label) -> String: return l.text)))
		await shot("radar-fourchette")
		var axe0 := app.find_child("RadarAxe0", true, false) as BaseButton
		check(axe0 != null, "Radar : axe cliquable")
		if axe0 != null:
			axe0.pressed.emit()
			await settle(8)
			var lignes_f: Array = app.find_children("RadarFenetreLigne_*_0", "Label", true, false)
			check(not lignes_f.is_empty() and lignes_f.all(func(l: Label) -> bool: return l.text.count("-") == 1), "Radar, fenêtre d'un axe : qualités en fourchette (%s)" % str(lignes_f.map(func(l: Label) -> String: return l.text)))
