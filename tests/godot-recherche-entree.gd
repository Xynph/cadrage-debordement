extends SceneTree

const Flow = preload("helpers/contextual_flow.gd")

var app: Control
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
	return ok

func attendre_moteur() -> bool:
	while app.waiting or not app.queued_action.is_empty(): await process_frame
	return check(app.bridge.last_response_ok and not app.model.is_empty(), "Réponse moteur · " + str(app.last_command) + " · " + str(app.last_error))

func bouton(nom: String) -> Button:
	return app.root_content.find_child(nom, true, false) as Button

func cliquer(nom: String) -> bool:
	var cible := bouton(nom)
	if not check(cible != null and not cible.disabled and cible.is_visible_in_tree(), "Bouton disponible · " + nom): return false
	cible.pressed.emit()
	return true

func ctrl(touche: Key) -> bool:
	var evenement := InputEventKey.new()
	evenement.keycode = touche
	evenement.ctrl_pressed = true
	evenement.pressed = true
	return app.navigation_controller.handle_shortcut(evenement)

func champ() -> LineEdit:
	return app.root_content.find_child("ImmersiveSearch", true, false) as LineEdit

func chercher(requete: String) -> bool:
	var recherche := champ()
	if not check(recherche != null and ctrl(KEY_K), "Ctrl+K ouvre la recherche de la barre"): return false
	check(recherche.has_focus(), "Ctrl+K donne le focus au champ")
	recherche.text = requete
	recherche.text_submitted.emit(requete)
	await process_frame # L'observation de la nouvelle page est différée par la coque.
	return check(app.route == "Recherche", "Page de recherche ouverte · " + requete)

func verifier_requete(requete: String) -> void:
	var recherche := champ()
	var bilan := app.root_content.find_child("SearchSummary", true, false) as Label
	var resultat := bouton("SearchResult0")
	check(app.route == "Recherche" and recherche != null and recherche.text == requete,
		"Le champ restitue la requête · " + requete)
	check(bilan != null and requete in bilan.text and resultat != null and requete in resultat.text,
		"La liste restitue les résultats · " + requete)

func jour_depuis_accueil() -> void:
	if not check(app.next_day_available(), "Une journée ordinaire peut avancer en carrière"): return
	var date: String = app.model.meta.calendarToday
	app.pause_menu()
	var menu := app.find_child("ImmersivePauseMenu", false, false) as AcceptDialog
	if not check(menu != null, "Menu pause ouvert"): return
	menu.custom_action.emit("home")
	if not check(app.route == "Accueil", "Accueil ouvert depuis le menu pause"): return
	check(not ctrl(KEY_J) and not app.waiting, "Ctrl+J à l'Accueil n'envoie aucune commande")
	await attendre_moteur()
	check(app.model.meta.calendarToday == date, "La date reste identique après Ctrl+J à l'Accueil")
	if cliquer("EntryResume"):
		check(app.route == "Réception" and app.model.meta.calendarToday == date, "Reprise à la même date en Réception")

func historique_et_fiche() -> void:
	if not await chercher("Staff"): return
	verifier_requete("Staff")
	if not await chercher("Finances"): return
	verifier_requete("Finances")
	if cliquer("NavigationBack"):
		await process_frame
		verifier_requete("Staff")
	if cliquer("NavigationForward"):
		await process_frame
		verifier_requete("Finances")
	var titulaires: Array = app.model.get("selection", {}).get("slots", [])
	if not check(not titulaires.is_empty(), "Feuille Monde avec titulaires"): return
	var identifiant := str(titulaires[0].get("playerId", ""))
	var joueur: Dictionary = {}
	for candidat: Dictionary in app.model.get("squad", []):
		if str(candidat.get("id", "")) == identifiant:
			joueur = candidat
			break
	if not check(not joueur.is_empty() and not str(joueur.get("name", "")).is_empty(), "Titulaire identifié dans l'effectif"): return
	if not await chercher(str(joueur.name)): return
	var ligne: Button
	for candidat: Button in app.root_content.find_children("SearchResult*", "Button", true, false):
		var contenu: Dictionary = candidat.get_meta("search_candidate", {})
		if contenu.get("kind") == "squad" and contenu.get("id") == identifiant:
			ligne = candidat
			break
	if not check(ligne != null and not ligne.disabled, "Résultat cliquable pour le titulaire"): return
	ligne.pressed.emit()
	var fiche: Node = app.root_content.find_child("ImmersivePlayerFull", true, false)
	check(app.route == "Effectif" and app.selected_player == identifiant
		and fiche != null and fiche.get_meta("player_id", "") == identifiant,
		"La fiche complète du titulaire s'ouvre depuis la recherche")

func retour_selection() -> void:
	if not await chercher("aucunclubzzzz"): return
	check(bouton("SearchResult0") == null, "Aucun résultat dans cette recherche")
	var retour := bouton("SearchBackToOffice")
	if not check(retour != null and not retour.disabled, "Retour disponible sans résultat"): return
	check(retour.text == "Réception", "Le bouton indique Réception")
	retour.pressed.emit()
	check(app.route == "Réception", "Le retour ouvre la Réception du sélectionneur")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	if await attendre_moteur():
		if check(app._command("new_career", {"mode":"world-champ", "club":102}), "Création Monde en club envoyée") and await attendre_moteur():
			if check(await Flow.settle_club_meetings(app, self, check), "Rendez-vous et décisions de départ réglés"):
				await jour_depuis_accueil()
				await historique_et_fiche()
		if check(app._command("new_career", {"mode":"world-champ", "nationalRole":"nation", "nation":"FRA"}), "Création Monde en sélection seule envoyée") and await attendre_moteur():
			if check(app.Immersive.Selections.nation_only(app.model), "Rôle sélection seule confirmé"):
				await retour_selection()
	app.bridge.stop()
	print("RECHERCHE ENTREE · ", failures.size(), " échec(s)")
	quit(0 if failures.is_empty() else 1)
