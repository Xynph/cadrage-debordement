extends SceneTree
## Parcours de « Continuer » dans le vrai jeu (Godot réel + worker réel, carrière Monde) : du 13/07 au premier jour de match,
## chaque clic arrive là où `ui/continuer_arrivee.gd` l'a décidé ; le bouton garde son libellé fixe, sans flèche ni destination ;
## l'arrivée varie (plusieurs écrans, jamais un écran inconnu de la table) ; un arrêt obligatoire n'est jamais détourné.
## CD_CONTINUER_CLUB=<id> : club de la carrière (défaut 102, les « graines » de la vérification : 102, 29, 7).
## CD_CONTINUER_SEQUENCE=<fichier> : écrit la suite des arrivées (comparaison entre deux lancements : même sauvegarde, même suite).
## Accord de Léo via le directeur, 30/11/2026. Vitesse maximale : aucune attente en temps réel.
const Flow = preload("helpers/contextual_flow.gd")
const Arrivee = preload("res://ui/continuer_arrivee.gd")
const MAX_CLICS := 14
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 4) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> bool:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
	return not app.waiting

func command(id: String, payload: Dictionary = {}) -> bool:
	if not app._command(id, payload):
		check(false, "Commande acceptée · " + id)
		return false
	await wait_idle()
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

## Tous les boutons qui reprennent l'action principale (Continuer de la barre et ses doublons dans les écrans).
func boutons_continuer() -> Array[Button]:
	var out: Array[Button] = []
	for noeud: Node in app.find_children("*", "Button", true, false):
		var bouton := noeud as Button
		if bouton == null or not bouton.is_visible_in_tree(): continue
		for connexion: Dictionary in bouton.pressed.get_connections():
			if connexion.callable == Callable(app, "primary_action"):
				out.append(bouton)
				break
	return out

