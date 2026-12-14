extends SceneTree
# Écran Recherche (Ctrl K), variante A « quatre familles côte à côte » (07/12/2026), carrière Monde réelle :
# colonnes (trois et les écrans en pastilles en petite fenêtre), ni défilement ni texte coupé à 1280, 1920 et 2560,
# famille entière page par page, tri des joueurs, clic direct, Précédent, aucun résultat.
const Flow = preload("helpers/contextual_flow.gd")
const Page = preload("res://ui/immersive08/search_canvas.gd")
var app: Control
var failures: Array[String] = []
var checks := 0
var captures := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame
	var until := Time.get_ticks_msec() + 60000
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	for frame in 3: await process_frame

func named(id: String) -> Node:
	return app.root_content.find_child(id, true, false) if is_instance_valid(app.root_content) else null

func press(id: String) -> bool:
	var button := named(id) as BaseButton
	check(button != null and button.is_visible_in_tree() and not button.disabled, "Bouton « %s » visible et actif" % id)
	if button == null or button.disabled: return false
	button.pressed.emit()
	await settle()
	return true

func results() -> Array:
	return app.root_content.find_children("SearchResult*", "Button", true, false)

func size_to(size: Vector2i) -> void:
	root.size = size
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(size)
	await settle()

func search(query: String) -> void:
	app._navigate("Bureau")
	await settle()
	app.management_ui.erase("search_state")
	app.navigation_controller.submit_search(query)
	await settle(30)

func capture(nom: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	await create_timer(1.2).timeout
	await settle(10)
	DirAccess.make_dir_recursive_absolute(captures)
	root.get_texture().get_image().save_png(captures.path_join(nom + ".png"))

func etape(nom: String) -> void:
	print("ETAPE %s %.1f s" % [nom, Time.get_ticks_msec() / 1000.0])

## Ni défilement, ni commande hors de la fenêtre, ni libellé rogné.
func geometry(place: String) -> void:
	var bar: VScrollBar = app.body_scroll.get_v_scroll_bar()
	check(not bar.visible or bar.max_value <= bar.page + 1.0, "%s : aucun défilement (%s / %s)" % [place, bar.max_value, bar.page])
	var page := named("SearchPage") as Control
	check(page != null, "%s : page de recherche" % place)
	if page == null: return
	var window := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1.0)
	var out: Array[String] = []
	for button: Button in page.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and not window.encloses(button.get_global_rect()): out.append(str(button.name))
	check(out.is_empty(), "%s : commandes dans la fenêtre (%s)" % [place, ", ".join(out)])
	var cut: Array[String] = []
	for label: Label in page.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or label.text.is_empty(): continue
		var font: Font = label.get_theme_font("font")
		var wide := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		if wide > label.size.x + 1.5: cut.append(label.text)
	check(cut.is_empty(), "%s : aucun texte coupé (%s)" % [place, " | ".join(cut.slice(0, 6))])

func run() -> void:
	captures = OS.get_environment("CD_RECHERCHE_CAPTURES")
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	until = Time.get_ticks_msec() + 240000
	for frame in 6: await process_frame
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
	await Flow.settle_club_meetings(app, self, check)
	var coach: Variant = app.get("coach")
	if is_instance_valid(coach) and coach.has_method("fermer_bulle"): coach.fermer_bulle()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await size_to(size)
		await colonnes(size)
	etape("colonnes")
	await famille()
	etape("famille")
	await ouvertures()
	etape("ouvertures")
	await vides()
	etape("vides")
	await actions()
	etape("actions")
	await fonctions()
	etape("fonctions")
	print("RECHERCHE ", JSON.stringify({"checks":checks, "failures":failures}))
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func colonnes(size: Vector2i) -> void:
	await search("a")
	var place := "%d" % size.x
	check(app.route == "Recherche", place + " : écran Recherche")
	for family in ["Joueurs", "Clubs", "Staff"]:
		check(named("SearchColumn_" + family) != null, "%s : colonne %s" % [place, family])
	var dense := size.x < 1920
	check((named("SearchColumn_Écrans") == null) == dense, place + " : écrans en colonne, ou en pastilles en petite fenêtre")
	if dense: check(named("SearchMore_Écrans") != null, place + " : les autres écrans derrière « +N »")
	var summary := named("SearchSummary") as Label
	check(summary != null and summary.text.contains("résultat"), place + " : compte")
	var lines: int = (named("SearchColumn_Clubs") as Control).find_children("SearchResult*", "Button", true, false).size()
	check(lines == (7 if dense else 10), "%s : %d lignes par colonne" % [place, lines])
	var first := named("SearchResult0") as Button
	check(first != null and first.has_focus() and str(first.get_meta("search_candidate").kind) in ["squad", "market"], place + " : le premier joueur a le focus")
	geometry(place + " colonnes")
	await capture("recherche-" + place)

