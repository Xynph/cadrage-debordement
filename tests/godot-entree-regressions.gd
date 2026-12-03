extends SceneTree
## Accueil et création. Les carrières et leurs emplacements passent par le vrai moteur Monde.
const Flow = preload("helpers/contextual_flow.gd")
const Lignes = preload("res://ui/creation_lignes.gd")
const LeagueDetail = preload("res://ui/league_detail_view.gd")
const PreferencesEntree = preload("res://ui/preferences_dialog.gd")
const ImmersiveDialogs = preload("res://ui/immersive08/dialogs.gd")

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
	var erreurs: Array[String] = []
	var lire := func(slots: Dictionary) -> void: reponses.append(slots)
	var signaler := func(message: String) -> void: erreurs.append(message)
	app.bridge.career_slots_changed.connect(lire)
	app.bridge.command_failed.connect(signaler)
	var ouverte := presser("EntryCareerSlots")
	check(ouverte, "Mes carrières s'ouvre depuis l'Accueil")
	var page := noeud("AccueilCarrieres")
	var id := page.get_instance_id() if page != null else 0
	var retour := noeud("AccueilRetour") as Button
	if retour != null: retour.grab_focus()
	var focus_id := retour.get_instance_id() if retour != null and retour.has_focus() else 0
	if ouverte:
		await attendre(func() -> bool: return not app.waiting and (not reponses.is_empty() or not erreurs.is_empty()),
			"Fin de la lecture des carrières")
	app.bridge.career_slots_changed.disconnect(lire)
	app.bridge.command_failed.disconnect(signaler)
	if not ouverte: return false
	check(erreurs.is_empty() and reponses.size() == 1 and reponses[0].get("active") is Dictionary, "Une seule réponse de liste avec la carrière active")
	check(app.bridge.sent_commands.count("career_slots") == nb + 1 and not app.waiting, "Point 5 · une ouverture ne redemande pas la liste")
	page = noeud("AccueilCarrieres")
	var focus := root.gui_get_focus_owner()
	check(page != null and page.get_instance_id() == id and focus != null and focus.get_instance_id() == focus_id,
		"Point 5 · le retour moteur conserve la page et son focus")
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

func tester_fermeture_pendant_ajustement() -> void:
	var fenetre := AcceptDialog.new()
	fenetre.dialog_text = "Ajustement de recette"
	ImmersiveDialogs.prepare(fenetre, 420, Color.WHITE)
	app.add_child(fenetre)
	fenetre.confirmed.connect(fenetre.queue_free)
	ImmersiveDialogs.show_centered(fenetre, Vector2i(420, 160))
	var id := fenetre.get_instance_id()
	check(fenetre.visible and fenetre.is_embedded(), "La fenêtre intégrée est ouverte pour l'ajustement")
	var fermer := func() -> void: fenetre.get_ok_button().pressed.emit()
	# L'ajustement différé attend deux images. Fermer après la première, quel que soit l'ordre des signaux.
	await process_frame
	fermer.call_deferred()
	await process_frame
	check(not is_instance_id_valid(id), "La fenêtre est libérée avant la reprise de son ajustement")

func derniere_route() -> String:
	var historique: Array = app.navigation_controller.history
	return str(historique.back().get("route", "")) if not historique.is_empty() else ""

func date_carriere() -> String:
	return str(app.model.get("meta", {}).get("calendarToday", ""))

func ouverture_emplacement(id: String, date: String) -> bool:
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
	var bonne_carriere := date_carriere() == date
	check(bonne_carriere, "La carrière demandée reprend à sa propre date parmi les deux du même club")
	if not await attendre(func() -> bool: return derniere_route() == "Réception", "La Réception est ajoutée à l'historique"): return false
	var taille: int = app.navigation_controller.history.size()
	var retour: bool = app.navigation_controller.revenir()
	check(taille == 1 and not retour and app.route == "Réception", "Point 15 · Précédent ne reprend pas les écrans de l'autre carrière")
	return reprise and bonne_carriere and taille == 1 and not retour and app.route == "Réception"

func presser_entree() -> void:
	for enfoncee: bool in [true, false]:
		var touche := InputEventKey.new()
		touche.keycode = KEY_ENTER
		touche.physical_keycode = KEY_ENTER
		touche.pressed = enfoncee
		root.push_input(touche, true)