## Avance ordinaire : « CONTINUER » seul, ni flèche dans le texte ni icône flèche, sur TOUS les écrans ; arrêt obligatoire :
## le nom de l'écran (« AVANT-MATCH → »). Parcourt les écrans qui portent un doublon de Continuer.
func balayage(etat: String) -> void:
	var trouves := 0
	for route: String in ["Bureau", "Classements", "Calendrier", "Rivalités", "Préparation", "Effectif", "Réception", "Finances"]:
		app._navigate(route)
		await settle(3)
		var nom: String = app.continue_name()
		for bouton: Button in boutons_continuer():
			trouves += 1
			var textes: Array[String] = [bouton.text]
			for etiquette: Node in bouton.find_children("*", "Label", true, false): textes.append((etiquette as Label).text)
			if nom.is_empty():
				check(bouton.icon == null, "%s · %s · %s : aucune icône flèche sur un Continuer ordinaire" % [etat, route, bouton.name])
				check(bouton.text.to_upper() == "CONTINUER", "%s · %s · %s : texte « CONTINUER » seul (« %s »)" % [etat, route, bouton.name, bouton.text])
				for texte: String in textes:
					check(not texte.contains("→") and (not texte.to_upper().contains("CONTINUER") or texte.to_upper() == "CONTINUER"), "%s · %s · %s : « CONTINUER » seul, sans flèche (« %s »)" % [etat, route, bouton.name, texte])
			else:
				check(bouton.text.to_upper().begins_with(nom) or bouton.text.to_upper().contains(nom), "%s · %s · %s : le bouton nomme « %s » (« %s »)" % [etat, route, bouton.name, nom, bouton.text])
	check(trouves >= 3, "%s : au moins 3 boutons Continuer repérés sur les écrans (%d)" % [etat, trouves])

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var club := int(OS.get_environment("CD_CONTINUER_CLUB")) if not OS.get_environment("CD_CONTINUER_CLUB").is_empty() else 102
	await command("new_career", {"mode": "world-champ", "club": club, "start": "premiers-clubs"})
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	app._navigate("Bureau")
	await settle()
	await balayage("ordinaire")
	var table: Array = []
	for ligne: Dictionary in Arrivee.DESTINATIONS: table.append(str(ligne.route))
	var suite: Array = []
	var arrivees := {}
	var tirages: Array = []
	for clic in MAX_CLICS:
		await Flow.settle_club_meetings(app, self, check)
		var cadence: Dictionary = app.model.get("meta", {}).get("calendarCadence", {})
		if cadence.get("matchReady", false) or not cadence.get("canAdvance", false): break
		var bouton := app.find_child("ImmersiveContinue", true, false) as Button
		check(bouton != null and bouton.text == "CONTINUER" and not bouton.disabled, "Bouton « CONTINUER » pour une avance ordinaire (" + (bouton.text if bouton != null else "absent") + ")")
		var etiquette := bouton.find_child("ContinueLabel", true, false) as Label if bouton != null else null
		var pastille := bouton.find_child("ContinueHint", true, false) as Label if bouton != null else null
		check(etiquette != null and etiquette.text == "CONTINUER" and pastille != null and not pastille.text.contains("→") and not pastille.text.contains("Courrier de match"), "Libellé « Continuer » sans destination (%s / %s)" % [etiquette.text if etiquette != null else "?", pastille.text if pastille != null else "?"])
		check(bouton != null and not bouton.tooltip_text.contains("Prochain arrêt") and not bouton.tooltip_text.contains("→"), "Info-bulle sans destination : " + (bouton.tooltip_text if bouton != null else ""))
		var date_avant := str(app.model.meta.get("calendarToday", ""))
		var route_avant: String = app.route
		app.primary_action()
		await wait_idle()
		if is_instance_valid(app.continue_progress): app.continue_progress.dismiss()
		await settle(2)
		var date_apres := str(app.model.meta.get("calendarToday", ""))
		var arret: Dictionary = app.model.meta.get("advanceUntilEvent", {}).get("stop", {}) if app.model.meta.get("advanceUntilEvent") is Dictionary else {}
		var obligatoire: bool = Arrivee.obligatoire(app.model)
		print("CD_ARRIVEE ", JSON.stringify({"du": date_avant, "au": date_apres, "arret": str(arret.get("kind", "")) + "/" + str(arret.get("type", "")), "ecran": app.route, "obligatoire": obligatoire}))
		suite.append(date_apres + " " + str(arret.get("kind", "")) + " " + app.route)
		check(date_apres >= date_avant, "Continuer ne recule jamais le calendrier (" + date_avant + " → " + date_apres + ")")
		check(app.route in table or app.route in ["Bureau", "Préparation", "Match", "Réception", "Composition", "Classements", "Recrutement", "Formation", "Club", "Presse", "Finances", "Effectif", "infirmerie", "fiche"], "Écran d'arrivée connu : " + app.route)
		# Tirage varié : seulement un arrêt ni obligatoire ni imposé par le moteur (courrier, « à noter », écran désigné) ; la
		# suite des tirages ne se répète jamais deux fois de suite, et chaque arrivée est une destination de la table.
		if not obligatoire and not Arrivee.imposee(app.model, "") and app.route != route_avant:
			check(app.route in table, "Arrivée tirée : une destination de la table (" + app.route + ")")
			check(tirages.is_empty() or tirages.back() != app.route, "Jamais deux fois de suite au même endroit (" + app.route + ")")
			tirages.append(app.route)
		if not obligatoire:
			if app.has_meta(Arrivee.META_DERNIER): arrivees[str(app.get_meta(Arrivee.META_DERNIER))] = true
		# Un arrêt obligatoire n'est jamais détourné : rendez-vous / décision / entretien => la scène ou La reprise s'ouvre.
		if str(arret.get("kind", "")) in ["rendez_vous", "decision", "conversation"]:
			check(obligatoire, "Arrêt obligatoire reconnu : " + str(arret.get("kind", "")))
	if app.model.meta.get("calendarCadence", {}).get("matchReady", false):
		check(app.continue_name() == "PRÉPARATION", "Jour de match : le bouton nomme la préparation (" + app.continue_name() + ")")
		await balayage("jour de match")
	check(suite.size() >= 8, "Parcours assez long pour juger la variété (%d clics)" % suite.size())
	var distincts := {}
	for ligne: String in suite: distincts[ligne.split(" ")[-1]] = true
	check(distincts.size() >= 2, "Continuer arrive à des endroits différents : %s" % str(distincts.keys()))
	check(tirages.size() >= 1, "Au moins une arrivée tirée parmi les écrans neufs (%s)" % str(tirages))
	print("CD_ARRIVEE_VARIETE ", JSON.stringify({"club": club, "clics": suite.size(), "ecrans": distincts.keys(), "tirages": tirages}))
	var sortie := OS.get_environment("CD_CONTINUER_SEQUENCE")
	if not sortie.is_empty():
		var fichier := FileAccess.open(sortie, FileAccess.WRITE)
		if fichier != null: fichier.store_string("\n".join(suite))
	finish()

func finish() -> void:
	if failures.is_empty(): print("Parcours de Continuer · %d contrôles réussis" % checks)
	else: printerr("Parcours de Continuer · %d échec(s) sur %d" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)
