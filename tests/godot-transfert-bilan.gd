extends SceneTree

const T = preload("res://ui/immersive08/transfert_kit.gd")
var app: Control
var erreurs := 0

func _initialize() -> void:
	call_deferred("run")

func verifier(vrai: bool, message: String) -> void:
	if vrai: return
	erreurs += 1
	printerr("BILAN ÉCHEC · ", message)

func noeud(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control

func run() -> void:
	var attendu: Dictionary = JSON.parse_string(OS.get_environment("CD_BILAN_ATTENDU"))
	var taille := OS.get_environment("CD_BILAN_TAILLE")
	var cotes := taille.split("x")
	root.size = Vector2i(int(cotes[0]), int(cotes[1]))
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var limite := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < limite: await process_frame
	app.timer.stop()
	var affaire := T.affaire(app, str(attendu.id))
	if affaire.is_empty():
		verifier(false, "Dossier signé absent après reprise du profil Monde")
		quitter()
		return
	T.ouvrir_affaire(app, affaire, {"kind": "affaires"})
	for i in 6: await process_frame
	var recap := noeud("Transfert_accord_recap")
	var panneau := noeud("Transfert_bilan_panneau")
	var bouton := noeud("Transfert_bilan_ouvrir") as Button
	if recap == null or panneau == null or bouton == null:
		verifier(false, "Accord conclu, entrée ou panneau absent")
		quitter()
		return
	verifier(recap.is_visible_in_tree() and not panneau.is_visible_in_tree(), "Accord visible à l’ouverture")
	bouton.pressed.emit()
	for i in 3: await process_frame
	verifier(panneau.is_visible_in_tree() and not recap.is_visible_in_tree(), "Le clic ouvre le bilan")
	verifier(bouton.text == "Revenir à l’accord", "Le contrôle indique comment revenir")
	var rect_bilan := panneau.get_global_rect()
	var rect_recap := recap.get_global_rect()
	verifier(rect_bilan.position.is_equal_approx(rect_recap.position) and is_equal_approx(rect_bilan.size.x, rect_recap.size.x),
		"Le bilan prend la place du récapitulatif et laisse le fil des échanges visible")
	verifier(rect_bilan.end.y <= bouton.get_global_rect().position.y, "Le bouton reste sous le bilan")
	var frontiere := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	var libelles := ["Transfert_bilan_etat", "Transfert_bilan_Minutes jouées", "Transfert_bilan_Titularisations", "Transfert_bilan_couverture"]
	var valeurs := [str(int(attendu.bilan.minutes)), str(int(attendu.bilan.titularisations))]
	for indice in libelles.size():
		var etiquette := noeud(libelles[indice]) as Label
		verifier(etiquette != null and etiquette.is_visible_in_tree() and frontiere.encloses(etiquette.get_global_rect()), libelles[indice])
		if indice in [1, 2] and etiquette != null: verifier(etiquette.text == valeurs[indice - 1], "Valeur du moteur · " + libelles[indice])
	for commande in ["Transfert_bilan_ouvrir", "Transfert_accord_recrutement", "Transfert_accord_fiche", "Transfert_accord_retour"]:
		var controle := noeud(commande)
		verifier(controle != null and controle.is_visible_in_tree() and frontiere.encloses(controle.get_global_rect()), commande + " visible")
	var sortie := OS.get_environment("CD_BILAN_CAPTURES")
	if not sortie.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		verifier(image.get_size() == Vector2i(int(cotes[0]), int(cotes[1])), "Dimensions de la capture")
		verifier(image.save_png(sortie.path_join("bilan-" + taille + ".png")) == OK, "Capture enregistrée")
	bouton.pressed.emit()
	verifier(recap.is_visible_in_tree() and not panneau.is_visible_in_tree(), "Retour à l’accord en un clic")
	quitter()

func quitter() -> void:
	if erreurs == 0: print("BILAN TRANSFERT OK · ", root.size)
	root.remove_child(app)
	app.free()
	quit(0 if erreurs == 0 else 1)
