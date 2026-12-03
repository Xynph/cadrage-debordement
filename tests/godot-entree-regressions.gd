extends SceneTree
## Accueil et création. Les carrières et leurs emplacements passent par le vrai moteur Monde.
const Flow = preload("helpers/contextual_flow.gd")
const Lignes = preload("res://ui/creation_lignes.gd")
const LeagueDetail = preload("res://ui/league_detail_view.gd")
const PreferencesEntree = preload("res://ui/preferences_dialog.gd")

var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func attendre(etat: Callable, message: String) -> bool:
	var limite := Time.get_ticks_msec() + 120000
	while not etat.call() and Time.get_ticks_msec() < limite: await process_frame
	var ok := bool(etat.call())
	check(ok, message)
	return ok

func noeud(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control if is_instance_valid(app.root_content) else null

func presser(nom: String) -> bool:
	var bouton := noeud(nom) as Button
	if bouton == null or bouton.disabled or not bouton.is_visible_in_tree(): return false
	bouton.pressed.emit()
	return true

func creer_carriere(club: int) -> bool:
	var lancee: bool = app._command("new_career", {"mode": "world-champ", "club": club, "start": "veille"})
	check(lancee, "Création Monde demandée pour le club %d" % club)
	if not lancee or not await attendre(func() -> bool: return not app.waiting, "Réponse à la création Monde"): return false
	var meta: Dictionary = app.model.get("meta", {})
	var edition: String = str(meta.get("database", {}).get("id", ""))
	var monde: String = str(meta.get("champDatabase", {}).get("id", ""))
	var modele_ok: bool = app.bridge.last_response_ok and not monde.is_empty() and edition == monde and app.model.get("club", {}).get("id") == club
	check(modele_ok, "Carrière Monde du club %d ouverte" % club)
	if not modele_ok: return false
	return await Flow.settle_club_meetings(app, self, check)

func ouvrir_liste() -> bool:
	var nb: int = app.bridge.sent_commands.count("career_slots")
	var reponses: Array[Dictionary] = []
	var lire := func(slots: Dictionary) -> void: reponses.append(slots)
	app.bridge.career_slots_changed.connect(lire, CONNECT_ONE_SHOT)
	var ouverte := presser("EntryCareerSlots")
	check(ouverte, "Mes carrières s'ouvre depuis l'Accueil")
	var page := noeud("AccueilCarrieres")
	var id := page.get_instance_id() if page != null else 0
	if ouverte:
		await attendre(func() -> bool: return not reponses.is_empty() or not app.waiting, "Fin de la lecture des carrières")
	if app.bridge.career_slots_changed.is_connected(lire): app.bridge.career_slots_changed.disconnect(lire)
	if not ouverte: return false
	check(reponses.size() == 1 and reponses[0].get("active") is Dictionary, "Une seule réponse de liste avec la carrière active")
	check(app.bridge.sent_commands.count("career_slots") == nb + 1 and not app.waiting, "Point 5 · une ouverture ne redemande pas la liste")
	page = noeud("AccueilCarrieres")
	check(page != null and page.get_instance_id() == id, "Point 5 · le retour moteur conserve la page et son focus")
	return page != null

func fermer_refus() -> bool:
	for enfant: Node in app.get_children():
		var avis := enfant as AcceptDialog
		if avis != null and avis.visible and avis.title == "Ta décision n'a pas été appliquée":
			avis.get_ok_button().pressed.emit()
			return true
	return false

func refus_nouvelle_carriere() -> bool:
	# Un fichier à la place du dossier d'emplacements force mkdir à échouer sur chaque plateforme.
	var obstruction: String = app._profile_path().path_join("Carrieres")
	var fichier := FileAccess.open(obstruction, FileAccess.WRITE)
	check(fichier != null, "Support de rangement rendu indisponible dans le profil temporaire")
	if fichier == null: return false
	fichier.close()
	var lancee := presser("EntryNewCareer")
	check(lancee, "Nouvelle carrière demandée depuis l'Accueil")
	if not lancee or not await attendre(func() -> bool: return not app.waiting, "Réponse au rangement impossible"): return false
	check(not app.bridge.last_response_ok and app._has_career() and app.route == "Accueil", "Le refus de rangement conserve la carrière ouverte")
	var ferme := fermer_refus()
	check(ferme, "Le refus est annoncé et acquitté")
	var retire := DirAccess.remove_absolute(obstruction) == OK
	check(retire, "Le support de rangement redevient disponible")
	return ferme and retire

func filtre_rivaux() -> void:
	var club := presser("CreationClub0")
	check(club, "Club avec derby choisi dans le championnat Élite")
	if not club: return
	if not await attendre(func() -> bool: return noeud("Filtre_Creation_rivaux") != null, "La pastille Rivaux attend l'aperçu du club"): return
	check(presser("Filtre_Creation_rivaux"), "Filtre Rivaux activé")
	var grille := noeud("CreationClubGrid")
	var clubs: Array = app.pack_manager.creation_catalogue()
	var depart: String = app.club_division
	var total := clubs.filter(func(c: Dictionary) -> bool: return c.division == depart and c.get("playable", true)).size()
	check(grille != null and grille.get_child_count() > 0 and grille.get_child_count() < total, "La liste montre seulement les rivaux de la division")
	check(presser("CreationDivision_accession"), "Changement de championnat vers Accession")
	grille = noeud("CreationClubGrid")
	var arrivee: String = app.club_division
	var attendus := clubs.filter(func(c: Dictionary) -> bool: return c.division == arrivee and c.get("playable", true)).size()
	check(arrivee == "accession" and noeud("Filtre_Creation_rivaux") == null and app.management_ui[Lignes.FILTRES].filtre == "tous", "Point 16 · championnat sans club choisi, filtre Tous rétabli")
	check(grille != null and attendus > 0 and grille.get_child_count() == attendus, "Tous les clubs du nouveau championnat sont listés")

func derniere_route() -> String:
	var historique: Array = app.navigation_controller.history
	return str(historique.back().get("route", "")) if not historique.is_empty() else ""

func identite_carriere(modele: Dictionary) -> String:
	return str(modele.get("meta", {}).get("careerId", ""))

func date_carriere() -> String:
	return str(app.model.get("meta", {}).get("calendarToday", ""))

func ouverture_emplacement(id: String, identite: String, date: String) -> bool:
	app._navigate("Finances")
	if not await attendre(func() -> bool: return derniere_route() == "Finances", "Finances est ajouté à l'historique de la carrière active"): return false
	app._navigate("Staff")
	if not await attendre(func() -> bool: return derniere_route() == "Staff", "Staff est ajouté à l'historique de la carrière active"): return false
	app.pause_menu()
	var pause := app.find_child("ImmersivePauseMenu", false, false) as AcceptDialog
	check(pause != null, "Le menu pause est ouvert depuis Staff")
	if pause == null: return false
	pause.custom_action.emit("career_slots")
	if not await attendre(func() -> bool: return not app.waiting, "Liste des emplacements du menu pause reçue"): return false
	var bouton := app.find_child("CareerSlotsOpen_" + id, true, false) as Button
	check(bouton != null and not bouton.disabled, "L'emplacement demandé est disponible dans Mes carrières")
	if bouton == null or bouton.disabled: return false
	bouton.pressed.emit()
	if not await attendre(func() -> bool: return not app.waiting, "Réponse à l'ouverture de l'emplacement"): return false
	var reprise: bool = app.bridge.last_response_ok and app.model.get("club", {}).get("id") == 0 and app.route == "Réception"
	check(reprise, "La carrière Monde du club 0 reprend dans sa Réception")
	var bonne_carriere := identite_carriere(app.model) == identite and date_carriere() == date
	check(bonne_carriere, "La carrière demandée reprend à sa propre date parmi les deux du même club")
	if not await attendre(func() -> bool: return derniere_route() == "Réception", "La Réception est ajoutée à l'historique"): return false
	var taille: int = app.navigation_controller.history.size()
	var retour: bool = app.navigation_controller.revenir()
	check(taille == 1 and not retour and app.route == "Réception", "Point 15 · Précédent ne reprend pas les écrans de l'autre carrière")
	return reprise and bonne_carriere and taille == 1 and not retour and app.route == "Réception"

func ouverture_suivie_de_coupure(id: String, identite_avant: String, identite_apres: String, date_apres: String) -> bool:
	app._navigate("Finances")
	if not await attendre(func() -> bool: return derniere_route() == "Finances", "L'ancienne carrière a un historique avant la coupure"): return false
	app._navigate("Accueil")
	if not await ouvrir_liste(): return false
	# Le moteur a répondu après avoir changé la carrière sur disque. Le pont reçoit cette réponse, mais la coque
	# la perd comme lors d'une coupure au dernier instant. La prochaine réponse reçue par la coque sera le snapshot.
	var recevoir := Callable(app, "_receive_model")
	var livrees: Array[String] = []
	var couper := func(modele: Dictionary) -> void:
		livrees.append(identite_carriere(modele))
		app.bridge.call_deferred("_transport_error", "Interruption de l’ouverture (recette)")
	app.bridge.model_changed.disconnect(recevoir)
	app.bridge.model_changed.connect(couper, CONNECT_ONE_SHOT)
	var envoyee := presser("CareerSlotsOpen_" + id)
	check(envoyee, "L'ouverture de l'autre emplacement est lancée depuis l’Accueil")
	var coupee := false
	if envoyee:
		coupee = await attendre(func() -> bool: return app.connection_error and not app.waiting, "Coupure détectée après la réponse du moteur au pont")
	if app.bridge.model_changed.is_connected(couper): app.bridge.model_changed.disconnect(couper)
	app.bridge.model_changed.connect(recevoir)
	if not coupee: return false
	check(livrees == [identite_apres] and identite_carriere(app.model) == identite_avant, "Le moteur a ouvert la carrière demandée avant que la coque puisse recevoir son modèle")
	app._clear_dialogs()
	if noeud("EntryReconnect") == null:
		var retour_accueil := presser("AccueilRetour")
		check(retour_accueil, "Le retour Accueil permet de relancer après la coupure")
		if not retour_accueil: return false
	var relancee := presser("EntryReconnect")
	check(relancee, "La reconnexion est disponible à l’Accueil après la coupure")
	if not relancee or not await attendre(func() -> bool: return not app.waiting and not app.connection_error, "Le moteur s'est reconnecté après la coupure d’ouverture"): return false
	var bonne_carriere := identite_carriere(app.model) == identite_apres and date_carriere() == date_apres
	check(bonne_carriere and app.model.get("club", {}).get("id") == 0, "La reconnexion reprend l'autre carrière du même club à sa propre date")
	if not await attendre(func() -> bool: return derniere_route() == "Réception", "La Réception de la carrière reprise entre dans l'historique"): return false
	var historique: Array = app.navigation_controller.history
	check(historique.size() == 1 and app.route == "Réception" and not app.navigation_controller.revenir(), "La reconnexion oublie les écrans de l'ancienne carrière")
	return bonne_carriere

func suppression_ciblee(id: String, identite_active: String, date_active: String) -> void:
	app._navigate("Accueil")
	if not await ouvrir_liste(): return
	var rangees: Array = app.bridge.career_slots.get("saved", [])
	var gardees := rangees.filter(func(entree: Dictionary) -> bool: return str(entree.id) != id)
	check(rangees.size() == 2 and gardees.size() == 1, "Une seule des deux carrières rangées est visée par la suppression")
	if rangees.size() != 2 or gardees.size() != 1: return
	var page := noeud("AccueilCarrieres")
	if page == null: return
	var page_id := page.get_instance_id()
	var ouverture := "CareerSlotsOpen_" + str(gardees[0].id)
	var ouverte := presser("CareerSlotsRemove_" + id)
	check(ouverte, "Confirmation de la suppression ciblée ouverte depuis l’Accueil")
	if not ouverte: return
	var confirmer := noeud("CareerSlotsConfirmOk") as Button
	check(confirmer != null and not confirmer.disabled, "La confirmation en place propose la suppression")
	if confirmer == null or confirmer.disabled: return
	await process_frame
	confirmer.grab_focus()
	check(root.gui_get_focus_owner() == confirmer, "La suppression peut être confirmée au clavier")
	var commandes: int = app.bridge.sent_commands.count("career_slots")
	for appui: bool in [true, false]:
		var entree := InputEventKey.new()
		entree.keycode = KEY_ENTER
		entree.pressed = appui
		root.push_input(entree, true)
	var envoyee: bool = app.bridge.sent_commands.count("career_slots") == commandes + 1
	check(envoyee, "Entrée envoie exactement une demande de suppression")
	if not envoyee or not await attendre(func() -> bool: return not app.waiting, "Réponse à la suppression ciblée"): return
	var reste: Array = app.bridge.career_slots.get("saved", [])
	check(app.bridge.last_response_ok and reste.size() == 1 and str(reste[0].id) == str(gardees[0].id) and noeud(ouverture) != null and noeud("CareerSlotsOpen_" + id) == null, "L'emplacement demandé a disparu et l'autre est encore accessible")
	check(identite_carriere(app.model) == identite_active and date_carriere() == date_active, "La suppression conserve la carrière active et sa progression")
	page = noeud("AccueilCarrieres")
	check(page != null and page.get_instance_id() == page_id, "La suppression conserve la page Mes carrières")
	var focus := root.gui_get_focus_owner() as Button
	check(focus != null and not focus.disabled and focus.is_visible_in_tree() and str(focus.name) in [ouverture, "AccueilRetour"], "Le clavier reprend sur l'ouverture restante ou sur le retour Accueil")

func tester_accueil_et_creation() -> void:
	if not await creer_carriere(0): return
	var premiere_identite := identite_carriere(app.model)
	var premiere_date := date_carriere()
	app._navigate("Accueil")
	if not await ouvrir_liste(): return
	check(presser("AccueilRetour"), "Retour depuis la première ouverture de Mes carrières")
	if not await attendre(func() -> bool: return not app.waiting, "Accueil disponible sans lecture en cours"): return
	if not await refus_nouvelle_carriere(): return
	await process_frame
	var liste := await ouvrir_liste()
	check(app.route == "Accueil" and liste and app._has_career(), "Point 9 · consulter la liste après un refus ne lance aucune création")
	if not liste or app.waiting: return
	var lancee := presser("CareerSlotsNew")
	check(lancee, "Nouvelle carrière demandée depuis Mes carrières")
	if not lancee: return
	app._render(false)
	if not await attendre(func() -> bool: return not app.waiting, "Le rangement reçoit sa réponse après reconstruction de la page"): return
	var en_creation: bool = app.route == "Création" and app.bridge.last_response_ok and not app._has_career()
	check(en_creation, "Point 5 · la demande de nouvelle carrière aboutit malgré la reconstruction")
	if not en_creation: return
	var rangees: Array = app.bridge.career_slots.get("saved", [])
	check(rangees.size() == 1, "La première carrière Monde a été rangée une fois")
	if rangees.size() != 1: return
	var premier_id := str(rangees[0].id)
	var club := str(rangees[0].club)
	await filtre_rivaux()
	if not await creer_carriere(0): return
	var deuxieme_identite := identite_carriere(app.model)
	check(not premiere_identite.is_empty() and not deuxieme_identite.is_empty() and premiere_identite != deuxieme_identite, "Deux créations du même club ont deux identités persistantes")
	var avancee: bool = app._command("advance_day", {"fromDate": date_carriere()})
	check(avancee, "La seconde carrière du même club avance d'une journée")
	if not avancee or not await attendre(func() -> bool: return not app.waiting, "Réponse à l'avance de la deuxième carrière"): return
	var deuxieme_date := date_carriere()
	var progressions_distinctes: bool = app.bridge.last_response_ok and not premiere_date.is_empty() and deuxieme_date > premiere_date
	check(progressions_distinctes, "Les deux carrières du même club ont des progressions distinctes")
	if not progressions_distinctes or not await Flow.settle_club_meetings(app, self, check): return
	app._navigate("Accueil")
	if not await ouvrir_liste(): return
	var deuxieme_rangee := presser("CareerSlotsNew")
	check(deuxieme_rangee, "Rangement de la deuxième carrière depuis Mes carrières")
	if not deuxieme_rangee or not await attendre(func() -> bool: return not app.waiting, "Réponse au deuxième rangement"): return
	rangees = app.bridge.career_slots.get("saved", [])
	var deuxiemes := rangees.filter(func(entree: Dictionary) -> bool: return str(entree.id) != premier_id)
	var meme_club: bool = rangees.size() == 2 and deuxiemes.size() == 1 and str(deuxiemes[0].club) == club
	check(app.bridge.last_response_ok and app.route == "Création" and meme_club, "Deux emplacements du même club sont disponibles ensemble")
	if not meme_club: return
	var deuxieme_id := str(deuxiemes[0].id)
	if not await creer_carriere(1): return
	if not await ouverture_emplacement(deuxieme_id, deuxieme_identite, deuxieme_date): return
	rangees = app.bridge.career_slots.get("saved", [])
	var autres := rangees.filter(func(entree: Dictionary) -> bool: return str(entree.id) != premier_id)
	check(rangees.size() == 2 and autres.size() == 1, "La première carrière et celle qui vient d'être rangée restent disponibles")
	if rangees.size() != 2 or autres.size() != 1: return
	var a_supprimer := str(autres[0].id)
	if await ouverture_suivie_de_coupure(premier_id, deuxieme_identite, premiere_identite, premiere_date):
		await suppression_ciblee(a_supprimer, premiere_identite, premiere_date)

func tester_intro_moteur_absent() -> void:
	var node_path := OS.get_environment("CD_NODE_EXECUTABLE")
	var intro_mode := OS.get_environment("CD_GODOT_INTRO_MODE")
	var intro_enabled := OS.get_environment("CD_GODOT_INTRO")
	OS.set_environment("CD_NODE_EXECUTABLE", OS.get_environment("CD_GODOT_DATA_DIR").path_join("moteur-absent"))
	OS.set_environment("CD_GODOT_INTRO_MODE", "courte")
	OS.set_environment("CD_GODOT_INTRO", "1")
	var demarrage: Control = load("res://main.tscn").instantiate()
	root.add_child(demarrage)
	var intro := demarrage.get_node_or_null("IntroSequence")
	check(demarrage.connection_error and not demarrage.waiting, "14. Le pont a signalé l'absence du moteur au démarrage")
	check(intro != null and bool(intro.get("_closing")), "14. L'intro se ferme dès le refus synchrone")
	demarrage.free()
	OS.set_environment("CD_NODE_EXECUTABLE", node_path)
	OS.set_environment("CD_GODOT_INTRO_MODE", intro_mode)
	OS.set_environment("CD_GODOT_INTRO", intro_enabled)

func _ouvrir_options_mesure() -> void:
	app.club_division = "elite"
	app.management_ui["creation_selection"] = 0
	app.management_ui["creation_step"] = "carriere"
	app._navigate("Création")

func _interrompre_mesure() -> void:
	check(app.waiting and app.last_command == "league_benchmark", "13. Une première mesure est en cours")
	app.bridge._transport_error("Interruption du banc d'essai (recette)")

func tester_reconnexion_mesure() -> void:
	_ouvrir_options_mesure()
	var choix := noeud("CreationLeaguePreset_auto") as Button
	check(choix != null and choix.disabled, "13. Selon ton PC attend la première mesure")
	call_deferred("_interrompre_mesure")
	if not await attendre(func() -> bool: return app.connection_error and not app.waiting, "13. Le pont signale l'interruption"): return
	check(not app.management_ui.has(LeagueDetail.REQUESTED), "13. Une mesure interrompue peut être redemandée")
	app._clear_dialogs()
	app._navigate("Accueil")
	var reconnectee := presser("EntryReconnect")
	check(reconnectee, "13. Réessayer la connexion est disponible à l’Accueil")
	if not reconnectee: return
	if not await attendre(func() -> bool: return not app.connection_error and not app.waiting, "13. Le moteur s'est reconnecté"): return
	_ouvrir_options_mesure()
	# Passer par la file des appels différés qui envoie la mesure à la fin de la construction.
	await process_frame
	check(app.last_command == "league_benchmark", "13. Les Options ont redemandé une mesure")
	if app.last_command != "league_benchmark": return
	await attendre(func() -> bool:
		var auto := noeud("CreationLeaguePreset_auto") as Button
		return auto != null and not auto.disabled and not LeagueDetail.benchmark(app).is_empty(),
		"13. Selon ton PC est disponible après reconnexion")

func tester_refus_premiers_pas() -> void:
	var sous_profil: String = app._profile_path().path_join("guide-recette")
	var obstacle := sous_profil.path_join("guide.json")
	var coach_test: Control = load("res://guide/coach_guide.gd").new()
	coach_test.profile.load_profile(sous_profil)
	var resultat := DirAccess.make_dir_recursive_absolute(obstacle)
	check(resultat == OK, "22. La destination du guide est un dossier et refuse le remplacement")
	if resultat != OK:
		coach_test.free()
		return
	var vrai_coach: Control = app.coach
	app.coach = coach_test
	var page: Control = PreferencesEntree.page(app, app.user_preferences)
	app.coach = vrai_coach
	app.add_child(page)
	var choix := page.find_child("PreferencesPremiersPas", true, false) as CheckButton
	var erreur := page.find_child("PreferencesError", true, false) as Label
	check(choix != null and choix.button_pressed, "22. Premiers pas est coché avant le refus")
	if choix != null and erreur != null:
		var avant: Dictionary = coach_test.profile.data.duplicate(true)
		choix.button_pressed = false
		check(coach_test.profile.data == avant and choix.button_pressed, "22. Le refus conserve la valeur et rétablit la case")
		check(erreur.visible and not erreur.text.is_empty() and erreur.text.contains(coach_test.profile.last_error), "22. Les Réglages affichent le refus d'écriture du guide")
		check(not coach_test.profile.last_error.is_empty() and DirAccess.dir_exists_absolute(obstacle), "22. L'écriture a été refusée et la destination est intacte")
		if DirAccess.remove_absolute(obstacle) == OK:
			choix.button_pressed = false
			var recharge: RefCounted = load("res://guide/guide_profile.gd").new()
			recharge.load_profile(sous_profil)
			check(not choix.button_pressed and not erreur.visible and recharge.data.get("premiers_pas", {}).get("fin") == "masque", "22. Le même choix est enregistré lorsqu'on réessaie sans l'obstacle")
		else:
			check(false, "22. L'obstacle de recette peut être retiré")
	else:
		check(false, "22. Les Réglages comportent la case et la ligne d'erreur")
	page.free()
	coach_test.free()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	tester_intro_moteur_absent()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	if await attendre(func() -> bool: return not app.waiting and not app.model.is_empty(), "Premier modèle du moteur reçu"):
		await tester_reconnexion_mesure()
		tester_refus_premiers_pas()
		await tester_accueil_et_creation()
	app.bridge.stop()
	print("ENTREE REGRESSIONS ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
