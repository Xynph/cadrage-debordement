extends SceneTree
## Personnalisation « Deux affiches pleine hauteur » (choix de Léo du 07/12/2026), Godot réel + worker réel, Monde :
## - deux affiches côte à côte, sans défilement ni texte hors cadre à 1280×720, 1920×1080 et 2560×1440, plein écran et
##   dans l'onglet des paramètres de l'Accueil ;
## - un vrai clic sur l'affiche agit (importer, utiliser le fichier, revenir au jeu de base) ;
## - aucun texte ne parle de noms réels ni d'un contenu attendu.
## Imprime PERSONNALISATION {checks, failures, captures}. CD_PACKS_CAPTURES=<dossier> active les captures graphiques.
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_PACKS_CAPTURES")
var captures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func occupe() -> bool: return app.waiting or not app.queued_action.is_empty()

## Une commande peut partir pendant les images de repos (fenêtre réelle) : on recommence jusqu'au calme.
func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while true:
		while occupe() and Time.get_ticks_msec() < until: await process_frame
		app.timer.stop()
		await settle()
		if not occupe() or Time.get_ticks_msec() >= until: break

func node(name: String) -> Control:
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null

func shot(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	var ecrite := root.get_texture().get_image().save_png(capture_dir.path_join(name + ".png")) == OK
	check(ecrite, "Capture " + name)
	if ecrite: captures.append(name)

func taille_fenetre(taille: Vector2i) -> void:
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	root.size = taille
	await settle(12)
	check(root.size == taille, "Fenêtre aux dimensions demandées · %dx%d" % [taille.x, taille.y])

## Vrai clic de souris : il doit traverser les textes et les images jusqu'à l'affiche.
func clic(point: Vector2) -> void:
	var survol := InputEventMouseMotion.new()
	survol.position = point
	survol.global_position = point
	root.push_input(survol, true)
	for appui in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = appui
		event.position = point
		event.global_position = point
		root.push_input(event, true)
	await process_frame

func affiches() -> Array:
	var rang := node("PackAffiches")
	return rang.get_children() if rang != null else []

## Le milieu haut de l'affiche : une zone sans commande, couverte par la photo.
func centre(index: int) -> Vector2:
	var cadre: Rect2 = (affiches()[index] as Control).get_global_rect()
	return cadre.position + cadre.size * Vector2(.5, .3)

func verifier_cadrage(etape: String) -> void:
	var page := node("CarnetPacks")
	var posters := affiches()
	check(page != null and posters.size() == 2, etape + " : deux affiches")
	if page == null or posters.size() != 2: return
	var zone: Node = page.get_parent()
	while zone != null and not zone is ScrollContainer: zone = zone.get_parent()
	check(zone != null and not (zone as ScrollContainer).get_v_scroll_bar().visible, etape + " : aucun défilement")
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	var vue := (zone as ScrollContainer).get_global_rect().grow(1) if zone != null else ecran
	for index in 2:
		var cadre: Rect2 = (posters[index] as Control).get_global_rect()
		check(ecran.encloses(cadre) and vue.encloses(cadre), "%s : affiche %d entière" % [etape, index + 1])
		for enfant: Node in posters[index].find_children("*", "Control", true, false):
			var controle := enfant as Control
			if not controle.is_visible_in_tree() or not (controle is Label or controle is Button): continue
			if str(controle.get("text")).is_empty(): continue
			check(cadre.grow(1).encloses(controle.get_global_rect()), "%s : « %s » dans son affiche" % [etape, str(controle.get("text")).left(40)])
	var pied := node("PacksFooter")
	check(pied != null and ecran.encloses(pied.get_global_rect()), etape + " : pied entier")
	# Diagnostic seulement (aucune vérification de plus) : si un cadrage de cette étape échoue, le journal dit pourquoi.
	if failures.any(func(m: String) -> bool: return m.begins_with(etape)):
		printerr("DIAGNOSTIC %s : erreur=« %s » statut=« %s » attente=%s défilement=%s pied=%s écran=%s" % [etape, str(app.last_error), str(app.status.text) if app.status != null else "?", str(app.waiting), str((zone as ScrollContainer).get_v_scroll_bar().max_value) if zone != null else "?", str(pied.get_global_rect()) if pied != null else "?", str(ecran)])

func textes() -> String:
	var lus: Array[String] = []
	for enfant: Node in app.root_content.find_children("*", "Control", true, false):
		var controle := enfant as Control
		if not controle.is_visible_in_tree(): continue
		lus.append(controle.tooltip_text)
		if controle is Label or controle is Button: lus.append(str(controle.get("text")))
	return "\n".join(lus).to_lower()

func verifier_textes(etape: String) -> void:
	var lus := textes()
	for interdit in ["vrai", "réel", "authentique", "officiel", "manquant", "introuvable", "indisponible"]:
		check(not interdit in lus, "%s : aucun « %s » à l'écran" % [etape, interdit])

func archive(id := "temoin-affiches") -> String:
	var chemin := str(app.model.meta.dataDir).path_join(id + ".zip")
	var manifeste := {"schema":"cd-identity-pack-v2", "id":id, "name":"Témoin " + id, "version":"1",
		"databaseId":app.model.meta.champDatabase.id, "rightsStatus":"test-local",
		"clubs":[{"id":102, "city":"Ville témoin"}], "players":[], "staff":[], "assets":[]}
	var zip := ZIPPacker.new()
	var ok := zip.open(chemin) == OK and zip.start_file("pack.json") == OK
	if ok:
		ok = zip.write_file(JSON.stringify(manifeste).to_utf8_buffer()) == OK
		ok = zip.close_file() == OK and ok
	ok = zip.close() == OK and ok
	check(ok, "Archive de recette créée")
	return chemin

func ouvrir() -> void:
	app._navigate("Création")
	await wait_engine()
	app.pack_manager.open("creation")
	await wait_engine()
	check(app.route == "Packs", "La personnalisation s'ouvre depuis la création")

func chaque_taille(etat: String) -> void:
	for taille: Vector2i in TAILLES:
		await taille_fenetre(taille)
		var etape := "%s %dx%d" % [etat, taille.x, taille.y]
		verifier_cadrage(etape)
		verifier_textes(etape)
		if etat == "base": await verifier_gabi(etape)
		shot(("packs-%d" % taille.x) if etat == "base" else "packs-%s-%d" % [etat, taille.x])

## « Gabi · ? » et « Visite » vivent dans la barre haute, jamais sur une affiche.
func verifier_gabi(etape: String) -> void:
	var gabi := app.coach as Control
	if gabi == null or not gabi.visible or gabi.expanded: return
	gabi._avoid_primary_controls()
	await process_frame
	check(node("PacksTopbar").get_global_rect().grow(2).encloses(gabi.get_global_rect()), etape + " : Gabi dans la barre haute")

const COMPLET := {"clubs":130, "players":5962, "logos":130, "competitions":16, "competitionLogos":24, "official":5900,
	"synthetic":0, "staff":900, "staffOfficial":900, "staffSynthetic":0, "cityPhotos":110, "stadiumPhotos":112,
	"journalists":120, "outlets":40}

func installer_le_fichier(id: String) -> void:
	app.pack_manager.picker.file_selected.emit(archive(id))
	await wait_engine()
	var installer: Button = null
	for bouton: Button in app.root_content.find_children("*", "Button", true, false):
		if bouton.text == "INSTALLER CE FICHIER": installer = bouton
	check(installer != null, "Installation proposée · " + id)
	if installer != null: installer.pressed.emit()
	await wait_engine()

func verifier_lignes(etape: String) -> void:
	var defile := node("PackOthers") as ScrollContainer
	check(defile != null, etape + " : liste des autres fichiers")
	if defile == null: return
	var liste := defile.get_child(0) as Control
	check(liste.get_child_count() == 2, etape + " : deux autres lignes")
	check(not defile.get_v_scroll_bar().visible, etape + " : liste sans défilement")
	var cadre := defile.get_global_rect().grow(1)
	for enfant: Node in liste.find_children("*", "Control", true, false):
		var controle := enfant as Control
		if not (controle is Label or controle is Button) or str(controle.get("text")).is_empty(): continue
		var texte := str(controle.get("text"))
		check(cadre.encloses(controle.get_global_rect()), "%s : « %s » entier dans la liste" % [etape, texte])
		if controle is Label:
			var label := controle as Label
			var largeur := label.get_theme_font("font").get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
			check(label.size.x + 1 >= largeur, "%s : « %s » non coupé (%d pour %d)" % [etape, texte, ceili(largeur), int(label.size.x)])

func trois_fichiers() -> void:
	await ouvrir()
	await taille_fenetre(TAILLES[1])
	for id in ["temoin-deux", "temoin-trois"]: await installer_le_fichier(id)
	var installes: Array = app.pack_manager.installed("creation")
	check(installes.size() == 3, "Trois fichiers installés")
	for fichier: Dictionary in installes: fichier["counts"] = COMPLET.duplicate()
	app._render(false)
	await settle()
	for taille: Vector2i in TAILLES:
		await taille_fenetre(taille)
		var etape := "trois %dx%d" % [taille.x, taille.y]
		verifier_cadrage(etape)
		verifier_textes(etape)
		verifier_lignes(etape)
		shot("packs-trois-%d" % taille.x)

func run() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	check(not app.model.is_empty(), "Moteur connecté")
	await wait_engine()
	await ouvrir()
	await taille_fenetre(TAILLES[1])
	check(node("PacksTopbar") != null and node("EntryWordmark") != null and node("PacksSteps") != null, "Barre haute : logo et fil des étapes")
	check(node("PackActiveRing") != null and (node("PackUseBase") as Button).disabled, "Jeu de base actif, liseré vert")
	check(node("PackDropZone") != null and node("PackCountries") != null and node("PackCountries").get_child_count() > 0, "Zone d'import et pays")
	await chaque_taille("base")
	await taille_fenetre(TAILLES[1])
	await clic(centre(1))
	check(app.pack_manager.picker.visible, "Un clic sur l'affiche d'import ouvre le sélecteur de fichiers")
	app.pack_manager.picker.hide()
	app.pack_manager.picker.file_selected.emit(archive())
	await wait_engine()
	var apercu: Variant = app.model.get("packs", {}).get("preview")
	var pack_id := str(apercu.get("id", "")) if apercu is Dictionary else ""
	check(not pack_id.is_empty() and node("PackImportZip") != null, "Analyse du fichier : fiche à droite, import toujours là")
	await chaque_taille("analyse")
	var installer: Button = null
	for bouton: Button in app.root_content.find_children("*", "Button", true, false):
		if bouton.text == "INSTALLER CE FICHIER": installer = bouton
	check(installer != null, "Installation proposée")
	if installer != null: installer.pressed.emit()
	await wait_engine()
	await chaque_taille("installe")
	await taille_fenetre(TAILLES[1])
	await clic(centre(1))
	await wait_engine()
	check(app.pack_manager.selected_id("creation") == pack_id, "Un clic sur l'affiche du fichier le choisit")
	await chaque_taille("actif")
	await taille_fenetre(TAILLES[1])
	await clic(centre(0))
	await wait_engine()
	check(app.pack_manager.selected_id("creation") == "base", "Un clic sur l'affiche du jeu de base le choisit")
	# La même page dans l'onglet des paramètres de l'Accueil.
	app._navigate("Accueil")
	await wait_engine()
	var lien := node("EntryPacks") as Button
	check(lien != null, "Lien Personnalisation de l'Accueil")
	if lien != null: lien.pressed.emit()
	await wait_engine()
	await chaque_taille("parametres")
	app._navigate("Accueil")
	await wait_engine()
	await trois_fichiers()
	print("PERSONNALISATION ", JSON.stringify({"checks":checks, "failures":failures, "captures":captures}))
	app.bridge.stop()
	var fin := Time.get_ticks_msec() + 2500
	while app.bridge.child_pid > 0 and Time.get_ticks_msec() < fin: await process_frame
	quit(0 if failures.is_empty() else 1)
