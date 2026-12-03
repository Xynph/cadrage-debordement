extends SceneTree
## Capture du vrai écran de création Monde, sur le serveur graphique virtuel du lanceur.
const Entry = preload("res://ui/entry_screens.gd")
const Kit = preload("res://ui/creation_options/kit.gd")
const CLUB := 30
const TAILLES := [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(2560, 1440)]
const ETATS := ["actuel", "rangs", "ville"]
const RANGS := ["Atout_Titulaires", "Atout_Remplacants", "Marge_Titulaires", "Marge_Remplacants"]
const ATTENTE_MS := 120000

var app: Control
var sortie := OS.get_environment("CD_CAPTURE_DOSSIER")
var echeance := 0


func _initialize() -> void:
	call_deferred("_executer")


func _executer() -> void:
	echeance = Time.get_ticks_msec() + ATTENTE_MS
	if sortie.is_empty() or OS.get_environment("CD_GODOT_DATA_DIR").is_empty() or DisplayServer.get_name() not in ["X11", "Windows"]:
		_echec("Lancer la capture via tests/maquette-dossier.cjs, sous Xvfb.")
		return
	OS.unset_environment("CD_MAQUETTE_DOSSIER")
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var maximiser := Callable(app, "_keep_filled_display")
	root.size_changed.disconnect(maximiser)
	root.focus_entered.disconnect(maximiser)
	if not await _attendre(func() -> bool: return not app.model.is_empty() and _moteur_libre()):
		_echec("Catalogue Monde indisponible.")
		return
	app.timer.stop()
	if app.pack_manager.mode("creation") != "world-champ":
		_echec("Le catalogue Monde est requis.")
		return
	var club := Kit.club_by_id(app, CLUB)
	if club.is_empty() or (club.get("history", {}).get("results", []) as Array).is_empty():
		_echec("Le palmarès du club %d manque dans le catalogue Monde." % CLUB)
		return
	app.club_division = str(club.division)
	Entry.begin_creation(app)
	await _mise_en_page()
	var ligne := _noeud("CreationClub%d" % CLUB) as BaseButton
	if ligne == null or ligne.disabled or not ligne.is_visible_in_tree():
		_echec("Le club %d ne peut pas être choisi." % CLUB)
		return
	ligne.pressed.emit()
	if not await _attendre(func() -> bool: return _moteur_libre() and Kit.preview_state(app, CLUB) != "pending") or Kit.preview(app, CLUB).is_empty():
		_echec("Aperçu Monde du club %d indisponible." % CLUB)
		return

	var succes := true
	root.mode = Window.MODE_WINDOWED
	root.position = Vector2i.ZERO
	for taille: Vector2i in TAILLES:
		root.size = taille
		if not await _attendre(func() -> bool: return root.size == taille and root.get_visible_rect().size == Vector2(taille)):
			_echec("Taille %s indisponible (fenêtre %s, toile %s)." % [taille, root.size, root.get_visible_rect().size])
			return
		for etat: String in ETATS:
			if etat == "actuel":
				OS.unset_environment("CD_MAQUETTE_DOSSIER")
			else:
				OS.set_environment("CD_MAQUETTE_DOSSIER", etat)
			app._render(false)
			await _mise_en_page()
			if not _capturer(etat, taille): succes = false
			if not await _verifier_detail(): succes = false

	OS.unset_environment("CD_MAQUETTE_DOSSIER")
	if not app._command("new_career", {"mode": "world-champ", "club": CLUB}):
		_echec("La création de la carrière Monde jetable a été refusée.")
		return
	if not await _attendre(_moteur_libre) or not app.bridge.last_response_ok:
		_echec("La carrière Monde jetable n'a pas été créée.")
		return
	var meta: Dictionary = app.model.get("meta", {})
	if str(meta.get("edition", "")) != "world-champ" or int(app.model.get("club", {}).get("id", -1)) != CLUB:
		_echec("La carrière jetable doit être créée en mode Monde avec le club %d." % CLUB)
		return
	app._close(0 if succes else 1)


func _moteur_libre() -> bool:
	return not app.waiting and app.queued_action.is_empty()


func _attendre(condition: Callable) -> bool:
	while not bool(condition.call()) and Time.get_ticks_msec() < echeance:
		await process_frame
	return bool(condition.call())


func _mise_en_page() -> void:
	for image in 8:
		await process_frame
	await RenderingServer.frame_post_draw


