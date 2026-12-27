extends SceneTree
## Fiche d'une sélection nationale : de vrais clics (souris) sur le vrai écran, puis lecture de l'écran d'arrivée.
## Convoqués → Disponibilités (et retour), pastilles de compétition et BILAN → la bonne édition, classement mondial
## cliquable avec la nation de départ mise en avant. Carrière Monde réelle ; résultats et convocations posés sur la
## seule projection affichée (aucune écriture de carrière).
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)

func settle() -> void:
	for index in 8: await process_frame
	# La fiche d'une sélection demande son XV au moteur (lecture seule) : on attend la réponse et le rendu qui suit.
	if app != null and not app.model.is_empty() and app.waiting:
		var until := Time.get_ticks_msec() + 45000
		while app.waiting and Time.get_ticks_msec() < until: await process_frame
		for index in 8: await process_frame

func pret() -> bool:
	var until := Time.get_ticks_msec() + 45000
	while (app.waiting or app.model.is_empty()) and app.last_error.is_empty() and Time.get_ticks_msec() < until:
		await process_frame
	await settle()
	return not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok

func nomme(id: String) -> Control:
	var n := app.find_child(id, true, false) as Control
	return n if n != null and not n.is_queued_for_deletion() and n.is_visible_in_tree() else null

func vers_vue(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)

func reel(c: Control) -> Rect2:
	return root.get_final_transform() * vers_vue(c)

## Vrai clic : défile jusqu'au contrôle, vérifie qu'il est bien sous la souris, puis appuie et relâche.
func clic(c: Control, libelle: String) -> bool:
	check(c != null, libelle + " : contrôle présent")
	if c == null: return false
	var parent: Node = c.get_parent()
	while parent is Control:
		if parent is ScrollContainer:
			(parent as ScrollContainer).ensure_control_visible(c)
			await settle()
		parent = parent.get_parent()
	var point := vers_vue(c).get_center()
	var bouge := InputEventMouseMotion.new()
	bouge.position = point
	bouge.global_position = point
	root.push_input(bouge, true)
	await process_frame
	var dessus := root.gui_get_hovered_control()
	check(dessus != null and (dessus == c or c.is_ancestor_of(dessus)), "%s : reçoit la souris (dessous : %s)" % [libelle, "rien" if dessus == null else str(dessus.name)])
	for appui in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appui
		e.position = point
		e.global_position = point
		root.push_input(e, true)
		await process_frame
	await settle()
	return true

func touche(code: Key, alt := false) -> void:
	for appui in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.alt_pressed = alt
		e.pressed = appui
		root.push_input(e, true)
		await process_frame
	await settle()

func fiche() -> String:
	var page := nomme("InternationalNationDetails")
	return "" if page == null else str(page.get_meta("nation_id"))

func onglet() -> String:
	var tabs := nomme("InternationalTabs") as TabContainer
	return "" if tabs == null else str(tabs.get_current_tab_control().name)

func fenetre() -> Control:
	var calque := app.get_node_or_null("SelectionsPetiteFenetre") as Control
	return calque if calque != null and not calque.is_queued_for_deletion() else null

func aller_fiche(id: String) -> void:
	if fenetre() != null: load("res://ui/selections_visuel.gd")._fermer_fenetre(app)
	app.management_ui.international_section = "callups"
	if app.management_ui.get("international") is Dictionary: app.management_ui.international.navigation_id = ""
	app._navigate("Sélections")
	await settle()
	app.navigation_controller.open_entity({"kind": "nation", "id": id})
	await settle()
	check(fiche() == id, "Fiche ouverte : " + id)

func editions_de(id: String) -> Array:
	var Fiche = load("res://ui/selections_nation.gd")
	for t: Dictionary in app.model.international.get("teams", []):
		if str(t.get("id", "")) == id: return Fiche.lire(app, t).editions
	return []

