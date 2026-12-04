extends SceneTree
## « Réponse du club » d'un ancien accord rouvert (voir godot-transfert-reponse-notre-offre.cjs) : lit « Notre offre ».

const T = preload("res://ui/immersive08/transfert_kit.gd")
var app: Control
var failures: Array = []
var rapport := {}

func _initialize() -> void:
	call_deferred("run")

func noeud(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control

func run() -> void:
	var attendu: Dictionary = JSON.parse_string(OS.get_environment("CD_NOTRE_OFFRE_ATTENDU"))
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var limite := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < limite: await process_frame
	app.timer.stop()
	var a := T.affaire(app, str(attendu.id))
	if a.is_empty():
		failures.append("Ancien accord absent après reprise du profil Monde")
		quitter()
		return
	T.ouvrir(app, "reponse_club", {"id": str(a.get("id", "")), "player_id": str(a.get("playerId", "")), "seller_id": int(float(str(a.get("clubId", -1))))})
	for i in 6: await process_frame
	var offre := noeud("Transfert_reponse_offre") as Label
	rapport.indemnite = T.argent(attendu.indemnite)
	rapport.salaire = T.argent(attendu.salaire)
	if offre == null or not offre.is_visible_in_tree():
		failures.append("« Notre offre » absente de la Réponse du club")
	else:
		rapport.affiche = offre.text
	var sortie := OS.get_environment("CD_NOTRE_OFFRE_CAPTURES")
	var panneau := noeud("Transfert_reponse_demande")
	if not sortie.is_empty() and DisplayServer.get_name() != "headless" and panneau != null:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var zone := Rect2i(panneau.get_global_rect())
		var nom := OS.get_environment("CD_NOTRE_OFFRE_NOM")
		if nom.is_empty(): nom = "notre-offre"
		rapport.capture = {"image": [image.get_width(), image.get_height()], "zone": [zone.position.x, zone.position.y, zone.size.x, zone.size.y]}
		var e1 := image.get_region(zone).save_png(sortie.path_join(nom + ".png"))
		var e2 := image.save_png(sortie.path_join(nom + "-ecran.png"))
		if e1 != OK or e2 != OK: failures.append("Captures non enregistrées (%d, %d)" % [e1, e2])
	quitter()

func quitter() -> void:
	rapport.failures = failures
	print("NOTRE OFFRE ", JSON.stringify(rapport))
	root.remove_child(app)
	app.free()
	quit(0 if failures.is_empty() else 1)