func supprimer_carriere_au_clavier(id: String) -> void:
	app._navigate("Accueil")
	if not await ouvrir_liste(): return
	await process_frame
	var nom := "CareerSlotsRemove_" + id
	var supprimer := noeud(nom) as Button
	var disponible := supprimer != null and not supprimer.disabled and supprimer.is_visible_in_tree()
	check(disponible, "Point 5 · la carrière Monde rangée peut être supprimée")
	if not disponible: return
	supprimer.grab_focus()
	presser_entree()
	var confirmer := noeud("CareerSlotsConfirmOk") as Button
	check(confirmer != null, "Point 5 · Entrée ouvre la confirmation de suppression")
	if confirmer == null: return
	await process_frame
	var nb: int = app.bridge.sent_commands.count("career_slots")
	confirmer.grab_focus()
	presser_entree()
	var envoyee: bool = app.bridge.sent_commands.count("career_slots") == nb + 1
	check(envoyee, "Point 5 · Entrée confirme et envoie une seule suppression")
	if not envoyee or not await attendre(func() -> bool: return not app.waiting, "Point 5 · réponse à la suppression reçue"): return
	check(app.bridge.last_response_ok and noeud(nom) == null and noeud("CareerSlotsConfirm") == null, "Point 5 · la liste ne montre plus la carrière supprimée ni sa confirmation")
	await process_frame
	var retour := noeud("AccueilRetour") as Button
	check(retour != null and not retour.disabled and retour.is_visible_in_tree() and root.gui_get_focus_owner() == retour, "Point 5 · le bouton Accueil a le focus clavier après la suppression")

func tester_accueil_et_creation() -> void:
	if not await creer_carriere(0): return
	await tester_fermeture_pendant_ajustement()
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
	if await ouverture_emplacement(deuxieme_id, deuxieme_date):
		await supprimer_carriere_au_clavier(premier_id)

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
	check(app.waiting and app.last_command == "league_benchmark", "13. La première mesure acceptée est encore en cours")
	app.bridge._transport_error("Interruption du banc d'essai (recette)")

func tester_refus_mesure() -> bool:
	var refus: Array[String] = []
	var alertes: Array[int] = []
	var signaler := func(message: String) -> void:
		if app.last_command == "league_benchmark": refus.append(message)
	var afficher := func(enfant: Node) -> void:
		var avis := enfant as AcceptDialog
		if avis != null and avis.title == "Ta décision n'a pas été appliquée": alertes.append(avis.get_instance_id())
	app.bridge.command_failed.connect(signaler)
	app.child_entered_tree.connect(afficher)
	var terminee := await verifier_refus_mesure(refus, alertes)
	app.bridge.command_failed.disconnect(signaler)
	app.child_entered_tree.disconnect(afficher)
	return terminee

func verifier_refus_mesure(refus: Array[String], alertes: Array[int]) -> bool:
	var message := "Paramètres de banc d’essai invalides."
	var commandes: int = app.bridge.sent_commands.count("league_benchmark")
	_ouvrir_options_mesure()
	var choix := noeud("CreationLeaguePreset_auto") as Button
	check(choix != null and choix.disabled, "13. Selon ton PC attend la première mesure")
	if not await attendre(func() -> bool: return refus.has(message), "13. Le moteur a refusé la première demande"): return false
	check(not app.connection_error and app.management_ui.has(LeagueDetail.REQUESTED), "13. Un refus moteur conserve la tentative")
	if not await attendre(func() -> bool:
		var options := noeud("CreationCareerOptions")
		return not app.waiting and options != null and options.get_meta("preview_state", "") == "ready",
		"13. L'aperçu du club est reçu après le refus"): return false
	check(fermer_refus() and alertes.size() == 1, "13. Le premier refus affiche une seule alerte et elle est acquittée")
	app._render(false)
	await process_frame
	check(not app.waiting and app.bridge.sent_commands.count("league_benchmark") == commandes + 1,
		"13. Reconstruire les Options ne redemande pas la mesure après un refus")
	var accueil: bool = presser("CreationBackHome") and app.route == "Accueil"
	check(accueil, "13. Retour à l'Accueil après le premier refus")
	var club_choisi: bool = accueil and presser("EntryNewCareer") and presser("CreationClub0")
	# Le choix du club peut demander les défis de départ en différé.
	await process_frame
	if not await attendre(func() -> bool: return not app.waiting, "13. Le choix du club est disponible"): return false
	var rouverte: bool = club_choisi and presser("CreationNext")
	check(rouverte, "13. Les Options sont rouvertes depuis l'Accueil")
	await process_frame
	if not await attendre(func() -> bool: return not app.waiting, "13. Les commandes de réouverture sont terminées"): return false
	check(refus.size() == 2 and refus[1] == message and not app.connection_error and app.management_ui.has(LeagueDetail.REQUESTED),
		"13. Le moteur refuse la seconde demande et conserve la tentative")
	check(fermer_refus(), "13. L'alerte du second refus est acquittée")
	app._render(false)
	await process_frame
	check(not app.waiting and app.bridge.sent_commands.count("league_benchmark") == commandes + 2 and alertes.size() == 2,
		"13. La réouverture ajoute une mesure et une seule alerte malgré la reconstruction")
	return true