## Écran d'arrivée d'une compétition : onglet Compétitions, sans fiche, et l'édition affichée est la bonne.
func verifier_competition(titre: String, edition_id: String, libelle: String) -> void:
	check(fiche().is_empty(), libelle + " : la fiche est quittée")
	check(onglet() == "Compétitions", libelle + " : onglet Compétitions (%s)" % onglet())
	var liste := nomme("InternationalEdition") as OptionButton
	var affiche := "" if liste == null or liste.selected < 0 else liste.get_item_text(liste.selected)
	check(affiche == titre, "%s : édition affichée « %s », attendue « %s » (%s)" % [libelle, affiche, titre, edition_id])

func retour_fiche(id: String, libelle: String) -> void:
	await touche(KEY_LEFT, true)
	check(fiche() == id, "%s : Précédent revient à la fiche %s (obtenu « %s », onglet %s)" % [libelle, id, fiche(), onglet()])

func verifier_convoques(id: String) -> void:
	var joueurs: Array = app.model.squad
	check(joueurs.size() >= 2, "Effectif réel disponible")
	if joueurs.size() < 2: return
	var avant: Variant = app.model.international.get("availability")
	var lignes: Array = []
	for i in 2:
		var nation: String = [id, "ENG"][i]
		lignes.append({"id": joueurs[i].id, "name": joueurs[i].name, "pos": joueurs[i].pos, "nation": nation, "nationName": nation,
			"competitionId": "six-nations-2027", "competitionName": "Tournoi des Six Nations 2027", "from": "2027-01-31", "through": "2027-02-07", "returnDate": "2027-02-08"})
	app.model.international.availability = {"date": "2027-01-31", "clubManaged": true, "absentCount": 2, "nextReturn": "2027-02-08", "horizonDate": "2027-05-01",
		"clubCallupCounts": {id: 1, "ENG": 1}, "positions": [], "players": lignes, "returned": [], "windows": []}
	await aller_fiche(id)
	await clic(nomme("NationChiffreConvoquesLien"), "Tuile Convoqués")
	check(fiche().is_empty(), "Convoqués : la fiche est quittée (reste « %s »)" % fiche())
	check(onglet() == "Disponibilités", "Convoqués : page Disponibilités affichée (%s)" % onglet())
	check(nomme("InternationalAbsence_" + str(joueurs[0].id).replace(":", "_")) != null, "Convoqués : le joueur de la nation est dans la liste")
	check(nomme("InternationalAbsence_" + str(joueurs[1].id).replace(":", "_")) == null, "Convoqués : liste réduite à la nation de la fiche")
	var tous := nomme("Filtre_dispo_tous")
	await clic(tous, "Convoqués : pastille Tous")
	check(nomme("InternationalAbsence_" + str(joueurs[1].id).replace(":", "_")) != null, "Convoqués : « Tous » rend la liste entière")
	await retour_fiche(id, "Convoqués")
	await clic(nomme("InternationalNationDirectory"), "← Sélections après un retour")
	check(fiche().is_empty() and onglet() == "InternationalVueEnsemble", "← Sélections revient à la vue d'ensemble (onglet %s)" % onglet())
	app.model.international.availability = avant

