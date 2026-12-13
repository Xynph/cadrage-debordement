extends SceneTree
## Crédits « Générique de film » (choix de Léo du 07/12/2026), Godot réel, sans carrière : toutes les mentions du fichier
## sont dans le générique, rien n'est coupé en 720p, 1080p et 1440p, pause, vitesse × 2, mentions, retour et Échap agissent.
## Imprime CREDITS {checks, failures, captures}. CD_CREDITS_CAPTURES=<dossier> active les captures graphiques.
const Credits = preload("res://ui/credits_view.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_CREDITS_CAPTURES")
var captures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func shot(nom: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	if root.get_texture().get_image().save_png(capture_dir.path_join(nom + ".png")) == OK: captures.append(nom)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	await settle()

func textes(page: Node) -> String:
	var lus := PackedStringArray()
	for etiquette: Label in page.find_child("CreditsRoll", true, false).find_children("*", "Label", true, false): lus.append(etiquette.text)
	return "\n".join(lus)

## Chaque ligne du fichier est lisible : telle quelle, ou par ses paires (élément, détail, licence).
func verifier_mentions(page: Node) -> void:
	var lu := textes(page)
	var data := Credits.load_data()
	check(data.get("sections", []).size() >= 8, "Rubriques lues du fichier")
	for section: Dictionary in data.get("sections", []):
		var paires: Dictionary = section.get("paires", {})
		var lignes: Array = section.get("lignes", [])
		for i in lignes.size():
			if not paires.has(str(i)):
				check(lu.contains(str(lignes[i])), "Mention affichée telle quelle : " + str(lignes[i]))
				continue
			for paire: Array in paires[str(i)]:
				check(lu.contains(str(paire[0]).to_upper()) and lu.contains(str(paire[1])) and (str(paire[2]).is_empty() or lu.contains(str(paire[2]))), "Paire affichée : " + str(paire[0]))

func verifier_geometrie(page: Control, contexte: String) -> void:
	var zone := page.get_global_rect().grow(1)
	check(zone.size.x >= root.size.x and zone.size.y >= root.size.y, "Plein cadre " + contexte)
	var barre := page.find_child("CreditsCommandes", true, false) as Control
	var commandes: Array = barre.find_children("*", "Button", true, false) + page.find_child("CreditsPagination", true, false).find_children("*", "Button", true, false)
	for bouton: Button in commandes:
		check(bouton.is_visible_in_tree() and zone.encloses(bouton.get_global_rect()), "Commande entière %s %s" % [bouton.name, contexte])
	for etiquette: Label in page.find_child("CreditsRoll", true, false).find_children("*", "Label", true, false):
		var r := etiquette.get_global_rect()
		check(r.position.x >= zone.position.x and r.end.x <= zone.end.x, "Texte dans la largeur « %s » %s" % [etiquette.text.left(30), contexte])
		check(etiquette.autowrap_mode != TextServer.AUTOWRAP_OFF or etiquette.get_minimum_size().x <= etiquette.size.x + 1, "Texte non coupé « %s » %s" % [etiquette.text.left(30), contexte])
		check(etiquette.get_theme_font_size("font_size") >= 12, "Police lisible " + contexte)

func run() -> void:
	root.size = Vector2i(1920, 1080); DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or not is_instance_valid(app.root_content) or app.root_content.find_child("EntryCredits", true, false) == null) and Time.get_ticks_msec() < limite: await process_frame
	app.timer.stop()
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille; DisplayServer.window_set_size(taille)
		await settle(10)
		(app.root_content.find_child("EntryCredits", true, false) as Button).pressed.emit()
		await settle(10)
		var page: Control = app.root_content.find_child("AccueilSousPage_credits", true, false)
		check(page != null, "Le lien Crédits ouvre le générique " + str(taille))
		if page == null: continue
		verifier_mentions(page)
		verifier_geometrie(page, str(taille))
		var avant: float = page.position_lue
		await create_timer(.5).timeout
		check(page.en_lecture and page.position_lue > avant, "Le générique défile " + str(taille))
		(page.find_child("CreditsPause", true, false) as Button).pressed.emit()
		avant = page.position_lue
		await create_timer(.3).timeout
		check(not page.en_lecture and is_equal_approx(page.position_lue, avant), "Pause arrête le défilement")
		(page.find_child("CreditsVitesse", true, false) as Button).pressed.emit()
		check(page.rapide, "× 2 accélère")
		page.position_lue = 0.0
		page.avancer(0.0)
		await settle()
		shot("credits-%d" % taille.x)
		(page.find_child("CreditsMentions", true, false) as Button).pressed.emit()
		await settle()
		check(page.position_lue > 0.0, "Mentions et données avance jusqu'aux mentions")
		shot("credits-mentions-%d" % taille.x)
		page.avancer(100000.0)
		await settle()
		var derniere := page.find_child("CreditsRubrique7", true, false) as Control
		check(derniere != null and derniere.get_global_rect().end.y <= (page.find_child("CreditsCommandes", true, false) as Control).get_global_rect().position.y, "La dernière rubrique se lit au-dessus des commandes")
		shot("credits-fin-%d" % taille.x)
		await key(KEY_SPACE)
		check(page.en_lecture and page.position_lue < page.fin(), "Espace en fin de générique le reprend au début")
		(page.find_child("AccueilRetour", true, false) as Button).pressed.emit()
		await settle(10)
		check(app.root_content.find_child("EntryCareerCard", true, false) != null, "Retour au menu")
	# Par-dessus l'écran en cours (lien de la fiche du club).
	app._credits()
	await settle(10)
	var calque: Control = app.get_node_or_null("CreditsPage")
	check(calque != null and app.find_children("*", "AcceptDialog", false, false).all(func(d: Node) -> bool: return not (d as Window).visible), "Une page, aucune fenêtre")
	if calque != null:
		verifier_mentions(calque)
		verifier_geometrie(calque, "calque")
		await key(KEY_ESCAPE)
		check(app.get_node_or_null("CreditsPage") == null, "Échap referme le générique")
	app._credits()
	await settle()
	app._clear_dialogs()
	check(app.get_node_or_null("CreditsPage") == null, "Fermeture avec les autres fenêtres")
	print("CREDITS ", JSON.stringify({"checks": checks, "failures": failures, "captures": captures}))
	if app.has_method("request_quit"): app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