func famille() -> void:
	await search("a")
	var rows: Array = results()
	var strongest := str(rows[0].get_meta("search_candidate").id)
	if await press("SearchSort"):
		check(str((named("SearchResult0") as Button).get_meta("search_candidate").id) != strongest, "Tri : l'ordre des joueurs s'inverse")
		await press("SearchSort")
		check(str((named("SearchResult0") as Button).get_meta("search_candidate").id) == strongest, "Tri : retour aux plus forts")
	for family in ["Clubs", "Staff", "Écrans", "Joueurs"]:
		if not await press("SearchFilter_" + family): continue
		check(named("SearchColumn_" + family) != null and app.root_content.find_children("SearchColumn_*", "Panel", true, false).size() == 1, "Famille %s seule" % family)
		geometry("Famille " + family)
		await capture("recherche-famille-" + family.to_lower())
	var before := str((named("SearchResult0") as Button).get_meta("search_candidate").id)
	if await press("SearchNext"):
		check(str((named("SearchResult0") as Button).get_meta("search_candidate").id) != before, "Page suivante : d'autres joueurs")
		geometry("Famille Joueurs, page 2")
		await press("SearchPrev")
		check(str((named("SearchResult0") as Button).get_meta("search_candidate").id) == before, "Page précédente : retour")
	await press("SearchFilter_Tout")
	check(named("SearchColumn_Clubs") != null and named("SearchColumn_Staff") != null, "« Tout » rouvre les colonnes")
	if await press("SearchMore_Clubs"):
		check(named("SearchColumn_Joueurs") == null and named("SearchColumn_Clubs") != null, "« +N » ouvre la suite de la famille")
	# Classement ouvert : le rang s'affiche en couleur, sans rien couper.
	for division: Dictionary in app.model.leagues:
		for club: Dictionary in division.rows: club.standingsOpen = true
	await press("SearchFilter_Tout")
	check(named("SearchRank") != null, "Rang du club une fois le classement ouvert")
	geometry("Colonnes avec rangs")

func ouvertures() -> void:
	await search("a")
	for family in ["Joueurs", "Clubs", "Staff", "Écrans"]:
		if app.route != "Recherche": await press("NavigationBack")
		var column := named("SearchColumn_" + family) as Control
		var button := column.find_children("SearchResult*", "Button", true, false)[0] as Button
		var target := str(button.get_meta("search_candidate").route)
		button.pressed.emit()
		await settle(20)
		check(app.route == target and app.route != "Recherche", "%s : un clic ouvre %s (%s)" % [family, target, app.route])
	await press("NavigationBack")
	await press("SearchFilter_Staff")
	(named("SearchResult0") as Button).pressed.emit()
	await settle(20)
	await press("NavigationBack")
	check(app.route == "Recherche" and named("SearchColumn_Staff") != null and named("SearchColumn_Clubs") == null, "Précédent revient à la famille choisie")

func vides() -> void:
	await search("zzqxwv")
	check(results().is_empty() and (named("SearchSummary") as Label).text == "Aucun résultat", "Aucun résultat")
	geometry("Aucun résultat")
	if await press("SearchBackToOffice"): check(app.route == "Bureau", "Retour au Bureau")
	await search("entrainement")
	var first := named("SearchResult0") as Button
	check(first != null and str(first.get_meta("search_candidate").kind) == "training", "Une seule famille : l'écran Entraînement en tête")
	geometry("Une seule famille")