## Le filtre de nation ne vit que pour l'arrivée depuis la fiche (et son retour par Précédent / Suivant) :
## menu, onglets, courrier, priorité du Bureau et recherche montrent la liste entière.
func verifier_filtre_ephemere(id: String) -> void:
	var joueurs: Array = app.model.squad
	if joueurs.size() < 2: return
	var avant: Variant = app.model.international.get("availability")
	var convocations: Variant = app.model.international.get("callups")
	var lignes: Array = []
	for i in 2:
		var nation: String = [id, "ENG"][i]
		lignes.append({"id": joueurs[i].id, "name": joueurs[i].name, "pos": joueurs[i].pos, "nation": nation, "nationName": nation,
			"competitionId": "six-nations-2027", "competitionName": "Tournoi des Six Nations 2027", "from": "2027-01-31", "through": "2027-02-07", "returnDate": "2027-02-08"})
	var dispo := {"date": "2027-01-31", "clubManaged": true, "absentCount": 2, "nextReturn": "2027-02-08", "horizonDate": "2027-05-01",
		"clubCallupCounts": {id: 1, "ENG": 1}, "positions": [], "players": lignes, "returned": [], "windows": []}
	app.model.international.availability = dispo
	app.model.international.callups = []

	await arriver_filtre(id, "Menu")
	await clic(nomme("Nav_Bureau"), "Menu Bureau")
	await clic(nomme("Nav_Sélections"), "Menu Sélections")
	if onglet() != "Disponibilités": await clic(nomme("InternationalTab_availability"), "Menu : onglet Disponibilités")
	liste_entiere(joueurs, "Menu Bureau → Sélections")

	await arriver_filtre(id, "Onglets")
	await clic(nomme("InternationalTab_callups"), "Onglet Convocations")
	await clic(nomme("InternationalTab_availability"), "Onglet Disponibilités")
	liste_entiere(joueurs, "Aller-retour par les onglets")

	await arriver_filtre(id, "Précédent puis Suivant")
	await retour_fiche(id, "Filtre")
	await touche(KEY_RIGHT, true)
	liste_filtree(joueurs, "Suivant")
	# Précédent depuis le menu : France est encore le dernier filtre consulté.
	await clic(nomme("Nav_Bureau"), "Après la fiche : menu Bureau")
	await touche(KEY_LEFT, true)
	liste_filtree(joueurs, "Précédent vers l'arrivée depuis la fiche")

	await clic(nomme("Filtre_dispo_tous"), "Suivant : pastille Tous")
	await retour_fiche(id, "Filtre après Tous")
	await touche(KEY_RIGHT, true)
	# accord de Léo via le directeur, 03/12
	liste_entiere(joueurs, "Suivant après « Tous »")

	await arriver_filtre(id, "Courrier")
	load("res://ui/immersive08/reception_reponses.gd")._open_international(app, {"id": "qa-courrier", "action": "national_callups", "kind": "international_callup"})
	await settle()
	await clic(nomme("InternationalTab_availability"), "Courrier : onglet Disponibilités")
	liste_entiere(joueurs, "Courrier")

	await arriver_filtre(id, "Priorité du Bureau")
	app._navigate("Accueil")
	await settle()
	load("res://ui/immersive08/office.gd").open_priority(app, {"action": "international"})
	await settle()
	liste_entiere(joueurs, "Priorité du Bureau")

	await arriver_filtre(id, "Recherche")
	check(app.navigation_controller.open_search_result({"kind": "menu", "route": "Sélections", "label": "Menu · Sélections internationales"}), "Recherche : résultat ouvert")
	await settle()
	if onglet() != "Disponibilités": await clic(nomme("InternationalTab_availability"), "Recherche : onglet Disponibilités")
	liste_entiere(joueurs, "Recherche")

	await arriver_filtre(id, "Recherche d'une sélection")
	check(app.navigation_controller.open_search_result({"kind": "nation", "id": "ENG", "route": "Sélections"}), "Recherche : sélection ouverte")
	await settle()
	await clic(nomme("InternationalNationDirectory"), "Recherche : ← Sélections")
	if onglet() != "Disponibilités": await clic(nomme("InternationalTab_availability"), "Recherche d'une sélection : onglet Disponibilités")
	liste_entiere(joueurs, "Recherche d'une sélection puis ← Sélections")

	# Aucun joueur du club convoqué : la tuile « 0 » n'est pas un lien.
	app.model.international.availability = dispo.merged({"absentCount": 1, "clubCallupCounts": {"ENG": 1}, "players": [lignes[1]]}, true)
	await aller_fiche(id)
	check(nomme("NationChiffreConvoques") != null and nomme("NationChiffreConvoquesLien") == null, "Tuile « 0 » convoqué : pas cliquable")
	app.model.international.availability = avant
	app.model.international.callups = convocations

func absence(joueur: Dictionary) -> Control:
	return nomme("InternationalAbsence_" + str(joueur.id).replace(":", "_"))

func arriver_filtre(id: String, libelle: String) -> void:
	await aller_fiche(id)
	await clic(nomme("NationChiffreConvoquesLien"), libelle + " : tuile Convoqués")
	liste_filtree(app.model.squad, libelle + " : arrivée depuis la fiche")

func liste_filtree(joueurs: Array, libelle: String) -> void:
	check(onglet() == "Disponibilités" and absence(joueurs[0]) != null and absence(joueurs[1]) == null, "%s : liste réduite à la nation (onglet %s)" % [libelle, onglet()])

