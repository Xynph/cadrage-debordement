extends SceneTree

const Flow = preload("helpers/contextual_flow.gd")
const Recherche = preload("res://ui/immersive08/recherche_ciblee.gd")
var app: Control
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
	return ok

func attendre() -> void:
	while app.waiting or not app.queued_action.is_empty(): await process_frame

func bouton(nom: String) -> Button:
	var page: Node = app.root_content
	if nom != "RechercheCibleeOuvrir":
		page = page.find_child("RechercheCibleeFenetre", true, false)
	return page.find_child(nom, true, false) as Button if page != null else null

func presser(nom: String) -> bool:
	var b := bouton(nom)
	if not check(b != null and not b.disabled, nom + " cliquable"): return false
	b.pressed.emit()
	return true

func caisse() -> float:
	if not check(app._command("export"), "Lecture de la caisse envoyée"): return -1.0
	await attendre()
	var sauvegarde: Variant = JSON.parse_string(str(app.model.get("meta", {}).get("exportText", "")))
	if not check(app.bridge.last_response_ok and sauvegarde is Dictionary, "Carrière exportée"): return -1.0
	var etat: Dictionary = sauvegarde.state
	return float(etat.clubs[int(etat.club)].cash)

func missions() -> int:
	return app.model.get("clubLife", {}).get("rechercheCiblee", {}).get("missions", []).size()

func identite() -> Variant:
	var variation: Variant = app.model.get("meta", {}).get("careerVariation")
	return variation.get("seed") if variation is Dictionary else null

func fermer_refus() -> void:
	for d: AcceptDialog in app.find_children("*", "AcceptDialog", true, false):
		if d.title == "Ta décision n'a pas été appliquée":
			d.hide()
			d.confirmed.emit()

