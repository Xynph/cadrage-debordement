extends SceneTree

const Board = preload("res://ui/contextual/board_room_view.gd")
const Finance = preload("res://ui/immersive08/finance_canvas.gd")
const Flow = preload("helpers/contextual_flow.gd")
const G = preload("res://ui/game_skin.gd")
const Negotiation = preload("res://ui/contract_negotiation.gd")
const Preferences = preload("res://ui/preferences_dialog.gd")
const ProjectionSalaires = preload("res://ui/immersive08/projection.gd")
const Selections = preload("res://ui/selections_visuel.gd")
const PERIODES := ["weekly", "monthly", "annual"]
const UNITES := ["/sem.", "/mois", "/an"]
const UNITES_LONGUES := ["par semaine", "par mois", "par an"]
const FACTEURS := [1.0, 52.0 / 12.0, 52.0]
const SAISIES := [12300, 53400, 640000]
const SALAIRES_HEBDO := [12300, 12323, 12308]
## L’atelier de préparation saisit par semaine, au pas de 100 €.
const HYPOTHESES_HEBDO := [12300, 12400, 12500]

var app: Control
var echecs: Array[String] = []
var controles := 0
var periode := 0

func _initialize() -> void:
	executer.call_deferred()

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		var erreur := "%s · %s" % [PERIODES[periode], message]
		echecs.append(erreur)
		printerr("ÉCHEC ", erreur)

func stabiliser() -> void:
	for image in 6:
		await process_frame

func attendre_moteur() -> bool:
	var limite := Time.get_ticks_msec() + 30000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite:
		await process_frame
	app.timer.stop()
	await stabiliser()
	var ok: bool = not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok
	verifier(ok, "Réponse du moteur : %s · %s" % [app.last_command, app.last_error])
	return ok

func nom(id: String) -> Control:
	return app.find_child(id, true, false) as Control

func textes(zone: Node) -> Array[String]:
	var resultat: Array[String] = []
	if zone == null:
		return resultat
	for enfant in [zone] + zone.find_children("*", "Control", true, false):
		if not (enfant as Control).is_visible_in_tree():
			continue
		if enfant is Label or enfant is Button:
			resultat.append(enfant.text)
		elif enfant is SpinBox:
			resultat.append(enfant.suffix)
	return resultat

func montant(hebdomadaire: Variant) -> String:
	return G.euros(roundi(float(hebdomadaire) * float(FACTEURS[periode]) / 100.0) * 100)

func valeur_et_unite(zone: Node, hebdomadaire: Variant, ecran: String) -> void:
	var affiches := textes(zone)
	var attendu := montant(hebdomadaire)
	var bloc := " · ".join(affiches).to_lower()
	verifier(affiches.any(func(t: String): return t == attendu or t.begins_with(attendu + " ")), "%s : montant %s dans %s" % [ecran, attendu, bloc])
	verifier(bloc.replace("/ ", "/").contains(UNITES[periode]) or bloc.contains(UNITES_LONGUES[periode]), "%s : unité %s dans %s" % [ecran, UNITES[periode], bloc])
	sans_unite_hebdo(bloc, ecran)

func sans_unite_hebdo(bloc: String, ecran: String) -> void:
	if periode == 0:
		return
	var normalise := bloc.to_lower().replace("/ ", "/")
	verifier(not normalise.contains("/sem") and not normalise.contains("par semaine"), "%s : aucune unité salariale hebdomadaire dans %s" % [ecran, bloc])

func choisir_periode() -> bool:
	# La fenêtre réelle applique le réglage puis redessine l'écran qui était ouvert.
	var reglage := Preferences.open(app, app.user_preferences)
	var choix := reglage.find_child("PreferencesSalaryPeriod", true, false) as OptionButton if reglage != null else null
	verifier(choix != null and choix.item_count == 3, "Les trois périodes figurent dans les réglages")
	if choix == null or choix.item_count != 3:
		return false
	choix.select(periode)
	choix.item_selected.emit(periode)
	reglage.confirmed.emit()
	await stabiliser()
	verifier(str(app.user_preferences.data.salary_period) == PERIODES[periode], "Réglage enregistré")
	return true

func ouvrir_finances(onglet: String) -> void:
	app.management_ui[Finance.KEY] = onglet
	app.management_ui[Finance.WAGES_SCOPE_KEY] = false
	app._navigate("Finances", false)
	await stabiliser()
	verifier(nom("ImmersiveFinance") != null, "Finances ouvertes · " + onglet)