func liste_entiere(joueurs: Array, libelle: String) -> void:
	check(onglet() == "Disponibilités" and absence(joueurs[0]) != null and absence(joueurs[1]) != null, "%s : liste entière (onglet %s)" % [libelle, onglet()])

func verifier_pastilles(id: String) -> void:
	await aller_fiche(id)
	var editions := editions_de(id)
	check(editions.size() >= 3, "Au moins trois compétitions sur la fiche (%d)" % editions.size())
	for e: Dictionary in editions:
		var eid := str(e.edition.get("id", ""))
		await aller_fiche(id)
		await clic(nomme("NationCompetition_" + eid.validate_node_name()), "Pastille " + eid)
		verifier_competition(str(e.titre), eid, "Pastille " + eid)
		await retour_fiche(id, "Pastille " + eid)

func verifier_bilan(id: String) -> void:
	await aller_fiche(id)
	var editions := editions_de(id)
	if editions.size() < 2: return
	var deja := editions.any(func(e: Dictionary): return (e.rencontres as Array).any(func(f: Dictionary): return f.get("result") is Dictionary))
	if not deja:
		var carte := nomme("NationChiffreBilan")
		check(carte != null and nomme("NationChiffreBilanLien") == null, "Bilan sans match joué : la tuile n'a pas d'air cliquable")
	# Un résultat posé dans une compétition qui n'est pas la première de la liste.
	var cible: Dictionary = editions[1]
	var f: Dictionary = cible.rencontres[0]
	f.result = {"home": 24, "away": 17}
	await aller_fiche(id)
	# Score de la fiche : le sien d'abord, comme la lettre qui le précède (27/12/2026).
	var chez_soi := str(f.get("homeId", "")) == id
	var rencontre := nomme("NationRencontre_" + str(f.get("id", "")).validate_node_name())
	var attendu := "V 24 – 17" if chez_soi else "D 17 – 24"
	check(rencontre != null and rencontre.find_children("*", "Label", true, false).any(func(l: Label): return l.text == attendu), "Derniers résultats : « %s »" % attendu)
	await clic(nomme("NationChiffreBilanLien"), "Tuile Bilan")
	verifier_competition(str(cible.titre), str(cible.edition.get("id", "")), "Tuile Bilan")
	await retour_fiche(id, "Tuile Bilan")
	f.erase("result")

## Lignes de la petite fenêtre : chaque nation qui a une fiche est cliquable, sans recouvrement, cible ≥ 24 px à 720p.
func verifier_lignes(origine: String, libelle: String) -> Control:
	var calque := fenetre()
	check(calque != null, libelle + " : petite fenêtre ouverte")
	if calque == null: return null
	var iv = load("res://ui/international_view.gd")
	var attendues: Array = (app.model.international.rankings as Array).filter(func(r: Dictionary): return not iv.team_by_id(app.model, str(r.get("nation", ""))).is_empty())
	var boutons: Array = []
	var manquantes := 0
	for r: Dictionary in attendues:
		var b := calque.find_child("ClassementNation_" + str(r.nation).validate_node_name(), true, false) as Button
		if b == null: manquantes += 1
		else: boutons.append(b)
	check(not attendues.is_empty() and manquantes == 0, "%s : chaque nation qui a une fiche est cliquable (%d manquantes sur %d)" % [libelle, manquantes, attendues.size()])
	var petites := 0
	var recouvrements := 0
	for i in boutons.size():
		var r := reel(boutons[i])
		if r.size.x < 23.99 or r.size.y < 23.99: petites += 1
		if i > 0 and r.intersection(reel(boutons[i - 1])).get_area() > 1.0: recouvrements += 1
	check(petites == 0 and recouvrements == 0, "%s : cibles ≥ 24 px (%d trop petites) sans recouvrement (%d)" % [libelle, petites, recouvrements])
	var marques := calque.find_children("ClassementNationRepere", "", true, false)
	if origine.is_empty():
		check(marques.is_empty(), libelle + " : aucune nation mise en avant depuis la vue d'ensemble")
	else:
		var ligne := calque.find_child("ClassementNation_" + origine.validate_node_name(), true, false) as Control
		check(marques.size() == 1 and ligne != null and ligne.get_parent().is_ancestor_of(marques[0]), libelle + " : nation de la fiche mise en avant avec un repère de forme")
		var defile := calque.find_child("SelectionsClassementListe", true, false) as Control
		check(ligne != null and defile != null and defile.get_global_rect().grow(1).encloses(ligne.get_global_rect()), libelle + " : la nation mise en avant est visible dès l'ouverture")
	return calque

