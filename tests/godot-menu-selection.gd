extends SceneTree
## Menu de gauche du sélectionneur sans club (choix de Léo du 22/12/2026) dans le vrai jeu : une entrée par écran, une seule
## allumée, page et fil d'Ariane au nom de l'entrée, aucun onglet en double ; Précédent revient à l'écran quitté.

const Parcours = preload("helpers/contextual_flow.gd")

var app: Control
var controles := 0
var echecs := 0
var sortie := OS.get_environment("CD_MENU_SELECTION_OUTPUT")

func capturer(nom: String) -> void:
	if sortie.is_empty(): return
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	verifier(root.get_texture().get_image().save_png(sortie.path_join("%s-%dx%d.png" % [nom, root.size.x, root.size.y])) == OK, "Capture " + nom)

func _initialize() -> void:
	call_deferred("run")

func verifier(condition: bool, message: String) -> void:
	controles += 1
	if condition: return
	echecs += 1
	print("ECHEC : ", message)

func attendre_moteur() -> bool:
	var limite := Time.get_ticks_msec() + 180000
	var calme := 0
	while calme < 8 and Time.get_ticks_msec() < limite:
		calme = 0 if app.waiting or app.model.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	var reponse: bool = calme >= 8 and app.bridge.last_response_ok
	verifier(reponse, "Réponse du moteur : " + str(app.last_error))
	return reponse

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if await attendre_moteur(): await tester()
	print("MENU SELECTION %d controles, %d echec" % [controles, echecs])
	app.closing = true
	app.bridge.stop()
	quit(1 if echecs else 0)

func noeud(nom: String) -> Control:
	return app.find_child(nom, true, false) as Control

func dans(zone: Control, contenant: Rect2, quoi: String) -> void:
	verifier(zone != null and contenant.grow(1).encloses(zone.get_global_rect()), quoi + (" : " + str(zone.get_global_rect()) if zone != null else " : absent"))

func calme() -> bool:
	for i in 20: await process_frame
	var reponse: bool = await attendre_moteur()
	for i in 10: await process_frame
	return reponse

func allumees() -> Array:
	return app.find_children("Nav_*", "Button", true, false).filter(func(b: Button): return b.has_meta("rail_actif")).map(func(b: Button): return str(b.name).trim_prefix("Nav_"))

func entree(nom: String) -> bool:
	var bouton := noeud("Nav_" + nom) as Button
	verifier(bouton != null and not bouton.disabled and bouton.is_visible_in_tree(), "Entrée « %s »" % nom)
	if bouton == null: return false
	bouton.pressed.emit()
	return await calme()

func fil() -> Array:
	return app.find_children("ImmersiveCrumb*", "Button", true, false).filter(func(b: Button): return b.is_visible_in_tree()).map(func(b: Button): return b.text)

