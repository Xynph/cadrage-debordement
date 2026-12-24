extends SceneTree
## « Mes carrières » (écran « Reprendre », 07/12/2026) dans la vraie application : deux carrières Monde, bascule,
## suppression confirmée en place ; tout l'écran tient sans défilement en 1280 × 720, 1920 × 1080 et 2560 × 1440.
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")
func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)
func settle() -> void:
	for frame in 8: await process_frame
func wait_engine() -> void:
	var deadline := Time.get_ticks_msec() + 120000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle()
func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	await wait_engine()
	check(not app.waiting and app.bridge.last_response_ok, "Commande moteur : " + id + " " + str(app.last_error))
func view() -> Control:
	var vue := app.get_node_or_null("CareerSlots") as Control
	return vue if vue != null and not vue.is_queued_for_deletion() else null
## Chaque commande et chaque texte visibles de l'écran tiennent dans la fenêtre (aucun défilement, rien de coupé).
## CD_SLOTS_CAPTURES=<dossier> (affichage réel) : une capture par taille, reprendre-<largeur>.png.
func layout_fits(size: Vector2i, nom := "reprendre") -> bool:
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(size)
	root.size = size
	app.size = Vector2(size)
	for frame in 8: await process_frame
	var vue := view()
	if vue == null: return false
	var captures := OS.get_environment("CD_SLOTS_CAPTURES")
	if not captures.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(captures.path_join("%s-%d.png" % [nom, size.x]))
	var cadre := Rect2(Vector2.ZERO, Vector2(size)).grow(1.0)
	var ok := true
	for node in vue.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.get_parent() is ScrollContainer: continue
		if (control is Button or control is Label) and not cadre.encloses(control.get_global_rect()):
			printerr("Hors écran %s : %s %s" % [size, control.name, control.get_global_rect()])
			ok = false
	var titre := vue.find_child("CareerSlotsCurrentName", true, false) as Label
	if titre != null and titre.get_minimum_size().x > titre.size.x + 1.0: ok = false
	return ok
func press(name: String) -> bool:
	var button := app.find_child(name, true, false) as Button
	if button == null or button.disabled or not button.is_visible_in_tree(): return false
	button.pressed.emit()
	return true
## Rendez-vous d'arrivée de la direction réglé comme le joueur (il bloque déjà tout le bureau) : sous l'écran Reprendre,
## c'est alors l'écran seul qui doit tenir le jeu immobile.
func regler_rendez_vous() -> void:
	for pas in 6:
		var scene: Variant = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
		if not scene is Dictionary: break
		if not scene.get("completed", false) and scene.get("ackAllowed", false):
			app._command("club_meeting_ack", {"meetingId": scene.get("id")})
			await wait_engine()
			scene = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
		if scene is Dictionary and scene.get("completed", false):
			app._command("club_meeting_continue", {"meetingId": scene.get("id")})
			await wait_engine()
		else: break
## Touche envoyée comme au clavier (Ctrl, Alt possibles).
func touche(code: Key, ctrl := false, alt := false, maj := false) -> void:
	for appuye in [true, false]:
		var evenement := InputEventKey.new()
		evenement.keycode = code
		evenement.physical_keycode = code
		evenement.ctrl_pressed = ctrl
		evenement.alt_pressed = alt
		evenement.shift_pressed = maj
		evenement.pressed = appuye
		root.push_input(evenement)
		await process_frame
	await settle()
## Sous l'écran Reprendre, le jeu ne réagit pas (même règle que sous une fenêtre) : Continuer, jour suivant, menu, retour,
## recherche.
func jeu_dessous_immobile() -> void:
	var route: String = app.route
	var commande: String = str(app.last_command)
	check(press("CareerSlotsRemove_" + str(app.bridge.career_slots.get("saved", [{}])[0].get("id", ""))), "Corbeille avant Annuler")
	await settle()
	check(press("CareerSlotsConfirmAnnuler"), "Suppression : Annuler")
	await settle()
	app.get_viewport().gui_release_focus()
	await touche(KEY_K, true)
	var focus := app.get_viewport().gui_get_focus_owner()
	check(not (focus is LineEdit) and (focus == null or view().is_ancestor_of(focus)), "Ctrl+K : pas de focus dans la recherche dessous")
	app.get_viewport().gui_release_focus()
	await touche(KEY_6)
	check(app.route == route, "Touche 6 : la page dessous ne change pas")
	route = app.route
	await touche(KEY_LEFT, false, true)
	check(app.route == route, "Alt+← : la page dessous ne change pas")
	app.get_viewport().gui_release_focus()
	await touche(KEY_SPACE)
	check(not app.waiting and str(app.last_command) == commande and view() != null, "Espace sans focus : Continuer ne part pas sous l'écran Reprendre")
	await wait_engine()
	commande = str(app.last_command)
	await touche(KEY_J, true)
	check(not app.waiting and str(app.last_command) == commande, "Ctrl+J : aucun jour ne passe sous l'écran Reprendre")
	await wait_engine()
	check(view() != null and app.bridge.career_slots.get("saved", []).size() == 1, "Écran Reprendre toujours ouvert, rien supprimé")