func verifier_classement(id: String) -> void:
	await aller_fiche(id)
	await clic(nomme("NationChiffreRangLien"), "Tuile Rang mondial")
	var calque := verifier_lignes(id, "Classement depuis la fiche")
	if calque != null:
		var autre := "NZL" if id != "NZL" else "RSA"
		await clic(calque.find_child("ClassementNation_" + autre, true, false) as Control, "Classement : ligne " + autre)
		check(fenetre() == null and fiche() == autre, "Classement : la ligne ouvre la fiche %s (obtenu « %s »)" % [autre, fiche()])
		await retour_fiche(id, "Classement")
		await clic(nomme("NationChiffreRangLien"), "Tuile Rang mondial (Échap)")
		await touche(KEY_ESCAPE)
		check(fenetre() == null and fiche() == id, "Classement : Échap ferme la petite fenêtre et reste sur la fiche")
	app.management_ui.international.navigation_id = ""
	app.management_ui.international_section = "callups"
	app._navigate("Sélections")
	await settle()
	await clic(nomme("SelectionsClassementMondial"), "Vue d'ensemble : Classement mondial")
	calque = verifier_lignes("", "Classement depuis la vue d'ensemble")
	if calque != null:
		await clic(calque.find_child("ClassementNation_NZL", true, false) as Control, "Vue d'ensemble : ligne NZL")
		check(fenetre() == null and fiche() == "NZL", "Vue d'ensemble : la ligne ouvre la fiche NZL")

## Précédent / Suivant après un aller-retour d'onglet puis l'ouverture d'une nation : l'historique remonte jusqu'au Bureau
## puis redescend jusqu'à la fiche (un onglet choisi sans changer d'écran ne recrée pas d'entrée en boucle).
func verifier_historique_onglets(id: String) -> void:
	if fenetre() != null: load("res://ui/selections_visuel.gd")._fermer_fenetre(app)
	app.management_ui.erase("international_section")
	if app.management_ui.get("international") is Dictionary: app.management_ui.international.navigation_id = ""
	app.navigation_controller.reset()
	app._navigate("Bureau")
	await settle()
	await clic(nomme("Nav_Sélections"), "Historique : menu Sélections")
	await clic(nomme("InternationalTab_availability"), "Historique : onglet Disponibilités")
	await clic(nomme("InternationalTab_callups"), "Historique : onglet Convocations")
	var lien := nomme("OpenNation_" + id)
	if lien == null: lien = nomme("ClassementNation_" + id)
	if lien != null: await clic(lien, "Historique : nation " + id)
	else:
		app.navigation_controller.open_entity({"kind": "nation", "id": id})
		await settle()
	check(fiche() == id, "Historique : fiche ouverte (%s)" % fiche())
	await touche(KEY_LEFT, true)
	check(app.route == "Sélections" and fiche().is_empty(), "Historique : premier Précédent, vue d'ensemble (route %s, fiche « %s »)" % [app.route, fiche()])
	await touche(KEY_LEFT, true)
	check(app.route == "Bureau", "Historique : second Précédent, retour au Bureau (route %s, onglet %s)" % [app.route, onglet()])
	await touche(KEY_RIGHT, true)
	check(app.route == "Sélections" and fiche().is_empty(), "Historique : premier Suivant, vue d'ensemble (route %s)" % app.route)
	await touche(KEY_RIGHT, true)
	check(fiche() == id, "Historique : second Suivant, la fiche (« %s », route %s)" % [fiche(), app.route])
	# Disponibilités ouvertes depuis la vue d'ensemble : l'étape de départ reste dans l'historique.
	await clic(nomme("InternationalNationDirectory"), "Historique : ← Sélections")
	var avant: int = app.navigation_controller.cursor
	load("res://ui/international_availability.gd").open(app)
	await settle()
	check(onglet() == "Disponibilités", "Historique : Disponibilités ouvertes (%s)" % onglet())
	var historique: Array = app.navigation_controller.history
	var rang: int = app.navigation_controller.cursor
	check(rang == avant + 1 and historique[avant].detail.get("section") != "availability", "Historique : l'étape de départ reste distincte des Disponibilités (rang %d après %d)" % [rang, avant])

