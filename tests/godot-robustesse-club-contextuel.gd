extends SceneTree

const Pages = preload("res://ui/immersive08/club_pages.gd")
const Parcours = preload("helpers/contextual_flow.gd")

var app: Control
var echecs: Array[String] = []

func _initialize() -> void:
	executer.call_deferred()

func verifier(ok: bool, message: String) -> bool:
	if not ok:
		echecs.append(message)
		printerr("FAIL : ", message)
	return ok

func poser() -> void:
	for i in 8: await process_frame

func attendre_reponse() -> bool:
	var limite := Time.get_ticks_msec() + 30000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	app.timer.stop()
	return verifier(not app.waiting, "Une réponse moteur est arrivée")

func commande(nom: String, payload: Dictionary) -> bool:
	if not verifier(app._command(nom, payload), "Commande envoyée : " + nom): return false
	if not await attendre_reponse(): return false
	await poser()
	return verifier(app.bridge.last_response_ok, nom + " : " + app.last_error)

func verifier_jalon() -> void:
	app.contextual_director.open_room("board")
	await poser()
	var salle := app.find_child("ContextualBoardRoom", true, false) as Control
	if not verifier(salle != null, "Rendez-vous Direction ouvert à 1280 × 720"): return
	var defilement := salle.find_child("BoardRoomActionsScroll", true, false) as ScrollContainer
	var types := salle.find_child("BoardObjectiveType", true, false) as HFlowContainer
	if not verifier(defilement != null and types != null and types.get_child_count() > 1, "Plusieurs types de jalon accessibles"): return
	var choix := types.get_child(1) as Button
	var nom := str(choix.name)
	choix.grab_focus()
	await poser()
	var barre := defilement.get_v_scroll_bar()
	defilement.scroll_vertical = int(barre.max_value - barre.page)
	var position := defilement.scroll_vertical
	if not verifier(choix.has_focus() and position > 0, "Choix de jalon focalisé dans la colonne défilée"): return
	var entree := InputEventKey.new()
	entree.keycode = KEY_ENTER
	entree.pressed = true
	root.push_input(entree)
	var relachement := InputEventKey.new()
	relachement.keycode = KEY_ENTER
	root.push_input(relachement)
	await poser()
	var nouveau_choix := salle.find_child(nom, true, false) as Button
	var nouveau_defilement := salle.find_child("BoardRoomActionsScroll", true, false) as ScrollContainer
	verifier(salle.draft_type == nom.trim_prefix("BoardObjectiveType_"), "Entrée sélectionne le type de jalon focalisé")
	verifier(nouveau_choix != null and nouveau_choix.has_focus(), "Le choix activé conserve le focus")
	verifier(nouveau_defilement != null and nouveau_defilement.scroll_vertical == position, "La colonne conserve sa position")
	verifier(not app.waiting, "Le choix local n'envoie aucune décision")

func choisir_mentorat(mentor: int, jeune: int, axe: int) -> Dictionary:
	var mentors := app.find_child("StaffMentorChoice", true, false) as OptionButton
	var jeunes := app.find_child("StaffMentorPupil", true, false) as OptionButton
	var axes := app.find_child("StaffMentorFocus", true, false) as OptionButton
	if not verifier(mentors != null and jeunes != null and axes != null, "Les trois listes de mentorat sont visibles"): return {}
	mentors.select(mentor)
	jeunes.select(jeune)
	jeunes.item_selected.emit(jeune)
	if not verifier(axes.item_count > axe, "Axe de mentorat disponible"): return {}
	axes.select(axe)
	return choix_mentorat()

func choix_mentorat() -> Dictionary:
	var choix := {}
	for nom in ["StaffMentorChoice", "StaffMentorPupil", "StaffMentorFocus"]:
		var champ := app.find_child(nom, true, false) as OptionButton
		if champ != null and champ.selected >= 0: choix[nom] = champ.get_item_metadata(champ.selected)
	return choix

func alerte_mentorat_visible() -> bool:
	for enfant in app.get_children():
		var dialogue := enfant as AcceptDialog
		if dialogue != null and dialogue.visible and dialogue.title == "Ta décision n'a pas été appliquée":
			return true
	return false

