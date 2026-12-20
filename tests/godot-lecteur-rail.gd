extends SceneTree
const Lecteur = preload("res://ui/lecteur_musique.gd")
var app: Control
var sortie := OS.get_environment("CD_LECTEUR_OUTPUT")
func _initialize() -> void: call_deferred("executer")
func attendre() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	for i in 12: await process_frame
func noeud(nom: String) -> Control:
	return app.find_child(nom, true, false) as Control
func taille(valeur: Vector2i) -> void:
	root.size = valeur
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(valeur)
	await create_timer(.3).timeout
	app._render(false)
	await attendre()
	await create_timer(.4).timeout
func executer() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre()
	app.soundscape.music().next()
	var echecs := 0
	for route in ["Bureau", "Effectif"]:
		app._navigate(route); await attendre()
		for valeur: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
			await taille(valeur)
			for n in ["GabiGuidage", "GabiVoile", "CoachGuide"]:
				var g := app.get_node_or_null(n) as CanvasItem
				if g == null: g = noeud(n)
				if g != null: g.visible = false
			await process_frame
			var bloc := noeud("LecteurMusique")
			var dock := noeud("ImmersiveSidebarDock")
			var sections := noeud("ImmersiveSidebarSections")
			var ok := bloc != null and dock != null
			if ok:
				var r := bloc.get_global_rect()
				ok = r.end.y <= dock.get_global_rect().position.y + 1.0
				if sections != null: ok = ok and r.position.y >= sections.get_global_rect().end.y - 1.0
				var titre := noeud("LecteurTitre") as Label
				ok = ok and titre.get_theme_font_size("font_size") >= 11
				var volume := noeud("LecteurVolume") as HSlider
				ok = ok and volume.get_global_rect().size.y >= 24.0
			print("LECTEUR ", route, " ", valeur, " ", "OK" if ok else "ECHEC", " ", bloc.get_global_rect() if bloc != null else "absent")
			if not ok: echecs += 1
			if DisplayServer.get_name() != "headless" and not sortie.is_empty():
				root.get_texture().get_image().save_png(sortie.path_join("lecteur-%s-%d.png" % [route, valeur.y]))
	# Commandes : suivant change de piste, pause bascule, volume écrit la préférence.
	var deck = app.soundscape.music()
	var avant: String = deck.current().id
	(noeud("LecteurSuivant") as Button).pressed.emit()
	var apres: String = deck.current().id
	(noeud("LecteurLecture") as Button).pressed.emit()
	var pause: bool = deck.is_paused()
	(noeud("LecteurLecture") as Button).pressed.emit()
	(noeud("LecteurVolume") as HSlider).value = 55
	print("COMMANDES suivant=", avant != apres, " pause=", pause, " volume=", app.soundscape.preferences.get_value("music_volume"))
	if avant == apres or not pause or app.soundscape.preferences.get_value("music_volume") != 55: echecs += 1
	print("LECTEUR_ECHECS ", echecs)
	app.closing = true
	app.bridge.stop()
	quit(0)