## Nom de club très long dans les lignes : jamais de « … » ni de coupe, le nom entier tient (plus petit ou sur plusieurs
## lignes) ; la colonne de droite garde sa largeur, date et corbeille restent dans l'écran, à chaque taille.
func nom_long_entier() -> void:
	var rangee: Dictionary = app.bridge.career_slots.get("saved", [])[0]
	var ancien: Variant = rangee.get("apercu")
	var long := "Association sportive olympique des rugbymen de la vallée de la Garonne et des coteaux"
	rangee["apercu"] = {"club": {"name": long}}
	for taille in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		view()._render()
		check(await layout_fits(taille, "reprendre-long"), "Nom très long : tout dans l'écran en %dx%d" % [taille.x, taille.y])
		var colonne := view().find_child("CareerSlotsOthers", true, false) as Control
		check(colonne != null and colonne.size.x <= load("res://ui/immersive08/components.gd").px(820) + 1.0, "Nom très long : colonne de droite à sa largeur en %dx%d" % [taille.x, taille.y])
		var corbeille := view().find_child("CareerSlotsRemove_" + str(rangee.get("id", "")), true, false) as Control
		check(corbeille != null and Rect2(Vector2.ZERO, Vector2(taille)).encloses(corbeille.get_global_rect()) and colonne.get_global_rect().grow(1.0).encloses(corbeille.get_global_rect()), "Nom très long : corbeille dans l'écran en %dx%d" % [taille.x, taille.y])
		var ok := false
		for noeud in view().find_children("CareerSlotsName", "Label", true, false):
			var nom := noeud as Label
			var ligne := nom.get_parent() as Control
			ok = nom.text == long.to_upper() and nom.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and not nom.clip_text and nom.get_visible_line_count() >= nom.get_line_count() and nom.size.x <= ligne.size.x + 1.0
		check(ok, "Nom très long : entier, sans « … » ni coupe en %dx%d" % [taille.x, taille.y])
	if ancien == null: rangee.erase("apercu")
	else: rangee["apercu"] = ancien
	view()._render()
	await settle()
## Le focus reste dans l'écran : Tab, Maj+Tab, flèches, Ctrl+Tab n'atteignent jamais la page cachée (Espace y agirait).
func focus_enferme() -> void:
	var route: String = app.route
	var dehors := 0
	# Chaque touche répétée plus de fois qu'il n'y a de commandes dans l'écran : sans piège, le focus en sortirait.
	for etape in [[KEY_TAB, false, false], [KEY_TAB, false, true], [KEY_DOWN, false, false], [KEY_RIGHT, false, false], [KEY_UP, false, false], [KEY_LEFT, false, false], [KEY_TAB, true, false], [KEY_TAB, true, true]]:
		for fois in 14:
			await touche(etape[0], etape[1], false, etape[2])
			var focus := app.get_viewport().gui_get_focus_owner()
			if focus != null and (view() == null or not view().is_ancestor_of(focus)):
				dehors += 1
				printerr("Focus hors de l'écran : %s" % focus.get_path())
	check(dehors == 0, "Tab, Maj+Tab, flèches, Ctrl+Tab : le focus reste dans l'écran Reprendre")
	check(app.route == route, "Tab et Ctrl+Tab : la page dessous ne change pas")
## « Sauvegarder sous » : nom proposé, deux sauvegardes nommées d'une même carrière, remplacement et suppression confirmés,
## réouverture qui laisse la sauvegarde en place.
func nommees() -> Array:
	return (app.bridge.career_slots.get("saved", []) as Array).map(func(e: Dictionary) -> String: return str(e.get("nom", "")))