func verifier_mentorat() -> void:
	var data: Dictionary = app.model.clubLife.staffMentoring
	if not data.get("enabled", false):
		if not await commande("staff_mentoring_enable", {"confirmed": true, "context": data.context}): return
		data = app.model.clubLife.staffMentoring
	var jeunes: Array = data.get("players", [])
	var jeune := -1
	for i in range(1, jeunes.size()):
		if jeunes[i].get("focusOptions", []).size() >= 2:
			jeune = i
			break
	if not verifier(jeune >= 1 and data.mentors.size() >= 2, "Deux mentors et un jeune avec deux axes sont disponibles"): return
	Pages.ouvrir(app, "mentor")
	await poser()
	var premier := choisir_mentorat(0, jeune, 0)
	var confirmer := app.find_child("StaffMentorConfirm", true, false) as Button
	if not verifier(confirmer != null and premier.size() == 3, "Première affectation remplie"): return
	var envois: int = app.bridge.sent_commands.count("staff_mentor_assign")
	var erreur: String = app.last_error
	confirmer.pressed.emit()
	verifier(Pages.actuelle(app) == "mentor", "L'affectation en attente laisse le formulaire ouvert")
	confirmer.pressed.emit()
	verifier(app.waiting and app.bridge.sent_commands.count("staff_mentor_assign") == envois + 1 and app.last_error == erreur, "Le double clic envoie une seule affectation sans alerte de refus")
	if not await attendre_reponse(): return
	await poser()
	if not verifier(app.bridge.last_response_ok and Pages.actuelle(app) == "mentorat", "L'acceptation revient au suivi des duos"): return
	verifier(not alerte_mentorat_visible(), "Aucune fausse alerte ne recouvre le suivi des duos")
	var duos: Array = app.model.clubLife.staffMentoring.assignments.duplicate(true)
	verifier(duos.size() == 1 and duos[0].staffId == premier.StaffMentorChoice and duos[0].playerId == premier.StaffMentorPupil, "Le moteur a affecté le premier mentor au jeune")
	Pages.ouvrir(app, "mentor")
	await poser()
	var second := choisir_mentorat(1, jeune, 1)
	confirmer = app.find_child("StaffMentorConfirm", true, false) as Button
	if not verifier(confirmer != null and second.size() == 3, "Second mentor et autre axe sélectionnés"): return
	if not verifier(app._command("club_sheet", {"club": int(app.model.club.id)}), "Une lecture moteur précède l'affectation"): return
	envois = app.bridge.sent_commands.count("staff_mentor_assign")
	erreur = app.last_error
	confirmer.pressed.emit()
	confirmer.pressed.emit()
	verifier(app.queued_action.get("command", "") == "staff_mentor_assign" and app.bridge.sent_commands.count("staff_mentor_assign") == envois and app.last_error == erreur, "Le double clic conserve une seule affectation en file sans alerte de refus")
	if not await attendre_reponse(): return
	await poser()
	verifier(app.bridge.sent_commands.count("staff_mentor_assign") == envois + 1, "L'affectation en file part une seule fois après la lecture")
	verifier(not app.bridge.last_response_ok and app.last_error.contains("ce jeune a déjà un mentor"), "Le moteur refuse un deuxième mentor pour le même jeune")
	verifier(Pages.actuelle(app) == "mentor" and choix_mentorat() == second, "Le refus conserve le mentor, le jeune et l'axe")
	app._clear_dialogs()
	app._render(false)
	await poser()
	verifier(choix_mentorat() == second, "Une reconstruction du formulaire conserve les choix refusés")
	verifier(app.model.clubLife.staffMentoring.assignments == duos, "Le refus conserve le duo déjà enregistré")
	await verifier_coupure_mentorat(second)