func parcourir() -> void:
	app._navigate("Recrutement", false)
	if not presser("RechercheCibleeOuvrir") or not presser("RecherchePosteChoisir_8"): return
	var avant := missions()
	var montant: float = await caisse()
	# Le brouillon conserve un choix périmé, refusé par le vrai moteur.
	var etat: Dictionary = app.management_ui.recherche_ciblee
	etat.role = "role-invalide"
	for tentative in 2:
		if not presser("RechercheLancer"): return
		check(app.waiting and app.last_command == "scout_mission", "Tentative %d envoyée" % (tentative + 1))
		await attendre()
		check(not app.bridge.last_response_ok and missions() == avant and etat.role == "role-invalide", "Refus sans mission avec le brouillon intact")
		fermer_refus()
	if not presser("RechercheRoleChoisir_1"): return
	var recruteurs := Recherche.recruteurs(app)
	if not check(not recruteurs.is_empty(), "Premier recruteur disponible"): return
	if recruteurs.size() >= 2:
		if not presser("RechercheRecruteurChoisir_1") or not presser("RechercheRecruteurChoisir_1"): return
	else:
		# Même brouillon qu'après ajout puis retrait du second recruteur.
		etat.recruteurs = [str(recruteurs[0].id)]
	var brouillon := int(etat.get("brouillon_id", 0))
	var premier_clic := bouton("RechercheLancer")
	if not presser("RechercheLancer"): return
	check(app.waiting and app.last_command == "scout_mission", "Première mission en cours au départ du Recrutement")
	var envois: int = app.bridge.sent_commands.count("scout_mission")
	premier_clic.pressed.emit()
	check(app.waiting and app.queued_action.is_empty() and app.bridge.sent_commands.count("scout_mission") == envois,
		"Double clic pendant l'envoi : une seule commande")
	var fenetre: Node = app.root_content.find_child("RechercheCibleeFenetre", true, false)
	if not presser("RechercheCibleeFenetreFermer"): return
	if not check(fenetre.is_queued_for_deletion(), "Fenêtre fermée pendant l'envoi"): return
	# Termine la fermeture sans céder la main au pont avant la réouverture.
	fenetre.free()
	if not presser("RechercheCibleeOuvrir"): return
	check(app.waiting and brouillon > 0 and int(app.management_ui.recherche_ciblee.get("brouillon_id", 0)) == brouillon,
		"Réouverture avant l'accusé : même brouillon")
	app._navigate("Bureau")
	if not check(app.route == "Bureau", "Bureau ouvert pendant l'envoi"): return
	await attendre()
	if not check(app.bridge.last_response_ok and missions() == avant + 1, "Première mission enregistrée"): return
	check(app.route == "Bureau", "La réponse laisse le manager au Bureau")
	app.navigation_controller.revenir()
	if not check(app.route == "Recrutement", "Précédent revient au Recrutement"): return
	var envoi := bouton("RechercheLancer")
	if not check(envoi != null, "Formulaire conservé après le succès"): return
	check(envoi.disabled, "Le formulaire restauré retrouve la mission en cours")
	# Deuxième clic forcé à la même place, sur le formulaire reconstruit.
	envoi.pressed.emit()
	check(not app.waiting, "Brouillon déjà envoyé : aucun second départ")
	await attendre()
	check(missions() == avant + 1, "Le deuxième clic ne crée pas de mission")
	if not presser("RechercheCibleeFenetreFermer"): return
	await process_frame
	if not presser("RechercheCibleeOuvrir"): return
	envoi = bouton("RechercheLancer")
	if not check(envoi != null and envoi.disabled, "Ciblée rouverte après l'accusé : la mission en cours protège toujours l'envoi"): return
	if not presser("RechercheRecruteurChoisir_0"): return
	envoi = bouton("RechercheLancer")
	if not check(envoi != null, "Formulaire reconstruit après le choix du recruteur"): return
	check(envoi.disabled, "Retirer le seul recruteur le réaffecte sans réarmer l'envoi")
	envoi.pressed.emit()
	check(not app.waiting, "Aucun envoi avec le même recruteur effectivement affecté")
	await attendre()
	check(missions() == avant + 1, "Aucune mission avec une affectation identique")
	var apres: float = await caisse()
	check(is_equal_approx(montant - apres, 5000.0), "Un seul débit de 5 000 €")
	if not presser("RecherchePrioriteChoisir_prioritaire") or not presser("RechercheLancer"): return
	await attendre()
	check(app.bridge.last_response_ok and missions() == avant + 2, "Nouvelle mission enregistrée après changement de priorité")
	apres = await caisse()
	check(is_equal_approx(montant - apres, 10000.0), "Deux missions volontaires : 10 000 € débités")

