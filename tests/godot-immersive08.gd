extends SceneTree
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Amicaux = preload("res://ui/amicaux.gd")
const Notation = preload("res://ui/notation_staff.gd")

var checks := 0
var failures: Array[String] = []
var app: Control
var parcours_fini := false	# vrai seulement si la portée jouée est allée jusqu'à sa dernière ligne

func settle() -> void:
	# Sous rendu logiciel, une requête du moteur tient la navigation en attente : on attend le moteur libre (30 s au plus).
	if is_instance_valid(app):
		var limite := Time.get_ticks_msec() + 30000
		while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	for i in 8: await process_frame

## Une fenêtre (AcceptDialog, Popup…) visible sous l'application ?
func visible_window() -> bool:
	for node: Node in app.find_children("*", "Window", true, false):
		if (node as Window).visible: return true
	return false

func worker() -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	check(not app.waiting and not app.model.is_empty(), "Réponse du vrai moteur")
	app.timer.stop()
	await settle()

# L'ouverture de la création lance l'estimation de fluidité (commande league_benchmark) : tant que le moteur répond,
# un voile d'attente absorbe les clics et la réponse reconstruit la page. On attend la fin avant d'interagir.
func engine_idle() -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	check(not app.waiting, "Le moteur a fini de répondre avant l’interaction")
	await settle()

func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	await worker()
	check(app.bridge.last_response_ok, "Commande native : " + id + " " + app.last_error)

func capture(id: String, close_coach: bool = true) -> void:
	# Gabi (accueil, moment clé du début) ouvre un voile modal qui absorbe le premier clic : le fermer ici, quel que
	# soit le mode (le rendu headless saute seulement l'image), comme le fait le joueur d'un clic sur le voile.
	if close_coach and is_instance_valid(app.coach): app.coach.close()
	if DisplayServer.get_name() == "headless": return
	await settle()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png(OS.get_environment("CD_IMMERSIVE_ARTIFACTS").path_join(id + ".png")) == OK, "Capture native : " + id)

func _initialize() -> void: call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition: failures.append(message); printerr("FAIL: " + message)

## Plus petit texte visible, en pixels réellement affichés (taille de police × échelle globale) : [px, nœud, texte].
func smallest_text(node: Node) -> Array:
	var result: Array = [INF, "", ""]
	for item: Node in node.find_children("*","Control",true,false):
		var control := item as Control
		if not control.is_visible_in_tree(): continue
		var font_size := 0
		var shown := ""
		if control is Label: font_size = control.get_theme_font_size("font_size"); shown = (control as Label).text
		elif control is Button: font_size = control.get_theme_font_size("font_size"); shown = (control as Button).text
		elif control is LineEdit:
			font_size = control.get_theme_font_size("font_size")
			shown = (control as LineEdit).text if not (control as LineEdit).text.is_empty() else (control as LineEdit).placeholder_text
		elif control is RichTextLabel: font_size = control.get_theme_font_size("normal_font_size"); shown = (control as RichTextLabel).get_parsed_text()
		if shown.strip_edges().is_empty() or font_size <= 0: continue
		var effective := float(font_size) * control.get_global_transform().get_scale().y
		if effective < result[0]: result = [effective, str(control.name), shown.left(40)]
	return result

## Plus petite commande visible, en pixels réellement affichés (côté le plus court du rectangle global) : [px, nœud, texte].
func smallest_target(node: Node) -> Array:
	var result: Array = [INF, "", ""]
	for item: Node in node.find_children("*","BaseButton",true,false):
		var control := item as Control
		if not control.is_visible_in_tree(): continue
		var bounds := control.get_global_rect()
		var side := minf(bounds.size.x, bounds.size.y)
		if side < result[0]: result = [side, str(control.name), (control as Button).text.left(40) if control is Button else ""]
	return result

## Page riche lisible et cliquable en 1280 × 720 : texte ≥ 11 px, commandes ≥ 24 px affichés.
func rich_720_readable(view: Control, label: String) -> void:
	var smallest := smallest_text(app.root_content)
	check(smallest[0]>=11.0,"Aucun texte sous 11 px en 720p · %s · %.1f px · %s « %s »" % [label,smallest[0],smallest[1],smallest[2]])
	if view==null: return
	var target := smallest_target(view)
	check(target[0]>=24.0,"Cibles d’au moins 24 px en 720p · %s · %.1f px · %s « %s »" % [label,target[0],target[1],target[2]])

func caption_fits(button: Button) -> bool:
	if button == null: return false
	var font := button.get_theme_font("font")
	var size := button.get_theme_font_size("font_size")
	var width := font.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var style := button.get_theme_stylebox("disabled" if button.disabled else "normal")
	return width + style.get_minimum_size().x <= button.size.x + 1

func reference_rects(expected: Dictionary) -> void:
	for id: String in expected:
		var node := app.find_child(id,true,false) as Control
		var actual := node.get_global_transform()*Rect2(Vector2.ZERO,node.size) if node!=null else Rect2()
		var source: Rect2 = approved_rect(expected[id])
		check(node!=null and actual.position.distance_to(source.position)<=1.5 and absf(actual.size.x-source.size.x)<=1.5 and absf(actual.size.y-source.size.y)<=1.5,
			"Rectangle du gabarit approuvé · %s · %s / %s" % [id,str(actual),str(source)])

## Les gabarits approuvés ont été relevés dans l'ancienne coque (rail de 248, bandeau de 78, en pixels de référence).
## La coque commune (rail de 309, barre de 64) pose la même zone de contenu, mise à l'échelle de la place restante
## (shell.gd, _fit_content) : le rectangle approuvé est transposé à l'identique, sans tolérance supplémentaire.
func approved_rect(source: Rect2) -> Rect2:
	var stage := app.find_child("ImmersiveContentStage",true,false) as Control
	var layout := app.find_child("ImmersiveLayout",true,false) as Control
	var inset := app.get("workspace_inset") as Control
	if stage==null or layout==null or inset==null: return source
	var unit: float = layout.get_global_transform().get_scale().x*load("res://ui/immersive08/components.gd").density
	var factor: float = inset.get_global_transform().get_scale().x/layout.get_global_transform().get_scale().x
	var origin := stage.get_global_transform()*Vector2.ZERO
	return Rect2(origin+(source.position-Vector2(248,78)*unit)*factor,source.size*factor)

func click(control: Control, fraction: Vector2 = Vector2(.5,.5)) -> void:
	var point := control.get_global_transform()*(control.size*fraction)
	var motion := InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=point
		event.global_position=point
		event.button_index=MOUSE_BUTTON_LEFT
		event.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed=down
		root.push_input(event,true)
	await process_frame