func ecrire_nom(nom: String) -> bool:
	var champ := app.find_child("CareerSlotsNom", true, false) as LineEdit
	if champ == null or not champ.editable: return false
	champ.text = nom
	champ.text_changed.emit(nom)
	return true
func bloc() -> Control:
	return app.find_child("CareerSlotsConfirm", true, false) as Control
func sauvegarder_sous(club: String) -> void:
	if view() == null:
		app.open_career_slots()
		await wait_engine()
	check(press("CareerSlotsSaveAs"), "Bouton Sauvegarder sous actif")
	await settle()
	var champ := app.find_child("CareerSlotsNom", true, false) as LineEdit
	check(champ != null and champ.text.begins_with(club.substr(0, 8)) and champ.has_focus(), "Nom proposé (club et date du jeu), champ prêt à écrire")
	for taille in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		check(await layout_fits(taille, "sous-vide"), "Sauvegarder sous : tout dans l'écran en %dx%d" % [taille.x, taille.y])
	check(ecrire_nom("   "), "Nom effacé")
	check(press("CareerSlotsSaveAsOk"), "Bouton Enregistrer actif")
	await settle()
	check(not app.waiting and nommees().is_empty() and view().find_child("CareerSlotsNom", true, false) != null, "Nom vide : rien n'est enregistré")
	# Entrée dans le champ enregistre (et ne referme pas l'écran) ; le curseur se déplace dans le nom.
	ecrire_nom("Avant la finale")
	(app.find_child("CareerSlotsNom", true, false) as LineEdit).grab_focus()
	(app.find_child("CareerSlotsNom", true, false) as LineEdit).caret_column = 5
	await touche(KEY_LEFT)
	champ = app.find_child("CareerSlotsNom", true, false) as LineEdit
	check(champ.has_focus() and champ.caret_column == 4, "Flèche gauche : le curseur bouge dans le nom")
	await touche(KEY_ENTER)
	await wait_engine()
	check(view() != null and nommees() == ["Avant la finale"], "Entrée : sauvegarde nommée enregistrée " + str(nommees()))
	check(club_name() == club and app._has_career(), "La carrière reste ouverte")
	var entree: Dictionary = app.bridge.career_slots.get("saved", [{}])[0]
	check(not view().jour_jeu(entree).is_empty() and view().describe(entree).contains("Enregistrée le"), "Date du jeu et date réelle : " + view().describe(entree))
	# Même nom : confirmation, rien avant.
	check(press("CareerSlotsSaveAs"), "Sauvegarder sous, seconde fois")
	await settle()
	ecrire_nom("AVANT la finale")
	var avant := str(entree.get("savedAt", ""))
	check(press("CareerSlotsSaveAsOk"), "Enregistrer sous un nom déjà pris")
	await settle()
	check(bloc() != null and not app.waiting and str(app.bridge.career_slots.saved[0].savedAt) == avant, "Nom déjà pris : confirmation demandée, rien de remplacé")
	for taille in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		check(await layout_fits(taille, "sous-remplacer-apres"), "Sauvegarder sous avec une sauvegarde : tout dans l'écran en %dx%d" % [taille.x, taille.y])
	if bloc() == null:
		press("CareerSlotsSaveAsOk")
		await settle()
	check(await capture_seule("sous-remplacer"), "Confirmation dans l'écran")
	await touche(KEY_ESCAPE)
	check(bloc() == null and app.find_child("CareerSlotsNom", true, false) != null, "Échap : la confirmation se ferme, la page reste")
	check(press("CareerSlotsSaveAsOk"), "Enregistrer de nouveau")
	await settle()
	check(press("CareerSlotsConfirmOk"), "Remplacer confirmé")
	await wait_engine()
	check(nommees() == ["AVANT la finale"] and str(app.bridge.career_slots.saved[0].savedAt) > avant, "Une seule sauvegarde, remplacée")
	# Menu de la carrière : « Sauvegarder sous » ouvre directement la page ; nom au plus long.
	view().queue_free()
	await settle()
	app.pause_menu()
	await settle()
	check(press("PauseSaveAs"), "Menu de la carrière : Sauvegarder sous")
	await wait_engine()
	var long := "Dernière journée avant la phase finale, effectif au complet !"
	check(ecrire_nom(long.substr(0, 60)) and press("CareerSlotsSaveAsOk"), "Page ouverte depuis le menu, nom de 60 caractères")
	await wait_engine()
	check(nommees().size() == 2, "Deux sauvegardes nommées de la même carrière " + str(nommees()))
	for taille in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		check(await layout_fits(taille, "nommees"), "Sauvegardes nommées : tout dans l'écran en %dx%d" % [taille.x, taille.y])
	# Rouvrir : la sauvegarde reste dans la liste.
	var id := str(app.bridge.career_slots.saved[0].id)
	check(press("CareerSlotsOpen_" + id), "Ouvrir une sauvegarde nommée")
	await wait_engine()
	check(club_name() == club and nommees().filter(func(n: String) -> bool: return not n.is_empty()).size() == 2, "Sauvegarde rouverte, toujours dans la liste " + str(nommees()))
	await regler_rendez_vous()
	app._navigate("Accueil")
	await settle()
	check(press("EntryCareerSlots"), "Accueil : Mes carrières")
	await wait_engine()
	check(app.find_child("CareerSlotsOpen_" + id, true, false) != null, "Accueil : sauvegarde nommée listée")
	# Deux secondes sans rien toucher : la page ne redemande pas la liste en boucle.
	var reponses := [0]
	var compter := func(_slots: Dictionary) -> void: reponses[0] += 1
	app.bridge.career_slots_changed.connect(compter)
	var fin := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < fin: await process_frame
	app.bridge.career_slots_changed.disconnect(compter)
	check(reponses[0] == 0 and not app.waiting, "Accueil : liste demandée une seule fois, carrière ouverte (%d réponses de trop)" % reponses[0])
	check(await capture_seule("accueil-nommees"), "Accueil : page affichée")
	check(press("CareerSlotsRemove_" + id), "Supprimer une sauvegarde nommée")
	await settle()
	check(bloc() != null and nommees().size() >= 2, "Suppression : confirmation demandée")
	check(press("CareerSlotsConfirmOk"), "Suppression confirmée")
	await wait_engine()
	check(app.find_child("CareerSlotsOpen_" + id, true, false) == null and club_name() == club, "Sauvegarde supprimée, carrière en cours intacte : %s · commande %s ok %s attente %s erreur « %s » · affichée %s · club %s" % [nommees(), app.last_command, app.bridge.last_response_ok, app.waiting, app.last_error, app.find_child("CareerSlotsOpen_" + id, true, false), club_name()])