func _noeud(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control if is_instance_valid(app.root_content) else null


func _texture(parent: Control) -> Texture2D:
	if parent == null or not parent.is_visible_in_tree(): return null
	if parent is TextureRect: return (parent as TextureRect).texture
	if parent is Button: return (parent as Button).icon
	for image: TextureRect in parent.find_children("*", "TextureRect", true, false):
		if image.is_visible_in_tree() and image.texture != null: return image.texture
	return null


func _debordements(dossier: Control) -> PackedStringArray:
	var details := PackedStringArray()
	var fenetre := root.get_visible_rect()
	if not dossier.is_visible_in_tree(): details.append("dossier masqué")
	if not fenetre.encloses(dossier.get_global_rect()): details.append("cadre " + str(dossier.get_global_rect()))
	for element: Control in dossier.find_children("*", "Control", true, false):
		if not element.is_visible_in_tree(): continue
		var rectangle := element.get_global_rect()
		if not fenetre.encloses(rectangle): details.append("%s %s" % [dossier.get_path_to(element), rectangle])
		var parent := element.get_parent()
		while parent != dossier:
			if parent is ScrollContainer and not (parent as ScrollContainer).get_global_rect().encloses(rectangle):
				details.append("%s coupé par %s" % [dossier.get_path_to(element), parent.name])
				break
			parent = parent.get_parent()
	for barre: ScrollBar in app.root_content.find_children("*", "ScrollBar", true, false):
		if barre.is_visible_in_tree(): details.append("défilement " + str(barre.get_parent().name))
	return details


func _capturer(etat: String, taille: Vector2i) -> bool:
	var nom := "dossier-%s-%dx%d" % [etat, taille.x, taille.y]
	var dossier := _noeud("CreationDossierFrame")
	var titre := _noeud("CreationClubTitle")
	var details := PackedStringArray()
	if dossier == null:
		details.append("dossier absent")
	else:
		details.append_array(_debordements(dossier))
	if titre == null or not titre.is_visible_in_tree() or int(app.management_ui.get(Entry.CREATION_SELECTION, -1)) != CLUB:
		details.append("club attendu absent")
	for nom_existant: String in ["CreationNext", "CreationClubFacts", "CreationRosterSummary", "CreationCash", "CreationPlayers", "CreationPresidentName", "CreationRivalsShort", "CreationFormatLink", "CreationGabiAdvice"]:
		var existant := _noeud(nom_existant)
		if existant == null or not existant.is_visible_in_tree(): details.append("élément du dossier absent " + nom_existant)
	var comparaison := _noeud("CreationComparison")
	if etat == "actuel":
		if comparaison != null or _noeud("CreationHonours") != null or _noeud("CreationCity") != null:
			details.append("ajout de maquette visible dans l'état actuel")
	else:
		var identites := _noeud("CreationManagePacks") as Button
		if identites == null or identites.text != "Identités": details.append("libellé Identités attendu")
		if comparaison == null or not comparaison.is_visible_in_tree(): details.append("comparaison absente")
		for cle: String in RANGS:
			var rang := _noeud("CreationRank_" + cle) as Label
			if rang == null or not rang.is_visible_in_tree() or not rang.text.contains(" / "):
				details.append("rang absent ou sans dénominateur " + cle)
		var palmares := _noeud("CreationHonours")
		if palmares == null or not palmares.is_visible_in_tree(): details.append("palmarès absent")
		var trophee := _texture(_noeud("CreationHonoursButton")) != null
		if palmares != null:
			for icone: TextureRect in palmares.find_children("CreationTrophy_*", "TextureRect", true, false):
				if _texture(icone) != null: trophee = true
		if not trophee: details.append("trophée absent")
	var ville := _texture(_noeud("CreationCity"))
	var stade := _texture(_noeud("CreationStadium"))
	if stade == null: details.append("photo du stade absente")
	if etat == "ville" and taille == Vector2i(2560, 1440) and ville == null:
		details.append("photo de ville absente à 2560×1440")
	if ville != null and (etat != "ville" or ville == stade): details.append("photo de ville inattendue ou identique au stade")
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != taille:
		details.append("rendu de la taille demandée indisponible")
	else:
		var erreur := image.save_png(sortie.path_join(nom + ".png"))
		if erreur != OK: details.append("écriture du PNG (%s)" % error_string(erreur))
	if not details.is_empty():
		print("MAQUETTE %s DEBORDE %s" % [nom, ", ".join(details)])
		return false
	print("MAQUETTE %s OK" % nom)
	return true


func _verifier_detail() -> bool:
	var ouvrir := _noeud("CreationHonoursButton") as Button
	if ouvrir == null or not ouvrir.is_visible_in_tree(): return true
	ouvrir.pressed.emit()
	await _mise_en_page()
	var detail := app.find_child("CreationHonoursWindow", true, false) as Control
	var fermer := app.find_child("CreationHonoursClose", true, false) as Button
	if detail == null or fermer == null or not detail.is_visible_in_tree() or not fermer.is_visible_in_tree():
		printerr("Le détail du palmarès compact ne s'ouvre pas.")
		return false
	var panneau := fermer.get_parent()
	while panneau != detail and not panneau is PanelContainer:
		panneau = panneau.get_parent()
	var visible := panneau is PanelContainer and root.get_visible_rect().encloses((panneau as PanelContainer).get_global_rect())
	fermer.pressed.emit()
	await _mise_en_page()
	if not visible or is_instance_valid(detail) and detail.is_visible_in_tree():
		printerr("Le détail du palmarès compact déborde ou ne se ferme pas.")
		return false
	return true


func _echec(message: String) -> void:
	printerr(message)
	if is_instance_valid(app):
		app._close(1)
	else:
		quit(1)