func finances() -> void:
	var finance: Dictionary = app.model.get("clubLife", {}).get("clubStrategy", {}).get("finance", {})
	var masse: Dictionary = ProjectionSalaires.payroll(app.model)
	# La synthèse a déjà été ouverte avant le changement dans Préférences.
	verifier(app.route == "Finances" and app.management_ui[Finance.KEY] == "summary", "La synthèse reste ouverte au changement du réglage")
	for onglet: String in ["summary", "budget"]:
		if onglet == "budget":
			await ouvrir_finances(onglet)
		var allocation := nom("FinanceAllocation")
		var attendu: String = montant(-float(finance.get("weeklyWages", 0))) + " " + UNITES[periode]
		var affiches := textes(allocation)
		verifier(attendu in affiches, "%s : répartition des salaires %s" % [onglet, attendu])
		if onglet == "summary":
			var titre_joueurs := "dont joueurs " + str(UNITES[periode])
			verifier(montant(masse.players_weekly) in affiches and titre_joueurs in affiches, "Synthèse : montant et unité de la sous-ligne joueurs")
		else:
			valeur_et_unite(nom("FinancePlayersPayroll"), masse.players_weekly, "Budget · masse des joueurs")
			var budget: Variant = finance.get("budget")
			if budget is Dictionary:
				valeur_et_unite(nom("FinanceSeasonBudgetPayroll"), float(budget.get("masseSalariale", 0)) / 52.0, "Budget de saison · masse des joueurs")
		var debit := "−" + G.euros(finance.get("weeklyWages", 0))
		verifier(debit in textes(nom("FinanceDue")), "%s : l’échéance datée reste un débit de %s" % [onglet, debit])
	await ouvrir_finances("transfers")
	valeur_et_unite(nom("FinanceTransferPayroll"), masse.players_weekly, "Finances · Transferts")
	await ouvrir_finances("wages")
	var titre := nom("FinanceSort_salary") as Button
	var titre_salaire := titre.text.to_lower() if titre != null else ""
	verifier(titre_salaire.begins_with(UNITES_LONGUES[periode]), "Finances · en-tête des salaires : " + titre_salaire)
	sans_unite_hebdo(titre_salaire, "Finances · en-tête des salaires")
	var plus_haut := 0.0
	for joueur: Dictionary in app.model.get("squad", []):
		plus_haut = maxf(plus_haut, float(joueur.get("salary", 0)))
	verifier(plus_haut > 0.0 and montant(plus_haut) in textes(nom("FinanceWageRows")), "Finances · montant du plus haut salaire du club")

func conseil() -> void:
	# Monte la vraie scène du Conseil avec le modèle Monde, même hors rendez-vous obligatoire.
	var salle := Board.new()
	salle.director = app.contextual_director
	root.add_child(salle)
	salle.size = Vector2(root.size)
	salle.update_frame(app.model)
	await stabiliser()
	var finance: Dictionary = app.model.get("clubLife", {}).get("clubStrategy", {}).get("finance", {})
	var salaires := salle.find_child("BoardFinance_weeklyWages", true, false) as Button
	valeur_et_unite(salaires, finance.get("weeklyWages", 0), "Conseil · salaires")
	if salaires != null:
		salaires.pressed.emit()
		await stabiliser()
		var moyens := salle.find_child("BoardRoomWindow", true, false)
		verifier(moyens != null, "Conseil : détail des moyens ouvert")
		if moyens != null:
			var legende: String = montant(finance.get("weeklyWages", 0)) + " " + UNITES[periode] + " salaires"
			var libelles := PackedStringArray()
			for barre in moyens.find_children("*", "Control", true, false):
				if barre.get_meta("semantic_role", "") == "barre_empilee":
					libelles.append((barre as Control).tooltip_text)
			verifier(" · ".join(libelles).contains(legende), "Conseil : légende salariale du graphique · " + legende)
			var fermer := moyens.find_child("BoardRoomWindowClose", true, false) as Button
			if fermer != null:
				fermer.pressed.emit()
	salle.queue_free()
	await stabiliser()

