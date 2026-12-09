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

## Point avec la direction à 1280 × 720 (discussion du 07/12/2026) : rien ne défile, les réponses tiennent à l'écran,
## la touche 1 répond au président (réponse d'affichage seul) sans envoyer de décision.
func verifier_jalon() -> void:
	app.contextual_director.open_room("board")
	await poser()
	var salle := app.find_child("ContextualBoardRoom", true, false) as Control
	if not verifier(salle != null, "Rendez-vous Direction ouvert à 1280 × 720"): return
	verifier(salle.find_children("*", "ScrollContainer", true, false).is_empty(), "Aucune colonne défilante dans la discussion")
	var reponse := salle.find_child("BoardReply_ok", true, false) as Button
	if not verifier(reponse != null and reponse.is_visible_in_tree() and not reponse.disabled, "Première réponse au président accessible"): return
	verifier(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(reponse.get_global_rect()), "La réponse tient dans l'écran")
	var touche := InputEventKey.new()
	touche.keycode = KEY_1
	touche.pressed = true
	root.push_input(touche)
	var relachement := InputEventKey.new()
	relachement.keycode = KEY_1
	root.push_input(relachement)
	await poser()
	verifier(salle.get("_noeud") == "prio", "La touche 1 répond au président")
	verifier(salle.find_child("BoardReply_performance", true, false) != null, "Les priorités suivent")
	verifier(not app.waiting, "Une réponse d'affichage seul n'envoie aucune décision")

func clic(nom: String) -> bool:
	var b := app.find_child(nom.validate_node_name(), true, false) as Button
	if not verifier(b != null and b.is_visible_in_tree() and not b.disabled, "Commande disponible : " + nom): return false
	b.pressed.emit()
	return true

## Vraie souris sur la vraie coque : au centre du contrôle.
func clic_souris(nom: String) -> bool:
	var c := app.find_child(nom, true, false) as Control
	if not verifier(c != null and c.is_visible_in_tree(), "Contrôle visible : " + nom): return false
	var ou := c.get_global_rect().get_center()
	var mouvement := InputEventMouseMotion.new()
	mouvement.position = ou
	mouvement.global_position = ou
	root.push_input(mouvement, true)
	for appuye in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appuye
		e.position = ou
		e.global_position = ou
		root.push_input(e, true)
	await poser()
	return true

func touche_clavier(code: Key, alt: bool = false) -> void:
	for appuye in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.alt_pressed = alt
		e.pressed = appuye
		root.push_input(e)
	await poser()

func mentorat_affiche() -> bool:
	var page := app.root_content.find_child("ClubSubpage_mentorat", true, false) as Control
	return app.route == "Staff" and page != null and page.is_visible_in_tree()

## Depuis le tableau des duos, avec la vraie navigation : la fiche du mentor se voit (pas sous le Mentorat) et Précédent
## revient ; la fiche du jeune revient au Mentorat par Échap comme par son lien de retour.
func verifier_fiches(mentor: String) -> void:
	if not await clic_souris("MentoratDuoMentor_0"): return
	var fiche := app.root_content.find_child("StaffProfile", true, false) as Control
	verifier(fiche != null and fiche.is_visible_in_tree() and str(fiche.get_meta("staff_id", "")) == mentor and app.root_content.find_child("ClubSubpage_mentorat", true, false) == null, "La fiche du mentor remplace le Mentorat")
	await touche_clavier(KEY_LEFT, true)
	if not verifier(mentorat_affiche(), "Précédent revient de la fiche du mentor au Mentorat"): Pages.ouvrir(app, "mentorat")
	await poser()
	for retour: String in ["Échap", "lien"]:
		if not await clic_souris("MentoratDuoMentor_0"): return
		var lien := app.root_content.find_child("StaffProfileMentorat", true, false) as Button
		verifier(lien != null and lien.text.contains("Retour au Mentorat"), "La fiche du mentor annonce son retour au Mentorat")
		if retour == "Échap": await touche_clavier(KEY_ESCAPE)
		elif not await clic_souris("StaffProfileMentorat"): return
		if not verifier(mentorat_affiche(), "%s : retour de la fiche du mentor au Mentorat" % retour):
			Pages.ouvrir(app, "mentorat")
			await poser()
	for retour: String in ["Échap", "lien"]:
		if not await clic_souris("MentoratFiche_0"): return
		var lien := app.root_content.find_child("PlayerBackToSquad", true, false) as Button
		if not verifier(lien != null and lien.text.contains("Mentorat"), "La fiche du jeune annonce son retour au Mentorat (%s)" % (lien.text if lien != null else "absente")): pass
		if retour == "Échap": await touche_clavier(KEY_ESCAPE)
		elif not await clic_souris("PlayerBackToSquad"): return
		if not verifier(mentorat_affiche(), "%s : retour de la fiche du jeune au Mentorat" % retour):
			Pages.ouvrir(app, "mentorat")
			await poser()

## Atelier : le mentor, le jeune, puis les pastilles de qualité apparaissent.
func choisir_mentorat(mentor: String, jeune: String) -> bool:
	var etat: Dictionary = app.management_ui.club_page
	if str(etat.get("staffId", "")) != mentor:
		if not clic("MentorChoix_" + mentor): return false
		await poser()
	if str(app.management_ui.club_page.get("playerId", "")) != jeune:
		if not clic("JeuneChoix_" + jeune): return false
		await poser()
	return true

func choix_mentorat() -> Array:
	var etat: Dictionary = app.management_ui.get("club_page", {})
	return [str(etat.get("staffId", "")), str(etat.get("playerId", ""))]

