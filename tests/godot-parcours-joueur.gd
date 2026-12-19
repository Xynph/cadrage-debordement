extends SceneTree
## Frise « Carrière au club » (onglet Parcours de la fiche, 19/12/2026) : faits posés dans le modèle comme le moteur les rend
## (`model.parcoursClub`), vrai Godot. Vétéran (huit saisons), jeune (débuts), nouveau (aucun fait : aucune frise).
## Contrôles : ordre, aucun texte explicatif, aucune infobulle, texte ≥ 11 px, tout dans la fenêtre, une seule note par fait
## (jamais de chiffre), joueur jamais observé = aucune pastille. CD_PARCOURS_CAPTURES=<dossier> : captures de A, B et C.
const Flow = preload("helpers/contextual_flow.gd")
const Frise = preload("res://ui/immersive08/fiche_frise.gd")
const Parcours = preload("res://ui/immersive08/fiche_parcours.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_PARCOURS_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(n: int = 10) -> void:
	for frame in n: await process_frame
func attendre() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(8)
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	await settle(12)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)
func vers_frise() -> void:
	var f := found("PlayerFrise")
	var sc: Node = f
	while sc != null and not (sc is ScrollContainer): sc = sc.get_parent()
	if sc == null: return
	(sc as ScrollContainer).scroll_vertical = int(f.global_position.y - (sc as Control).global_position.y + (sc as ScrollContainer).scroll_vertical - 12.0)
	await settle(6)

func ouvrir(id: String) -> void:
	app.management_ui.immersive_player_tab = Parcours.ONGLET
	app._navigate("Effectif")
	await settle(6)
	app.navigation_controller.open_entity({"kind": "player", "id": id, "section": "parcours"})
	await settle(30)