## Bouton « N convoqués » / « Groupe au complet » de la vue d'ensemble : Précédent revient à la vue d'ensemble puis à
## l'écran d'avant, Suivant redescend jusqu'aux Disponibilités (vraies touches, écran affiché vérifié).
func verifier_historique_convoques() -> void:
	var avant: Variant = app.model.international.get("availability")
	var joueur: Dictionary = app.model.squad[0]
	var ligne := {"id": joueur.id, "name": joueur.name, "pos": joueur.pos, "nation": "FRA", "nationName": "FRA",
		"competitionId": "six-nations-2027", "competitionName": "Tournoi des Six Nations 2027", "from": "2027-01-31", "through": "2027-02-07", "returnDate": "2027-02-08"}
	for cas: Array in [["InternationalCallupsSome", [ligne], "N convoqués"], ["InternationalCallupsNone", [], "Groupe au complet"]]:
		var libelle: String = cas[2]
		app.model.international.availability = {"date": "2027-01-31", "clubManaged": true, "absentCount": (cas[1] as Array).size(), "nextReturn": "2027-02-08", "horizonDate": "2027-05-01",
			"positions": [], "players": cas[1], "returned": [], "windows": []}
		if fenetre() != null: load("res://ui/selections_visuel.gd")._fermer_fenetre(app)
		app.management_ui.erase("international_section")
		if app.management_ui.get("international") is Dictionary: app.management_ui.international.navigation_id = ""
		app.navigation_controller.reset()
		app._navigate("Bureau")
		await settle()
		await clic(nomme("Nav_Sélections"), libelle + " : menu Sélections")
		await clic(nomme(cas[0]), libelle + " : bouton de la vue d'ensemble")
		check(onglet() == "Disponibilités", "%s : Disponibilités affichées (%s)" % [libelle, onglet()])
		for tour in 2:
			await touche(KEY_LEFT, true)
			check(app.route == "Sélections" and onglet() == "InternationalVueEnsemble", "%s : Précédent affiche la vue d'ensemble (route %s, onglet %s)" % [libelle, app.route, onglet()])
			await touche(KEY_LEFT, true)
			check(app.route == "Bureau", "%s : second Précédent affiche le Bureau (route %s, onglet %s)" % [libelle, app.route, onglet()])
			await touche(KEY_RIGHT, true)
			check(app.route == "Sélections" and onglet() == "InternationalVueEnsemble", "%s : Suivant affiche la vue d'ensemble (route %s, onglet %s)" % [libelle, app.route, onglet()])
			await touche(KEY_RIGHT, true)
			check(app.route == "Sélections" and onglet() == "Disponibilités", "%s : second Suivant affiche les Disponibilités (route %s, onglet %s)" % [libelle, app.route, onglet()])
	app.model.international.availability = avant

func run() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	check(await pret(), "Démarrage du vrai moteur")
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102})
	check(await pret(), "Création d’une carrière club Monde")
	if app.model.is_empty() or not app.bridge.last_response_ok:
		await app._close(1)
		return
	check(await load("res://qa_runner.gd").settle_club_meetings(app, self, check), "Rendez-vous d'accueil réglés")
	app.timer.stop()
	root.size = Vector2i(1280, 720)
	await settle()
	await verifier_convoques("FRA")
	await verifier_filtre_ephemere("FRA")
	await verifier_pastilles("FRA")
	await verifier_bilan("FRA")
	await verifier_classement("FRA")
	await verifier_historique_onglets("FRA")
	await verifier_historique_convoques()
	print("NATION_LIENS ", JSON.stringify({"checks": checks, "failures": failures}))
	await app._close(0 if failures.is_empty() else 1)
