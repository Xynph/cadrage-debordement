extends SceneTree
## Temps d'ouverture des écrans principaux et des fiches (joueur, club), Godot réel + moteur réel, carrière Monde.
## Chaque écran s'ouvre depuis le Bureau, une première fois puis une seconde (CD_OUVERTURE_RONDES pour davantage).
## Pour chaque ouverture, en ms depuis le clic :
##   rendu   : retour de l'appel (écran construit, fil principal occupé) ;
##   affiche : fin de la deuxième image suivante, réponse du moteur comprise si l'écran en attend une ;
##   complet : dernière image où le nombre de nœuds de la page a changé (listes posées en plusieurs images) ;
##   gel     : image la plus longue.
## CD_OUVERTURE_SAUVEGARDE : carrière importée au lieu d'une carrière neuve. CD_OUVERTURE_VUES : quelques écrans.
## CD_OUVERTURE_SIGNATURES : dossier où écrire le contenu affiché par écran (comparaison avant/après).
## Imprime une ligne OUVERTURE_ECRANS en JSON. Les temps sont une mesure, sans limite. Contrôles, à chaque écran :
##   - ouvrir un écran déjà vu ne touche pas au thème commun à tout le jeu (chaque retouche refait la mise en forme de tous
##     les textes affichés : c'était ≈ 40 ms par onglet) ;
##   - ui/recherche_noeuds.gd rend ce que rendait le parcours nœud par nœud (fenêtres affichées, défilements, focus).
const Flow = preload("helpers/contextual_flow.gd")
const Recherche = preload("res://ui/recherche_noeuds.gd")
const ECRANS: Array[String] = ["Réception", "Effectif", "Vestiaire", "Composition", "Préparation", "Plan de jeu", "Match", "Recrutement", "Suivi",
	"Club", "Staff", "Travail du club", "Stratégie", "Finances", "Classements", "Calendrier", "Rivalités", "Formation", "Centre", "Suivi des jeunes",
	"Carrière", "Sélections", "Réglages", "Bureau", "Fiche joueur", "Fiche joueur du marché", "Fiche club"]
var rondes := maxi(2, OS.get_environment("CD_OUVERTURE_RONDES").to_int())
var retouches := 0
var app: Control
var checks := 0
var failures: Array[String] = []
var joueur := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func calme(images := 6) -> void:
	for i in images: await process_frame

func attendre() -> void:
	var fin := Time.get_ticks_msec() + 240000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	await calme()

func commande(id: String, payload: Dictionary = {}) -> void:
	check(app._command(id, payload), "Commande acceptée · " + id)
	await attendre()
	check(app.bridge.last_response_ok, "Moteur · " + id + " · " + str(app.last_error))

func ouvrir(ecran: String, ronde: int) -> void:
	match ecran:
		"Fiche joueur":
			var effectif: Array = app.model.get("squad", [])
			check(app.navigation_controller.open_entity({"kind": "player", "id": str(effectif[5].id)}), "Fiche joueur ouverte (ronde %d)" % ronde)
		"Fiche joueur du marché":
			var marche: Array = app.model.get("market", [])
			if marche.size() > 3: check(app.navigation_controller.open_entity({"kind": "market", "id": str(marche[3].id)}), "Fiche du marché ouverte")
		"Fiche club": check(app.navigation_controller.open_entity({"kind": "club", "id": str(club_autre())}), "Fiche club ouverte")
		_: app._navigate(ecran)

func club_autre() -> int:
	var mien := int(app.model.get("club", {}).get("id", 0))
	for division: Dictionary in app.model.get("leagues", []):
		for ligne: Dictionary in division.get("rows", []):
			if int(ligne.get("id", -1)) != mien: return int(ligne.id)
	return -1

func compter(noeud: Node) -> int:
	var n := 1
	for e: Node in noeud.get_children(): n += compter(e)
	return n

func noeuds() -> int:
	return compter(app.root_content) if is_instance_valid(app.root_content) else 0

func mesurer(ecran: String, ronde: int) -> Dictionary:
	var debut := Time.get_ticks_usec()
	ouvrir(ecran, ronde)
	var rendu := (Time.get_ticks_usec() - debut) / 1000.0
	var gel := rendu
	var affiche := 0.0
	var images := 0
	var sans_changement := 0
	var complet := 0.0
	var avant := -1
	var moteur := false
	while sans_changement < 12 and Time.get_ticks_usec() - debut < 60000000:
		var image := Time.get_ticks_usec()
		await process_frame
		var maintenant := Time.get_ticks_usec()
		gel = maxf(gel, (maintenant - image) / 1000.0)
		if app.waiting:
			moteur = true
			images = 0
			sans_changement = 0
			continue
		images += 1
		if images == 2: affiche = (maintenant - debut) / 1000.0
		var n := noeuds()
		if n != avant:
			complet = (maintenant - debut) / 1000.0
			sans_changement = 0
		else: sans_changement += 1
		avant = n
	return {"rendu": snappedf(rendu, .1), "affiche": snappedf(affiche, .1), "complet": snappedf(maxf(complet, affiche), .1), "gel": snappedf(gel, .1), "noeuds": avant, "moteur": moteur}

func _retouche() -> void: retouches += 1

## Parcours de référence : enfants publics seulement, comme `get_children()`.
func parcourir(noeud: Node, dans_fenetre: bool, fenetres: Array[Node], defilements: Array[Node]) -> void:
	for e: Node in noeud.get_children():
		if e is Window and (e as Window).visible: fenetres.append(e)
		var dedans := dans_fenetre or e is Window
		if e is ScrollContainer and not dedans: defilements.append(e)
		parcourir(e, dedans, fenetres, defilements)