func tester() -> void:
	# Carrière lancée comme le joueur (27/12/2026) : création « Sélection seule », clic sur la nation, « Diriger … ».
	load("res://ui/entry_screens.gd").begin_creation(app)
	if not await calme(): return
	app.management_ui["creation_role"] = "nation"
	app._render()
	if not await calme(): return
	for nom: String in ["CreationNation_ENG", "CreationStart"]:
		var bouton := noeud(nom) as Button
		verifier(bouton != null and not bouton.disabled, "Création « Sélection seule » : " + nom)
		if bouton == null: return
		bouton.pressed.emit()
		if not await calme(): return
	var mandat: Dictionary = app.model.get("international", {})
	verifier(mandat.get("role") == "nation" and mandat.get("nation") == "ENG", "« Diriger » ouvre la carrière de l'Angleterre")
	if mandat.get("nation") != "ENG": return
	var Menu: Script = load("res://ui/menu_selection.gd")
	# Hors rassemblement : pas de feuille, donc pas d'entrée qui ne mènerait nulle part.
	app._navigate("Sélections")
	if not await calme(): return
	verifier((noeud("Nav_Feuille de match") != null) == Menu.feuille(app), "Feuille de match : au menu seulement si elle existe")
	for essai in 20:
		if Menu.feuille(app): break
		if not await Parcours.command_wait(app, self, verifier, "advance_until_event", {"fromDate": str(app.model.meta.calendarToday)}): return
	verifier(Menu.feuille(app), "Rassemblement atteint")
	var noms := ["Bureau", "Réception", "Convocations", "Feuille de match", "Calendrier", "Compétitions", "Sélections libres"]
	var reperes := {"Convocations": "InternationalVueEnsemble", "Feuille de match": "NationalSheetPanel", "Bureau": "InternationalNationDetails",
		"Compétitions": "InternationalEditionYear", "Sélections libres": "InternationalTabs"}
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = taille
		app._render()
		if not await calme(): return
		verifier(app.find_children("Nav_*", "Button", true, false).map(func(b: Button): return str(b.name).trim_prefix("Nav_")) == noms, "%s : sept entrées dans l'ordre" % taille)
		var ecran := Rect2(Vector2.ZERO, app.get_viewport_rect().size)
		var carriere := noeud("ImmersiveSidebarAction0") as Button
		dans(carriere, ecran, "%s : Carrière en bas" % taille)
		for nom: String in noms:
			if not await entree(nom): return
			dans(noeud("Nav_" + nom), ecran, "%s : %s" % [taille, nom])
			verifier(allumees() == [nom], "%s : seule entrée allumée %s" % [nom, allumees()])
			if reperes.has(nom):
				var repere := noeud(reperes[nom])
				verifier(repere != null and repere.is_visible_in_tree(), "%s ouvre son écran" % nom)
			verifier(noeud("InternationalTabPastilles") == null and noeud("NationalSection_sheet") == null, "%s : pas d'onglets en double" % nom)
			if nom != "Réception" and taille.x == 1920: verifier(fil().back() == nom, "Fil d'Ariane %s" % [fil()])
			if nom in ["Bureau", "Convocations", "Calendrier", "Compétitions", "Sélections libres"] and app.heading != null and is_instance_valid(app.heading):
				verifier(app.heading.text == nom.to_upper(), "Titre de la page « %s »" % app.heading.text)
			if nom == "Bureau": verifier(noeud("InternationalNationDirectory") == null and noeud("NationChiffreConvoques") == null, "Bureau : ni retour ni joueurs du club")
			await capturer("%d-%s" % [noms.find(nom) + 1, nom.to_lower().replace(" ", "-").replace("é", "e").replace("è", "e")])
	# Classement d'une édition (27/12/2026) : tableau de la poule, notre sélection et sa fiche au clic ; poules en français.
	if not await entree("Compétitions"): return
	var vue := noeud("InternationalEditionMode") as OptionButton
	vue.select(0)
	vue.item_selected.emit(0)
	if not await calme(): return
	var lignes := app.find_children("InternationalStandingNation_*", "Button", true, false)
	verifier(noeud("InternationalStandings") != null and lignes.size() >= 4, "Classement : une ligne par sélection (%d)" % lignes.size())
	for pastille: Button in app.find_children("InternationalEditionPool_*", "Button", true, false):
		verifier(not pastille.text.to_lower().contains("north") and not pastille.text.to_lower().contains("south"), "Poule en français : " + pastille.text)
	var points: Array = lignes.map(func(b: Button): return int((b.find_child("Valeur_points", true, false) as Label).text))
	var tries: Array = points.duplicate()
	tries.sort()
	tries.reverse()
	verifier(points == tries, "Classement dans l'ordre des points %s" % [points])
	# Les cartes de Convocations mènent aux entrées, et Précédent en revient.
	for cas: Array in [["InternationalFigureEditionsLien", "Compétitions"], ["InternationalFigureJobsLien", "Sélections libres"], ["InternationalFigureReturnLien", "Calendrier"], ["InternationalCallupsSome", "Feuille de match"]]:
		if not await entree("Convocations"): return
		var carte := noeud(cas[0]) as Button
		verifier(carte != null, "Carte " + cas[0])
		if carte == null: continue
		carte.pressed.emit()
		if not await calme(): return
		verifier(allumees() == [cas[1]], "%s ouvre %s %s" % [cas[0], cas[1], allumees()])
		app.navigation_controller._travel(-1)
		if not await calme(): return
		verifier(allumees() == ["Convocations"], "Précédent depuis %s %s" % [cas[1], allumees()])
	verifier(noeud("InternationalFigureCalledLien") == null, "« Joueurs convoqués » : la liste est à côté, pas de clic")
	# Une autre sélection : aucune entrée allumée, retour à l'écran quitté.
	app.navigation_controller.open_entity({"kind": "nation", "id": "FRA"})
	if not await calme(): return
	verifier(allumees().is_empty() and noeud("InternationalNationDirectory") != null, "Fiche d'une autre sélection %s" % [allumees()])
	(noeud("ImmersiveSidebarAction0") as Button).pressed.emit()
	if not await calme(): return
	verifier(app.route == "Carrière" and allumees().is_empty(), "Carrière s'ouvre d'en bas")