func run() -> void:
	if not sortie.is_empty(): DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	await attendre()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await attendre()
	if not await Flow.settle_club_meetings(app, self, check): finish(); return
	app.coach.close()
	var ids: Array = app.model.squad.map(func(p: Dictionary) -> String: return str(p.id))
	var veteran := str(ids[0])
	var jeune := str(ids[1])
	var nouveau := str(ids[2])
	var recrue := str(ids[3])
	# Faits comme le moteur les rend : [saison, semaine|-1, genre, a, b, c, d].
	var faits_v: Array = [
		[1, 3, "arrivee", "transfert", 58, null, null], [1, 8, "debut", 2, 58, null, null], [1, -1, "bilan", 14, 2, 1020, 59],
		[2, 12, "blessure", 6, null, null, null], [2, 18, "retour", 6, null, null, null], [2, -1, "bilan", 18, 4, 1340, 63],
		[3, 2, "prolongation", 5, null, null, null], [3, -1, "bilan", 22, 6, 1710, 66], [3, -1, "titre", 1, null, null, null],
		[4, 5, "pret", 7, null, null, null], [4, 20, "finpret", null, null, null, null], [4, -1, "bilan", 9, 1, 640, 66],
		[5, -1, "capitaine", null, null, null, null], [5, -1, "bilan", 24, 7, 1900, 70], [5, -1, "titre", 2, null, null, null],
		[6, 9, "blessure", 12, null, null, null], [6, 21, "retour", 12, null, null, null], [6, -1, "bilan", 15, 3, 1100, 70],
		[7, -1, "bilan", 20, 5, 1550, 71], [8, 1, "prolongation", 9, null, null, null], [8, -1, "bilan", 19, 4, 1480, 69]]
	var faits_j: Array = [
		[1, 0, "arrivee", "formation", null, null, null], [1, 4, "debut", 1, 52, null, null], [1, 9, "debut", 2, 53, null, null],
		[1, 9, "debut", 3, 54, null, null], [1, -1, "bilan", 8, 2, 520, 55]]
	app.model["parcoursClub"] = {veteran: faits_v, jeune: faits_j, recrue: [[8, 3, "arrivee", "libre", 60, null, null]]}
	var combos := [["A", Vector2i(1920, 1080), "1080"], ["B", Vector2i(1920, 1080), "1080"], ["C", Vector2i(1920, 1080), "1080"],
		["A", Vector2i(2560, 1440), "1440"], ["B", Vector2i(2560, 1440), "1440"], ["C", Vector2i(2560, 1440), "1440"],
		["A", Vector2i(1280, 720), "720"], ["B", Vector2i(1280, 720), "720"], ["C", Vector2i(1280, 720), "720"]]
	for combo: Array in combos:
		OS.set_environment("CD_PARCOURS_VARIANTE", str(combo[0]))
		await taille(combo[1])
		var cle := "%s-%s" % [combo[0], combo[2]]
		await ouvrir(veteran)
		var frise := found("PlayerFrise")
		check(frise != null, cle + " : frise du vétéran")
		if frise == null: continue
		check(str(frise.get_meta("variante")) == combo[0], cle + " : variante demandée")
		check(found("FriseFait") != null, cle + " : des faits dessinés")
		for etiquette: Label in frise.find_children("*", "Label", true, false):
			check(etiquette.tooltip_text.is_empty(), cle + " : aucune infobulle (%s)" % etiquette.text)
			check(etiquette.get_theme_font_size("font_size") >= 11, cle + " : texte ≥ 11 px (%s)" % etiquette.text)
			check(not etiquette.text.contains(". ") and etiquette.text.length() < 40, cle + " : aucune phrase (%s)" % etiquette.text)
		# Une seule note : aucune pastille de lettre autre que « Palier » ; jamais de chiffre de Niveau.
		for p: Node in frise.find_children("*", "Control", true, false):
			if p.has_meta("lettre"): check(str(p.name).begins_with("FrisePalier") or str(p.name).begins_with("FriseNote"), cle + " : seule la lettre du staff est une pastille")
		check(int(frise.find_children("FrisePalier*", "Control", true, false).size()) <= 8, cle + " : peu de paliers")
		await vers_frise()
		await capture("frise-%s-veteran" % cle)
		await ouvrir(jeune)
		check(found("PlayerFrise") != null and found("PlayerFrise").find_children("FriseFait*", "Control", true, false).size() >= 4, cle + " : frise du jeune (arrivée, trois premières)")
		await vers_frise()
		await capture("frise-%s-jeune" % cle)
		await ouvrir(recrue)
		check(found("PlayerFrise") != null and found("FriseClub") != null and found("FriseSaison8") != null, cle + " : recrue, une ligne avec l'écusson")
		await vers_frise()
		await capture("frise-%s-recrue" % cle)
		await ouvrir(nouveau)
		check(found("PlayerFrise") == null, cle + " : fiche vide pour un nouveau joueur, aucune frise")
		check(found("PlayerParcoursRail") != null, cle + " : le reste de l'onglet est là")
	# Ordre : le moteur rend du plus ancien au plus récent ; les lignes de l'écran gardent cet ordre.
	var l := Frise.lignes(app, app.model.squad.filter(func(p: Dictionary) -> bool: return str(p.id) == veteran)[0])
	var derniere := -1
	for x: Dictionary in l:
		check(int(x.saison) >= derniere, "Ordre des saisons")
		derniere = int(x.saison)
	check(l.any(func(x: Dictionary) -> bool: return x.genre == "blessure") and l.any(func(x: Dictionary) -> bool: return x.genre == "titre"), "Blessure et titre au parcours")
	# Joueur jamais observé : aucun Niveau connu, donc aucun palier.
	var inconnu: Dictionary = {"id": "inconnu-x", "name": "Inconnu", "pos": "Pilier gauche", "age": 24}
	app.model.parcoursClub["inconnu-x"] = [[1, 0, "arrivee", "libre", 61, null, null]]
	var li := Frise.lignes(app, inconnu)
	check(li.size() == 1 and not li.any(func(x: Dictionary) -> bool: return x.genre == "palier"), "Joueur jamais observé : pas de palier")
	finish()

func finish() -> void:
	print("PARCOURS JOUEUR : %d contrôles, %d échec(s)" % [checks, failures.size()])
	for f in failures: print(" - ", f)
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