func memes_noeuds(ecran: String) -> void:
	var fenetres: Array[Node] = []
	var defilements: Array[Node] = []
	parcourir(app, false, fenetres, [] as Array[Node])
	check(Recherche.fenetres_visibles(app) == fenetres, "%s : mêmes fenêtres affichées que le parcours complet (%d)" % [ecran, fenetres.size()])
	parcourir(app.root_content, false, [] as Array[Node], defilements)
	check(Recherche.defilements(app.root_content) == defilements, "%s : mêmes défilements que le parcours complet (%d)" % [ecran, defilements.size()])

## Un menu déroulant ouvert est un nœud interne du moteur : il ne compte pas comme une fenêtre ouverte, une vraie fenêtre si.
func fenetres_et_menus() -> void:
	var boite := Control.new()
	app.add_child(boite)
	var avant := Recherche.fenetres_visibles(app).size()
	var choix := OptionButton.new()
	choix.add_item("Un")
	boite.add_child(choix)
	choix.show_popup()
	await calme(2)
	check(choix.get_popup().visible and Recherche.fenetres_visibles(app).size() == avant, "Menu déroulant ouvert : pas une fenêtre")
	choix.get_popup().hide()
	var fenetre := AcceptDialog.new()
	boite.add_child(fenetre)
	fenetre.popup()
	await calme(2)
	check(Recherche.fenetres_visibles(app).has(fenetre), "Fenêtre ouverte trouvée")
	var defile := ScrollContainer.new()
	fenetre.add_child(defile)
	check(not Recherche.defilements(boite).has(defile) and not Recherche.hors_fenetre(boite, defile) and Recherche.hors_fenetre(boite, choix), "Contenu d'une fenêtre laissé de côté")
	boite.free()
	await calme(2)

## Contenu affiché : textes, états des boutons, places et tailles, images et couleurs.
func signer(noeud: Node, chemin: String, lignes: PackedStringArray) -> void:
	for e: Node in noeud.get_children():
		var ici := chemin + "/" + (str(e.name) if not str(e.name).begins_with("@") else e.get_class() + str(e.get_index()))
		var ligne := ici
		if e is Control:
			var c := e as Control
			if not c.visible: ligne += " (caché)"
			var r := c.get_global_rect()
			ligne += " %d,%d %dx%d a%.2f" % [roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y), c.modulate.a]
			if not c.tooltip_text.is_empty(): ligne += " i«" + c.tooltip_text + "»"
			if c is Label or c is Button or c is LineEdit or c is RichTextLabel: ligne += " «%s» %d %s" % [str(c.get("text")), c.get_theme_font_size("font_size"), c.get_theme_color("font_color").to_html()]
			if c is BaseButton: ligne += "%s%s" % [" grisé" if (c as BaseButton).disabled else "", " enfoncé" if (c as BaseButton).button_pressed else ""]
			if c is TextureRect:
				var t := (c as TextureRect).texture
				ligne += " img%s" % (str(t.get_size()) + t.resource_path if t != null else "-")
		lignes.append(ligne.replace("\n", "⏎"))
		signer(e, ici, lignes)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var fin := Time.get_ticks_msec() + 240000
	while app.model.is_empty() and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	var sauvegarde := OS.get_environment("CD_OUVERTURE_SAUVEGARDE")
	if not app.model.get("meta", {}).get("hasCareer", false):
		if sauvegarde.is_empty(): await commande("new_career", {"mode": "world-champ", "club": 0})
		else: await commande("import", {"text": FileAccess.get_file_as_string(sauvegarde)})
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	check(app.model.get("club") is Dictionary, "Carrière Monde ouverte")
	var seules := OS.get_environment("CD_OUVERTURE_VUES")
	var dossier := OS.get_environment("CD_OUVERTURE_SIGNATURES")
	var resultats := {}
	for theme: Theme in [ThemeDB.get_default_theme(), ThemeDB.get_project_theme(), root.theme, app.theme]:
		if theme != null and not theme.changed.is_connected(_retouche): theme.changed.connect(_retouche)
	for ronde in rondes:
		for ecran: String in ECRANS:
			if not seules.is_empty() and ecran not in seules.split(","): continue
			if ecran == "Sélections" and not app.model.get("international") is Dictionary: continue
			app._navigate("Bureau" if ecran != "Bureau" else "Réception")
			await attendre()
			await calme(20)
			if not resultats.has(ecran): resultats[ecran] = []
			retouches = 0
			resultats[ecran].append(await mesurer(ecran, ronde))
			if ronde > 0: check(retouches == 0, "%s : écran déjà vu, thème commun retouché %d fois" % [ecran, retouches])
			await attendre()
			memes_noeuds(ecran)
			if is_instance_valid(app.coach): app.coach.close()
			if not dossier.is_empty():
				var lignes: PackedStringArray = []
				signer(app.root_content, "", lignes)
				var f := FileAccess.open(dossier.path_join("%s-%d.txt" % [ecran.replace(" ", "_"), ronde + 1]), FileAccess.WRITE)
				f.store_string("\n".join(lignes))
				f.close()
	await fenetres_et_menus()
	print("OUVERTURE_ECRANS ", JSON.stringify({"checks": checks, "failures": failures, "ecrans": resultats}))
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