func relancer_apres_envoi(enregistre: bool) -> bool:
	var ancien := missions()
	var montant: float = await caisse()
	var carriere: Variant = identite()
	# Seule la mission nouvellement enregistrée vaut accusé.
	if not presser("RecherchePrioriteChoisir_standard" if enregistre else "RecherchePrioriteChoisir_continue"): return false
	if enregistre:
		# Retour aux critères de la première mission, encore en cours : la même recherche n'est pas relancée.
		var identique := bouton("RechercheLancer")
		if not check(identique != null and identique.disabled, "Relance identique à une mission en cours : envoi désarmé"): return false
		# Critères qu'aucune mission en cours n'utilise (âge 18-23) : un nouvel envoi est possible.
		if not presser("RechercheCritere_ageChoisir_1"): return false
	if not enregistre: app.management_ui.recherche_ciblee.role = "role-invalide"
	var reception := Callable(app, "_receive_model")
	var refus := Callable(app, "_failed")
	app.bridge.model_changed.disconnect(reception)
	if not enregistre: app.bridge.command_failed.disconnect(refus)
	var envoye := presser("RechercheLancer")
	var envois: int = app.bridge.sent_commands.count("scout_mission")
	var limite := Time.get_ticks_msec() + 30000
	while envoye and app.bridge.last_timing.get("command") != "scout_mission" and Time.get_ticks_msec() < limite:
		await process_frame
	if not enregistre: app.bridge.command_failed.connect(refus)
	app.bridge.model_changed.connect(reception)
	if not envoye: return false
	var projection: Dictionary = app.bridge.model
	var nouvelles: Array = projection.get("clubLife", {}).get("rechercheCiblee", {}).get("missions", [])
	var attendu := ancien + int(enregistre)
	if not check(app.bridge.last_timing.get("command") == "scout_mission" and app.bridge.last_response_ok == enregistre
			and nouvelles.size() == attendu and missions() == ancien and app.waiting,
			"Le pont connaît l'issue de l'envoi, la coque n'a reçu aucun accusé"):
		return false
	if enregistre:
		app.bridge._report_stderr("Diagnostic simulé après l'enregistrement du repérage")
		check(app.waiting and not app.connection_error and app.has_meta("recherche_ciblee_envoi"), "Le diagnostic seul conserve le suivi de l'envoi")
	app.bridge._transport_error("Coupure simulée avant l'accusé du repérage")
	var envoi := bouton("RechercheLancer")
	check(app.connection_error and envoi != null and envoi.disabled, "Le brouillon attend la carrière restaurée")
	app._clear_dialogs()
	app.primary_action()
	if not check(app.waiting and app.last_command == "snapshot", "Relancer demande le modèle sauvegardé"): return false
	await attendre()
	if not check(app.bridge.last_response_ok and identite() == carriere and missions() == attendu, "Relancer affiche les missions réellement enregistrées dans la même carrière"): return false
	envoi = bouton("RechercheLancer")
	if not check(envoi != null and envoi.disabled == enregistre, "La mission retrouvée confirme le brouillon, son absence autorise le réessai"): return false
	if enregistre: envoi.pressed.emit()
	else: check(app.management_ui.recherche_ciblee.role == "role-invalide", "Le réessai conserve les critères du repérage absent")
	check(not app.waiting and app.bridge.sent_commands.count("scout_mission") == envois, "Aucun second envoi après Relancer")
	var apres: float = await caisse()
	return check(is_equal_approx(montant - apres, 5000.0 if enregistre else 0.0), "Un seul débit si la mission existe, aucun si elle est absente")

func rejouer_fin_mission() -> void:
	# Rejoue l'évolution de la projection Monde au rapport, indépendamment du calendrier.
	var modele: Dictionary = app.model
	var projection: Dictionary = modele.duplicate(true)
	var cible: Dictionary = projection.clubLife.rechercheCiblee
	var liste: Array = cible.missions
	if not check(liste.size() >= 2, "La fin concerne une mission parmi plusieurs missions Monde"): return
	var terminee: Dictionary = liste.pop_back()
	var identiques: Array = liste.filter(func(mission: Dictionary) -> bool:
		return mission.maillot == terminee.maillot and mission.role == terminee.role and mission.priorite == terminee.priorite)
	if not check(not identiques.is_empty(), "Un autre repérage aux mêmes critères reste en cours"): return
	# Les repérages aux mêmes critères finissent aussi : rien ne court plus pour ce profil.
	var finies: Array = identiques.map(func(mission: Dictionary): return mission.id)
	finies.append(terminee.id)
	cible.missions = liste.filter(func(mission: Dictionary) -> bool: return mission.id not in finies)
	for mission: Dictionary in projection.clubLife.regenScouting.missions:
		if mission.id in finies: mission.status = "done"
	for mission: Variant in projection.get("decisions", {}).get("recruitment", {}).get("missions", []):
		if mission is Dictionary and mission.get("id") in finies: mission.status = "done"
	app.model = projection
	app._render(false)
	var envoi := bouton("RechercheLancer")
	check(envoi != null and not envoi.disabled, "Après le rapport de sa mission, mêmes critères et nouvel envoi possible")
	app.model = modele
	app._render(false)
	envoi = bouton("RechercheLancer")
	check(envoi != null and envoi.disabled, "Le même brouillon reste protégé si sa propre mission est encore en cours")