func key(code: Key, ctrl: bool = false, alt: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.ctrl_pressed=ctrl
	event.alt_pressed=alt
	event.pressed=true
	root.push_input(event,true)
	await settle()

func entry() -> void:
	check(app.find_child("ImmersiveWelcome",true,false)!=null,"L’accueil natif utilise la composition immersive")
	# Photo de titre de la banque d'images (lot 7) ; l'ancien stade reste le repli.
	var art: TextureRect = app.find_child("Art_titre_principal",true,false)
	if art == null: art = app.find_child("Art_entry_ground",true,false)
	check(art!=null and art.texture!=null,"La photo de titre est chargée dans l’accueil")
	check(app.find_child("EntryResume",true,false)==null,"Aucune reprise proposée sans carrière")
	var world: Array = app.pack_manager.creation_catalogue()
	if not world.is_empty():
		var world_chip: Label = app.find_child("EntryWorldCount",true,false)
		var playable := world.filter(func(club: Dictionary): return club.get("playable",true)).size()
		check(world_chip!=null and world_chip.text=="Monde · %d clubs jouables" % playable,"Accueil distingue les clubs jouables des clubs invités")
	await capture("00-accueil-2560x1440")
	var new_career: Button = app.find_child("EntryNewCareer",true,false)
	check(new_career!=null,"L’accueil propose « Nouvelle carrière »")
	if new_career==null: return
	await click(new_career)
	await settle()
	await engine_idle()
	check(app.find_child("CreationEditionRow",true,false)==null,"La création montre un seul catalogue")
	# Étape « 1 Toi » d'abord (qui es-tu ?, 07/12/2026) ; le choix du club suit (étape 2).
	check(app.route=="Création" and app.find_child("CreationIdentityTitle",true,false)!=null,"Nouvelle carrière ouvre d’abord l’étape 1 Toi")
	app.management_ui["creation_step"]="club"
	app._render()
	await settle()
	check(app.route=="Création" and app.find_child("CreationNext",true,false)!=null,"Nouvelle carrière ouvre le vrai catalogue et l’action de création")
	var summary := app.find_child("CreationCompetitionSummary",true,false) as Control
	var choices := app.find_child("CreationClubsScroll",true,false) as ScrollContainer
	check(app.find_child("CreationPagination",true,false)==null and summary!=null and choices!=null and choices.size.y>=240,"Le championnat précède une grille unique de clubs")
	if choices!=null:
		var first: Button = choices.find_children("CreationClub*","Button",true,false)[0]
		var second: Button = choices.find_children("CreationClub*","Button",true,false)[1]
		var first_id := first.name
		var expected := int(str(second.name).trim_prefix("CreationClub"))
		await click(second)
		await settle()
		var title := app.find_child("CreationClubTitle",true,false) as Label
		check(int(app.selected_club)==expected and title!=null and app.find_child("CreationRosterSummary",true,false)!=null,"Le dossier illustré suit le vrai club choisi")
		await click(app.find_child(first_id,true,false))
		await settle()
	await capture("07-creation-2560x1440")
	app._navigate("Accueil")
	await settle()
	var packs: Button = app.find_child("EntryPacks",true,false)
	await click(packs)
	await settle()
	var tabs := app.find_child("PreferencesTabs", true, false) as TabContainer
	var atelier := app.find_child("CarnetPacks", true, false) as Control
	check(
		app.route == "Accueil" and tabs != null and tabs.current_tab >= 0
		and tabs.get_tab_title(tabs.current_tab) == "Personnalisation"
		and atelier != null and tabs.is_ancestor_of(atelier) and atelier.is_visible_in_tree()
		and app.pack_manager.accueil_scope() == "creation"
		and shown_texts(atelier).any(func(texte: String): return texte.begins_with("NOUVELLE CARRIÈRE")),
		"L’onglet des identités conserve le gestionnaire de packs de création"
	)
	var base_art := app.find_child("Art_stade_grand_interieur_plein_soir",true,false) as TextureRect
	var import_art := app.find_child("Art_match_tunnel",true,false) as TextureRect
	check(base_art!=null and base_art.texture!=null and import_art!=null and import_art.texture!=null and app.find_child("PackNewCareer",true,false)==null,"L’atelier vide montre le jeu de base et le parcours d’import")
	await capture("08-packs-2560x1440")
	var retour := app.find_child("AccueilRetour", true, false) as Button
	check(retour != null and retour.is_visible_in_tree() and not retour.disabled, "Retour à l’accueil accessible depuis l’onglet des identités")
	if retour != null: await click(retour)
	await settle()
	check(app.route == "Accueil" and app.find_child("EntryPacks", true, false) != null and app.find_child("PreferencesPage", true, false) == null, "Retour depuis l’atelier conserve le parcours d’entrée")

func pacific() -> void:
	app.pack_manager.creation_mode = "world-pacific"
	app._render()
	await settle()
	check(app.pack_manager.mode("creation")=="world-pacific","Le nouveau catalogue par défaut est celui du Pacifique")
	var catalogue: Array = app.model.meta.get("pacificCatalogue", [])
	var count := catalogue.filter(func(club: Dictionary): return club.get("playable",true)).size()
	var badge := app.find_child("EntryWorldCount",true,false) as Label
	check(badge!=null and badge.text=="Monde · %d clubs jouables" % count,"Accueil indique le vrai nombre de clubs jouables au Pacifique")
	await click(app.find_child("EntryNewCareer",true,false))
	await settle()
	await passer_etape_toi()
	if not await edition_action("CreationCountry_international"): return
	var division := app.find_child("CreationDivision_srp",true,false) as Button
	check(division!=null,"Le vrai choix de division Pacifique est présent")
	if division==null: return
	await click(division)
	await settle()
	var choices := app.find_child("CreationClubsScroll",true,false) as ScrollContainer
	var last := app.find_child("CreationClub67",true,false) as Button
	check(choices!=null and last!=null and choices.get_global_rect().encloses(last.get_global_rect()),"Les dix clubs du Pacifique restent visibles dans Création en 1440p")
	var ground := app.find_child("Art_pacific_ground",true,false) as TextureRect
	check(ground!=null and ground.texture!=null,"Le terrain côtier original est importé dans la création Pacifique")
	await capture("43-pacifique-creation-2560x1440")
	root.size=Vector2i(1280,720)
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
	await settle()
	app._render()
	await settle()
	choices=app.find_child("CreationClubsScroll",true,false)
	last=app.find_child("CreationClub67",true,false)
	check(choices!=null and last!=null and choices.get_global_rect().grow(1).encloses(last.get_global_rect()),"Les dix clubs du Pacifique restent visibles dans Création en 720p")
	await capture("49-pacifique-creation-1280x720")
	root.size=Vector2i(2560,1440)
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
	await settle()
	app._render()
	await settle()
	await click(app.find_child("CreationClub58",true,false))
	await settle()
	await click(app.find_child("CreationNext",true,false))
	await settle()
	await click(app.find_child("CreationStart",true,false))
	await worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	check(app.bridge.last_response_ok and app.model.meta.get("edition")=="world-pacific" and app.model.club.id==58,"Le vrai club Pacifique est créé par son bouton")
	if not app.bridge.last_response_ok: return
	var preparation: Dictionary = app.model.meta.get("pacificPreparation",{})
	check(not preparation.is_empty() and app.model.next==null,"Le moteur fournit l’attente du premier match")
	app._navigate("Composition")
	await settle()
	await onglet_feuille("face") # le face-à-face est un onglet du panneau (maquette A, 07/12/2026)
	check(app.find_child("TacticsNoReport",true,false)!=null and app.find_child("TacticsVigilance",true,false)!=null,"Tactique reste complète sans rapport sur le prochain adversaire")
	await onglet_feuille("feuille")
	app._navigate("Presse")
	await settle()
	var press_subhead := app.find_child("CompetitionSubhead",true,false) as Label
	check(app.find_child("RevuePapier",true,false)!=null and press_subhead!=null and press_subhead.text.begins_with("Ligue du Pacifique"),"Presse 1440p reprend le vrai nom de la compétition depuis le classement (Revue de presse, accord de Léo via le directeur, 30/11)")
	if app.management_ui.get("competition") is Dictionary: app.management_ui.competition.tab="league"
	app._navigate("Bureau")
	await settle()
	var office := app.find_child("OfficePreparationAction",true,false) as Button
	# Bureau C2 (08/12/2026) : la préparation est la porte « Avant-match » du bloc du XV ; le Bureau n'agit plus sur place.
	check(office!=null and (office.accessibility_name.begins_with("Avant-match") or office.accessibility_name.to_upper().begins_with(str(app.continue_name()))),"Le Bureau expose la préparation avant le premier match")
	await capture("44-pacifique-bureau-2560x1440")
	app._navigate("Calendrier")
	await settle()
	var calendar := app.find_child("CompetitionPacificLink",true,false) as Button
	check(calendar!=null,"Le calendrier signale la préparation Pacifique")
	await capture("45-pacifique-calendrier-2560x1440")
	if calendar!=null: await click(calendar)
	else: app._navigate("Rivalités")
	await settle()
	check(app.route=="Rivalités","Le calendrier ouvre le dossier de préparation")
	var advance := app.find_child("PacificPreparationAdvance",true,false) as Button
	check(advance!=null,"La commande officielle est accessible dans Rivalités en 1440p")
	await capture("46-pacifique-preparation-2560x1440")
	if advance==null or preparation.is_empty(): return
	var start := int(app.model.meta.week)
	await click(advance)
	await worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	check(app.bridge.last_response_ok and int(app.model.meta.week)==start+mini(4,int(preparation.weeksUntil)),"Le clic effectue au plus quatre semaines réelles")
	app._navigate("Bureau")
	await settle()
	start=int(app.model.meta.week)
	if not await advance_until("ImmersiveContinue", func(): return int(app.model.meta.week)>start): return
	check(app.bridge.last_response_ok and int(app.model.meta.week)>start,"Le Bureau fait avancer la même préparation")
	app._navigate("Rivalités")
	await settle()
	for i in 6:
		if app.model.next is Dictionary: break
		advance=app.find_child("PacificPreparationAdvance",true,false)
		if advance==null: break
		await click(advance)
		await worker()
		await ContextualFlow.settle_club_meetings(app, self, check)
	check(app.model.next is Dictionary and app.model.next.get("date")=="2027-02-13" and app.model.next.get("competitionId")=="srp","La préparation s’arrête sur le vrai premier match Pacifique")
	app._navigate("Bureau")
	await settle()
	var date := app.find_child("OfficeFixtureDate",true,false) as Label
	check(date!=null and date.text.begins_with("13/02/2027"),"Bureau 1440p : date réelle du prochain match")
	# Bureau C2 : le nom du terrain n'est plus au Bureau, il se lit au Calendrier.
	app._navigate("Calendrier")
	await settle()
	var venue := app.find_child("CompetitionNextVenue",true,false) as Label
	check(venue!=null and venue.text=="Terrain désigné","Calendrier 1440p : terrain encore à désigner")
	app._navigate("Bureau")
	await settle()
	await capture("47-pacifique-premier-match-2560x1440")
	root.size=Vector2i(1280,720)
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
	await settle()
	app._navigate("Calendrier")
	await settle()
	venue=app.find_child("CompetitionNextVenue",true,false) as Label
	check(venue!=null and venue.text=="Terrain désigné","Calendrier 720p : le terrain est préservé")
	app._navigate("Bureau")
	await settle()
	date=app.find_child("OfficeFixtureDate",true,false) as Label
	check(date!=null and date.text.begins_with("13/02/2027"),"Bureau 720p : la date est préservée")
	await capture("48-pacifique-premier-match-1280x720")
	app._navigate("Presse")
	await settle()
	press_subhead=app.find_child("CompetitionSubhead",true,false) as Label
	check(app.find_child("RevuePapier",true,false)!=null and press_subhead!=null and press_subhead.text.begins_with("Ligue du Pacifique"),"Le vrai nom du Pacifique est conservé dans le journal compact (Revue de presse, accord de Léo via le directeur, 30/11)")
	if app.management_ui.get("competition") is Dictionary: app.management_ui.competition.tab="league"
	parcours_fini = true

## « Nouvelle carrière » ouvre d’abord l’étape « 1 Toi » (#1620, 07/12/2026) ; l’identité du manager est facultative :
## on passe au choix du club comme le parcours d’accueil (étape club), puis les contrôles d’origine.
func passer_etape_toi() -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle()
	check(app.route=="Création" and app.find_child("CreationIdentityTitle",true,false)!=null,"Nouvelle carrière ouvre d’abord l’étape 1 Toi")
	app.management_ui["creation_step"]="club"
	app._render()
	await settle()

func edition_action(id: String) -> bool:
	# Le moteur répond encore (mesure de la machine, aperçu du club) : sa réponse reconstruit la page et détruit le
	# bouton trouvé. On attend la fin avant de le chercher.
	var deadline := Time.get_ticks_msec() + 30000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle()
	var button := app.find_child(id,true,false) as Button
	var available := button!=null and button.is_visible_in_tree() and not button.disabled
	check(available,"Commande utilisable · " + id)
	if not available: return false
	var parent := button.get_parent()
	while parent!=null:
		if parent is ScrollContainer: parent.ensure_control_visible(button)
		parent=parent.get_parent()
	await settle()
	await click(button)
	await settle()
	return true

# L’écran de progression de « Continuer » retient les clics : on le referme comme le joueur (« Fermer → ») et on attend
# qu’il ait disparu.
func close_progress() -> void:
	var overlay := app.continue_progress as Control
	if overlay==null or not overlay.visible: return
	await settle()	# le bouton « Fermer » se place une image après l’arrêt
	var close := overlay.find_child("ContinueProgressClose",true,false) as Button
	if close!=null and close.is_visible_in_tree(): await click(close)
	var deadline := Time.get_ticks_msec() + 30000
	while overlay.visible and Time.get_ticks_msec() < deadline: await process_frame
	await settle()

# Carrière Monde au calendrier quotidien : « Continuer » s’arrête à chaque événement (rendez-vous, courrier, décisions de
# la reprise). On reclique la même commande, depuis la même page, jusqu’à l’ÉTAT attendu (jamais une minuterie).
func advance_until(id: String, reached: Callable) -> bool:
	var place: String = app.route
	for press in 60:
		# Lot D (#1795) : les amicaux se jouent, « Continuer » s'arrête leur jour ; on le confie au staff par « Jour suivant ».
		if ContextualFlow.friendly_day(app.model):
			if not await ContextualFlow.pass_friendly(app, self, check): return false
			await ContextualFlow.settle_club_meetings(app, self, check)
			await close_progress()
			app._navigate(place)
			await settle()
			if reached.call(): break
		# Un amical avant le match officiel : la carte du calendrier porte son propre « Continuer » (#1665).
		var bouton := id
		if id=="CompetitionChampAdvance" and not Amicaux.prochain(app.model).is_empty(): bouton = "CompetitionFriendlyAdvance"
		if not await edition_action(bouton): return false
		await worker()
		await ContextualFlow.settle_club_meetings(app, self, check)
		await close_progress()
		var done: bool = reached.call() or not app.bridge.last_response_ok
		if app.route!=place:
			app._navigate(place)
			await settle()
		if done: break
	return true

# Toute première partie du profil : Gabi attend au vestiaire, plein écran (08/12/2026) ; on lui répond comme le joueur.
func sortir_du_vestiaire() -> void:
	await settle()
	if app.get_node_or_null("GabiVestiaire")==null: return
	if not await edition_action("GabiVestiaire_connais"): return
	if not await edition_action("GabiVestiaire_suite"): return
	await worker()
	check(app.get_node_or_null("GabiVestiaire")==null,"Gabi laisse la main après le vestiaire")

# La page d’une rencontre ne montre plus de provenance (#1028, règle d’immersion ; option A du directeur, 02/12/2026) :
# la date et l’heure sont affichées, aucune source, aucun fuseau technique, ni en texte ni en info-bulle.
const PROVENANCE := ["Date publiée", "Jour de phase publié", "Date retenue", "Date provisoire", "Date de phase annoncée",
	"Fenêtre du", "Heure locale · ", "Europe/", "Pacific/", "Asia/", "Horaire publié", "RFU", "centre de match"]

func shown_texts(view: Control) -> Array:
	var texts: Array = []
	for item: Node in view.find_children("*","Control",true,false):
		var control := item as Control
		if not control.is_visible_in_tree(): continue
		if control is Label: texts.append((control as Label).text)
		elif control is Button: texts.append((control as Button).text)
		elif control is RichTextLabel: texts.append((control as RichTextLabel).get_parsed_text())
		texts.append(control.tooltip_text)
	return texts

func without_provenance(texts: Array) -> bool:
	return PROVENANCE.all(func(mark: String): return not texts.any(func(text: String): return text.contains(mark)))

func japan(compact: bool) -> void:
	var division := "jlo-d2" if compact else "jlo-d1"
	var dimensions := "1280x720" if compact else "2560x1440"
	if compact:
		root.size=Vector2i(1280,720)
		if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
		await settle()
		app._render()
		await settle()
	var catalogue: Array = app.model.meta.get("champCatalogue",[])
	var playable := catalogue.filter(func(club: Dictionary): return club.get("playable",true)).size()
	var badge := app.find_child("EntryWorldCount",true,false) as Label
	check(badge!=null and badge.text=="Monde · %d clubs jouables" % playable,"Accueil compte les vrais clubs jouables du catalogue Japon")
	if not await edition_action("EntryNewCareer"): return
	await passer_etape_toi()
	if not await edition_action("CreationCountry_JP"): return
	if not await edition_action("CreationDivision_"+division): return
	var first := 80 if compact else 68
	var last := 88 if compact else 80
	var scroll := app.find_child("CreationClubsScroll",true,false) as ScrollContainer
	for club_id in range(first,last):
		var club := app.find_child("CreationClub%d" % club_id,true,false) as Button
		check(scroll!=null and club!=null and scroll.get_global_rect().grow(1).encloses(club.get_global_rect()),"Club Japon %d dans le sélecteur à %s" % [club_id,dimensions])
	var ground := app.find_child("Art_japan_ground",true,false) as TextureRect
	var texture: Texture2D = ground.texture if ground!=null else null
	if texture is AtlasTexture: texture=texture.atlas
	check(texture!=null and texture.resource_path.ends_with("japan-ground.png"),"Le PNG original est décodé et cadré dans le jeu")
	await capture(("54" if compact else "53")+"-japon-creation-"+dimensions)
	var club_id := 80 if compact else 72
	if not await edition_action("CreationClub%d" % club_id): return
	if not await edition_action("CreationNext"): return
	if not await edition_action("CreationStart"): return
	await worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	var meta: Dictionary = app.model.meta
	check(app.bridge.last_response_ok and meta.get("edition")=="world-champ" and meta.get("mode")=="world" and meta.get("leagueId")==division and app.model.get("club",{}).get("id")==club_id,"Création de la vraie carrière dans la division sélectionnée")
	if not app.bridge.last_response_ok: return
	app._navigate("Bureau")
	await settle()
	check(app.model.next==null and meta.get("japanPreparation",{}).get("nextDate")=="2026-12-13","Premier match annoncé par le moteur pendant l’attente")
	await capture(("58" if compact else "55")+"-japon-bureau-"+dimensions)
	# Bureau C2 : depuis le Bureau, l'avance passe par « Continuer » (la porte « Avant-match » ouvre seulement le dossier).
	var actions := ["ImmersiveContinue","JapanPreparationAdvance","JapanPreparationDossierAdvance","ImmersiveContinue"]
	for i in actions.size():
		match i:
			1:
				app._navigate("Rivalités")
				await settle()
				await capture(("59" if compact else "56")+"-japon-rivalites-"+dimensions)
			2:
				if compact: app._navigate("Préparation")
				else:
					app._navigate("Calendrier")
					await settle()
					if not await edition_action("CompetitionJapanLink"): return
				check(app.route=="Préparation","Le calendrier ouvre la préparation japonaise")
			3: app._navigate("Bureau")
		await settle()
		var week := int(app.model.meta.week)
		var limit := int(app.model.meta.get("japanPreparation",{}).get("weeksUntil",0))
		if not await advance_until(actions[i], func(): return int(app.model.meta.week)>=week+mini(4,limit)): return
		check(app.bridge.last_response_ok and int(app.model.meta.week)==week+mini(4,limit),"Avance réelle jusqu’à la semaine du match · " + str(actions[i]))
	var next: Variant = app.model.next
	check(next is Dictionary and next.get("competitionId")==division and next.get("date")=="2026-12-13","L’avance s’arrête au vrai premier match de la division")
	if not next is Dictionary: return
	var date := app.find_child("OfficeFixtureDate",true,false) as Label
	var projection := preload("res://ui/immersive08/projection.gd")
	# Bureau C2 (08/12/2026) : la date réelle est dans le bloc « Prochain adversaire » ; le nom du terrain se lit au Calendrier.
	check(date!=null and date.text.begins_with("13/12/2026"),"Le Bureau montre la date réelle à " + dimensions)
	await capture(("60" if compact else "57")+"-japon-premier-match-"+dimensions)
	app._navigate("Calendrier")
	await settle()
	var venue := app.find_child("CompetitionNextVenue",true,false) as Label
	check(venue!=null and venue.text==projection.fixture_venue(next),"Le Calendrier montre le lieu réel à " + dimensions)
	app._navigate("Bureau")
	await settle()
	if not await edition_action("OfficePreparationAction"): return
	check(app.route=="Préparation" and app.find_child("JapanPreparationDossierAdvance",true,false)==null,"Le vrai dossier de match a remplacé l’avance")
	# Calendrier quotidien : le coup d’envoi n’existe que le jour du match.
	if not await ContextualFlow.prepare_match_day(app, self, check): return
	app._navigate("Match")
	await settle()
	check(app.model.get("selection",{}).get("valid",false),"La feuille de match réelle est valide")
	check(app.pause_button!=null,"Le coup d’envoi est disponible sur la feuille de match japonaise")
	if app.pause_button==null: return
	# Avant le coup d’envoi, le bouton visible est celui de l’avant-match (même action que app.pause_button), comme match_flow.
	var opening: Variant = app.match_screen.get("opening")
	await click(opening.kickoff if opening!=null and opening.is_visible_in_tree() else app.pause_button)
	await worker()
	# La causerie d’avant-match, si elle s’ouvre, se passe par la commande publique.
	var talk: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	if talk is Dictionary and str(talk.get("phase", ""))=="pre": await ContextualFlow.skip_talk(app, self, "pre", check)
	check(app.bridge.last_response_ok and app.model.live is Dictionary and app.model.live.get("pair")==next.get("pair"),"Coup d’envoi des deux vraies équipes japonaises")
	parcours_fini = true

func nationale(compact: bool) -> void:
	app.pack_manager.creation_mode = "world-nationale"
	app._render()
	await settle()
	var dimensions := "1280x720" if compact else "2560x1440"
	if compact:
		root.size=Vector2i(1280,720)
		if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
		await settle()
		app._render()
		await settle()
	var catalogue: Array = app.model.meta.get("nationaleCatalogue",[])
	var playable := catalogue.filter(func(club: Dictionary): return club.get("playable",true)).size()
	var badge := app.find_child("EntryWorldCount",true,false) as Label
	check(badge!=null and badge.text=="Monde · %d clubs jouables" % playable,"Accueil compte les vrais clubs jouables de l’édition Nationale")
	if not await edition_action("EntryNewCareer"): return
	await passer_etape_toi()
	if not await edition_action("CreationCountry_FR"): return
	if not await edition_action("CreationDivision_nationale"): return
	var scroll := app.find_child("CreationClubsScroll",true,false) as ScrollContainer
	for club_id in range(88,102):
		var club := app.find_child("CreationClub%d" % club_id,true,false) as Button
		check(scroll!=null and club!=null and scroll.get_global_rect().grow(1).encloses(club.get_global_rect()),"Club de Nationale %d visible à %s" % [club_id,dimensions])
		if club!=null:
			for label: Label in club.find_children("*","Label",true,false):
				check(club.get_global_rect().grow(1).encloses(label.get_global_rect()),"Le libellé %s tient dans la carte de club" % label.text)
	var picture := app.find_child("Art_nationale_ground",true,false) as TextureRect
	var texture: Texture2D = picture.texture if picture!=null else null
	if texture is AtlasTexture: texture=texture.atlas
	check(texture!=null and texture.resource_path.ends_with("nationale-ground.png"),"Illustration originale Nationale décodée dans Création")
	var preview := app.find_child("Art_entry_preview",true,false) as TextureRect
	var preview_credit := app.find_child("EntryPreviewCredit",true,false) as Label
	check(preview!=null and preview.get_meta("immersive_art", "")=="entry-preview" and preview_credit!=null and preview_credit.is_visible_in_tree(),"L’aperçu du club sans photo utilise l’illustration de tunnel identifiée")
	if not compact:
		var selected: int = app.selected_club
		(app.find_child("CreationClub88",true,false) as Button).grab_focus()
		for size in [Vector2i(1280,720), Vector2i(1600,900), Vector2i(1920,1080), Vector2i(2560,1440)]:
			root.size = size
			if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(size)
			await create_timer(.2).timeout
			await settle()
			var creation_list := app.find_child("CreationClubsScroll",true,false) as ScrollContainer
			var start := app.find_child("CreationNext",true,false) as Button
			var last_club := app.find_child("CreationClub101",true,false) as Button
			check(creation_list!=null and last_club!=null and creation_list.get_global_rect().grow(1).encloses(last_club.get_global_rect()),"La dernière carte de Nationale reste visible après redimensionnement à %s" % size)
			check(start!=null and root.get_visible_rect().grow(1).encloses(start.get_global_rect()),"L’action de création reste visible après redimensionnement à %s" % size)
			var focus := root.gui_get_focus_owner()
			check(focus!=null and focus.name=="CreationClub88" and app.selected_club==selected,"Le focus et la sélection survivent au redimensionnement à %s" % size)
	await capture(("63" if compact else "62")+"-nationale-creation-"+dimensions)
	var club_id := 101 if compact else 100
	if not await edition_action("CreationClub%d" % club_id): return
	if not await edition_action("CreationNext"): return
	if not await edition_action("CreationStart"): return
	await worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	var meta: Dictionary = app.model.meta
	check(app.bridge.last_response_ok and meta.get("edition")=="world-nationale" and meta.get("leagueId")=="nationale" and app.model.get("club",{}).get("id")==club_id,"La carrière et le club sélectionnés sont confirmés par le moteur")
	var fixture: Variant = app.model.get("next")
	check(fixture is Dictionary and fixture.get("date")=="2026-08-21" and fixture.get("kickoffLocal")=="19:30","Le moteur annonce la date et l’heure locales de la première journée")
	if not fixture is Dictionary: return
	var date := app.find_child("OfficeFixtureDate",true,false) as Label
	var projection := preload("res://ui/immersive08/projection.gd")
	# Bureau C2 : le terrain n'est plus au Bureau, il est contrôlé juste après au Calendrier (CompetitionNextVenue).
	check(date!=null and date.text.contains("21/08/2026 · 19:30"),"Le Bureau affiche la date et l’heure projetées à " + dimensions)
	await capture(("65" if compact else "64")+"-nationale-bureau-"+dimensions)
	app._navigate("Calendrier")
	await settle()
	var next_date := app.find_child("CompetitionNextDate",true,false) as Label
	var next_venue := app.find_child("CompetitionNextVenue",true,false) as Label
	check(next_date!=null and next_date.text==projection.fixture_date(fixture) and next_venue!=null and next_venue.text==projection.fixture_venue(fixture),"La tuile Calendrier garde la date et le terrain réels")
	if next_date!=null and next_venue!=null:
		check(not next_date.get_global_rect().intersects(next_venue.get_global_rect()),"La date et le terrain du prochain rendez-vous ne se chevauchent pas")
	await capture(("67" if compact else "66")+"-nationale-calendrier-"+dimensions)
	var fixture_id := ""
	for listed: Dictionary in app.model.calendar:
		if listed.date==fixture.date and listed.competitionId==fixture.competitionId and [listed.home.id,listed.away.id]==fixture.pair:
			fixture_id = str(listed.id)
			break
	var rows := app.find_children("CalendarFixture_*","Button",true,false)
	var first := rows.find_custom(func(row: Node): return row.get_meta("fixture_id", "")==fixture_id)
	check(first>=0,"Le premier match s’ouvre depuis sa vraie ligne de calendrier")
	if first>=0:
		await click(rows[first])
		await settle()
		var detail := app.find_child("CompetitionFixtureDetails", true, false) as Control
		check(detail!=null and detail.is_visible_in_tree(),"Le détail de la rencontre est une page visible (plus de fenêtre)")
		if detail!=null:
			var texts := detail.find_children("*","Label",true,false).map(func(label: Label): return label.text)
			check("Date publiée" in texts and "Heure locale · Europe/Paris" in texts,"Le détail distingue la date publiée et le fuseau du match")
			await key(KEY_ESCAPE)
	if not await edition_action("CompetitionPrepareMatch"): return
	check(app.route=="Préparation" and app.model.next is Dictionary and app.model.next.pair==fixture.pair and app.model.next.date==fixture.date,"Le calendrier ouvre le vrai dossier du match")
	app._navigate("Composition")
	await settle()
	check(app.find_child("NationaleLicenceNotice",true,false)!=null,"La feuille de match affiche l’avis de qualification projeté")
	await capture(("69" if compact else "68")+"-nationale-tactique-"+dimensions)
	app._navigate("Match")
	await settle()
	check(app.pause_button!=null and app.model.get("selection",{}).get("valid",false),"Le coup d’envoi est disponible sur la feuille de match réelle")
	if app.pause_button==null: return
	await click(app.pause_button)
	await worker()
	check(app.bridge.last_response_ok and app.model.live is Dictionary and app.model.live.get("pair")==fixture.get("pair"),"Le match de Nationale démarre avec les deux vrais clubs")
	parcours_fini = true

## Onglet du panneau de droite de la Composition : "feuille", "face", "doublures" ou "premiere".
func onglet_feuille(cle: String) -> void:
	var onglet := app.find_child("TacticsVue_"+cle,true,false) as Button
	check(onglet!=null,"Onglet de la composition : "+cle)
	if onglet!=null: onglet.pressed.emit()
	await settle()

func champ(compact: bool) -> void:
	var dimensions := "1280x720" if compact else "2560x1440"
	if compact:
		root.size=Vector2i(1280,720)
		if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
		await settle()
		app._render()
		await settle()
	var catalogue: Array = app.model.meta.get("champCatalogue", [])
	var count := catalogue.filter(func(club: Dictionary): return club.get("playable",true)).size()
	var badge := app.find_child("EntryWorldCount",true,false) as Label
	check(badge!=null and badge.text=="Monde · %d clubs jouables" % count,"Accueil compte les clubs jouables de Champ Rugby")
	check(app.pack_manager.playable_club_count("creation")==count,"Une seule source pour le nombre de clubs jouables")
	var career_card := app.find_child("EntryCareerCard",true,false) as Control
	var identity_block := app.find_child("EntryNewCareer",true,false) as Control
	check(career_card!=null and identity_block!=null and career_card.get_global_rect().encloses(identity_block.get_global_rect()),"Accueil : le carnet contient ses actions")
	if career_card!=null:
		var page_rect := app.get_global_rect()
		check(page_rect.encloses(career_card.get_global_rect()),"Accueil : le carnet tient tout entier à l'écran (%s)" % dimensions)	# Packs : même police de titre que le choix du club, et le même nombre de clubs que l'accueil.
	app.pack_manager.open("creation")
	await settle()
	var reality_title: Label = null
	for label: Label in app.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and label.text=="Personnalisation": reality_title=label
	check(reality_title!=null and reality_title.get_theme_font("font").resource_path.ends_with("BarlowCondensed-Bold.tres"),"Packs : titre en police condensée de l'écran suivant")
	var pack_numbers: Array = []
	for label: Label in app.find_children("*","Label",true,false):
		if label.is_visible_in_tree(): pack_numbers.append(label.text)
	check(("%d" % count) in pack_numbers and ("Clubs jouables" in pack_numbers),"Packs : « %d Clubs jouables », comme à l'accueil" % count)
	var registry_total := int(app.model.meta.get("champDatabase",{}).get("clubCount",count))
	check(registry_total==count or not (("%d" % registry_total) in pack_numbers),"Packs : le total du registre (%d, clubs invités compris) n'est pas affiché" % registry_total)
	for pack_button_name in ["PackBack","PackImportZip","PackUseBase"]:
		var pack_button := app.find_child(pack_button_name,true,false) as Button
		check(pack_button!=null and pack_button.get_theme_font("font").resource_path.ends_with("BarlowCondensed-Bold.tres"),"Packs : « %s » dans la police condensée des titres" % pack_button_name)
	var pack_guide := app.coach as Control
	var pack_slot := app.find_child("PacksGabiSlot",true,false) as Control
	check(pack_slot!=null,"Packs : place réservée à Gabi dans le pied de page")
	if pack_guide!=null and pack_guide.visible and not pack_guide.expanded and pack_slot!=null:
		pack_guide._avoid_primary_controls()
		# Le pied de page commence sous son filet (séparation de la colonne) : Gabi y reste entièrement.
		var footer_top: float = (pack_slot.get_parent() as Control).get_global_rect().position.y
		check(pack_guide.get_global_rect().position.y >= footer_top - .5,"Packs à %s : Gabi et Visite laissent une marge sous le filet du pied de page" % dimensions)
	app._navigate("Accueil")
	await settle()
	if not await edition_action("EntryNewCareer"): return
	await passer_etape_toi()
	if not await edition_action("CreationCountry_GB"): return
	if not await edition_action("CreationDivision_champ"): return
	# Création : Gabi (« Gabi · ? », « Visite ») ne recouvre aucun bouton de la page.
	var guide := app.coach as Control
	if guide!=null and guide.visible and not guide.expanded:
		guide._avoid_primary_controls()
		var guide_zone := guide.get_global_rect()
		for creation_button: Button in app.root_content.find_children("*","Button",true,false):
			if creation_button.is_visible_in_tree() and creation_button.get_parent()!=guide._compact and not guide.is_ancestor_of(creation_button) and not creation_button.text.is_empty():
				check(not guide_zone.intersects(creation_button.get_global_rect().intersection(Rect2(Vector2.ZERO,Vector2(root.size)))),"Création à %s : Gabi ne recouvre pas « %s »" % [dimensions,creation_button.text.left(30)])
		check(app.find_child("CreationGabiSlot",true,false)!=null,"Création : emplacement réservé à Gabi dans le bandeau")
	var scroll := app.find_child("CreationClubsScroll",true,false) as ScrollContainer
	for id in range(102,116):
		var club := app.find_child("CreationClub%d" % id,true,false) as Button
		check(scroll!=null and club!=null and scroll.is_ancestor_of(club),"Club de Champ Rugby %d dans la liste unique à %s" % [id,dimensions])
	check(app.find_child("CreationCompetitionSummary",true,false)!=null,"Le championnat est présenté avant la sélection")
	var club_id := 115 if compact else 102
	if not await edition_action("CreationClub%d" % club_id): return
	check(app.find_child("CreationStadium",true,false)!=null,"Le dossier du club affiche son stade")
	await capture(("71" if compact else "70")+"-champ-creation-"+dimensions)
	if not await edition_action("CreationNext"): return
	if not await edition_action("CreationStart"): return
	await worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	await sortir_du_vestiaire()
	check(app.bridge.last_response_ok and app.model.meta.get("edition")=="world-champ" and app.model.meta.get("leagueId")=="champ" and app.model.club.get("id")==club_id and app.model.calendar.size()==26,"La carrière Champ est créée avec les 26 vraies rencontres")
	if app.model.calendar.is_empty(): return
	var first: Dictionary = app.model.calendar.front()
	check(app.model.get("next")==null and first.date=="2026-09-19" and first.timezone=="Europe/London" and str(first.scheduleSource).begins_with("rfu-published"),"La préparation précède le vrai premier match publié")
	# La frise des échéances n'existe plus (30/11) : la carte du Bureau affiche la date et l'heure du premier match publié.
	# Bureau C2 (08/12/2026) : le bloc « Prochain adversaire » les porte dans « OfficeFixtureDate » (« 19/09/2026 · 15:00 · lieu »).
	app._navigate("Bureau")
	await settle()
	var when := app.find_child("OfficeFixtureDate", true, false) as Label
	check(when!=null and when.text.contains("19/09/2026") and when.text.contains(first.kickoffLocal),"La carte du Bureau affiche la date et l’heure du premier match")
	await capture(("73" if compact else "72")+"-champ-bureau-"+dimensions)
	# Recrutement, aide de Gabi ouverte (mode grand, bandeau en service) : « Approcher le joueur » reste dégagé.
	var market_ids: Array = app.model.get("market",[]).filter(func(player: Dictionary): return player.get("available",false)).map(func(player: Dictionary): return str(player.id))
	if app.coach!=null and not market_ids.is_empty() and app.navigation_controller.open_market_player(market_ids[0]):
		await settle()
		var offer_guide := app.coach as Control
		offer_guide.open_help()
		await settle()
		var offer := app.find_child("OfferRecruitment",true,false) as Button
		if offer!=null and offer.is_visible_in_tree():
			app.body_scroll.ensure_control_visible(offer)
			await settle()
			offer_guide._avoid_primary_controls()
			check(not offer_guide.get_global_rect().intersects(offer.get_global_rect()),"Recrutement à %s : Gabi ouvert ne recouvre pas « %s »" % [dimensions,offer.text])
		offer_guide.close()
		await settle()
	app._navigate("Rivalités" if compact else "Calendrier")
	await settle()
	if not await advance_until("ChampPreparationAdvance" if compact else "CompetitionChampAdvance", func(): return app.model.get("next") is Dictionary and not Amicaux.est(app.model.next)): return
	var upcoming: Variant = app.model.get("next")
	check(app.bridge.last_response_ok and app.model.meta.week==first.week and upcoming is Dictionary and upcoming.date==first.date and upcoming.venue==first.venue,"La vraie commande s’arrête au prochain match, avec sa date et son terrain")
	if not upcoming is Dictionary: return
	app._navigate("Calendrier")
	await settle()
	var calendar_date := app.find_child("CompetitionNextDate",true,false) as Label
	var calendar_venue := app.find_child("CompetitionNextVenue",true,false) as Label
	check(calendar_date!=null and first.kickoffLocal in calendar_date.text and calendar_venue!=null and calendar_venue.text==first.venue,"Le calendrier présente l’heure locale et le lieu du premier match")
	await capture(("75" if compact else "74")+"-champ-calendrier-"+dimensions)
	var rows := app.find_children("CalendarFixture_*","Button",true,false)
	var found := rows.find_custom(func(row: Node): return row.get_meta("fixture_id", "")==str(first.id))
	check(found>=0,"La première journée du Champ est accessible au clic")
	if found>=0:
		# La date et l’adversaire ont leur propre lien : la rencontre s’ouvre par la ligne, ici sous la pastille du lieu.
		var lieu := (rows[found] as Node).find_child("CalendarPlace",true,false) as Control
		await click(lieu if lieu!=null else rows[found] as Control)
		await settle()
		var detail := app.find_child("CompetitionFixtureDetails", true, false) as Control
		check(detail!=null and detail.is_visible_in_tree(),"Le vrai détail du match Champ est une page visible")
		if detail!=null:
			var notes := shown_texts(detail)
			check(notes.any(func(note: String): return note.contains("19/09/2026 · "+str(first.kickoffLocal)+" (heure locale)")) and without_provenance(notes),"La fiche montre la date et l’heure locale du match, sans mention de provenance")
			await key(KEY_ESCAPE)
	if not await edition_action("CompetitionPrepareMatch"): return
	check(app.route=="Préparation" and app.model.next==upcoming,"Le calendrier ouvre le vrai dossier de préparation du match")
	parcours_fini = true

func reception() -> void:
	app._navigate("Bureau")
	await settle()
	var nav: Button = app.find_child("Nav_Réception", true, false)
	check(nav != null, "Réception accessible depuis le rail")
	if nav == null: return
	await click(nav)
	await settle()
	var list: VBoxContainer = app.find_child("InboxMessageRows", true, false)
	check(app.route == "Réception" and list != null, "La Réception ouvre un écran propre")
	if list == null: return
	# Les courriers d'une même rencontre sont groupés sous un en-tête repliable : on déplie chaque
	# groupe pour que tous les messages du moteur soient consultables, puis on ne compte que les lignes de message.
	# La boîte regroupe les messages du moteur, les avis du calendrier : le total attendu est
	# celui que la Réception construit elle-même, et il couvre au moins chaque message du moteur.
	var expected_total: int = preload("res://ui/immersive08/reception_canvas.gd")._messages(app).size()
	check(expected_total >= app.model.messages.size(), "La boîte contient au moins chaque message du moteur")
	check(await represented_tabs() == expected_total, "Chaque message reçu du moteur est consultable (« Tous », lignes « ×N » comprises)")
	list = await expand_threads()
	# Direction A (18/11) : plus de bandeau photo ; l'en-tête du mail porte l'icône du service expéditeur.
	check(app.find_child("InboxDetail", true, false) != null and app.find_child("Art_mail_staff", true, false) == null, "Mail ouvert en grand, sans bandeau photo")
	await capture("05-reception-2560x1440")
	var first: Button = message_rows(list)[0]
	var original: String = first.get_meta("message_text")
	app.find_child("InboxFolder1", true, false).pressed.emit()
	await settle()
	list = app.find_child("InboxMessageRows", true, false)
	var last: Button = message_rows(list)[message_rows(list).size()-1]
	var unread: String = last.get_meta("message_text")
	var last_count := int(last.get_meta("message_count", 1))
	last.pressed.emit()
	await settle()
	check(lettre_texte() == unread,"Un message sélectionné reste lisible dans les non lus")
	# #1581 : ouvrir un courrier le marque déjà lu ; il reste affiché sous « Non lus » jusqu'à ce qu'on quitte ce dossier.
	# Le geste explicite devient : « Non lu » puis « Lu », puis retour dans « Non lus » où le message n'est plus.
	app.find_child("InboxToggleRead", true, false).pressed.emit()
	await settle()
	app.find_child("InboxToggleRead", true, false).pressed.emit()
	await settle()
	app.find_child("InboxFolder0", true, false).pressed.emit()
	await settle()
	app.find_child("InboxFolder1", true, false).pressed.emit()
	await settle()
	list = app.find_child("InboxMessageRows", true, false)
	list = await expand_threads()
	check(represented(list) == expected_total-last_count, "Le marquage explicite retire le message des non lus")
	app.find_child("InboxFolder0", true, false).pressed.emit()
	await settle()
	list = app.find_child("InboxMessageRows", true, false)
	# Les avis du calendrier précèdent désormais l'alerte contrat et n'offrent pas de traitement :
	# on sélectionne le premier message traitable qui ouvre l'effectif (alerte contrat).
	original = await select_actionable()
	check(lettre_texte() == original,"La sélection affiche le texte complet reçu")
	app.find_child("InboxToggleFavorite", true, false).pressed.emit()
	await settle()
	# Plus de dossier Favoris (Léo, 22/12/2026) : l'étoile reste sur la ligne et la recherche « favori » le retrouve seul.
	app.find_child("InboxRechercheBouton", true, false).pressed.emit()
	await settle()
	var champ: LineEdit = app.find_child("InboxRecherche", true, false)
	check(champ != null, "Champ de recherche ouvert")
	champ.text = "favori"
	champ.text_changed.emit("favori")
	await settle()
	list = app.find_child("InboxMessageRows", true, false)
	check(message_rows(list).size() == 1, "Recherche « favori » limitée au message épinglé")
	if app.find_child("InboxToggleArchive", true, false) == null and not message_rows(list).is_empty():
		message_rows(list)[0].pressed.emit()
		await settle()
	var archive_button: Button = app.find_child("InboxToggleArchive", true, false)
	check(archive_button != null, "L’archivage du message sélectionné est proposé dans les favoris")
	if archive_button != null: archive_button.pressed.emit()
	app.find_child("InboxRechercheBouton", true, false).pressed.emit()
	await settle()
	await choose_archives()
	list = app.find_child("InboxMessageRows", true, false)
	check(message_rows(list).size() == 1 and message_rows(list)[0].get_meta("message_text") == original, "Le dossier Archives retrouve le message traité")
	if app.find_child("InboxToggleArchive", true, false) == null and not message_rows(list).is_empty():
		message_rows(list)[0].pressed.emit()
		await settle()
	var unarchive_button: Button = app.find_child("InboxToggleArchive", true, false)
	check(unarchive_button != null, "Le message archivé peut être désarchivé")
	if unarchive_button != null: unarchive_button.pressed.emit()
	app.find_child("InboxFolder0", true, false).pressed.emit()
	await settle()
	list = app.find_child("InboxMessageRows", true, false)
	check(await represented_tabs() == expected_total, "Réouvrir restaure le message dans la boîte")
	await show_info_tab()
	list = await expand_threads()
	# Le changement de dossier ne garantit pas que l'alerte contrat reste le message sélectionné (la boîte
	# réaffiche aussi les avis du calendrier) : on la rouvre par son texte avant d'activer « ouvrir ».
	for row: Button in message_rows(list):
		if row.get_meta("message_text") == original:
			row.pressed.emit()
			await settle()
			break
	app.find_child("InboxOpenMessageAction", true, false).pressed.emit()
	await settle()
	check(app.route == "Effectif", "L'alerte contrat ouvre l'effectif réel")

## Archives : le classeur à droite de la recherche.
func choose_archives() -> void:
	var chip := app.find_child("InboxFolder3", true, false) as Button
	check(chip != null and chip.accessibility_name.begins_with("Archives"), "Archives disponibles")
	if chip == null: return
	chip.pressed.emit()
	await settle()

## Vue « Tous » : décisions et informations ensemble (22/12/2026).
func show_info_tab() -> void:
	app.find_child("InboxFolder0", true, false).pressed.emit()
	await settle()

func represented_tabs() -> int:
	await show_info_tab()
	return represented(await expand_threads())

## Courriers représentés par la liste : une ligne « ×N » réunit N courriers identiques consécutifs.
func represented(list: Node) -> int:
	var total := 0
	for row: Node in message_rows(list): total += int(row.get_meta("message_count", 1))
	return total

func message_rows(list: Node) -> Array:
	return list.get_children().filter(func(node: Node): return node.has_meta("message_id"))

func select_actionable() -> String:
	await show_info_tab()
	var list: VBoxContainer = await expand_threads()
	var count: int = message_rows(list).size()
	for index in count:
		list = app.find_child("InboxMessageRows", true, false)
		var rows: Array = message_rows(list)
		if index >= rows.size(): break
		var text: String = rows[index].get_meta("message_text")
		rows[index].pressed.emit()
		await settle()
		var open_action: Button = app.find_child("InboxOpenMessageAction", true, false)
		if app.find_child("InboxToggleArchive", true, false) != null and open_action != null and (open_action.text.contains("Effectif") or open_action.text.contains("échéances")): return text
	return ""

## Texte de la lettre ouverte (corps en texte riche avec liens : texte brut sans balises).
func lettre_texte() -> String:
	var text := app.find_child("InboxMessageText", true, false)
	if text is RichTextLabel: return (text as RichTextLabel).get_parsed_text()
	return str(text.get("text")) if text != null else ""

func expand_threads() -> VBoxContainer:
	for attempt in 24:
		var list: VBoxContainer = app.find_child("InboxMessageRows", true, false)
		var closed: Array = list.get_children().filter(func(node: Node): return node.has_meta("thread_key") and node is Button and node.text.begins_with("▸"))
		if closed.is_empty(): return list
		closed[0].pressed.emit()
		await settle()
	return app.find_child("InboxMessageRows", true, false)

func resize_shell() -> void:
	app._navigate("Bureau")
	await settle()
	var fixture: Control = app.find_child("OfficeFixture",true,false)
	var journal: Control = app.find_child("OfficeJournal",true,false)
	var score_ecrit := RegEx.create_from_string("^\\d+-\\d+$")
	var calendrier: Control = app.find_child("OfficeCalendar",true,false)
	check(calendrier!=null and calendrier.find_children("*","Label",true,false).filter(func(l: Label): return score_ecrit.search(l.text)!=null).is_empty(),"Les résultats attendent le premier match joué")
	var action: Button = app.find_child("ImmersiveContinue",true,false)
	var history: Array = app.navigation_controller.history.duplicate(true)
	for size in [Vector2i(1920,1080),Vector2i(1600,900),Vector2i(1280,720),Vector2i(1440,900),Vector2i(2560,1440)]:
		root.size = size
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(size)
		await create_timer(.16).timeout
		await settle()
		var screen := Rect2(Vector2.ZERO,Vector2(root.size))
		check(root.size==size and app.size==Vector2(size),"Fenêtre et canvas natif redimensionnés à "+str(size))
		# Bureau C2 (08/12/2026) : le Bureau est recomposé au redimensionnement, ses contrôles sont donc des instances neuves : on les
		# relit par leur nom, et on vérifie qu'ils existent toujours et que la navigation est intacte.
		fixture = app.find_child("OfficeFixture",true,false)
		journal = app.find_child("OfficeJournal",true,false)
		action = app.find_child("ImmersiveContinue",true,false)
		check(fixture!=null and journal!=null and action!=null and app.navigation_controller.history==history,"Le resize conserve contrôles et navigation à "+str(size))
		if fixture==null or journal==null or action==null: continue
		for control: Control in [fixture,journal,action]:
			var box := control.get_global_transform()*Rect2(Vector2.ZERO,control.size)
			check(screen.grow(1).encloses(box),"%s entièrement visible à %s" % [control.name,str(size)])
		if size in [Vector2i(1280,720),Vector2i(1440,900)]:
			await capture("06-bureau-redimensionne-%dx%d" % [size.x,size.y])
	root.size = Vector2i(1440,900)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await settle()
	app._navigate("Calendrier")
	await settle()
	# Depuis le 22/11/2026, le programme jour par jour (ancienne grille mensuelle) est dans Entraînement › Mois :
	# le Calendrier ouvre directement la liste des rencontres.
	check(app.find_child("CalendarMonthGrid",true,false)==null,"Calendrier : liste des rencontres, plus de grille mensuelle")
	var locations: Array[String] = []
	# Liste enrichie : chaque ligne dit « Dom. » ou « Ext. » en couleur, et doit correspondre au moteur.
	var own: Variant = app.model.club.id
	var list := app.find_child("CalendarScroll",true,false)
	var lines: Array = list.find_children("CalendarFixture_*","Button",true,false) if list!=null else []
	for line: Button in lines:
		var found: Array = app.model.calendar.filter(func(f: Dictionary): return str(f.id)==str(line.get_meta("fixture_id","")))
		var place := line.find_child("CalendarPlace",true,false)
		if found.is_empty() or place==null: continue
		var word: String = (place.get_child(0) as Label).text
		if word=="Dom." and found[0].home.id==own: locations.append("à domicile")
		elif word=="Ext." and found[0].away.id==own: locations.append("à l’extérieur")
	check(locations.any(func(label): return "domicile" in label),"Le Calendrier identifie les matchs à domicile · marqueurs=%s · table=%s · ligue=%s · tableau CarnetCalendar=%s" % [str(locations),str(app.get_meta("calendar_table",false)),str(app.model.meta.get("leagueId")),str(app.find_child("CarnetCalendar",true,false))])
	check(locations.any(func(label): return "extérieur" in label),"Le Calendrier identifie les déplacements")
	await capture("14-calendrier-reperes-1440x900")
	var show_month: Button = app.find_child("CalendarShowMonth",true,false)
	check(show_month!=null,"Le programme du mois reste accessible depuis le Calendrier")
	root.size = Vector2i(2560,1440)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await settle()

func recent_office_results() -> void:
	var original: Dictionary = app.model
	app.model = original.duplicate(true)
	var fixtures: Array = app.model.calendar
	if fixtures.size() < 9:
		check(false,"La recette des résultats nécessite neuf rencontres")
		app.model = original
		return
	for index in 6:
		fixtures[index].played = true
		fixtures[index].score = [16 + index, 20]
	# Le calendrier du Monde ne place pas les matchs à domicile et à l'extérieur aux mêmes rangs que l'ancien jeu : la recette fixe
	# elle-même le terrain des trois premières rencontres affichées (domicile, extérieur, neutre) et celui du dernier résultat (extérieur).
	var own: Dictionary = app.model.club
	var other: Callable = func(fixture: Dictionary) -> Dictionary: return fixture.away if fixture.home.id == own.id else fixture.home
	var host: Callable = func(fixture: Dictionary, club_home: bool) -> void:
		var opponent: Dictionary = other.call(fixture)
		fixture.home = own if club_home else opponent
		fixture.away = opponent if club_home else own
	host.call(fixtures[5], false)
	host.call(fixtures[6], true)
	host.call(fixtures[7], false)
	fixtures[8].neutral = true
	app.model.next = fixtures[6]
	app.model.meta.week = fixtures[6].week
	app._navigate("Bureau")
	await settle()
	root.size = Vector2i(1440,900)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await settle()
	# Bureau C2 (08/12/2026) : le prochain match est le bloc « Prochain adversaire » (écusson, nom, lien du club, lieu).
	var card: Control = app.find_child("OfficeFixture",true,false)
	var skin := preload("res://ui/game_skin.gd")
	var next_opponent: Dictionary = other.call(fixtures[6])
	var next_crest := card.find_child("OfficeOpponentCrest",true,false)
	var next_name := card.find_child("OfficeScheduledOpponent",true,false) as Label
	var next_link := card.find_child("OfficeOpponentFileAction",true,false) as Button
	var nom_adverse: String = skin.club_name(next_opponent)
	check(next_crest!=null and next_name!=null and next_name.text==nom_adverse and next_link!=null and next_link.accessibility_name==nom_adverse,"Le bloc du prochain match affiche le blason et le nom de l'adversaire")
	var place := card.find_child("OfficeFixtureDate",true,false) as Label
	check(place!=null and place.text.ends_with("domicile"),"Le lieu du prochain match est affiché dans le bloc · " + (place.text if place!=null else "absent"))
	# La bande des cinq résultats n'existe plus : le calendrier du Bureau montre les deux derniers, score du club à gauche.
	var calendrier: Control = app.find_child("OfficeCalendar",true,false)
	var score_ecrit := RegEx.create_from_string("^\\d+-\\d+$")
	var scores: Array = calendrier.find_children("*","Label",true,false).filter(func(l: Label): return score_ecrit.search(l.text)!=null) if calendrier!=null else []
	check(scores.size()==2 and scores[scores.size()-1].text=="20-21","Les deux derniers résultats du plus ancien au plus récent, score du club à gauche · "+str(scores.map(func(label: Label): return label.text)))
	var last_row := app.find_child("OfficeCalendrier2",true,false) as Button
	check(last_row!=null and last_row.accessibility_name.begins_with(skin.club_name(other.call(fixtures[5]))),"La ligne du dernier résultat nomme son adversaire")
	check(calendrier!=null and app.body_scroll.get_global_rect().grow(1).encloses(calendrier.get_global_rect()),"Résultats entièrement visibles à 1440 × 900 sans défiler")
	await capture("48-bureau-cinq-resultats-1440x900")
	app.model = original
	root.size = Vector2i(2560,1440)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app._navigate("Calendrier")
	await settle()

const FAMILIES = [
		["Recrutement","ImmersiveMarketRows","10-recrutement"],
		["Club","ClubStadium","11-club"],
		["Finances","FinanceVerdict","12-finances"],
		["Classements","StandingsRows","13-competitions"],
		["Calendrier","CarnetCalendar","14-calendrier"],
		["Formation","AcademyImmersiveRows","15-formation"],
		# Staff : vue par service par défaut (23/11/2026), tableau sous « Tout le staff » ; la page du Club les porte.
		["Staff","ImmersiveClub","16-staff"],
		["Travail du club","CarnetSupport","17-travail-du-club"],
		["Stratégie","CarnetStrategie","18-strategie"],
		["Préparation","ImmersivePreparation","20-preparation"],
		["Plan de jeu","ImmersivePlaybook","21-plan-de-jeu"],
		["Centre","ImmersiveCentre","22-centre"],
		["Presse","RevuePapier","23-presse"],
		["Rivalités","RivalryWorkspace","24-rivalites"],
		["Vestiaire","ImmersiveLockerRoom","25-vestiaire"],
		["Carrière","ImmersiveManagerCareer","26-carriere"]
]

func families() -> void:
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	# Coque commune : Entraînement est un onglet de Tactique (plus d'entrée dans le rail).
	app._navigate("Composition")
	await settle()
	var training: Button = app.find_child("TacticsTab4",true,false)
	await click(training)
	await settle()
	check(app.route=="Composition" and app.find_child("TacticsTabOpenFull",true,false)!=null,"Onglet Entraînement de Tactique dans la même page")
	await click(app.find_child("TacticsTabOpenFull",true,false))
	await settle()
	var week: Control = app.find_child("ImmersiveTraining",true,false)
	check(week!=null and app.management_ui.preparation.tab==2,"Plan d'entraînement : raccordé à la vraie préparation")
	if week!=null:
		await capture("09-entrainement-2560x1440")
		app.Immersive.open_preparation(app,0)
		await settle()
	for item: Array in FAMILIES:
		app._navigate(item[0])
		await settle()
		var view: Control = app.find_child(item[1],true,false)
		check(view!=null and view.is_visible_in_tree(),"Gabarit raccordé au vrai parcours · "+str(item[0])+" · route "+str(app.route)+" · vue "+str(item[1])+" trouvée : "+str(view!=null)+" · presse vide : "+str(app.model.get("clubLife",{}).get("press",{}).is_empty()))
		if item[0]=="Formation":
			var selected: String = app.management_ui.immersive_academy.get("player","")
			var roster: Array = app.model.decisions.development.academy
			var matches := roster.filter(func(p: Dictionary): return p.id==selected)
			# Plus de dossier fixe à droite (19/11/2026) : le clic sur le nom ouvre la fiche complète de l'Espoir.
			check(matches.size()==1 and app.find_child("AcademyImmersiveDossier",true,false)==null and app.find_child("AcademyName_"+str(selected).validate_node_name(),true,false)!=null,"Formation : nom de l'Espoir cliquable, sans dossier fixe")
			if matches.size()==1 and app.navigation_controller.open_entity({"kind":"academy","id":str(selected)}):
				await settle()
				# Notation façon FM (choix B de Léo, 24/11) : lettre du staff en pastille ronde, estimée sur le niveau général
				# (jamais la note au poste), aucun chiffre du moteur.
				var general := app.find_child("PlayerGlobalRating",true,false) as Control
				var attendue := Notation.texte_note(Notation.resume(app.model,matches[0],true).niveau_note)
				check(app.route=="Formation" and general!=null and str(general.get_meta("lettre",""))==attendue and general.find_children("*","Label",true,false).all(func(l: Label): return not l.text.is_valid_int()),"La fiche d'un Espoir montre la lettre du staff sur son niveau général, sans chiffre : "+(str(general.get_meta("lettre","")) if general!=null else "absente")+" / "+attendue)
				check(app.find_child("FullPlayerTab4",true,false)!=null,"Fiche d'un Espoir : onglet Développement (suivi individuel sans fenêtre)")
				app._navigate("Formation")
				await settle()
			else: check(false,"La progression Formation distingue le vrai niveau général de la note au poste")
		if item[0]=="Recrutement":
			check(caption_fits(app.find_child("MarketSort_Niveau",true,false)),"Le libellé de tri par niveau reste entier en 1440p")
		if view!=null: await capture(item[2]+"-2560x1440")
		if item[0]=="Presse" and view!=null: await press_panes()
	app._navigate("Finances")
	await settle()
	var wages: Button = app.find_child("FinanceTab_wages",true,false)
	check(wages!=null,"Onglet des salaires actif en Finances")
	if wages!=null:
		await click(wages)
		await settle()
		check(app.find_child("FinanceLedgerPlot",true,false)==null,"Les salaires ont leur propre composition")
		await capture("19-finances-salaires-2560x1440")
	app._navigate("Classements")
	await settle()
	var calendar: Button = app.find_child("Section_Calendrier",true,false)
	if calendar!=null: await click(calendar)
	await settle()
	check(app.route=="Calendrier","Compétitions ouvre le calendrier avec son onglet")
	app._navigate("Composition")
	await settle()
	var set_piece: Button = app.find_child("TacticsTab2",true,false)
	if set_piece!=null: await click(set_piece)
	await settle()
	check(app.route=="Composition" and app.find_child("TacticsTabOpenFull",true,false)!=null,"Phases arrêtées : onglet de la Tactique")
	await click(app.find_child("TacticsTabOpenFull",true,false))
	await settle()
	check(app.route=="Plan de jeu" and app.find_child("PlaybookTabs",true,false).current_tab==1,"Carnet de jeu ouvre la sous-vue des phases arrêtées")
	var lineout: TextureRect = app.find_child("Art_lineout_analysis",true,false)
	check(lineout!=null and lineout.texture!=null and lineout.is_visible_in_tree(),"La photo de touche apparaît dans les phases arrêtées")
	await capture("38-plan-de-jeu-phases-2560x1440")

func press_panes() -> void:
	# Revue de presse, onglet de Compétitions (accord de Léo via le directeur, 30/11) : Journal puis Historique ; plus d'onglet Portraits.
	check(app.find_child("RevueVueJournal",true,false)!=null and app.find_child("RevueVueHistorique",true,false)!=null and app.find_child("PressCanvasTab2",true,false)==null,"La Revue de presse ouvre le journal avec ses deux vues (Journal, Historique), sans Portraits")
	if app.find_child("RevueVueHistorique",true,false)==null: return
	await click(app.find_child("RevueVueHistorique",true,false))
	await settle()
	check(app.find_child("RevueArchives",true,false)!=null and app.find_child("RevueArchives",true,false).is_visible_in_tree(),"Le clic monte le contenu réel de l'historique")
	await capture("50-presse-historique-2560x1440")
	await click(app.find_child("RevueVueJournal",true,false))
	await settle()
	check(app.find_child("RevuePapier",true,false)!=null,"Revenir au journal réaffiche la feuille")
	if app.management_ui.get("competition") is Dictionary: app.management_ui.competition.tab="league"

func desktop_1080() -> void:
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	root.size=Vector2i(1920,1080)
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
	await settle()
	for item: Array in FAMILIES:
		app._navigate(item[0])
		await settle()
		var view: Control = app.find_child("ImmersiveFinance" if item[0]=="Finances" else item[1],true,false)
		check(view!=null and view.is_visible_in_tree(),"Vue immersive ouverte directement en 1080p · "+str(item[0]))
		var work: ScrollContainer = app.body_scroll
		var bar := work.get_v_scroll_bar()
		# La grille mensuelle du Monde grandit avec les lignes de chaque jour (séances, matchs, retours) : son défilement vertical est propre
		# au contenu, seule la largeur doit tenir.
		check(app.body.size.x<=work.size.x+1 and (bar.max_value<=bar.page+1 or item[0]=="Calendrier"),"Gabarit contenu dans la surface 1080p · "+str(item[0])+" · défilement=%s/%s · table=%s" % [str(bar.max_value),str(bar.page),str(app.get_meta("calendar_table",false))])
		if item[0]=="Recrutement":
			for id in ["MarketSort_Niveau","MarketSort_Âge"]:
				check(caption_fits(app.find_child(id,true,false)),"Libellé de tri entier en 1080p · "+id)
		if item[0] in ["Club","Recrutement"]: await capture(item[2]+"-1920x1080")
		# « Presse » ouvre l'onglet Revue de presse de Compétitions (accord de Léo via le directeur, 30/11) : Classements reprend son tableau.
		if item[0]=="Presse" and app.management_ui.get("competition") is Dictionary: app.management_ui.competition.tab="league"
	app.Immersive.open_training(app)
	await settle()
	check(app.find_child("ImmersiveTraining",true,false)!=null,"Entraînement ouvre son gabarit à 1080p")
	await capture("09-entrainement-1920x1080")
	app._navigate("Match")
	await settle()
	# Avant le coup d'envoi : tableau de bord (match_avant.gd) avec l'affiche photo du tunnel ; le terrain 3D revient au coup d'envoi.
	var pitch: Control = app.find_child("ImmersiveMatchPitch",true,false)
	var tunnel: TextureRect = app.find_child("MatchPosterPhoto",true,false)
	check(pitch!=null and tunnel!=null and tunnel.texture!=null and tunnel.is_visible_in_tree(),"Le jour de match conserve son visuel et la scène à 1080p")
	var kickoff_1080: Control = app.match_screen.opening.kickoff if app.match_screen!=null and "opening" in app.match_screen and app.match_screen.opening!=null else null
	if kickoff_1080!=null:
		check(kickoff_1080.is_visible_in_tree() and Rect2(Vector2.ZERO,Vector2(root.size)).grow(1).encloses(kickoff_1080.get_global_rect()),"Coup d’envoi directement accessible en 1080p")
	await capture("27-avant-match-1920x1080")
	root.size=Vector2i(1280,720)
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
	await settle()
	# Gabarits riches ouverts dès 1280 × 720 (shell.gd, RICH_FROM_720P) ; les autres gardent le repli compact.
	var rich_720: Array = app.Immersive.RICH_FROM_720P
	check(rich_720.has("Classements") and rich_720.has("Finances") and rich_720.has("Recrutement") and rich_720.has("Préparation") and rich_720.has("Plan de jeu") and rich_720.has("Centre"),"Liste explicite des gabarits riches dès 720p")
	# open_training (ci-dessus) laisse la Préparation sur l'Entraînement : la boucle ouvre d'abord le Dossier.
	if app.management_ui.get("preparation") is Dictionary: app.management_ui.preparation.tab = 0
	app.management_ui.market.immersive_tab = 0
	for route: String in ["Finances","Calendrier","Formation","Plan de jeu","Centre","Préparation","Recrutement",
		"Classements","Club","Staff","Travail du club","Stratégie","Presse","Rivalités","Vestiaire","Carrière"]:
		app._navigate(route)
		await settle()
		# « Presse » est l'onglet Revue de presse de Compétitions (famille Classements, accord de Léo via le directeur, 30/11) : mêmes contrôles de gabarit riche.
		if route!="Rivalités" and rich_720.has("Classements" if route=="Presse" else route):
			var family: Array = FAMILIES.filter(func(item: Array): return item[0]==route)[0]
			var rich_view: Control = app.find_child("ImmersiveFinance" if route=="Finances" else family[1],true,false)
			check(rich_view!=null and rich_view.is_visible_in_tree(),"Gabarit riche ouvert en 720p · "+route)
			check(app.find_child("CompactRouteArt",true,false)==null,"Plus de repli compact en 720p · "+route)
			if route in ["Préparation","Plan de jeu","Centre"]:
				# Commandes denses revues pour la densité 0,5 (C.reach) : texte et cibles contrôlés.
				rich_720_readable(rich_view,route)
				if route=="Préparation": await capture("20-preparation-1280x720")
			else:
				var smallest := smallest_text(app.root_content)
				check(smallest[0]>=11.0,"Aucun texte sous 11 px en 720p · %s · %.1f px · %s « %s »" % [route,smallest[0],smallest[1],smallest[2]])
			if route=="Travail du club":
				# « Voir l'entraînement » est posé dans le gabarit : il ne pousse plus la page ni n'ajoute de défilement.
				var observe := app.find_child("ContextualObserveTraining",true,false) as Button
				check(observe!=null and observe.is_visible_in_tree() and observe.get_parent().is_ancestor_of(rich_view) and not observe.get_parent() is Container,"Travail du club : « Voir l'entraînement » intégré au gabarit")
				check(app.find_child("ContextualPageWorkspace",true,false)==null,"Travail du club : pas de défilement ajouté autour de la page")
				if observe!=null: check(Rect2(Vector2.ZERO,app.size).encloses(observe.get_global_rect()),"Travail du club : « Voir l'entraînement » entier dans la fenêtre")
			if route in ["Classements","Recrutement","Club","Carrière"]: await capture(family[2]+"-1280x720")
		elif route=="Calendrier":
			check(app.find_child("CalendarShowMonth",true,false)!=null,"Calendrier en 720p : liste et lien vers le programme du mois")
		elif route=="Rivalités":
			var tab := app.find_child("RivalryTab0",true,false) as Button
			# « Tableau des duels » (maquette A, 08/12/2026) : plus de bandeau photo, les trois chiffres et la liste.
			check(app.find_child("RivalryHeroTile0",true,false)!=null and app.find_child("RivalryPairs",true,false)!=null,"Rivalités à 720p : chiffres et tableau des duels")
			check(tab!=null and tab.get_meta("immersive_style_applied",false) and tab.focus_mode==Control.FOCUS_ALL and not tab.disabled,"Le tableau paginé garde ses commandes immersives et accessibles à 720p")
			await capture("61-rivalites-1280x720")
		else:
			var art: Control = app.find_child("CompactRouteArt",true,false)
			var photo: TextureRect = art.get_child(0) as TextureRect if art!=null else null
			check(photo!=null and photo.texture!=null and art.is_visible_in_tree(),"Illustration visible dans le repli à 720p · "+route)
			var first_action: Button = null
			for candidate: Button in app.body.find_children("*","Button",true,false):
				# « OBSERVER LA PRÉPARATION » (ContextualObserveTraining) est l'entrée du système contextuel (director.gd),
				# posée en tête du corps de « Travail du club » avec le style du bandeau contextuel : la DA compacte
				# s'applique aux commandes propres de la page, pas à cette entrée.
				if candidate.is_visible_in_tree() and candidate.name != "ContextualObserveTraining": first_action = candidate; break
			# Certaines pages s'ouvrent désormais sur un bandeau contextuel : la première vraie commande visible porte la DA.
			# Un club sans parcours à examiner ouvre un Centre sans aucune commande : la page est alors la seule chose à contrôler.
			if first_action == null and route == "Centre" and app.body.find_child("CarnetAcademyPathways",true,false) != null:
				first_action = null
				check(art != null and app.body.find_children("*","Button",true,false).filter(func(b: Button): return b.is_visible_in_tree()).is_empty(),"Le Centre sans parcours n'offre aucune commande à styler")
			else: check(first_action != null and first_action.get_meta("immersive_style_applied",false),"Les vraies actions de la page utilisent la DA compacte · "+route+" · "+(str(first_action.name)+" "+str(first_action.get_meta_list()) if first_action!=null else "aucune commande · boutons="+str(app.body.find_children("*","Button",true,false).map(func(b: Button): return "%s:%s:%s" % [b.name,b.text,b.is_visible_in_tree()]))+" · corps="+str(app.body.get_children().map(func(node: Node): return node.name))))
		check(app.body.size.x<=app.body_scroll.size.x+1,"Le repli ne rogne pas la largeur utile · "+route)
		if route=="Finances": await capture("12-finances-1280x720")
	await rich_720_subpages()
	root.size=Vector2i(2560,1440)
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
	await settle()

## Sous-pages riches en 1280 × 720 : Consignes, les cinq onglets de l'Entraînement et les trois du Plan de jeu.
func rich_720_subpages() -> void:
	app.Immersive.open_preparation(app,1)
	app._render()
	await settle()
	var consignes := app.find_child("PreparationConsignes",true,false) as Control
	check(consignes!=null and consignes.is_visible_in_tree(),"Consignes ouvertes dans la Préparation riche en 720p")
	rich_720_readable(app.find_child("ImmersivePreparation",true,false) as Control,"Préparation · Consignes")
	app.management_ui.preparation.tab = 0
	for tab in 3:
		if not app.management_ui.get("immersive_training") is Dictionary: app.management_ui.immersive_training = {}
		app.management_ui.immersive_training.tab = tab
		app.Immersive.open_training(app)
		app._render()
		await settle()
		var training := app.find_child("ImmersiveTraining",true,false) as Control
		check(training!=null and training.is_visible_in_tree() and app.find_child("CompactRouteArt",true,false)==null,"Entraînement riche en 720p · onglet %d" % tab)
		rich_720_readable(training,"Entraînement · onglet %d" % tab)
		if tab == 0: await capture("09-entrainement-%d-1280x720" % tab)
	app.management_ui.immersive_training.tab = 0
	app.management_ui.preparation.tab = 0
	app._navigate("Plan de jeu")
	for tab in 3:
		app.management_ui.playbook_tab = tab
		app._render()
		await settle()
		var playbook := app.find_child("ImmersivePlaybook",true,false) as Control
		check(playbook!=null and playbook.is_visible_in_tree(),"Plan de jeu riche en 720p · onglet %d" % tab)
		rich_720_readable(playbook,"Plan de jeu · onglet %d" % tab)
	app.management_ui.playbook_tab = 0
	# Sélections (30/11/2026, accord de Léo via le directeur, 30/11) : mêmes fonctions, même seuil de 24 px.
	for section: String in ["callups", "offers", "availability"]:
		app.management_ui.international_section = section
		app._navigate("Sélections")
		await settle()
		var selections := app.find_child("InternationalSelections",true,false) as Control
		check(selections!=null and selections.is_visible_in_tree(),"Sélections riche en 720p · %s" % section)
		rich_720_readable(selections,"Sélections · %s" % section)
	app.management_ui.international_section = "callups"

func navigation_flow() -> void:
	app._navigate("Bureau")
	await settle()
	await click(app.find_child("OfficeTrainingPorte",true,false))
	await settle()
	check(app.find_child("ImmersiveTraining",true,false)!=null,"Le dossier d’entraînement du Bureau ouvre sa vraie page")
	var command_id: int = app.bridge._next_id
	await click(app.find_child("ImmersiveContinue",true,false))
	await settle()
	check(app.route=="Match" and app._live().is_empty() and app.management_ui.preparation.tab==2 and app.bridge._next_id==command_id,"Continuer ouvre l’avant-match sans lancer la rencontre et mémorise l’entraînement")
	var back: Button = app.find_child("NavigationBack",true,false)
	var forward: Button = app.find_child("NavigationForward",true,false)
	# L'avant-match se joue hors coque (revue DA du 19/11/2026) : pas de boutons ← → dans une barre haute absente, l'historique
	# reste accessible au clavier (Alt gauche / Alt droite) ; dans la coque, il reste accessible à la souris.
	if app.get_meta("hors_coque",false):
		check(back==null and app.navigation_controller._destination(-1)>=0 and app.navigation_controller._destination(1)<0,"L’historique de lecture est accessible au clavier depuis l’avant-match hors coque")
		await key(KEY_LEFT,false,true)
	else:
		check(back!=null and not back.disabled and forward!=null and forward.disabled,"L’historique de lecture est accessible à la souris")
		if back!=null: await click(back); await settle()
		else: await key(KEY_LEFT,false,true)
	check(app.find_child("ImmersiveTraining",true,false)!=null,"Retour restaure l’entraînement plutôt que le dossier adverse")
	await key(KEY_RIGHT,false,true)
	check(app.route=="Match" and app._live().is_empty(),"Alt droite rétablit l’avant-match")
	var original_size := root.size
	root.size = Vector2i(1280, 720)
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
	app._navigate("Bureau")
	await settle()
	await click(app.find_child("ImmersiveContinue",true,false))
	await settle()
	# Préparation riche dès 720p : l'Entraînement s'ouvre par son onglet de la Préparation (et de Tactique).
	await click(app.find_child("PreparationTabEntrainement",true,false))
	await settle()
	check(app.route=="Préparation" and app.management_ui.preparation.tab==2 and app.find_child("ImmersiveTraining",true,false)!=null,"Entraînement riche sélectionné dans la Préparation en 720p")
	command_id = app.bridge._next_id
	await click(app.find_child("ImmersiveContinue",true,false))
	await settle()
	check(app.route=="Match" and app._live().is_empty() and app.bridge._next_id==command_id,"Continuer ouvre l’avant-match en 720p sans commande")
	check(app.find_child("MatchPosterPhoto",true,false)!=null,"L’avant-match illustré s’ouvre aussi en 720p")
	var match_smallest := smallest_text(app.root_content)
	check(match_smallest[0]>=11.0,"Aucun texte sous 11 px dans l’avant-match en 720p · %.1f px · %s « %s »" % [match_smallest[0],match_smallest[1],match_smallest[2]])
	await key(KEY_LEFT,false,true)
	check(app.route=="Préparation" and app.management_ui.preparation.tab==2,"Alt gauche retrouve l’onglet Entraînement sélectionné sur place")
	root.size = original_size
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
	# Le gabarit natif se redimensionne après un délai (cf. resize_shell) : sans cette attente, l'effectif s'ouvre
	# encore en repli compact (ni tableau ni fiche complète).
	await create_timer(.16).timeout
	await settle()
	# La fiche complète est un état mémorisé (meta immersive08_full_player) : on part du tableau de l'effectif.
	app.set_meta("immersive08_full_player",false)
	# L'alerte contrat de la Réception ouvre l'effectif sur l'onglet « Contrats », mémorisé : on revient au tableau d'ensemble.
	app.management_ui.roster.immersive_tab = 0
	app._navigate("Effectif")
	await settle()
	var player_id: String = app.selected_player
	var open_full: Button = null
	# Clic sur le nom du joueur = fiche complète (décision de Léo, 19/11/2026 ; plus de dossier fixe à droite).
	for attempt in 40:
		open_full = app.find_child("SquadOpenPlayer_"+player_id.validate_node_name(),true,false) as Button
		if open_full != null: break
		await process_frame
	check(open_full != null, "L’effectif propose l’ouverture de la fiche joueur · route "+str(app.route)+" · fiche="+str(app.find_child("ImmersivePlayerFull",true,false)!=null)+" · tableau="+str(app.find_child("ImmersiveRosterTable",true,false)!=null)+" · taille "+str(root.size)+" · app "+str(app.size)+" · fenêtre "+str(app.get_window().size)+" · joueurs="+str(app.model.get("squad",[]).size())+" · corps="+str(app.body.get_child_count() if app.body!=null else -1)+" · enfants="+str(app.body.get_children().map(func(node: Node): return node.name) if app.body!=null else []))
	if open_full != null:
		await click(open_full)
		await settle()
	await click(app.find_child("Nav_Bureau",true,false))
	await settle()
	await key(KEY_LEFT,false,true)
	check(app.selected_player==player_id and app.find_child("ImmersivePlayerFull",true,false)!=null,"Retour historique restaure la fiche du même joueur")
	await key(KEY_LEFT,false,true)
	check(app.selected_player==player_id and app.find_child("ImmersiveRosterTable",true,false)!=null,"La fiche et le tableau de l’effectif sont deux étapes distinctes")
	app._navigate("Réception")
	await settle()
	var training_task: Button
	# La recommandation est dans le panneau du courrier ouvert : on ouvre les lignes de « Tous ».
	for onglet in ["InboxFolder0"]:
		if training_task != null: break
		var chip := app.find_child(onglet, true, false) as Button
		if chip == null: continue
		chip.pressed.emit()
		await settle()
		var ouvertes: VBoxContainer = await expand_threads()
		for index in message_rows(ouvertes).size():
			var lignes: Array = message_rows(app.find_child("InboxMessageRows", true, false))
			if index >= lignes.size(): break
			lignes[index].pressed.emit()
			await settle()
			for task: Button in app.find_children("InboxRecommendation*","Button",true,false):
				if task.text == "Organiser la charge de la semaine": training_task = task; break
			if training_task != null: break
	check(training_task!=null,"La Réception propose la charge collective encore à décider · boutons : "+str(app.find_children("InboxRecommendation*","Button",true,false).map(func(b: Button): return b.text)))
	if training_task!=null:
		await click(training_task)
		await settle()
		check(app.find_child("ImmersiveTraining",true,false)!=null,"La recommandation de charge ouvre l’entraînement")

func dialogs() -> void:
	app._navigate("Bureau")
	await settle()
	var open_notebook: Button = app.find_child("OpenCoachNotebook",true,false)
	check(open_notebook!=null,"Le Bureau donne accès au carnet personnel")
	if open_notebook!=null:
		await click(open_notebook)
		await settle()
		var notebook: AcceptDialog = app.get_node_or_null("CoachNotebook")
		check(notebook!=null and notebook.visible and notebook.find_child("CoachNoteText",true,false)!=null,
			"Le carnet du Bureau ouvre le vrai éditeur de notes")
		if notebook!=null:
			await capture("39-carnet-coach-2560x1440")
			var editor := notebook.find_child("CoachNoteText",true,false) as TextEdit
			editor.grab_focus()
			editor.insert_text_at_caret("Repère de recette")
			root.size=Vector2i(1280,720)
			if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
			await create_timer(.17).timeout
			await settle()
			check(Rect2i(Vector2i.ZERO,root.size).encloses(Rect2i(notebook.position,notebook.size))
				and absi(notebook.position.x*2+notebook.size.x-root.size.x)<=2
				and editor.text=="Repère de recette" and editor.has_focus(),"Carnet centré après resize sans perdre la saisie ni le focus")
			await capture("40-carnet-coach-1280x720")
			app._clear_dialogs()
			root.size=Vector2i(2560,1440)
			if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
			await settle()
	# Coque commune : Ctrl K met le focus dans le champ de la barre haute (aucune fenêtre) ; Entrée ouvre l'écran Recherche.
	await key(KEY_K,true)
	var search: LineEdit = app.root_content.find_child("ImmersiveSearch",true,false)
	check(search!=null and search.has_focus() and app.get_node_or_null("NavigationPalette")==null,"Ctrl K : focus dans la recherche de la barre, sans fenêtre")
	if search!=null and search.has_focus():
		search.text="entrainement"
		await key(KEY_ENTER)
		await capture("31-recherche-2560x1440")
		var result: Button = app.root_content.find_child("SearchResult0",true,false)
		check(app.route=="Recherche" and result!=null,"Entrée ouvre l'écran Recherche avec ses résultats")
		if result!=null: await click(result); await settle()
		check(app.route=="Préparation" and app.find_child("ImmersiveTraining",true,false)!=null,"Le résultat ouvre le véritable menu Entraînement")
	app.preferences_window()
	await settle()
	var preferences: AcceptDialog = app.get_node_or_null("PreferencesDialog")
	check(preferences!=null and preferences.visible and preferences.find_child("PreferencesMotion",true,false)!=null,"Paramètres natifs et mode calme disponibles")
	if preferences!=null and preferences.visible:
		check(Rect2i(Vector2i.ZERO,root.size).encloses(Rect2i(preferences.position,preferences.size)),"La fenêtre de paramètres tient dans l’écran 1440p")
		await capture("32-parametres-2560x1440")
		var tabs: TabContainer = preferences.find_child("PreferencesTabs",true,false)
		tabs.current_tab=1
		await settle()
		check(tabs.find_child("PreferencesInterfaceVolume",true,false).is_visible_in_tree() and tabs.find_child("PreferencesStadiumVolume",true,false).is_visible_in_tree(),"L’onglet Son conserve les deux volumes indépendants")
		root.size=Vector2i(1440,900)
		if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
		await create_timer(.17).timeout
		await settle()
		check(Rect2i(Vector2i.ZERO,root.size).encloses(Rect2i(preferences.position,preferences.size)) and tabs.current_tab==1,"Redimensionner conserve l’onglet et toute la fenêtre des paramètres")
		await capture("34-parametres-son-1440x900")
		preferences.canceled.emit()
		root.size=Vector2i(2560,1440)
		if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
		await settle()
	app.pause_menu()
	await settle()
	var pause: AcceptDialog = app.get_node_or_null("ImmersivePauseMenu")
	check(pause!=null and pause.visible,"Menu carrière et sauvegardes ouvrable")
	if pause!=null and pause.visible:
		check(Rect2i(Vector2i.ZERO,root.size).encloses(Rect2i(pause.position,pause.size)),"Le menu carrière tient dans l’écran")
		await capture("33-menu-carriere-2560x1440")
		app.file_dialog.current_dir=OS.get_environment("CD_IMMERSIVE_ARTIFACTS")
		pause.custom_action.emit("export")
		await settle()
		check(app.file_dialog.visible and not app.import_mode,"Exporter ouvre le vrai choix du fichier")
		var filename: String = app.file_dialog.current_file
		await capture("41-export-carriere-2560x1440")
		root.size=Vector2i(1280,720)
		if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
		await create_timer(.17).timeout
		await settle()
		var list_height := 0.0
		for list: ItemList in app.file_dialog.get_vbox().find_children("*","ItemList",true,false):
			if list.is_visible_in_tree(): list_height=maxf(list_height,list.size.y)
		check(list_height>=160 and app.file_dialog.current_file==filename,"Le sélecteur garde sa liste et le nom de fichier en 720p")
		await capture("42-export-carriere-1280x720")
		app.file_dialog.hide()
		root.size=Vector2i(2560,1440)
		if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
		await settle()
	await key(KEY_F1)
	check(app.coach.expanded,"F1 ouvre l’aide du coach")
	await capture("35-coach-gabi-2560x1440",false)
	app.coach.close()
	await key(KEY_S,true)
	await worker()
	check(app.last_command=="save" and app.bridge.last_response_ok,"Ctrl S sauvegarde via le moteur")

func footer_feedback() -> void:
	root.size=Vector2i(1280,720)
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
	await create_timer(.26).timeout
	await settle()
	var button: Button = app.find_child("DecisionFeedbackButton",true,false)
	# Gabi vit dans le bandeau du haut (14/11/2026) : plus de dock dans le pied de page.
	var dock: Control = app.find_child("GabiBandeau",true,false)
	# Coque commune : médaillon de Gabi (54 × 36 px à 1920) à côté de « F1 », au moins 24 px en 720p.
	check(dock!=null and dock.is_visible_in_tree() and dock.get_global_rect().size.x>=24,"Place physique pour Gabi dans le bandeau en 720p")
	check(button!=null and not button.disabled and not dock.get_global_rect().intersects(button.get_global_rect()),"Le reçu et le coach ont des cibles distinctes en 720p")
	if button!=null:
		await click(button)
		await settle()
		var feedback: AcceptDialog = app.get_node_or_null("DecisionFeedbackDialog")
		check(feedback!=null and feedback.visible,"Le premier clic réel ouvre le reçu, même avec Gabi")
		if feedback!=null: feedback.queue_free()
	root.size=Vector2i(2560,1440)
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
	await settle()

func match_flow() -> void:
	app._navigate("Match")
	await settle()
	var frame: Control = app.find_child("ImmersiveMatchPitch",true,false)
	check(frame!=null and app.find_child("MatchPosterPhoto",true,false)!=null,"Avant-match illustré dans le vrai écran de rencontre")
	if frame==null: return
	var scene: Node3D = app.match_view
	var match_ui: Control = app.match_screen
	await capture("27-avant-match-2560x1440")
	# Un rendez-vous de direction peut s'être ouvert pendant le parcours : le moteur refuse alors la rencontre.
	await ContextualFlow.settle_club_meetings(app, self, check)
	# Avant le coup d'envoi, le bouton visible est celui du bandeau du tableau de bord (même action que app.pause_button).
	var kickoff: Button = match_ui.opening.kickoff if "opening" in match_ui and match_ui.opening!=null and match_ui.opening.is_visible_in_tree() else app.pause_button
	var kickoff_rect := kickoff.get_global_rect()
	var event_seen := {"pressed":false}
	kickoff.pressed.connect(func(): event_seen.pressed=true,CONNECT_ONE_SHOT)
	await click(kickoff)
	await worker()
	var scene_kept_at_kickoff: bool = app.match_view==scene and app.match_screen==match_ui
	# Depuis la causerie d'avant-match, le coup d'envoi attend qu'elle soit traitée : on la passe par la commande publique.
	var talk_scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	if talk_scene is Dictionary and str(talk_scene.get("phase", "")) == "pre":
		await ContextualFlow.skip_talk(app, self, "pre", check)
		await settle()
	# Une fois la rencontre lancée, le direct est tenu par l'écran contextuel (ContextualLiveMatch, ui/contextual/live_view.gd) qui
	# remplace l'écran de l'avant-match : on relit l'écran réellement affiché et on contrôle ses vrais éléments.
	match_ui = app.match_screen
	var live_ready: bool = app.model.get("live") is Dictionary and match_ui!=null and is_instance_valid(match_ui)
	var contextual: bool = live_ready and match_ui.name == "ContextualLiveMatch"
	check(live_ready and (contextual or not match_ui.opening.visible),
		"Coup d’envoi réel ouvre le direct et retire l’ouverture · clic=%s, commande=%s, erreur=%s, contrôle=%s, direct=%s, causerie=%s, sélection=%s, route=%s, écran=%s, scène conservée au clic=%s"
		% [str(event_seen.pressed), app.last_command, app.last_error, str(kickoff_rect), str(typeof(app.model.get("live"))), str(app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")), str(app.model.get("selection",{}).get("valid")), str(app.route), str(match_ui.name if match_ui!=null else null), str(scene_kept_at_kickoff)])
	if not live_ready: return
	check(contextual,"Le direct est tenu par l’écran contextuel du match")
	if not contextual: return
	var live_stage: Node3D = match_ui.stage
	check(live_stage!=null and live_stage.is_inside_tree(),"Le direct porte sa scène de match")
	await command("tick",{"steps":12})
	await command("pause",{"paused":true})
	match_ui = app.match_screen
	check(app.model.live.paused and match_ui.play.text=="Reprendre" and not match_ui.clock.text.strip_edges().is_empty() and match_ui.clock.text!="TERMINÉ","Le direct reflète la vraie pause · "+str(match_ui.play.text)+" · "+str(match_ui.clock.text))
	await capture("28-match-direct-2560x1440")
	var journal_tab: Button
	for button: Button in match_ui.find_children("*","Button",true,false):
		if button.text=="JOURNAL": journal_tab=button; break
	check(journal_tab!=null,"Le direct propose l’onglet Journal")
	if journal_tab!=null:
		await click(journal_tab)
		await settle()
		if match_ui.drawer_tab!="Journal":
			print("DIAG journal : clic sans effet, bouton ",journal_tab.get_global_rect()," visible=",journal_tab.is_visible_in_tree()," désactivé=",journal_tab.disabled," onglet=",match_ui.drawer_tab," fenêtre=",root.size)
			journal_tab.pressed.emit()
	await settle()
	check(match_ui.drawer_tab=="Journal" and match_ui._journal_shell.visible,"Le journal du match reste accessible au clic")
	var score_before: Array = app.model.live.score.duplicate()
	root.size=Vector2i(1280,720)
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
	await create_timer(.16).timeout
	await settle()
	check(app.match_screen==match_ui and match_ui.stage==live_stage and match_ui.drawer_tab=="Journal" and match_ui._journal_shell.visible and app.model.live.score==score_before,"Resize du direct préserve scène, onglet et score · écran conservé=%s · scène conservée=%s · onglet=%s" % [str(app.match_screen==match_ui),str(is_instance_valid(match_ui) and match_ui.stage==live_stage),str(match_ui.drawer_tab if is_instance_valid(match_ui) else "")])
	check(is_instance_valid(match_ui) and Rect2(Vector2.ZERO,Vector2(root.size)).grow(1).encloses(match_ui.get_global_rect()),"Le direct tient dans la fenêtre en 720p après resize")
	await capture("29-journal-direct-1280x720")
	root.size=Vector2i(2560,1440)
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_size(root.size)
	await settle()
	await command("delegate")
	match_ui = app.match_screen
	check(app.model.live.finished and match_ui!=null and match_ui.finish.visible and match_ui.clock.text=="TERMINÉ" and not app.match_finish.disabled,"La fin du vrai match expose résultat et validation")
	await capture("30-resultat-2560x1440")
	# Après-match (ui/contextual/apres_match.gd) : il recouvre le direct et porte « Valider le résultat ».
	await settle()
	var apres: Variant = match_ui.get("apres_match") if is_instance_valid(match_ui) else null
	var valider := (apres as Control).find_child("ApresMatchValider", true, false) as Button if apres is Control and is_instance_valid(apres) else null
	check(valider != null and valider.is_visible_in_tree(), "L’après-match recouvre le direct avec « Valider le résultat »")
	await click(valider if valider != null else app.match_finish)
	await worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	check(app.model.live==null and not app.model.history.is_empty(),"La validation du résultat alimente l’historique de carrière")

func run() -> void:
	check(ResourceLoader.exists("res://ui/immersive08/components.gd"), "Composants natifs de la DA approuvée disponibles")
	if not failures.is_empty():
		print("immersive08 : ", checks, " contrôles, ", failures.size(), " échecs")
		quit(1)
		return
	var kit: GDScript = load("res://ui/immersive08/components.gd")
	check(kit.font(700).resource_path.ends_with("BarlowCondensed-Bold.tres"), "Graisse700 exacte des titres approuvés")
	check(kit.font(500).resource_path.ends_with("BarlowCondensed-Medium.tres"), "Graisse500 exacte des libellés approuvés")
	var card: Control = kit.card("TITRE RÉEL", Vector2(600, 400))
	root.add_child(card)
	await process_frame
	check(card is PanelContainer, "Tuile native indépendante")
	check(card.find_child("CardTitle", true, false).text == "TITRE RÉEL", "Titre éditable, pas texte dans une image")
	var button: Button = kit.button("Décider", func(): card.set_meta("action", true), true)
	card.get_meta("content").add_child(button)
	button.pressed.emit()
	check(card.get_meta("action", false), "Bouton fonctionnel")
	check(button.focus_mode == Control.FOCUS_ALL, "Action accessible au clavier")
	var photo: Control = kit.photo("office-hero", Vector2(400, 280))
	card.get_meta("content").add_child(photo)
	check(photo is TextureRect and photo.texture != null, "Illustration décodée par Godot")
	check(photo.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Illustration ne bloque pas les actions")
	for id in ["brand", "tactics-briefing", "training-session", "stadium", "academy-training", "trophy", "scouting", "hospitality", "forest", "player-hero", "recruit-profile", "mail-staff"]:
		var texture: Texture2D = kit.texture(id)
		check(texture != null and texture.get_width() > 0, "Texture native : " + id)
	card.queue_free()
	await process_frame
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(2560, 1440)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await worker()
	var scope := OS.get_environment("CD_IMMERSIVE_SCOPE")
	if scope in ["pacific", "japan", "japan-d2", "nationale", "nationale-compact", "champ", "champ-compact"]:
		app.set_meta("calendar_table",true)
		match scope:
			"pacific": await pacific()
			"japan", "japan-d2": await japan(scope=="japan-d2")
			"champ", "champ-compact": await champ(scope=="champ-compact")
			_: await nationale(scope=="nationale-compact")
		check(parcours_fini, "Parcours interrompu avant sa fin · " + scope)
		app.queue_free()
		await settle()
		print("immersive08 ", scope, " : ", checks, " contrôles, ", failures.size(), " échecs")
		quit(0 if failures.is_empty() else 1)
		return
	if OS.get_environment("CD_IMMERSIVE_SCOPE") != "office": await entry()
	await command("new_career", {"club":0, "mode":"world-champ"})
	await ContextualFlow.settle_club_meetings(app, self, check)
	# Une carrière Monde s'ouvre sur la préparation d'avant-saison (aucune rencontre « next ») : on avance, jour après jour
	# par la vraie commande publique du calendrier, jusqu'au coup d'envoi de la première rencontre publiée, pour retrouver
	# un Bureau avec une rencontre à préparer.
	if not await ContextualFlow.prepare_match_day(app, self, check): return
	app._navigate("Bureau")
	await settle()
	check(app.find_child("ImmersiveShell", true, false) != null, "Raccordement dans le vrai rendu du jeu")
	var output := FileAccess.open(OS.get_environment("CD_IMMERSIVE_ARTIFACTS").path_join("model.json"), FileAccess.WRITE)
	output.store_string(JSON.stringify(app.model))
	output.close()
	check(ResourceLoader.exists("res://ui/immersive08/shell.gd"), "Shell immersif natif disponible")
	if ResourceLoader.exists("res://ui/immersive08/shell.gd"):
		var shell: GDScript = load("res://ui/immersive08/shell.gd")
		await command("export")
		var before: String = app.model.meta.exportText
		var disk := str(app.model.meta.dataDir).path_join("donnees.json")
		var bytes := FileAccess.get_file_as_bytes(disk)
		check(shell.render(app), "Rendu natif du Bureau pris en charge")
		await settle()
		for id in ["ImmersiveShell", "ImmersiveSidebar", "ImmersiveTopbar", "OfficeFixture", "OfficeXv", "OfficeGroup", "OfficeStandings", "OfficeJournal"]:
			check(app.find_child(id, true, false) != null, "Élément réel : " + id)
		check(app.size.x >= 2500, "2560p exploités sans agrandir un canvas 1600p")
		for id in ["OfficeFixture", "OfficeXv", "OfficeGroup", "OfficeStandings", "OfficeJournal"]:
			var tile: Control = app.find_child(id, true, false)
			if tile == null: continue
			check(tile.get_global_rect().end.x <= app.size.x + 1, "Tuile dans la largeur : " + id)
			check(tile.size.x >= 300, "Largeur utile en 1440p : " + id)
			# Le Bureau tient sur une page (30/11) : chaque bloc est entier dans le premier écran.
			check(tile.get_global_rect().end.y <= app.body_scroll.get_global_rect().end.y + 1, "Tuile entièrement visible en 1440p : " + id)
		# Composition « C2 Grand terrain » (08/12/2026) : quatre colonnes alignées en haut, dans l'ordre, sans se toucher
		# (messages ; mon XV ; classement ; prochain adversaire), le XV le plus large, XV et dernière colonne au même pied.
		var tetes: Array = ["OfficeJournal", "OfficeXv", "OfficeStandings", "OfficeFixture"].map(func(id: String): return app.find_child(id, true, false))
		var pied := app.find_child("OfficeClub", true, false) as Control
		check(tetes.all(func(bloc: Variant): return bloc != null) and pied != null, "Les quatre colonnes du Bureau sont présentes")
		if tetes.all(func(bloc: Variant): return bloc != null) and pied != null:
			var cadres: Array = tetes.map(func(bloc: Control): return bloc.get_rect())
			var largeur: float = cadres[0].size.x
			var parts := [1.08, 1.52, 1.04, .92]
			for i in 4:
				check(absf(cadres[i].position.y - cadres[0].position.y) <= 1.5, "Colonnes alignées en haut · %d · %s" % [i, str(cadres[i])])
				check(absf(cadres[i].size.x / largeur - parts[i] / parts[0]) <= .03, "Largeur de colonne du gabarit C2 · %d · %s" % [i, str(cadres[i])])
				if i > 0: check(cadres[i].position.x >= cadres[i - 1].end.x, "Colonnes sans chevauchement · %d" % i)
			check(absf(cadres[1].end.y - pied.get_rect().end.y) <= 4.0, "XV et dernière colonne au même pied · %s / %s" % [str(cadres[1]), str(pied.get_rect())])
		await capture("01-bureau-2560x1440")
		app._navigate("Effectif")
		shell.render(app)
		await settle()
		var roster: Control = app.find_child("ImmersiveRosterTable", true, false)
		if OS.get_environment("CD_IMMERSIVE_SCOPE") != "office": check(roster != null, "Table Effectif dense de la référence 1440p")
		if roster != null:
			# Fiche fixe de droite retirée (19/11/2026) ; panneaux XV / SEMAINE / GROUPE à gauche (21/11/2026, dépliés par
			# défaut, 470 + 24) : le tableau prend le reste de la largeur du gabarit ; le bandeau des filtres est aligné sur lui,
			# recherche à 16 de sa gauche (marge intérieure).
			# Haut de page à 24 au lieu de 22 depuis l'échelle d'espacements (oui de Léo, 25/12/2026) : tout descend de 2.
			# Le tableau descend jusqu’au bas libre de la coque (audit du 28/12 : bande vide) : sa hauteur suit la page.
			var page_effectif := app.find_child("CarnetSquad", true, false)
			var en_plus: float = page_effectif.haut_page - page_effectif.HAUT_PAGE
			check(en_plus > 0.0, "En 1440p, l’effectif prend la place libre sous le gabarit (%.0f)" % en_plus)
			# Tableaux communs (choix A de Léo, 28/12/2026) : onglets sous le titre, une seule rangée de filtres au-dessus des
			# en-têtes ; le tableau commence 156 plus haut et finit au même pied.
			reference_rects({"ImmersiveRosterTable":Rect2(774,318,1754,1028 + en_plus),
				"RosterTab0":Rect2(280,198,153,44), "RosterSearch":Rect2(790,264,273,42), "RosterSearchGlyph":Rect2(804,274,21,21)})
			check(app.find_child("PlayerDossier",true,false) == null and app.find_child("SelectedPlayerCard",true,false) == null, "Plus de dossier fixe à droite de l'effectif")
			var list: VBoxContainer = app.find_child("ImmersiveRosterRows", true, false)
			var row_buttons: Array = list.get_children().filter(func(node:Node):return node is Button)
			# La pagination à 24 lignes a été remplacée par une table complète à défilement interne
			# (voir godot-squad-column-sort : « au-delà de l'ancienne limite ») : chaque joueur du groupe a sa ligne.
			check(row_buttons.size() == app.model.squad.size(), "Une ligne par joueur du groupe dans la table à défilement interne")
			var all_ids: Array = row_buttons.map(func(node:Node):return str(node.get_meta("player_id")))
			check(app.find_child("RosterPaginationNext",true,false) == null, "Plus de pagination : le groupe entier défile dans la table")
			check(all_ids.size()==app.model.squad.size(), "Tout le groupe consultable sans changer de page")
			check(all_ids.all(func(id):return all_ids.count(id)==1), "Aucun joueur omis ou dupliqué dans la table")
			var roster_scroll := app.find_child("SquadScroll",true,false) as ScrollContainer
			check(roster_scroll != null, "Conteneur de défilement interne de la table")
			var saved_scroll: int = 0
			if roster_scroll != null:
				roster_scroll.scroll_vertical = 120
				await settle()
				saved_scroll = roster_scroll.scroll_vertical
			app._navigate("Bureau");app._navigate("Effectif");await settle()
			roster_scroll = app.find_child("SquadScroll",true,false) as ScrollContainer
			check(roster_scroll != null and roster_scroll.scroll_vertical == saved_scroll, "Retour respecte le défilement volontaire sans révéler à nouveau le dossier")
			list=app.find_child("ImmersiveRosterRows",true,false)
			for id in ["RosterColumn_FIN DE CONTRAT", "RosterColumn_CONDITION", "RosterColumnPotential", "OpenComparison", "SquadOpenPlayer_"+str(app.selected_player).validate_node_name(), "CarteJoueurInfo_"+str(app.selected_player).validate_node_name()]:
				check(app.find_child(id, true, false) != null, "Fonction Effectif : " + id)
			var selected_before: String = app.selected_player
			var target: Dictionary = app.model.squad[1]
			var search: LineEdit = app.find_child("RosterSearch", true, false)
			search.text = str(target.name)
			search.text_changed.emit(search.text)
			await settle()
			check(list.get_children().filter(func(node:Node):return node is Button).size() == 1, "Recherche réelle réduit la liste")
			check(app.selected_player == selected_before, "Filtrer conserve le dossier lu")
			var person: Button = list.get_children().filter(func(node:Node):return node is Button)[0]
			person.grab_focus()
			await settle()
			check(app.selected_player == str(target.id), "Sélection exacte par ID")
			check(app.find_child("SquadOpenPlayer_"+str(target.id).validate_node_name(), true, false) != null, "Nom du joueur sélectionné cliquable vers sa fiche")
			search.text = ""
			search.text_changed.emit("")
			await settle()
			check(list.get_children().filter(func(node:Node):return node is Button).size() == app.model.squad.size(), "Effacer la recherche retrouve le groupe entier")
			await capture("02-effectif-2560x1440")
			app.find_child("SquadOpenPlayer_"+str(target.id).validate_node_name(),true,false).pressed.emit()
			await settle()
			var full:Control=app.find_child("ImmersivePlayerFull",true,false)
			check(full!=null,"La fiche complète est une vraie page, pas un bouton inerte")
			if full!=null:
				var shirt: Label = full.find_child("FullPlayerNumber",true,false)
				var expected_number := "—" if target.get("shirtNumber")==null else str(int(target.shirtNumber))
				check(shirt!=null and shirt.text==expected_number and shirt.get_theme_font_size("font_size")==120,"Le bandeau reprend le vrai numéro en filigrane (maquette du 19/11)")
				var role_pitch: Control = full.find_child("PlayerRolePitch",true,false)
				check(role_pitch!=null and role_pitch.is_visible_in_tree() and role_pitch.size==Vector2(160,214),"Le terrain des postes tient dans la carte Postes et rôles")
				# Rôles du poste (option A choisie par Léo le 22/11/2026) : un clic sur un rôle surligne ses qualités clés.
				var FicheRoles = preload("res://ui/immersive08/fiche_roles.gd")
				var role_buttons: Array = full.find_children("PlayerRole_*","Button",true,false)
				check(not role_buttons.is_empty() and role_buttons.size() <= FicheRoles.LIGNES_MAX,"La fiche liste les rôles des postes du joueur")
				if not role_buttons.is_empty():
					var dernier: Button = role_buttons[-1]
					var role_id := dernier.name.trim_prefix("PlayerRole_")
					dernier.pressed.emit()
					await settle()
					var choisi: Array = FicheRoles.role(role_id)
					check(not choisi.is_empty() and app.find_child("RoleCle_"+str(choisi[3][0]),true,false)!=null and app.find_child("RoleUtile_"+str(choisi[4][0]),true,false)!=null,"Clic sur un rôle : qualités clés (vert) et utiles (bleu) surlignées dans la grille")
					check(app.find_child("PlayerRoleSelection",true,false)!=null and app.find_child("PlayerRoleSien",true,false)!=null,"Rôle choisi bien marqué, et « Son rôle » reste visible après un autre choix")
					full=app.find_child("ImmersivePlayerFull",true,false)
				# Notation façon FM (choix B) : lettre du staff ronde + palier écrit en pilule + phrase de potentiel, aucun chiffre.
				var global_rating := full.find_child("PlayerGlobalRating",true,false) as Control
				var note_attendue := Notation.resume(app.model,target,true)
				check(global_rating != null and str(global_rating.get_meta("lettre","")) == Notation.texte_note(note_attendue.niveau_note), "Lettre du staff dans la fiche complète")
				# Revue du 24/11 (ecart 6) : la lettre du Niveau = la lettre de son role (meme estimation du staff) ; une seule
				# lettre, jamais deux, même quand le staff n'est pas sûr (décision de Léo du 04/12/2026).
				var nc_sien: Variant = target.get("niveauCalcule")
				if nc_sien is Dictionary and full.find_child("PlayerRoleNote_" + str(nc_sien.get("role", "")), true, false) != null:
					var note_sien := full.find_child("PlayerRoleNote_" + str(nc_sien.get("role", "")), true, false) as Control
					check(str(note_sien.get_meta("lettre", "")) == str(global_rating.get_meta("lettre", "")), "Lettre du Niveau = lettre de son role (%s / %s)" % [str(global_rating.get_meta("lettre", "")), str(note_sien.get_meta("lettre", ""))])
				var paires_ok := true
				for v in range(30, 100, 3):
					for demi: float in [0.0, 1.0, 2.5, 4.5, 9.0]:
						var lp := Notation.paire(float(v), demi, 65.0)
						if int(lp.bas) != int(lp.haut) or int(lp.bas) != Notation.indice(float(v), 65.0): paires_ok = false
				check(paires_ok, "Une seule note, même staff pas sûr (décision de Léo du 04/12/2026) : la lettre de l'estimation")
				var palier := full.find_child("PlayerPalier",true,false) as Control
				check(palier != null and str(palier.get_meta("palier","")) == str(note_attendue.palier.texte) and palier.size.y > palier.size.x * .1, "Palier écrit dans une pilule : " + (str(palier.get_meta("palier","")) if palier != null else "absent"))
				check(full.find_child("PlayerGlobalPotential",true,false) != null and full.find_child("PlayerPotentielPhrase",true,false) != null, "Potentiel : lettre + phrase du staff")
				# Notation relative (20/12/2026) : trois états de confiance, potentiel = niveau à 25 ans et plus, jamais « plafond ».
				var etats_ok: bool = str(Notation.paire(70.0, 4.0, 65.0).conf) == "pleine" and str(Notation.paire(70.0, 7.0, 65.0).conf) == "pale" and str(Notation.paire(70.0, 12.0, 65.0).conf) == "inconnue"
				check(etats_ok, "Doute du staff : pleine jusqu'à 4,5 pts, pâle jusqu'à 9, au-delà « ? »")
				var vieux := target.duplicate(true)
				vieux["age"] = 28
				var rv: Dictionary = Notation.resume(app.model, vieux, true)
				check(int(rv.potentiel_note.bas) == int(rv.niveau_note.bas) or int(rv.potentiel_note.bas) < 0, "À 25 ans et plus, le potentiel montré rejoint le Niveau")
				var plafond := false
				for cran: String in Notation.PHRASES:
					for phrase_p: String in Notation.PHRASES[cran]:
						if phrase_p.to_lower().contains("plafond"): plafond = true
				check(not plafond, "Aucune phrase de potentiel ne parle de plafond")
				Notation.configurer("etoiles")
				check(Notation.demi_etoiles(0.0) == 1 and Notation.demi_etoiles(1.0) == 10 and Notation.texte_note({"bas": 8, "haut": 8, "u": 0.5}).ends_with("étoiles"), "Étoiles : de 0,5 à 5, lues en toutes lettres")
				Notation.configurer("lettres")
				var hero_chiffres := (full.find_child("PlayerGlobalRating",true,false).get_parent() as Control).find_children("*","Label",true,false).filter(func(l: Label): return l.text == str(int(target.rating)) or l.text == "/ 100")
				check(hero_chiffres.is_empty(), "Aucun chiffre du moteur à côté de la lettre (niveau ou « / 100 »)")
				# Postes et rôles (décision de Léo du 24/11) : Niveau au rôle en LETTRE E- à S+ (niveau-calcule.cjs),
				# « Son rôle » = rôle du Niveau calculé, aucun chiffre de note dans la carte, aucune décimale sur la fiche.
				var notes_role: Array = full.find_children("PlayerRoleNote_*", "", true, false)
				check(not notes_role.is_empty(), "Notes des rôles présentes dans Postes et rôles")
				var lettres_ok := true
				var chiffre_re := RegEx.create_from_string("\\d")
				for n: Node in notes_role:
					var lettre_role := str(n.get_meta("lettre", ""))
					if not (lettre_role in Notation.LETTRES or "/" in lettre_role): lettres_ok = false
					for l: Node in n.find_children("*", "Label", true, false):
						if chiffre_re.search((l as Label).text) != null: lettres_ok = false
				check(lettres_ok, "Notes des rôles en lettres, sans chiffre")
				var nc: Variant = target.get("niveauCalcule")
				check(nc is Dictionary and nc.get("roles") is Dictionary and not (nc.roles as Dictionary).is_empty(), "Niveau calculé selon le poste et le rôle reçu du moteur")
				if nc is Dictionary and full.find_child("PlayerRole_" + str(nc.get("role", "")), true, false) != null:
					var sien := full.find_child("PlayerRoleSien", true, false) as Control
					var bouton_sien := full.find_child("PlayerRole_" + str(nc.get("role", "")), true, false) as Control
					check(sien != null and absf(sien.global_position.y - bouton_sien.global_position.y) < bouton_sien.size.y, "« Son rôle » = rôle du Niveau calculé (%s)" % str(nc.get("role", "")))
				var decimales := RegEx.create_from_string("(^|[^\\d])\\d{2},\\d($|[^\\d])")
				var avec_decimale: Array = full.find_children("*", "Label", true, false).filter(func(l: Label): return l.is_visible_in_tree() and decimales.search(l.text) != null)
				check(avec_decimale.is_empty(), "Aucune décimale de note sur la fiche : " + ", ".join(avec_decimale.map(func(l: Label): return l.text)))
				check(app.find_child("ProfilePlayerName",true,false).text.to_lower()==str(target.name).to_lower(),"Identité exacte dans la fiche complète")
				check(app.find_child("OpenPlayerCoachNote",true,false)!=null,"Carnet personnel conservé sur la fiche")
				await capture("04-fiche-joueur-2560x1440")
				# Les 36 attributs sont sur la première page (onglet Attributs supprimé, décision du 19/11/2026).
				check(app.find_child("FullPlayerTab1",true,false) == null, "Plus d'onglet Attributs")
				var attributes: Dictionary = target.get("attributesV2", {})
				var detailed := app.find_child("PlayerDetailedAttributes",true,false) as Panel
				check(detailed != null and attributes.size() == 36 and detailed.find_children("PlayerDetailedAttribute_*", "Label", true, false).size() == 36, "Les 36 attributs du joueur sont affichés")
				check(app.find_children("PlayerAttribute_*", "Label", true, false).is_empty(), "Aucune grille des 11 qualités internes")
				for key: String in attributes:
					var value := app.find_child("PlayerDetailedAttribute_" + key,true,false) as Label
					check(value != null and value.text.replace(",", ".").to_float() == float(attributes[key]), "Attribut affiché à sa valeur exacte : " + key)
				app.find_child("FullPlayerTab5",true,false).pressed.emit()
				await settle()
				for id in ["ProfileContextCompetition","ProfileContextDevelopment","ProfileContextForm","ProfileContextStaff","ProfileMean_rating"]:
					check(app.find_child(id,true,false)!=null,"Contexte métier de la fiche complète : "+id)
				await capture("36-fiche-joueur-reperes-2560x1440")
				app.find_child("PlayerBackToSquad",true,false).pressed.emit()
				await settle()
				check(app.find_child("ImmersiveRosterTable",true,false)!=null,"Retour au tableau sans perdre le joueur")
			else:app.set_meta("immersive08_full_player",false)
		app._navigate("Composition")
		await settle()
		var tactics: Control = app.find_child("ImmersiveTactics",true,false)
		check(tactics != null,"Composition native de la maquette validée (variante 1 du 19/11)")
		if tactics != null:
			# Terrain à gauche, à droite le panneau à onglets : feuille (banc), face-à-face, doublures (maquette A, 07/12/2026).
			await onglet_feuille("face")
			var impact := app.find_child("TacticsImpact",true,false) as Control
			var ri := impact.get_global_rect() if impact!=null else Rect2()
			await onglet_feuille("doublures")
			var under := app.find_child("TacticsCandidates",true,false) as Control
			var ru := under.get_global_rect() if under!=null else Rect2()
			await onglet_feuille("feuille")
			var pitch := app.find_child("TacticsPitch",true,false) as Control
			var bench := app.find_child("TacticsBench",true,false) as Control
			check(pitch!=null and bench!=null and ri.has_area() and ru.has_area(),"Terrain, banc, impact et candidats présents")
			if pitch!=null and bench!=null and ri.has_area() and ru.has_area():
				var rp := pitch.get_global_rect()
				var rb := bench.get_global_rect()
				check(rp.end.x<=rb.position.x+1 and rp.end.x<=ri.position.x+1,"Terrain à gauche du banc et de l'impact")
				check(ru.position.x>=rp.end.x-1,"Candidats à droite du terrain")
				check(rp.size.y>rp.size.x*1.25 and rp.size.y<rp.size.x*1.7,"Terrain vertical aux proportions du terrain (%s)" % str(rp.size))
			for slot in 23:
				var jersey: Button = app.find_child("LineupSlot%02d" % (slot+1),true,false)
				check(jersey != null,"Poste réel disponible : "+str(slot+1))
			check(app.find_child("Art_tactics_briefing",true,false)==null and app.find_child("TacticsIdentity",true,false)==null,"Plus de bandeau photo ni de colonne « Identité de jeu »")
			check(app.find_child("TacticsValidate",true,false)!=null and app.find_child("LineupAutomatic",true,false)!=null,"Valider la feuille et Proposition du staff dans l’en-tête de l’écran")
			await capture("03-tactique-2560x1440")
		for pair in [["OfficePreparationAction", "Préparation"], ["OfficeGroupPorte", "Effectif"], ["OfficeStandingsPorte", "Classements"], ["OfficeCalendarPorte", "Calendrier"]]:
			app._navigate("Bureau")
			shell.render(app)
			await settle()
			var action: Button = app.find_child(pair[0], true, false)
			check(action != null, "Action réelle : " + pair[0])
			if action != null:
				action.pressed.emit()
				await settle()
				check(app.route == pair[1], "Navigation : " + pair[0])
		await command("export")
		check(before == app.model.meta.exportText, "Rendu et navigation préservent état et RNG")
		if OS.get_environment("CD_IMMERSIVE_SCOPE") != "office":
			await reception()
		await resize_shell()
		await recent_office_results()
		if OS.get_environment("CD_IMMERSIVE_SCOPE") != "office":
			await families()
			await desktop_1080()
			await navigation_flow()
		check(bytes == FileAccess.get_file_as_bytes(disk), "Rendu et navigation ne modifient aucun octet du profil")
		if OS.get_environment("CD_IMMERSIVE_SCOPE") != "office": await dialogs()
		app._navigate("Composition")
		await settle()
		var fly_half: Button=app.find_child("LineupSlot10",true,false)
		await click(fly_half,Vector2(.97,.92))
		await settle()
		# Choix de Léo (19/11/2026) : un clic sur un poste remplit les candidats sous le terrain, jamais une fenêtre.
		check(app.selected_slot==9,"Le bas de la carte 10 sélectionne son poste")
		if app.find_child("TacticsCandidatesTitle",true,false)==null:
			await click(app.find_child("LineupSlot10",true,false),Vector2(.97,.92)) # second appui : ses candidats
			await settle()
		var candidates_title := app.find_child("TacticsCandidatesTitle",true,false) as Label
		check(candidates_title!=null and candidates_title.text.contains("N° 10"),"Les candidats du n° 10 s’affichent sous le terrain")
		check(not visible_window(),"Aucune fenêtre ouverte par le choix d’un poste")
		root.size=Vector2i(1280,720)
		await settle()
		var candidates_panel := app.find_child("TacticsCandidates",true,false) as Control
		check(candidates_panel!=null and candidates_panel.is_visible_in_tree(),"Candidats présents en 720p")
		await capture("37-candidats-1280x720")
		root.size=Vector2i(2560,1440)
		await settle()
		# Consignes : « Modifier → » ouvre l'onglet Consignes de la Tactique, même page (attaque et défense).
		var original_defense:String=app.model.tactics.defense
		var modify := app.find_child("TacticsPlanModify",true,false) as Button
		check(modify!=null,"Résumé du plan avec « Modifier → »")
		if modify!=null: modify.pressed.emit()
		await settle()
		check(app.route=="Composition" and int(app.management_ui.get("tactique_onglet",0))==1,"« Modifier → » ouvre les consignes")
		var attack: Button=app.find_child("TacticsTabAttack_occupation",true,false)
		check(attack!=null,"Choix d’attaque dans les consignes")
		if attack!=null:
			attack.pressed.emit()
			await worker()
		check(app.bridge.last_response_ok and app.model.tactics.attack=="occupation","Le choix d’attaque commande réellement le moteur")
		check(app.model.tactics.defense==original_defense,"Changer l’attaque conserve la défense")
		var pressure: Button=app.find_child("TacticsTabDefense_pression",true,false)
		check(pressure!=null,"Choix défensif dans les consignes")
		if pressure!=null:
			pressure.pressed.emit()
			await worker()
		check(app.bridge.last_response_ok and app.model.tactics.defense=="pression" and app.model.tactics.attack=="occupation","Consigne défensive enregistrée sans écraser l’attaque")
		app.management_ui.tactique_onglet=0
		app._navigate("Composition")
		await settle()
		var plan_summary := app.find_child("TacticsPlanSummaryTexte",true,false) as Label
		check(plan_summary!=null and plan_summary.text.begins_with("Plan ·") and app.find_child("TacticsDefenseSummary",true,false)!=null,"Pastilles Plan et Défense sur la composition")
		await capture("03b-tactique-plan-2560x1440")
		if OS.get_environment("CD_IMMERSIVE_SCOPE") != "office": await footer_feedback()
		app.find_child("LineupSlot01",true,false).pressed.emit()
		await settle()
		check(app.selected_slot==0,"Le premier appui sélectionne le n° 1")
		if app.find_child("TacticsCandidateRows",true,false)==null:
			app.find_child("LineupSlot01",true,false).pressed.emit() # second appui : ses candidats
			await settle()
		check(app.find_child("TacticsFrontRowRule",true,false)!=null,"Encart « Première ligne formée » sur le n° 1")
		var eligibility:Array=app.model.selection.slots[0].eligibleIds
		var chosen:String=""
		var candidate_rows := app.find_child("TacticsCandidateRows",true,false)
		for candidate in (candidate_rows.get_children() if candidate_rows!=null else []):
			if not candidate is Button: continue
			var player_id:String=candidate.get_meta("player_id","")
			var status := candidate.find_child("TacticsCandidateStatus",true,false) as Label
			check(status!=null and not status.text.is_empty(),"Statut écrit pour chaque candidat : "+player_id)
			if chosen.is_empty() and player_id in eligibility and player_id!=str(app.model.selection.slots[0].playerId):chosen=player_id
		check(not chosen.is_empty(),"Autre joueur qualifié disponible dans la fixture")
		if not chosen.is_empty():
			(app.find_child("TacticsCandidate_"+chosen.validate_node_name(),true,false) as Button).pressed.emit()
			await worker()
			check(app.bridge.last_response_ok and str(app.model.selection.slots[0].playerId)==chosen,"Affectation réelle du joueur qualifié")
			check(not visible_window(),"Affectation sans fenêtre")
			# Charge individuelle : depuis la fiche du joueur (clic sur son nom sur le terrain).
			var name_link := app.find_child("TacticsName01",true,false) as Button
			check(name_link!=null,"Nom du n° 1 cliquable")
			# La fiche s'ouvre sur sa vue d'ensemble (un onglet Repères a été visité plus haut).
			app.management_ui.immersive_player_tab=0
			if name_link!=null: name_link.pressed.emit()
			await settle()
			check(app.route=="Effectif" and app.get_meta("immersive08_full_player",false) and app.selected_player==chosen,"Clic sur le nom : fiche complète du joueur")
			var load_action := app.find_child("PlayerLoad",true,false) as Button
			check(load_action!=null,"La fiche propose la charge individuelle")
			if load_action!=null:
				load_action.pressed.emit()
				await settle()
			var recovery:Button=app.find_child("IndividualLoad_repos",true,false)
			check(recovery!=null,"Sous-menu de consignes individuelles illustré")
			if recovery!=null:recovery.pressed.emit();await worker()
			var person:Dictionary=app.model.squad.filter(func(player:Dictionary):return str(player.id)==chosen)[0]
			check(app.bridge.last_response_ok and person.loadPlan=="repos","Charge individuelle enregistrée dans la partie")
		await command("save")
		await command("export")
		var saved:String=app.model.meta.exportText
		app.queue_free()
		await settle()
		app=load("res://main.tscn").instantiate()
		root.add_child(app)
		await worker()
		await command("export")
		check(saved==app.model.meta.exportText,"Reprise native : choix tactiques, composition et charge exactement conservés")
		if OS.get_environment("CD_IMMERSIVE_SCOPE") != "office": await match_flow()
	app.queue_free()
	await settle()
	print("immersive08 : ", checks, " contrôles, ", failures.size(), " échecs")
	quit(0 if failures.is_empty() else 1)