## Capture de l'écran tel quel en 1920 × 1080 (affichage réel seulement).
func capture_seule(nom: String) -> bool:
	var captures := OS.get_environment("CD_SLOTS_CAPTURES")
	if captures.is_empty() or DisplayServer.get_name() == "headless": return true
	for frame in 8: await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(captures.path_join(nom + "-%d.png" % root.size.x)) == OK
func club_name() -> String:
	return str(app.model.get("club", {}).get("name", ""))
func finish() -> void:
	var output := OS.get_environment("CD_SLOTS_OUTPUT")
	var file := FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks, "failures":failures}))
	file.close()
	print("career-slots godot : %d contrôles, %d échecs" % [checks, failures.size()])
	await app._close(0 if failures.is_empty() else 1)

func run() -> void:
	root.size = Vector2i(2560, 1440)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await command("new_career", {"mode":"world-champ", "club":0})
	var first := club_name()
	check(not first.is_empty(), "Première carrière créée")
	# Accueil : « Mes carrières » à côté de « Nouvelle carrière ».
	app._navigate("Accueil")
	await settle()
	check(app.find_child("EntryCareerSlots", true, false) != null, "Accueil : bouton Mes carrières")
	# Menu de la carrière : « Mes carrières ».
	app.pause_menu()
	await settle()
	var menu := app.get_node_or_null("ImmersivePauseMenu") as AcceptDialog
	var listed := false
	if menu != null:
		for button in menu.find_children("*", "Button", true, false): listed = listed or (button as Button).text == "Mes carrières"
		menu.queue_free()
	check(listed, "Menu de la carrière : Mes carrières")
	app.open_career_slots()
	await wait_engine()
	var dialog := view()
	check(dialog != null and dialog.is_visible_in_tree(), "Mes carrières s’ouvre")
	if dialog == null:
		await finish()
		return
	check(dialog.get_global_rect().size.is_equal_approx(Vector2(root.size)), "Écran Reprendre en plein écran")
	check(app.bridge.career_slots.get("active", {}).get("club", "") == first, "Carrière en cours listée")
	var nom_affiche := dialog.find_child("CareerSlotsCurrentName", true, false) as Label
	check(nom_affiche != null and nom_affiche.text == first.to_upper(), "Carrière en cours en grand")
	check(dialog.find_child("CareerSlotsResume", true, false) != null and dialog.find_child("CareerSlotsFigures", true, false) != null, "Reprendre et les quatre repères")
	check(dialog.find_children("CareerSlotsPlaceholder*", "", true, false).size() == 2, "Une seule carrière : deux silhouettes à droite")
	check(await layout_fits(Vector2i(1920, 1080), "reprendre-une"), "Une seule carrière : écran sans défilement en 1920x1080")
	# Reprendre referme l'écran sur la carrière en cours, sans commande.
	check(press("CareerSlotsResume"), "Bouton Reprendre actif")
	await settle()
	check(view() == null and club_name() == first, "Reprendre : retour à la carrière en cours")
	app.open_career_slots()
	await wait_engine()
	# Nouvelle carrière : la première est rangée, pas remplacée.
	check(press("CareerSlotsNew"), "Bouton Nouvelle carrière actif")
	await wait_engine()
	check(view() == null or view().is_queued_for_deletion(), "Dialogue fermé après la nouvelle carrière")
	check(not app._has_career() and app.route == "Création", "Choix du club ouvert, aucune carrière en cours")
	check(app.bridge.career_slots.get("saved", []).size() == 1, "Première carrière rangée")
	await command("new_career", {"mode":"world-champ", "club":1})
	var second := club_name()
	check(not second.is_empty() and second != first, "Seconde carrière créée")
	await regler_rendez_vous()
	app.open_career_slots()
	await wait_engine()
	var saved: Array = app.bridge.career_slots.get("saved", [])
	check(saved.size() == 1 and str(saved[0].get("club", "")) == first, "Première carrière proposée à l’ouverture")
	if saved.is_empty():
		await finish()
		return
	var first_id := str(saved[0].id)
	check(saved[0].get("apercu") is Dictionary and saved[0].apercu.get("club", {}).get("name", "") == first, "Carrière rangée avec son aperçu (blason, division)")
	for taille in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		check(await layout_fits(taille), "Écran Reprendre sans défilement ni texte coupé en %dx%d" % [taille.x, taille.y])
	await nom_long_entier()
	await focus_enferme()
	await jeu_dessous_immobile()
	# Échap referme l'écran.
	var echap := InputEventAction.new()
	echap.action = "ui_cancel"
	echap.pressed = true
	Input.parse_input_event(echap)
	await settle()
	check(view() == null, "Échap : retour")
	var navigation: Node = app.navigation_controller
	if is_instance_valid(navigation) and is_instance_valid(navigation._back):
		check(navigation._back.disabled == (navigation._blocked() or navigation._destination(-1) < 0), "Après l'écran : Page précédente recalculée")
	app.open_career_slots()
	await wait_engine()
	check(press("CareerSlotsOpen_" + first_id), "Bouton Ouvrir actif")
	await wait_engine()
	check(club_name() == first, "Première carrière rouverte")
	app.open_career_slots()
	await wait_engine()
	saved = app.bridge.career_slots.get("saved", [])
	check(saved.size() == 1 and str(saved[0].get("club", "")) == second, "Seconde carrière rangée à son tour")
	if saved.is_empty():
		await finish()
		return
	check(press("CareerSlotsRemove_" + str(saved[0].id)), "Bouton Supprimer actif")
	await settle()
	var confirm := view().find_child("CareerSlotsConfirm", true, false) as Control if view() != null else null
	check(confirm != null and confirm.is_visible_in_tree(), "Suppression : confirmation demandée")
	check(app.bridge.career_slots.get("saved", []).size() == 1, "Rien supprimé avant confirmation")
	if confirm != null:
		check(press("CareerSlotsConfirmOk"), "Confirmation : Supprimer")
		await wait_engine()
	check(app.bridge.career_slots.get("saved", []).is_empty(), "Carrière supprimée après confirmation")
	check(club_name() == first, "Carrière en cours intacte")
	await sauvegarder_sous(first)
	await finish()