func verifier_coupure_mentorat(choix_refuse: Dictionary) -> void:
	# Sauvegarde le premier duo pour garder le même refus lors de la reprise.
	if not await commande("save", {}): return
	var confirmer := app.find_child("StaffMentorConfirm", true, false) as Button
	if not verifier(confirmer != null and choix_mentorat() == choix_refuse, "Les choix refusés peuvent être resoumis"): return
	var envois: int = app.bridge.sent_commands.count("staff_mentor_assign")
	var erreur: String = app.last_error
	confirmer.pressed.emit()
	confirmer.pressed.emit()
	if not verifier(app.waiting and app.bridge.sent_commands.count("staff_mentor_assign") == envois + 1 and app.last_error == erreur, "Après un refus, la nouvelle affectation attend sa réponse sans fausse alerte"): return
	var pid: int = app.bridge.child_pid
	# Coupure venue de l'extérieur, comme un vrai plantage : sous Linux, OS.kill de Godot récupère le processus et le pont
	# interrogerait ensuite un numéro devenu inconnu.
	var coupe := false
	if pid > 0:
		coupe = OS.kill(pid) == OK if OS.get_name() == "Windows" else OS.execute("kill", ["-9", str(pid)]) == 0
	if not verifier(coupe, "Le moteur est coupé pendant l'affectation"): return
	var limite := Time.get_ticks_msec() + 30000
	while (app.waiting or not app.connection_error or app.bridge.child_pid > 0) and Time.get_ticks_msec() < limite:
		await process_frame
	await poser()
	if not verifier(not app.waiting and app.connection_error and app.bridge.child_pid <= 0, "La coupure libère l'attente de l'affectation"): return
	app._clear_dialogs()
	app.primary_action()
	if not await attendre_reponse(): return
	if not verifier(app.bridge.last_response_ok and not app.connection_error and app.bridge.child_pid > 0, "Le moteur reprend la carrière sauvegardée"): return
	Pages.ouvrir(app, "mentor", {"staffId": choix_refuse.StaffMentorChoice, "playerId": choix_refuse.StaffMentorPupil, "focus": choix_refuse.StaffMentorFocus})
	await poser()
	confirmer = app.find_child("StaffMentorConfirm", true, false) as Button
	if not verifier(confirmer != null and choix_mentorat() == choix_refuse, "Le formulaire de mentorat est utilisable après la reprise"): return
	envois = app.bridge.sent_commands.count("staff_mentor_assign")
	confirmer.pressed.emit()
	if not verifier(app.waiting and app.bridge.sent_commands.count("staff_mentor_assign") == envois + 1, "Après la coupure, la confirmation envoie de nouveau l'affectation"): return
	if not await attendre_reponse(): return
	await poser()
	verifier(not app.bridge.last_response_ok and app.last_error.contains("ce jeune a déjà un mentor"), "Après la coupure, le moteur répond à la nouvelle affectation")
	app._clear_dialogs()

func verifier_centre(taille: Vector2i, nom_defilement: String) -> void:
	root.size = taille
	await poser()
	app._navigate("Centre")
	await poser()
	var parcours := app.find_child("CentreOnglet_Parcours", true, false) as Button
	if not verifier(parcours != null, "Onglet Parcours à " + str(taille)): return
	parcours.pressed.emit()
	await poser()
	var defilement := app.find_child(nom_defilement, true, false) as ScrollContainer
	var tri := app.find_child("CentreParcoursListeTri_nom", true, false) as Button
	if not verifier(defilement != null and tri != null, "Liste Parcours et tri par nom à " + str(taille)): return
	defilement.scroll_vertical = 64
	var position := defilement.scroll_vertical
	if not verifier(position > 0, "Liste du Centre défilée à " + str(taille)): return
	tri.pressed.emit()
	await poser()
	defilement = app.find_child(nom_defilement, true, false) as ScrollContainer
	verifier(defilement != null and defilement.scroll_vertical == position, "Le tri conserve la position à " + str(taille))
	tri = app.find_child("CentreParcoursListeTri_nom", true, false) as Button
	if not verifier(tri != null, "Tri utilisable après reconstruction à " + str(taille)): return
	tri.pressed.emit()
	app.call_deferred("_navigate", "Club")
	await poser()
	verifier(app.route == "Club" and app.find_child(nom_defilement, true, false) == null, "Le départ pendant le tri détache la liste à " + str(taille))

func executer() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var limite := Time.get_ticks_msec() + 30000
	while app.model.is_empty() and Time.get_ticks_msec() < limite: await process_frame
	app.timer.stop()
	if verifier(not app.model.is_empty() and app.bridge.last_response_ok, "Carrière préparée ouverte dans le jeu"):
		if await Parcours.settle_club_meetings(app, self, verifier, "board"):
			await verifier_jalon()
			if await Parcours.settle_club_meetings(app, self, verifier):
				await verifier_mentorat()
				var donnees: Dictionary = app.model.clubLife.academyPathways
				var centre_actif: bool = donnees.get("active", false)
				if not centre_actif:
					var contexte: Dictionary = donnees.context.duplicate()
					contexte["confirmed"] = true
					centre_actif = await commande("academy_activate", contexte)
				if centre_actif:
					await verifier_centre(Vector2i(1280, 720), "CentreParcoursListeDefile")
					await verifier_centre(Vector2i(1024, 576), "CentreCompactDefile")
	app.closing = true
	app.bridge.stop()
	# Quitter avant la fin du moteur fait signaler son processus déjà récupéré (Linux).
	var fin := Time.get_ticks_msec() + 15000
	while app.bridge.child_pid > 0 and Time.get_ticks_msec() < fin: await process_frame
	verifier(app.bridge.child_pid <= 0, "Moteur arrêté avant la sortie")
	if echecs.is_empty(): print("ROBUSTESSE_CLUB_CONTEXTUEL_OK")
	quit(0 if echecs.is_empty() else 1)