func qualite(cle: String) -> Button:
	return app.find_child("MentoratQualite_" + cle, true, false) as Button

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
	var jeune: Dictionary = {}
	for i in range(1, jeunes.size()):
		if jeunes[i].get("focusOptions", []).size() >= 2:
			jeune = jeunes[i]
			break
	if not verifier(not jeune.is_empty() and data.mentors.size() >= 2, "Deux mentors et un jeune avec deux axes sont disponibles"): return
	var premier := str(data.mentors[0].id)
	var second := str(data.mentors[1].id)
	var pupille := str(jeune.id)
	var axe := str(jeune.focusOptions[0].key)
	var autre := str(jeune.focusOptions[1].key)
	Pages.ouvrir(app, "mentorat")
	await poser()
	if not await choisir_mentorat(premier, pupille): return
	var pastille := qualite(axe)
	if not verifier(pastille != null and not pastille.disabled, "Première affectation prête"): return
	var envois: int = app.bridge.sent_commands.count("staff_mentor_assign")
	var erreur: String = app.last_error
	pastille.pressed.emit()
	pastille.pressed.emit()
	verifier(app.waiting and app.bridge.sent_commands.count("staff_mentor_assign") == envois + 1 and app.last_error == erreur, "Le double clic envoie une seule affectation sans alerte de refus")
	if not await attendre_reponse(): return
	await poser()
	if not verifier(app.bridge.last_response_ok and Pages.actuelle(app) == "mentorat" and choix_mentorat() == ["", ""], "L'acceptation vide l'atelier et montre le duo"): return
	verifier(app.find_child("MentoratDuo_0", true, false) != null, "Le duo apparaît dans le tableau")
	verifier(not alerte_mentorat_visible(), "Aucune fausse alerte ne recouvre le suivi des duos")
	var duos: Array = app.model.clubLife.staffMentoring.assignments.duplicate(true)
	verifier(duos.size() == 1 and duos[0].staffId == premier and duos[0].playerId == pupille and duos[0].focus == axe, "Le moteur a affecté le premier mentor au jeune")
	await verifier_fiches(premier)
	# Second mentor sur le même jeune : l'écran le dit avant le clic ; la commande forcée est refusée et le choix reste.
	# Le jeune suivi amène son mentor : le second se choisit ensuite.
	if not clic("JeuneChoix_" + pupille): return
	await poser()
	verifier(choix_mentorat() == [premier, pupille], "Le jeune suivi amène son mentor")
	if not clic("MentorChoix_" + second): return
	await poser()
	verifier(qualite(autre) != null and qualite(autre).disabled and app.find_child("MentoratRefus", true, false) != null, "Jeune déjà suivi : qualités éteintes")
	var force := {"confirmed": true, "context": app.model.clubLife.staffMentoring.context.duplicate(true), "staffId": second, "playerId": pupille, "focus": autre}
	if not verifier(app._command("staff_mentor_assign", force), "Commande refusable envoyée"): return
	if not await attendre_reponse(): return
	await poser()
	verifier(not app.bridge.last_response_ok and app.last_error.contains("ce jeune a déjà un mentor"), "Le moteur refuse un deuxième mentor pour le même jeune")
	verifier(Pages.actuelle(app) == "mentorat" and choix_mentorat() == [second, pupille], "Le refus conserve le mentor et le jeune")
	app._clear_dialogs()
	app._render(false)
	await poser()
	verifier(choix_mentorat() == [second, pupille], "Une reconstruction de l'écran conserve le choix refusé")
	verifier(app.model.clubLife.staffMentoring.assignments == duos, "Le refus conserve le duo déjà enregistré")
	await verifier_coupure_mentorat(premier, pupille, autre)

func verifier_coupure_mentorat(mentor: String, pupille: String, axe: String) -> void:
	# Sauvegarde le premier duo pour retrouver le même à la reprise.
	if not await commande("save", {}): return
	if not await choisir_mentorat(mentor, pupille): return
	var pastille := qualite(axe)
	if not verifier(pastille != null and not pastille.disabled, "Changement de qualité prêt"): return
	var envois: int = app.bridge.sent_commands.count("staff_mentor_assign")
	var erreur: String = app.last_error
	pastille.pressed.emit()
	pastille.pressed.emit()
	if not verifier(app.waiting and app.bridge.sent_commands.count("staff_mentor_assign") == envois + 1 and app.last_error == erreur, "La nouvelle affectation attend sa réponse sans fausse alerte"): return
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
	Pages.ouvrir(app, "mentorat", {"staffId": mentor, "playerId": pupille})
	await poser()
	pastille = qualite(axe)
	if not verifier(pastille != null and not pastille.disabled, "L'atelier est utilisable après la reprise"): return
	envois = app.bridge.sent_commands.count("staff_mentor_assign")
	pastille.pressed.emit()
	if not verifier(app.waiting and app.bridge.sent_commands.count("staff_mentor_assign") == envois + 1, "Après la coupure, le clic envoie de nouveau l'affectation"): return
	if not await attendre_reponse(): return
	await poser()
	verifier(app.bridge.last_response_ok, "Après la coupure, le moteur répond à la nouvelle affectation : " + app.last_error)
	var finis: Array = app.model.clubLife.staffMentoring.get("termines", [])
	verifier(finis.is_empty() and app.find_child("MentoratAucunTermine", true, false) != null, "Un duo sans aucune séance n'entre pas dans l'historique")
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