## Les fonctions de staff les plus longues du jeu (registres), plus un intitulé à la limite des 160 caractères d'une
## sauvegarde : entières, dans leur rangée, hors de la lettre de niveau ; puis un échantillon de pages à 1280.
func fonctions() -> void:
	await size_to(Vector2i(1280, 720))
	await search("a")
	# Échantillon (la CI limite chaque suite) : première page de chaque famille, page 8 et dernière page du Staff.
	for family in ["Joueurs", "Clubs", "Écrans", "Staff"]:
		await press("SearchFilter_" + family)
		geometry("1280 %s page 1" % family)
	roles("1280 Staff page 1")
	for page: int in [7, 1000000]:
		Page._changer(app, named("SearchPage") as Control, {"page":page})
		await settle()
		var repere := (named("SearchPageNumber") as Label).text
		check(repere.begins_with("8 /") if page == 7 else repere.split(" / ")[0] == repere.split(" / ")[1], "1280 Staff : page %s" % repere)
		roles("1280 Staff page " + repere)
	var longues: Array = JSON.parse_string(OS.get_environment("CD_RECHERCHE_FONCTIONS"))
	check(longues != null and longues.size() >= 40 and str(longues[1]).length() >= 60, "Fonctions les plus longues fournies")
	var membres: Array = []
	for team: Dictionary in app.model.staff.teams: membres.append_array(team.members)
	var origine: Array = membres.map(func(person: Dictionary): return str(person.get("roleLabel", "")))
	for i in mini(longues.size(), membres.size()): membres[i].roleLabel = longues[i]
	# 1920 (rangées les plus basses) et 1280 (petite fenêtre) : les deux tailles serrées.
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await size_to(size)
		await search("a")
		roles("%d colonnes, fonctions longues" % size.x)
		await press("SearchFilter_Staff")
		roles("%d famille Staff, fonctions longues" % size.x)
	for i in mini(longues.size(), membres.size()): membres[i].roleLabel = origine[i]

## Chaque rangée de staff montre sa fonction en entier, dans la rangée et sans passer sur la lettre.
func roles(place: String) -> void:
	geometry(place)
	var faux: Array[String] = []
	for ligne: Button in results():
		var entry: Dictionary = ligne.get_meta("search_candidate")
		if str(entry.kind) != "staff": continue
		var texte := ""
		var cadre := ligne.get_global_rect().grow(1.5)
		var lettre := ligne.find_child("SearchStaffLevel", true, false) as Control
		for label: Label in ligne.find_children("*", "Label", true, false):
			if not str(label.name).contains("SearchRole"): continue
			texte += label.text
			var zone := label.get_global_rect()
			var encre := Rect2(zone.position, Vector2(label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x, zone.size.y))
			if encre.position.y < cadre.position.y - 2.0 or encre.end.y > cadre.end.y + 2.0 or encre.end.x > cadre.end.x: faux.append("hors rangée : " + label.text)
			if lettre != null and encre.grow(-2.0).intersects(lettre.get_global_rect()): faux.append("sur la lettre : " + label.text)
		var attendu := ""
		for team: Dictionary in app.model.staff.teams:
			for person: Dictionary in team.members:
				if str(person.get("id", "")) == str(entry.id): attendu = str(person.get("roleLabel", person.get("role", "")))
		if texte.replace(" ", "") != attendu.to_upper().replace(" ", ""): faux.append("incomplète : %s au lieu de %s" % [texte, attendu])
	check(faux.is_empty(), "%s : fonctions entières (%s)" % [place, " | ".join(faux.slice(0, 4))])