func club() -> void:
	app.management_ui["immersive08_club_tab"] = "overview"
	app._navigate("Club", false)
	await stabiliser()
	var lien := nom("ClubWagesLink")
	verifier(lien != null, "Club : salaires et cotisations présents")
	if lien == null:
		return
	var attendus := textes(lien.get_parent()).filter(func(t: String): return t.begins_with("Salaires et cotisations · "))
	var ligne: String = attendus[0] if not attendus.is_empty() else ""
	var masse: Dictionary = ProjectionSalaires.payroll(app.model)
	verifier(ligne.contains(montant(masse.charge_weekly)), "Club : montant des salaires et cotisations · " + ligne)
	verifier(ligne.contains(UNITES[periode]) or ligne.contains(UNITES_LONGUES[periode]), "Club : unité des salaires et cotisations · " + ligne)
	sans_unite_hebdo(ligne, "Club · salaires et cotisations")

func recrutement() -> void:
	app.management_ui.market.immersive_tab = 1
	app.management_ui.market.position = "Tous"
	app._navigate("Recrutement", false)
	await stabiliser()
	var entete := nom("MarketSort_Salaire") as Button
	var titre := entete.text.to_lower().replace("/ ", "/") if entete != null else ""
	verifier(titre.contains(UNITES[periode]), "Recrutement · en-tête du salaire : " + titre)
	sans_unite_hebdo(titre, "Recrutement · en-tête du salaire")
	var tableau := nom("ImmersiveMarketRows")
	if tableau == null:
		verifier(false, "Recrutement : tableau présent")
		return
	var pistes := {}
	for joueur: Dictionary in app.model.get("market", []):
		pistes[str(joueur.id)] = joueur
	var lignes := 0
	for ligne in tableau.find_children("MarketPlayer_*", "Button", false, false):
		var joueur: Dictionary = pistes.get(str(ligne.get_meta("player_id", "")), {})
		var salaire: Variant = joueur.get("salary")
		if not (salaire is int or salaire is float):
			continue
		valeur_et_unite(ligne, salaire, "Recrutement · " + str(joueur.name))
		lignes += 1
		if lignes == 3:
			break
	verifier(lignes > 0, "Recrutement : au moins un salaire connu dans le tableau")

func formation() -> void:
	app._navigate("Formation", false)
	await stabiliser()
	var page := nom("ImmersiveAcademy")
	verifier(page != null, "Formation ouverte")
	if page == null:
		return
	var developpement: Dictionary = app.model.get("decisions", {}).get("development", {})
	var jeunes: Array = developpement.get("academy", [])
	var selection := str(app.management_ui.get("immersive_academy", {}).get("player", ""))
	var choisis := jeunes.filter(func(p: Dictionary): return str(p.id) == selection)
	verifier(choisis.size() == 1 and developpement.get("promotionAvailable", false), "Formation : un espoir sélectionné et une place professionnelle")
	if choisis.size() == 1:
		valeur_et_unite(nom("AcademyContractSalary"), choisis[0].get("salary", 0), "Formation · premier contrat")

func selections() -> void:
	# Une offre chiffrée permet de vérifier l'écran même sans poste ouvert au premier jour.
	var international: Dictionary = app.model.get("international", {}).duplicate()
	international.jobs = [{"nation": "france", "name": "France", "salaryMin": 52, "salaryMax": 104}]
	var offres := Selections.offres(app, international, "club")
	root.add_child(offres)
	offres.size = Vector2(root.size)
	await stabiliser()
	var titre := offres.find_child("Tri_salaire", true, false) as Button
	var texte := titre.text.to_lower() if titre != null else ""
	verifier(texte.contains(UNITES[periode]), "Sélections · en-tête des offres : " + texte)
	sans_unite_hebdo(texte, "Sélections · en-tête des offres")
	var fourchette := montant(1000).trim_suffix(" €") + "–" + montant(2000)
	verifier(fourchette in textes(offres), "Sélections · fourchette depuis les k€ annuels : " + fourchette)
	offres.queue_free()
	await stabiliser()

