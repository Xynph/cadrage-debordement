extends SceneTree
## Étoiles de la liste de suivi hors de l'écran « Suivi » (vrai Godot, carrière Monde, deux matchs joués) : touche Y sur une ligne
## de l'Effectif, étoile des Statistiques, pastille de la fiche d'un autre joueur que le nôtre, même habillage que l'étoile du
## Recrutement. Ligne SUIVI_ETOILES {checks, failures}. Captures : CD_SUIVI_CAPTURES=<dossier>.
const Flow = preload("helpers/contextual_flow.gd")
const Etoile = preload("res://ui/immersive08/etoile_suivi.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_SUIVI_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 90000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func node(name: String) -> Control: return app.find_child(name, true, false) as Control
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	app.coach.close()
	await settle(12)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(sortie)
	check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(6)
	app._render(false)
	await settle(12)
func touche(cible: Control, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	cible.gui_input.emit(ev)
	await wait_worker()
	await settle(10)
func ouvrir_stats() -> void:
	app._clear_dialogs()
	app.management_ui.erase("competition_page")
	if not app.management_ui.get("competition") is Dictionary: app.management_ui.competition = {}
	app.management_ui.competition.tab = "stats"
	app.management_ui.competition.stats_vue = "joueurs"
	app._navigate("Classements")
	await settle(12)
	await wait_worker()
	await settle(12)

## Étoile : même police, même taille, mêmes couleurs que celle du Recrutement (composant de la ligne du marché).
func meme_habillage(etoile: Button, ref: Button, cle: String) -> void:
	check(etoile.get_theme_font_size("font_size") == ref.get_theme_font_size("font_size"), "%s : même taille de caractère que le Recrutement (%d / %d)" % [cle, etoile.get_theme_font_size("font_size"), ref.get_theme_font_size("font_size")])
	check(etoile.get_theme_color("font_color") == ref.get_theme_color("font_color") or etoile.text != ref.text, cle + " : même couleur que le Recrutement")
	check(etoile.get_global_rect().size.y >= 20.0 and etoile.get_global_rect().size.x >= 12.0, "%s : cible assez grande (%s)" % [cle, str(etoile.get_global_rect().size)])

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 60000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app.coach.speech.set_muted(true)
	check(await Flow.command_wait(app, self, check, "new_career", {"mode": "world-champ", "club": 0, "start": "premiers-clubs"}), "Carrière Monde créée")
	await wait_worker()
	await Flow.settle_club_meetings(app, self, check)
	await wait_worker()
	app.coach.close()
	for m in 2: check(await Flow.play_to_result(app, self, check), "Match %d joué" % (m + 1))
	check(await Flow.prepare_match_day(app, self, check), "Jour du match suivant")
	# Référence : étoile du Recrutement.
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(20)
	await wait_worker()
	var ref: Button = null
	for b: Button in app.root_content.find_children("Star_*", "Button", true, false):
		ref = b
		break
	check(ref != null, "Recrutement : étoile de référence")
	# --- Effectif : touche Y sur une ligne ciblée.
	app._navigate("Effectif", false)
	await settle(20)
	var ligne: Button = null
	for b: Button in app.root_content.find_children("*", "Button", true, false):
		if b.has_meta("player_id") and not str(b.name).begins_with("Suivi_") and str(b.name).begins_with("SquadPlayer"):
			ligne = b
			break
	check(ligne != null, "Effectif : ligne de joueur")
	if ligne != null:
		var id := str(ligne.get_meta("player_id"))
		ligne.grab_focus()
		check(not Etoile.suivi(app, id), "Effectif : joueur non suivi au départ")
		var etoile0 := node("Suivi_" + id.replace(":", "_")) as Button
		check(etoile0 != null and etoile0.text == "☆", "Effectif : étoile vide avant Y")
		if etoile0 != null and ref != null: meme_habillage(etoile0, ref, "Effectif")
		await touche(ligne, KEY_Y)
		check(Etoile.suivi(app, id), "Effectif : Y épingle le joueur ciblé (catégorie %s)" % str(Etoile.lignes(app).filter(func(r: Dictionary): return str(r.id) == id).map(func(r: Dictionary): return r.categorie)))
		var etoile1 := node("Suivi_" + id.replace(":", "_")) as Button
		check(etoile1 != null and etoile1.text == "★", "Effectif : étoile pleine après Y")
		await capture("effectif-etoile-1280" if root.size.x == 1280 else "effectif-etoile-1920")
		var ligne2: Button = null
		for b: Button in app.root_content.find_children("*", "Button", true, false):
			if b.has_meta("player_id") and str(b.get_meta("player_id")) == id and str(b.name).begins_with("SquadPlayer"): ligne2 = b
		if ligne2 != null:
			ligne2.grab_focus()
			await touche(ligne2, KEY_Y)
			check(not Etoile.suivi(app, id), "Effectif : Y de nouveau retire le joueur")
	# --- Statistiques : étoile sur une ligne de classement individuel.
	for taille_px: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await taille(taille_px)
		await ouvrir_stats()
		var etoiles: Array = app.root_content.find_children("Suivi_*", "Button", true, false).filter(func(b: Button): return b.is_visible_in_tree())
		check(etoiles.size() >= 3, "Statistiques %d : étoiles sur les lignes (%d)" % [taille_px.x, etoiles.size()])
		if not etoiles.is_empty():
			var e: Button = etoiles[0]
			if ref != null: meme_habillage(e, ref, "Statistiques %d" % taille_px.x)
			var idj := str(e.get_meta("player_id"))
			e.pressed.emit()
			await wait_worker()
			await settle(12)
			check(Etoile.suivi(app, idj), "Statistiques %d : clic sur l'étoile suit le joueur" % taille_px.x)
			await capture("stats-etoile-%d" % taille_px.x)
			var e2 := node("Suivi_" + idj.replace(":", "_")) as Button
			if e2 != null:
				e2.pressed.emit()
				await wait_worker()
				check(not Etoile.suivi(app, idj), "Statistiques %d : second clic retire" % taille_px.x)
	# --- Fiche d'un autre joueur que le nôtre.
	var autre := ""
	for c: Dictionary in app.model.get("market", []):
		autre = str(c.id)
		break
	check(not autre.is_empty(), "Joueur d'un autre club trouvé")
	if not autre.is_empty():
		await taille(Vector2i(1920, 1080))
		app.navigation_controller.open_entity({"kind": "player", "id": autre})
		await settle(20)
		await wait_worker()
		var pastille := node("FicheSuivi") as Button
		check(pastille != null and pastille.text.contains("Suivre"), "Fiche d'un autre joueur : pastille « Suivre » (route %s)" % app.route)
		await capture("fiche-autre-1920")
		if pastille != null:
			pastille.pressed.emit()
			await wait_worker()
			await settle(12)
			check(Etoile.suivi(app, autre), "Fiche d'un autre joueur : un clic le suit")
			var apres := node("FicheSuivi") as Button
			check(apres != null and apres.text.contains("Suivi") and not apres.text.contains("Suivre"), "Fiche : pastille « Suivi » après le clic")
			check(str(Etoile.lignes(app).filter(func(r: Dictionary): return str(r.id) == autre)[0].categorie) == "cibles", "Fiche d'un autre club : catégorie Cibles")
	print("SUIVI_ETOILES ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
