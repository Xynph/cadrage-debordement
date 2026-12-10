extends SceneTree
## Voir godot-qui-mene-barre.cjs. Godot réel + worker réel, carrière Monde. Imprime QUI_MENE {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
var app: Control
var Choix: GDScript
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.4).timeout
	for frame in frames: await process_frame

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func noeud(nom: String) -> Control:
	return app.find_child(nom, true, false) as Control

func choisi(nom: String) -> bool:
	return noeud(nom) != null and bool(noeud(nom).get_meta("choisi", false))

func capture(id: String) -> void:
	var dossier := OS.get_environment("CD_QUI_MENE_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	# Capture sans le voile des premiers pas de Gabi (carrière neuve), qui assombrirait l'écran.
	var calque := app.get_node_or_null(str(load("res://ui/immersive08/gabi_guidage.gd").NOM)) as Control
	if calque != null:
		calque.process_mode = Node.PROCESS_MODE_DISABLED
		calque.visible = false
	await create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join("%s-%dx%d.png" % [id, root.size.x, root.size.y]))

func taille_ecran(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	app._navigate("Bureau"); await settle(12)

## La barre et ses trois pièces sont à l'écran, entières.
func barre_tient(ecran: String, taille: Vector2i) -> void:
	var cadre := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	var barre := noeud("QuiMeneBarre")
	check(barre != null and barre.is_visible_in_tree(), "%s %s : barre visible" % [ecran, taille])
	if barre == null: return
	for nom in ["QuiMeneBarre", "QuiMeneTitre", "QuiMeneDate", "QuiMeneMoi", "QuiMeneStaff"]:
		var bloc := noeud(nom)
		check(cadre.grow(1.0).encloses(bloc.get_global_rect()), "%s %s : %s dans l'écran (%s)" % [ecran, taille, nom, bloc.get_global_rect()])
		if nom != "QuiMeneBarre": check(barre.get_global_rect().grow(1.0).encloses(bloc.get_global_rect()), "%s %s : %s dans la barre" % [ecran, taille, nom])
	check(not noeud("QuiMeneMoi").get_global_rect().intersects(noeud("QuiMeneStaff").get_global_rect()), "%s %s : les deux choix ne se chevauchent pas" % [ecran, taille])
	for nom in ["QuiMeneMoi", "QuiMeneStaff"]:
		var bouton := noeud(nom)
		var mot := bouton.find_child("Mot", true, false) as Control
		check(bouton.get_global_rect().grow(1.0).encloses(mot.get_global_rect()), "%s %s : libellé de %s entier" % [ecran, taille, nom])

func preparation(taille: Vector2i) -> void:
	await taille_ecran(taille)
	app._navigate("Préparation"); await settle(16); await wait_engine()
	barre_tient("Préparation", taille)
	var barre := noeud("QuiMeneBarre")
	if barre == null: return
	for nom in ["PreparationTheirXI", "PreparationThreats"]:
		var panneau := noeud(nom)
		if panneau != null: check(not panneau.get_global_rect().intersects(barre.get_global_rect()), "Préparation %s : %s au-dessus de la barre" % [taille, nom])
	var defilement: ScrollContainer = app.body_scroll
	check(not defilement.get_v_scroll_bar().visible, "Préparation %s : sans défilement" % taille)
	for jeton: Node in noeud("PreparationTheirXI").find_children("PreparationTheirXIName_*", "Control", true, false):
		check(noeud("PreparationTheirXI").get_global_rect().grow(2.0).encloses((jeton as Control).get_global_rect()), "Préparation %s : %s sur le terrain" % [taille, jeton.name])

func avant_match(taille: Vector2i) -> void:
	await taille_ecran(taille)
	app._navigate("Match"); await settle(16); await wait_engine()
	barre_tient("Avant-match", taille)
	var avant: Control = app.match_screen.find_child("MatchOpening", true, false)
	check(avant.overflows().is_empty(), "Avant-match %s : rien ne déborde %s" % [taille, avant.overflows()])
	var cadre := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	for nom in ["MatchKickoff", "MatchPrematchTiles", "MatchOpenDelegation", "MatchOpenHelp"]:
		var bloc := noeud(nom)
		check(bloc != null and bloc.is_visible_in_tree() and cadre.grow(1.0).encloses(bloc.get_global_rect()), "Avant-match %s : %s à l'écran" % [taille, nom])
	var barre := noeud("QuiMeneBarre")
	if barre != null: check(not barre.get_global_rect().intersects(noeud("MatchPrematchTiles").get_global_rect()), "Avant-match %s : la barre sous les vérifications" % taille)
	var mot := noeud("MatchKickoffLabel") as Label
	check(mot.get_theme_font("font").get_string_size(mot.text, HORIZONTAL_ALIGNMENT_LEFT, -1, mot.get_theme_font_size("font_size")).x <= mot.size.x + 1.0, "Avant-match %s : « %s » entier" % [taille, mot.text])

func run() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	Choix = load("res://ui/choix_match.gd")
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Carrière créée")
	await wait_engine()
	check(not bool(app.model.meta.get("calendarCadence", {}).get("matchReady", false)), "Départ avant le jour du match")
	var fichier := str(app.model.meta.dataDir).path_join("choix-match.json")

	# Avant le jour du match : « Je dirige » par défaut, le clic enregistre et n'envoie rien.
	await preparation(Vector2i(1920, 1080))
	check(choisi("QuiMeneMoi") and not choisi("QuiMeneStaff") and Choix.qui(app) == "moi", "Par défaut : je dirige")
	check(not FileAccess.file_exists(fichier), "Rien d'écrit sans clic")
	var envoyee := str(app.last_command)
	(noeud("QuiMeneStaff") as Button).pressed.emit(); await settle(8)
	check(choisi("QuiMeneStaff") and not choisi("QuiMeneMoi"), "Le clic allume « Le staff s'en charge »")
	check(str(app.last_command) == envoyee and not app.waiting and app._live().is_empty(), "Le clic n'envoie rien au moteur")
	app.remove_meta("choix_match")
	check(FileAccess.file_exists(fichier) and Choix.qui(app) == "staff", "Le choix est relu depuis le disque")
	for taille: Vector2i in TAILLES:
		await preparation(taille)
		check(choisi("QuiMeneStaff"), "%s : le choix reste affiché" % taille)
		await capture("preparation")
	# Les trois onglets de la Préparation : Consignes et Entraînement portent la même barre.
	for taille: Vector2i in TAILLES:
		await preparation(taille)
		(noeud("PreparationTabConsignes") as Button).pressed.emit(); await settle(16)
		barre_tient("Consignes", taille)
		check(choisi("QuiMeneStaff") and not app.body_scroll.get_v_scroll_bar().visible, "Consignes %s : même choix, sans défilement" % taille)
		for nom in ["PreparationAttack", "PreparationDefense", "PreparationPlaybookNote", "PreparationOpenZones"]:
			check(noeud(nom) != null and not noeud(nom).get_global_rect().intersects(noeud("QuiMeneBarre").get_global_rect()), "Consignes %s : %s au-dessus de la barre" % [taille, nom])
		await capture("consignes")
		(noeud("PreparationTabEntrainement") as Button).pressed.emit(); await settle(20); await wait_engine()
		barre_tient("Entraînement", taille)
		check(choisi("QuiMeneStaff") and not app.body_scroll.get_v_scroll_bar().visible, "Entraînement %s : même choix, sans défilement" % taille)
		var palette := noeud("TrainingPalette")
		var barre := noeud("QuiMeneBarre")
		check(palette != null and barre != null and not palette.get_global_rect().intersects(barre.get_global_rect()), "Entraînement %s : la palette au-dessus de la barre" % taille)
		if palette != null:
			for vignette: Node in palette.find_children("*", "Button", true, false):
				check(palette.get_global_rect().grow(2.0).encloses((vignette as Control).get_global_rect()), "Entraînement %s : %s dans la palette" % [taille, vignette.name])
		await capture("entrainement")

	# Jour du match : l'avant-match reprend le choix.
	check(await Flow.prepare_match_day(app, self, check), "Jour de match atteint")
	if not app.model.selection.get("valid", false):
		app._command("auto_lineup")
		await wait_engine()
	check(app._live().is_empty(), "Rien n'a été simulé en avance")
	check(Choix.qui(app) == "staff", "Le choix tient jusqu'au jour du match")
	for taille: Vector2i in TAILLES:
		await avant_match(taille)
		check((noeud("MatchKickoffLabel") as Label).text == "SIMULER" and choisi("QuiMeneStaff"), "%s : « Simuler »" % taille)
		await capture("avant-match-staff")
		(noeud("QuiMeneMoi") as Button).pressed.emit(); await settle(12)
		check((noeud("MatchKickoffLabel") as Label).text != "SIMULER" and choisi("QuiMeneMoi"), "%s : « Je dirige » rend le coup d'envoi" % taille)
		check(root.gui_get_focus_owner() == noeud("MatchKickoff"), "%s : le focus revient au grand bouton" % taille)
		barre_tient("Avant-match je dirige", taille)
		await capture("avant-match-moi")
		(noeud("QuiMeneStaff") as Button).pressed.emit(); await settle(12)
		check(app._live().is_empty() and not app.waiting, "%s : changer de choix ne lance rien" % taille)

	await confirmations()

	# « Oui » (depuis Continuer, sur le Bureau) : le match est joué hors écran, on arrive au résultat.
	await taille_ecran(Vector2i(1920, 1080))
	app.primary_action(); await settle(6)
	await oui_sans_image_du_match("depuis Continuer")
	await resultat("depuis Continuer")
	for taille: Vector2i in TAILLES:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await settle(40)
		await capture("resultat")
	await feuille_a_22()
	finir()

## La confirmation : ouverte par chaque chemin qui lancerait le match, refermée sans rien changer.
func confirmations() -> void:
	for taille: Vector2i in TAILLES:
		await avant_match(taille)
		(noeud("MatchKickoff") as Button).pressed.emit(); await settle(12)
		confirmation_tient("grand bouton %s" % taille)
		check(root.gui_get_focus_owner() == noeud("ConfirmationStaffNon"), "%s : le focus attend sur « Non »" % taille)
		await capture("confirmation")
		for code: Key in [KEY_TAB, KEY_RIGHT, KEY_DOWN, KEY_LEFT, KEY_UP, KEY_TAB]:
			await touche(code)
			var cible := root.gui_get_focus_owner()
			check(cible != null and cible.name in [&"ConfirmationStaffNon", &"ConfirmationStaffOui"], "%s : le focus reste dans la fenêtre (%s)" % [taille, "aucun" if cible == null else str(cible.name)])
		(noeud("ConfirmationStaffNon") as Button).pressed.emit(); await settle(8)
		check(noeud("ConfirmationStaff") == null and app.route == "Match" and noeud("MatchKickoff") != null, "%s : « Non » rend l'avant-match" % taille)
	# Échap ferme la fenêtre et rien d'autre.
	(noeud("MatchKickoff") as Button).pressed.emit(); await settle(8)
	await touche(KEY_ESCAPE)
	check(noeud("ConfirmationStaff") == null and app.route == "Match" and app._live().is_empty(), "Échap : comme « Non »")
	# Page « Détail » : le visage de Gabi demande la même confirmation.
	(noeud("MatchOpenDelegation") as Button).pressed.emit(); await settle(16)
	(noeud("MatchDelegationConfirm") as Button).pressed.emit(); await settle(8)
	confirmation_tient("page de délégation")
	(noeud("ConfirmationStaffNon") as Button).pressed.emit(); await settle(8)
	check(noeud("MatchDelegationPage") != null, "« Non » rend la page de délégation")
	(noeud("MatchDelegationCancel") as Button).pressed.emit(); await settle(12)
	# Continuer, les boutons qui le répètent et « Jour suivant » : sur place, sans changer d'écran.
	for route: String in ["Bureau", "Préparation"]:
		app._navigate(route); await settle(16); await wait_engine()
		check(app.primary_text().begins_with("SIMULER"), "%s : Continuer annonce « Simuler » (%s)" % [route, app.primary_text()])
		app.primary_action(); await settle(8)
		confirmation_tient("Continuer sur " + route)
		(noeud("ConfirmationStaffNon") as Button).pressed.emit(); await settle(8)
		check(noeud("ConfirmationStaff") == null and app.route == route, "%s : « Non » laisse où on était" % route)
		app.next_day_action(); await settle(8)
		confirmation_tient("Jour suivant sur " + route)
		# Espace répété : la fenêtre se referme, aucun match n'est lancé.
		await touche(KEY_SPACE)
		check(app._live().is_empty() and not app.waiting, "%s : Espace ne simule pas" % route)
		var reste := noeud("ConfirmationStaffNon") as Button
		if reste != null: reste.pressed.emit(); await settle(8)
	# « Je dirige » : Continuer garde son chemin habituel, sans fenêtre.
	app._navigate("Préparation"); await settle(16)
	(noeud("QuiMeneMoi") as Button).pressed.emit(); await settle(8)
	app._navigate("Bureau"); await settle(16)
	check(app.primary_text().begins_with("PRÉPARATION"), "Je dirige : Continuer inchangé (%s)" % app.primary_text())
	app.primary_action(); await settle(16)
	check(noeud("ConfirmationStaff") == null and app.route == "Préparation", "Je dirige : Continuer mène à la préparation")
	(noeud("QuiMeneStaff") as Button).pressed.emit(); await settle(8)
	check(app._live().is_empty(), "Rien n'a été lancé pendant les refus")

func touche(code: Key) -> void:
	for appuyee in [true, false]:
		var evenement := InputEventKey.new()
		evenement.keycode = code
		evenement.physical_keycode = code
		evenement.pressed = appuyee
		root.push_input(evenement)
		await process_frame
	await settle(8)

func confirmation_tient(ou: String) -> void:
	var panneau := noeud("ConfirmationStaffPanneau")
	check(panneau != null and panneau.is_visible_in_tree() and app._live().is_empty() and not app.waiting, "Confirmation (%s) : ouverte, rien n'est lancé" % ou)
	if panneau == null: return
	var cadre := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	check(cadre.encloses(panneau.get_global_rect()), "Confirmation (%s) : entière à l'écran" % ou)
	for nom in ["ConfirmationStaffTitre", "ConfirmationStaffHome", "ConfirmationStaffGabi", "ConfirmationStaffAway", "ConfirmationStaffDate", "ConfirmationStaffNon", "ConfirmationStaffOui"]:
		check(noeud(nom) != null and panneau.get_global_rect().grow(1.0).encloses(noeud(nom).get_global_rect()), "Confirmation (%s) : %s dans la fenêtre" % [ou, nom])

## « Oui », puis chaque image jusqu'à la fin des commandes : ni causerie ni direct avant le résultat.
func oui_sans_image_du_match(ou: String) -> void:
	(noeud("ConfirmationStaffOui") as Button).pressed.emit()
	var vus: Array[String] = []
	var images := 0
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until:
		await process_frame
		images += 1
		var directeur: Node = app.contextual_director
		var fini: bool = app.model.get("live") is Dictionary and bool(app.model.live.get("finished", false))
		if directeur.active() and not (directeur.kind == "live" and fini) and not str(directeur.kind) in vus: vus.append(str(directeur.kind))
		if not fini and is_instance_valid(app.match_screen) and app.match_screen.is_visible_in_tree() and not app._live().is_empty() and noeud("MatchPoster") == null and not "direct" in vus: vus.append("direct")
	check(images > 0 and vus.is_empty(), "%s : aucune scène du match avant le résultat (%s)" % [ou, vus])
	await wait_engine()

## Après « Oui » : match terminé, bilan à l'écran, plus de fenêtre ni de page.
func resultat(ou: String) -> void:
	check(app.model.get("live") is Dictionary and not app.model.live.is_empty() and app.model.live.get("finished", false), "Résultat %s : match joué par le staff (%s)" % [ou, str(app.last_command)])
	var until := Time.get_ticks_msec() + 20000
	while noeud("ApresMatch") == null and Time.get_ticks_msec() < until: await process_frame
	var bilan := noeud("ApresMatch")
	check(bilan != null and bilan.is_visible_in_tree(), "Résultat %s : l'écran du résultat s'ouvre seul" % ou)
	check(noeud("ConfirmationStaff") == null and str(app.management_ui.get("avant_page", "")).is_empty(), "Résultat %s : plus de fenêtre ni de page" % ou)

## Feuille à 22 (pilier manquant) : « Simuler » ouvre la page de délégation, où l'on choisit, au lieu de lancer.
## Un autre match : le choix fait pour le précédent ne le suit pas.
func feuille_a_22() -> void:
	app.queued_action = {}
	app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_QUI_MENE_SAUVEGARDE"))})
	await wait_engine()
	check(app.model.get("selection", {}).get("reducedBench") != null and app._live().is_empty(), "Partie à 22 importée")
	check(Choix.qui(app) == "moi", "Autre rencontre : je dirige par défaut")
	await taille_ecran(Vector2i(1920, 1080))
	app._navigate("Match"); await settle(16); await wait_engine()
	(noeud("QuiMeneStaff") as Button).pressed.emit(); await settle(12)
	(noeud("MatchKickoff") as Button).pressed.emit(); await settle(16)
	check(noeud("MatchDelegationPage") != null and app._live().is_empty(), "Feuille à 22 : « Simuler » ouvre le choix, rien n'est lancé")
	(noeud("MatchDelegationConfirm") as Button).pressed.emit(); await settle(8)
	confirmation_tient("feuille à 22")
	await oui_sans_image_du_match("à 22")
	await resultat("à 22")

func finir() -> void:
	print("QUI_MENE ", JSON.stringify({"checks": checks, "failures": failures}))
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