## Famille « Actions » : verbes courts et gestes d'un joueur choisi ; seulement ceux d'aujourd'hui, par les écrans existants.
func actions() -> void:
	# Début de carrière : pas encore de prochain match ; une rencontre posée dans le modèle ouvre « Composer ».
	await search("composer")
	var sans_match := app.model.get("next") == null
	check(not sans_match or trouver("composer") == null, "Actions : pas de « Composer » sans prochain match")
	var origine: Variant = app.model.get("next")
	app.model.next = {"label": "Division test · Journée 1", "round": 1, "week": 1}
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await size_to(size)
		var place := "Actions %d" % size.x
		await search("composer")
		check(trouver("composer") != null, place + " : « Composer » trouvé")
		await search("a")
		check((named("SearchColumn_Actions") != null) == (size.x >= 1920), place + " : colonne Actions, ou pastilles en petite fenêtre")
		check(trouver("composer") != null, place + " : « Composer » parmi les résultats de « a »")
		geometry(place + " colonnes")
		await capture("recherche-actions-colonnes-%d" % size.x)
		await search("composer")
		geometry(place)
		await capture("recherche-actions-%d" % size.x)
		# « Préparer le match » : seulement le jour où Continuer y mène (même signal que les autres écrans).
		await search("preparer")
		check((trouver("match") != null) == (app.continue_name() in ["PRÉPARATION", "AVANT-MATCH"]), place + " : « Préparer le match » suit le jour de match (%s)" % app.continue_name())
	# Entrée sur « Composer » : l'écran Composition.
	await search("composer")
	var ligne := trouver("composer")
	if ligne != null:
		ligne.pressed.emit()
		await settle(20)
		check(app.route == "Composition", "« Composer » ouvre la Composition (%s)" % app.route)
	app.model.next = origine
	# Joueur choisi : fiche, prolongation (effectif) et offre (marché), jamais pour plus de trois joueurs.
	var effectif: Dictionary = {}
	for p: Dictionary in app.model.squad:
		if p.get("renewal") is Dictionary and p.renewal.get("available", false) == true and not str(p.get("name", "")).is_empty(): effectif = p; break
	check(not effectif.is_empty(), "Actions : un joueur de l'effectif prolongeable")
	if not effectif.is_empty():
		await search(str(effectif.name))
		check(trouver("fiche:" + str(effectif.id)) != null and trouver("prolonger:" + str(effectif.id)) != null, "Actions : fiche et prolongation du joueur choisi")
		check(trouver("offre:" + str(effectif.id)) == null, "Actions : pas d'offre pour son propre joueur")
		geometry("Actions joueur")
		await capture("recherche-actions-joueur")
		var prolonger := trouver("prolonger:" + str(effectif.id))
		if prolonger != null:
			prolonger.pressed.emit()
			await settle(30)
			await negociation_affichee("« Prolonger » (Entrée)", "Effectif")
			await capture("recherche-actions-prolonger")
	var marche: Dictionary = {}
	for p: Dictionary in app.model.market:
		if not str(p.get("name", "")).is_empty(): marche = p; break
	if not marche.is_empty():
		await search("Offre pour " + str(marche.name))
		var offre := trouver("offre:" + str(marche.id))
		check(offre != null, "Actions : offre pour un joueur du marché")
		if offre != null:
			offre.pressed.emit()
			await settle(30)
			await negociation_affichee("« Offre pour » (Entrée)", "Recrutement")
			await capture("recherche-actions-offre")
	await search("a")
	var gestes := 0
	for bouton: Button in results():
		var entry: Dictionary = bouton.get_meta("search_candidate")
		if str(entry.kind) == "action" and str(entry.get("id", "")).contains(":"): gestes += 1
	check(gestes == 0, "Actions : aucun geste de joueur pour une recherche large")

func trouver(id: String) -> Button:
	for bouton: Button in results():
		var entry: Dictionary = bouton.get_meta("search_candidate")
		if str(entry.kind) == "action" and str(entry.id) == id: return bouton
	return null

## L'écran obtenu est réellement affiché : la route a quitté la Recherche, la page de recherche n'est plus dans l'arbre
## et la page de négociation ou de transfert est visible (un état posé sans dessin ne suffit pas).
func negociation_affichee(place: String, route: String) -> void:
	check(app.route == route, "%s : route %s (%s)" % [place, route, app.route])
	var recherche := named("SearchPage") as Control
	check(recherche == null or not recherche.is_visible_in_tree(), place + " : la page de recherche n'est plus affichée")
	var vue: Control = null
	for noeud: Node in app.root_content.find_children("*", "Control", true, false):
		if (str(noeud.name) == "NegoDonnant" or str(noeud.name).begins_with("RecrutementSubpage_")) and (noeud as Control).is_visible_in_tree(): vue = noeud
	check(vue != null, place + " : page de négociation ou de transfert visible")
	if vue != null: check(vue.get_global_rect().size.x > 400.0 and root.get_visible_rect().intersects(vue.get_global_rect()), place + " : page dans la fenêtre")
