extends SceneTree
# Liste des candidats de la Composition (club, et feuille de la sélection qui reprend le même écran) : le bouton (i) de
# chaque nom reste dans la colonne Joueur, sans mordre sur la colonne Postes, à 1280 × 720, 1920 × 1080 et 2560 × 1440
# (défaut vu sur la capture de la feuille de la sélection, 04/12/2026).
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []
var checks := 0
var sortie := OS.get_environment("CD_CANDIDATS_INFO_OUTPUT")

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func named(id: String) -> Control:
	return app.root_content.find_child(id, true, false) as Control

func finish() -> void:
	print("CANDIDATS INFO : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func capture(id: String) -> void:
	if DisplayServer.get_name() == "headless" or sortie.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(sortie.path_join(id + ".png"))

## Chaque (i) des lignes de candidats : entier avant le début de la colonne Postes (titre « POSTES » du tableau).
func controler(taille: Vector2i) -> void:
	root.size = taille
	await settle(4)
	app._navigate("Composition")
	await settle(10)
	# Bulle d'aide de l'écran (première visite) fermée par « Compris » : capture lisible, liste non assombrie.
	for noeud: Node in root.find_children("*", "Button", true, false):
		var b := noeud as Button
		if b.is_visible_in_tree() and b.text.strip_edges() == "Compris": b.pressed.emit()
	await settle(6)
	(named("TacticsVue_doublures") as Button).pressed.emit() # candidats du poste (maquette A, 07/12/2026)
	await settle(6)
	var tri := named("CandidateSort_positions")
	check(tri != null, "%s : titre de la colonne Postes" % str(taille))
	if tri == null: return
	var echelle := absf(tri.get_global_transform_with_canvas().get_scale().x)
	# Le lien de tri commence 4 unités avant la colonne (marge du lien).
	var debut_postes := tri.get_global_rect().position.x + 4.0 * echelle
	var lignes := 0
	var mordent: Array[String] = []
	for noeud: Node in named("TacticsCandidates").find_children("TacticsCandidateName_*", "Control", true, false):
		var nom := noeud as Control
		if not nom.is_visible_in_tree(): continue
		var info := nom.find_child("CarteJoueurInfo_*", false, false) as Control
		check(info != null, "%s : (i) après le nom %s" % [str(taille), nom.name])
		if info == null: continue
		lignes += 1
		var r := info.get_global_rect()
		if r.end.x > debut_postes + 0.5: mordent.append("%s (fin %.0f > %.0f)" % [str(nom.text), r.end.x, debut_postes])
		check(r.position.x >= nom.get_global_rect().end.x - 0.5, "%s : (i) après le nom, jamais sur ses lettres (%s)" % [str(taille), nom.text])
	check(lignes >= 10, "%s : lignes de candidats lues (%d)" % [str(taille), lignes])
	check(mordent.is_empty(), "%s : aucun (i) sur la colonne Postes : %s" % [str(taille), ", ".join(mordent.slice(0, 5))])
	# Noms lisibles en entier (initiale + nom complet, jamais coupés) ; statut court, entier, avant le lien d'action.
	var coupes: Array[String] = []
	var statuts: Array[String] = []
	for noeud: Node in named("TacticsCandidates").find_children("TacticsCandidate_*", "Button", true, false):
		var ligne := noeud as Button
		if not ligne.is_visible_in_tree() or not ligne.has_meta("player_id"): continue
		var nom := ligne.find_child("TacticsCandidateName_*", false, false) as Button
		if nom != null:
			var largeur_nom := nom.get_theme_font("font").get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nom.get_theme_font_size("font_size")).x
			if largeur_nom > nom.size.x + 0.5: coupes.append("%s (%.0f > %.0f)" % [nom.text, largeur_nom, nom.size.x])
			if nom.text.contains("…") or not nom.text.contains(". ") and nom.text.contains(" "): coupes.append("forme « %s »" % nom.text)
		var statut := ligne.find_child("TacticsCandidateStatus", false, false) as Label
		if statut == null: continue
		var fin_texte := statut.global_position.x + statut.get_theme_font("font").get_string_size(statut.text, HORIZONTAL_ALIGNMENT_LEFT, -1, statut.get_theme_font_size("font_size")).x * absf(statut.get_global_transform_with_canvas().get_scale().x)
		if fin_texte > statut.get_global_rect().end.x + 0.5: statuts.append("%s coupé" % statut.text)
		if statut.text.contains("échanger") or statut.text.contains("(actuel)"): statuts.append("%s : forme longue" % statut.text)
		for lien: Node in ligne.find_children("*", "Button", false, false):
			var action := lien as Button
			if action == nom or not action.is_visible_in_tree() or action.text.strip_edges().is_empty(): continue
			var debut_action := action.get_global_rect().end.x - action.get_theme_font("font").get_string_size(action.text, HORIZONTAL_ALIGNMENT_LEFT, -1, action.get_theme_font_size("font_size")).x * absf(action.get_global_transform_with_canvas().get_scale().x)
			if fin_texte > debut_action - 4.0: statuts.append("%s sous « %s »" % [statut.text, action.text])
	check(coupes.is_empty(), "%s : noms des candidats entiers, initiale + nom : %s" % [str(taille), ", ".join(coupes.slice(0, 5))])
	check(statuts.is_empty(), "%s : statut court et entier, jamais sous le lien d'action : %s" % [str(taille), ", ".join(statuts.slice(0, 5))])
	await capture("candidats-%dx%d" % [taille.x, taille.y])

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
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await controler(taille)
	finish()