func tester_reconnexion_mesure() -> bool:
	if not await tester_refus_mesure(): return false
	# Même envoi qu'une demande de nouvelle mesure, avec une machine simulée de 6 Tio.
	LeagueDetail._send_benchmark(app.get_instance_id(), {"cores": 6144, "memoryGb": 6144.0, "refresh": true})
	var temoin: String = app._profile_path().path_join("mesure-retenue.json")
	if not await attendre(func() -> bool: return FileAccess.file_exists(temoin), "13. Le moteur retient la réponse avant la coupure"): return false
	var mesure: Variant = JSON.parse_string(FileAccess.get_file_as_string(temoin))
	check(mesure is Dictionary and mesure.get("ok", false) and mesure.get("payload", {}).get("memoryGb") == 4096
		and mesure.get("payload", {}).get("cores") == 4096, "13. Le moteur accepte les deux valeurs bornées à 4 096")
	call_deferred("_interrompre_mesure")
	if not await attendre(func() -> bool: return app.connection_error and not app.waiting, "13. Le pont signale l'interruption"): return false
	check(not app.management_ui.has(LeagueDetail.REQUESTED), "13. Une mesure interrompue peut être redemandée")
	app._clear_dialogs()
	app._navigate("Accueil")
	var reconnectee := presser("EntryReconnect")
	check(reconnectee, "13. Réessayer la connexion est disponible à l’Accueil")
	if not reconnectee: return false
	if not await attendre(func() -> bool: return not app.connection_error and not app.waiting, "13. Le moteur s'est reconnecté"): return false
	_ouvrir_options_mesure()
	# Passer par la file des appels différés qui envoie la mesure à la fin de la construction.
	await process_frame
	check(app.last_command == "league_benchmark", "13. Les Options ont redemandé une mesure")
	if app.last_command == "league_benchmark":
		await attendre(func() -> bool:
			var auto := noeud("CreationLeaguePreset_auto") as Button
			return auto != null and not auto.disabled and not LeagueDetail.benchmark(app).is_empty(),
			"13. Selon ton PC est disponible après reconnexion")
	return true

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
	root.gui_embed_subwindows = true
	tester_intro_moteur_absent()
	var chemin_moteur := "native_engine/worker_path"
	var moteur_normal: Variant = ProjectSettings.get_setting(chemin_moteur, ProjectSettings.globalize_path("res://../engine/worker.cjs"))
	ProjectSettings.set_setting(chemin_moteur, ProjectSettings.globalize_path("res://../../tests/helpers/entree-banc-worker.cjs"))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	ProjectSettings.set_setting(chemin_moteur, moteur_normal)
	app.timer.stop()
	var moteur_normal_connecte := false
	if await attendre(func() -> bool: return not app.waiting and not app.model.is_empty(), "Premier modèle du moteur reçu"):
		moteur_normal_connecte = await tester_reconnexion_mesure()
	app._clear_dialogs()
	# Une sortie anticipée du banc de mesure ne doit pas laisser son moteur de recette traiter les carrières.
	if not moteur_normal_connecte or app.waiting or app.connection_error:
		app.free()
		app = load("res://main.tscn").instantiate()
		root.add_child(app)
		app.timer.stop()
		moteur_normal_connecte = await attendre(func() -> bool: return not app.waiting and not app.model.is_empty(),
			"Premier modèle du moteur normal reçu avant les tests de carrière")
	if moteur_normal_connecte:
		tester_refus_premiers_pas()
		await tester_accueil_et_creation()
	app.bridge.stop()
	print("ENTREE REGRESSIONS ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