func rejouer_premier_rapport_continue() -> void:
	var avant: float = await caisse()
	if not presser("RecherchePrioriteChoisir_continue") or not presser("RechercheLancer"): return
	await attendre()
	if not check(app.bridge.last_response_ok and missions() == 1, "Première mission Continue enregistrée"): return
	var modele: Dictionary = app.model
	var projection: Dictionary = modele.duplicate(true)
	var cible: Dictionary = projection.clubLife.rechercheCiblee
	var premier: Dictionary = cible.missions[0]
	# Même évolution que dans la recette moteur : le rapport quitte la file et le deuxième cycle porte un nouvel ID.
	var cycle: Dictionary = premier.duplicate()
	cycle.id = "mission-cycle-suivant"
	cycle.cycle = 2
	cible.missions = [cycle]
	var registre: Array = projection.clubLife.regenScouting.missions
	var relance: Dictionary = {}
	for mission: Dictionary in registre:
		if mission.id == premier.id:
			relance = mission.duplicate()
			mission.status = "done"
			mission.remaining = 0
			relance.id = cycle.id
			relance.week = int(mission.week) + 2
			break
	if not check(not relance.is_empty() and cible.disponible, "Le premier cycle est terminé et il reste de la place pour un envoi"): return
	registre.append(relance)
	app.model = projection
	app._render(false)
	var envoi := bouton("RechercheLancer")
	var commandes: int = app.bridge.sent_commands.count("scout_mission")
	if check(envoi != null, "Le brouillon Continue reste ouvert au premier rapport"):
		check(envoi.disabled, "Le premier rapport avec relance automatique ne réarme pas l'envoi")
		envoi.pressed.emit()
		check(not app.waiting and app.bridge.sent_commands.count("scout_mission") == commandes, "Aucun départ forcé pendant le deuxième cycle")
		await attendre()
	cible.missions = []
	relance.status = "done"
	relance.remaining = 0
	# Le registre du recrutement suit : plus aucune mission de ce profil ne court.
	for mission: Variant in projection.get("decisions", {}).get("recruitment", {}).get("missions", []):
		if mission is Dictionary and mission.get("id") in [premier.id, cycle.id]: mission.status = "done"
	app.model = projection
	app._render(false)
	envoi = bouton("RechercheLancer")
	check(envoi != null and not envoi.disabled, "L'absence de cycle en cours réarme le brouillon Continue")
	app.model = modele
	app._render(false)
	var apres: float = await caisse()
	check(is_equal_approx(avant - apres, 5000.0), "Le premier rapport Continue conserve un seul débit de 5 000 €")

func ouvrir_autre_carriere(carriere: Variant, id: String, perdre_reponse: bool = false) -> void:
	app.open_career_slots()
	await attendre()
	var ouvrir := app.find_child("CareerSlotsOpen_" + id, true, false) as Button
	if not check(ouvrir != null and not ouvrir.disabled, "L'autre carrière est proposée dans Mes carrières"): return
	var ancien_brouillon: Dictionary = app.management_ui.get("recherche_ciblee", {})
	var ancien_id := int(ancien_brouillon.get("brouillon_id", 0))
	var reception := Callable(app, "_receive_model")
	if perdre_reponse: app.bridge.model_changed.disconnect(reception)
	ouvrir.pressed.emit()
	if perdre_reponse:
		var limite := Time.get_ticks_msec() + 30000
		while app.waiting and not app.bridge.career_reopened and Time.get_ticks_msec() < limite:
			await process_frame
		app.bridge.model_changed.connect(reception)
		if not check(app.waiting and app.bridge.last_response_ok and app.bridge.career_reopened and identite() == carriere and missions() > 0,
				"L'ouverture de l'original a réussi, son modèle n'est pas arrivé à la coque"): return
		app.bridge._transport_error("Coupure simulée avant la réponse à Ouvrir")
		app._clear_dialogs()
		app.primary_action()
		if not check(app.waiting and app.last_command == "snapshot", "Relancer recharge la sauvegarde Monde ouverte"): return
	await attendre()
	if not check(app.bridge.last_response_ok and identite() == carriere and int(app.model.club.id) == 102 and missions() == 0,
			"Mes carrières a ouvert une autre sauvegarde Monde du même club, sans repérage"): return
	if not perdre_reponse:
		check(not app.has_meta("recherche_ciblee_brouillons") and not app.management_ui.has("recherche_ciblee"), "La sauvegarde ouverte explicitement n'hérite ni du brouillon ni de son suivi")
	app._navigate("Recrutement", false)
	if perdre_reponse:
		var brouillon_charge: Dictionary = app.management_ui.get("recherche_ciblee", {})
		var envoi_rearme := bouton("RechercheLancer")
		check(ancien_id > 0 and int(brouillon_charge.get("brouillon_id", 0)) == ancien_id and envoi_rearme != null and not envoi_rearme.disabled,
			"Après Relancer, le même brouillon est réarmé dans la sauvegarde sans sa mission")
		return
	if not presser("RechercheCibleeOuvrir") or not presser("RecherchePosteChoisir_8"): return
	var envoi := bouton("RechercheLancer")
	check(envoi != null and not envoi.disabled, "Le même poste peut faire l'objet d'un repérage dans cette carrière")