func planification() -> void:
	app._navigate("Préparation", false)
	await stabiliser()
	var ouvrir := nom("PreparationManagerPlanning") as Button
	verifier(ouvrir != null and not ouvrir.disabled, "Préparer la suite accessible depuis Préparation")
	if ouvrir == null or ouvrir.disabled:
		return
	ouvrir.pressed.emit()
	await stabiliser()
	var onglets := nom("PlannerTabs") as TabBar
	verifier(onglets != null, "Préparer la suite : onglets présents")
	if onglets == null:
		return
	onglets.current_tab = 1
	await stabiliser()
	var champ := nom("PlannerSalary") as SpinBox
	var ajouter := nom("PlannerScenarioAdd") as Button
	var joueurs := nom("PlannerCandidate") as OptionButton
	verifier(champ != null and champ.is_visible_in_tree() and ajouter != null and not ajouter.disabled and joueurs != null and joueurs.item_count > 0, "Effectif futur : saisie et joueur disponibles")
	if champ == null or ajouter == null or ajouter.disabled or joueurs == null or joueurs.item_count == 0:
		return
	# La saisie de l’hypothèse reste hebdomadaire (sa conversion touche l’argent : lot séparé).
	champ.get_line_edit().text = str(HYPOTHESES_HEBDO[periode])
	champ.apply()
	verifier(champ.value == float(HYPOTHESES_HEBDO[periode]), "Effectif futur : saisie hebdomadaire retenue")
	ajouter.pressed.emit()
	if not await attendre_moteur():
		return
	var joueur_id := str(app.management_ui.get("planning_ui", {}).get("candidate", ""))
	verifier(app.last_command == "manager_plan_scenario", "Effet réel du bouton Ajouter ou remplacer")
	var planning: Dictionary = app.model.get("managerPlanning", {})
	var operations: Array = planning.get("settings", {}).get("scenario", [])
	var attendues := operations.filter(func(op: Dictionary): return str(op.get("playerId", "")) == joueur_id)
	var hebdo := int(attendues[0].get("salary", -1)) if attendues.size() == 1 else -1
	verifier(hebdo == HYPOTHESES_HEBDO[periode], "Effectif futur : moteur reçoit %s € hebdo (reçu %d, joueur %s, hypothèses %s)" % [HYPOTHESES_HEBDO[periode], hebdo, joueur_id, str(operations)])
	var bloc := " · ".join(textes(nom("ManagerPlanning")))
	verifier(bloc.contains(montant(HYPOTHESES_HEBDO[periode]) + " " + UNITES[periode]), "Effectif futur : salaire enregistré réaffiché dans l’unité choisie")

func prolongation() -> void:
	app._navigate("Effectif", false)
	await stabiliser()
	var joueur := {}
	for candidat: Dictionary in app.model.get("squad", []):
		if candidat.get("renewal", {}).get("available", false):
			joueur = candidat
			break
	verifier(not joueur.is_empty(), "Prolongation : un joueur peut négocier")
	if joueur.is_empty():
		return
	Negotiation.open(app, joueur, false)
	await stabiliser()
	var offre := app.get_node_or_null("ContractOffer") as ConfirmationDialog
	verifier(offre != null and offre.visible, "Fenêtre de prolongation ouverte")
	if offre == null:
		return
	var roles: Dictionary = joueur.renewal.get("roles", {})
	var bouton_role := offre.find_child("NegoRole_" + str(roles.get("attendu", "")), true, false) as Button
	if bouton_role == null:
		var boutons := offre.find_children("NegoRole_*", "Button", true, false)
		if not boutons.is_empty():
			bouton_role = boutons[0] as Button
	if bouton_role != null:
		bouton_role.pressed.emit()
		await stabiliser()
	var champ := offre.find_child("OfferSalary", true, false) as SpinBox
	verifier(champ != null and champ.is_visible_in_tree(), "Champ salarial visible dans la négociation")
	if champ != null:
		verifier(champ.suffix == "€ " + UNITES[periode], "Prolongation · unité du champ : " + champ.suffix)
		champ.get_line_edit().text = str(SAISIES[periode])
		champ.apply()
		await stabiliser()
		var ligne := offre.find_child("NegoLigneSalaire", true, false)
		valeur_et_unite(ligne, SALAIRES_HEBDO[periode], "Prolongation · proposition")
	offre.canceled.emit()
	await stabiliser()

func finir() -> void:
	print("SALAIRES_AFFICHAGE %d contrôles, %d échec(s)" % [controles, echecs.size()])
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)

func executer() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if not await attendre_moteur():
		finir()
		return
	var texte := FileAccess.get_file_as_string(OS.get_environment("CD_SALAIRES_CARRIERE"))
	var importe: bool = not texte.is_empty() and app._command("import", {"text": texte})
	verifier(importe, "Import de la carrière Monde")
	if not importe or not await attendre_moteur():
		finir()
		return
	verifier(app.model.get("meta", {}).get("edition") == "world-champ", "Carrière world-champ active")
	if not await Flow.settle_club_meetings(app, self, verifier):
		finir()
		return
	for index in PERIODES.size():
		periode = index
		await ouvrir_finances("summary")
		if not await choisir_periode():
			break
		await finances()
		await conseil()
		await club()
		await recrutement()
		await formation()
		await selections()
		await planification()
		await prolongation()
	finir()