func parcourir_deux_carrieres() -> void:
	var premiere: Variant = identite()
	if not check(premiere != null, "La graine de la première carrière est connue"): return
	if not check(app._command("career_slots", {"action": "new"}), "Rangement de la première carrière demandé"): return
	await attendre()
	var rangees: Array = app.bridge.career_slots.get("saved", [])
	if not check(app.bridge.last_response_ok and rangees.size() == 1, "Première carrière rangée"): return
	var id := str(rangees[0].id)
	if not check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Création Monde au même club envoyée"): return
	await attendre()
	var seconde: Variant = identite()
	if not check(app.bridge.last_response_ok and seconde != null and seconde != premiere, "Seconde carrière Monde du même club créée"): return
	if not check(await Flow.settle_club_meetings(app, self, check), "Rendez-vous de la seconde carrière réglés"): return
	if not check(app._command("export"), "Export Monde avant le premier repérage demandé"): return
	await attendre()
	var texte := str(app.model.get("meta", {}).get("exportText", ""))
	if not check(app.bridge.last_response_ok and not texte.is_empty(), "Export Monde prêt à copier"): return
	if not check(app._command("career_slots", {"action": "new"}), "Rangement de l'original de la copie demandé"): return
	await attendre()
	rangees = app.bridge.career_slots.get("saved", [])
	if not check(app.bridge.last_response_ok and rangees.size() == 2, "Original et première carrière rangés"): return
	var original := str(rangees[0].id if str(rangees[0].id) != id else rangees[1].id)
	if not check(app._command("import", {"text": texte}), "Import de la copie Monde demandé"): return
	await attendre()
	if not check(app.bridge.last_response_ok and identite() == seconde and missions() == 0, "Une copie Monde de même graine est ouverte pour le repérage"): return
	await parcourir()
	if not (await relancer_apres_envoi(true)): return
	rejouer_fin_mission()
	var soumis: Dictionary = app.management_ui.recherche_ciblee.duplicate(true)
	if not (await relancer_apres_envoi(false)): return
	# Revient au brouillon envoyé avant de perdre la réponse à Ouvrir.
	app.management_ui.recherche_ciblee = soumis
	app._render(false)
	var envoi := bouton("RechercheLancer")
	if not check(envoi != null and envoi.disabled, "Le brouillon est encore protégé dans la copie avant le changement de sauvegarde"): return
	await ouvrir_autre_carriere(seconde, original, true)
	await ouvrir_autre_carriere(premiere, id)
	await rejouer_premier_rapport_continue()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await attendre()
	if check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Création Monde envoyée"):
		await attendre()
		if check(app.bridge.last_response_ok, "Création Monde réussie"):
			if check(await Flow.settle_club_meetings(app, self, check), "Rendez-vous réglés"):
				await parcourir_deux_carrieres()
	app.bridge.stop()
	print("RECHERCHE_CIBLEE_ENVOI ", JSON.stringify({"failures": failures}))
	quit(0 if failures.is_empty() else 1)
