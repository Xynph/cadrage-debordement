extends SceneTree
## Écran « Finances » (revue DA du 19/11/2026 ; Synthèse « façon Effectif » du 22/11/2026, option B : cinq tuiles,
## trois colonnes de listes, solde) : verdict en mots, barre d'onglets chiffrés sur tous les onglets (07/12/2026,
## elle remplace la colonne de verdict),
## tout ce qui a l'air cliquable change d'écran / d'onglet, aucune fenêtre ouverte par un clic, aucun or (réservé à
## Continuer), valeurs lues dans les données du club. Carrière world-champ préparée par le .cjs.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")
const Finance = preload("res://ui/immersive08/finance_canvas.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const Mercato = preload("res://ui/immersive08/finance_mercato.gd")
const TABS := ["summary", "cash", "wages", "transfers", "budget", "clubs"]
## Zones cliquables dont le clic doit mener ailleurs (écran ou onglet différent) ; les tris et pages restent sur place.
const PREFIXES := ["FinanceSeasonBudget", "FinanceMetricLink", "FinanceVerdictLink", "FinanceWatch", "FinanceDueRow", "FinanceAllocationRow", "FinanceLedgerRow_", "FinanceCommitmentLink", "FinanceAdjustBudget", "FinanceRecruitment", "FinanceTransferContracts", "FinanceBudgetDecisions", "FinanceTotalLink", "FinanceProjection", "FinanceMargin", "FinancePlayersPayroll", "FinanceForecastWeeks", "FinanceNothingCommitted", "FinanceWagesScope", "FinanceWagesSeasonEnd", "FinanceWagesCount", "FinanceVerdictMargin", "FinanceVerdictAutonomy", "FinanceMetric0", "FinanceMetric2", "FinanceTransfersLeft", "FinanceTransferRow", "FinanceCascade", "FinanceWagesCap", "FinanceTransferLeft", "FinanceTransferBalance", "FinanceTransferEnding", "FinanceTransferReachable", "FinanceTransferPayrollLien", "FinanceTransferMovesLien", "FinancePosteRow", "FinancePosteChercher", "FinancePosteJoueur_", "FinancePosteFins"]
var app: Control
var checks := 0
var failures: Array[String] = []
var proof := OS.get_environment("CD_FINANCES_ARTIFACTS")

func _initialize() -> void: call_deferred("run")
func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: " + message)
func settle() -> void:
	for i in 12: await process_frame
func worker() -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await settle()
func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	await worker()
	check(app.bridge.last_response_ok, "Worker réel " + id + " : " + app.last_error)
func named(id: String) -> Control: return app.body.find_child(id, true, false)
func open_windows() -> Array[String]:
	var found: Array[String] = []
	for node: Node in root.find_children("*", "Window", true, false):
		if (node as Window).visible: found.append(str(node.name))
	return found
## Aplats dorés : fonds de bouton ou de panneau (tous états). Le texte, le contour et l'anneau de focus dorés sont permis.
func gold_used(node: Node) -> int:
	var count := 0
	for control: Node in node.find_children("*", "Control", true, false):
		for style_name: String in ["panel", "normal", "hover", "pressed", "disabled"]:
			var style := (control as Control).get_theme_stylebox(style_name) as StyleBoxFlat
			if style != null and style.bg_color.a > .05 and (style.bg_color.is_equal_approx(Charte.OR) or style.bg_color.is_equal_approx(Charte.OR_VIF)):
				count += 1
				break
	return count

func ouvrir(tab: String) -> void:
	app._clear_dialogs()
	app.management_ui[Finance.KEY] = tab
	app.management_ui[Finance.WAGES_SCOPE_KEY] = false
	app._navigate("Bureau")
	await settle()
	app._navigate("Finances")
	await settle()
## Textes dont la largeur naturelle dépasse leur boîte (le jeu les coupe avec « … »).
func textes_coupes(vue: Node) -> Array[String]:
	var coupes: Array[String] = []
	for noeud: Node in vue.find_children("*", "Label", true, false):
		var l := noeud as Label
		if not l.is_visible_in_tree() or l.text.is_empty() or l.size.x <= 0.0: continue
		var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		if largeur > l.size.x + 1.0: coupes.append("%s (%d dans %d)" % [l.text, int(largeur), int(l.size.x)])
	return coupes
func etat() -> String:
	return "%s|%s|%s" % [app.route, str(app.management_ui.get(Finance.KEY, "")), str(app.management_ui.get(Finance.WAGES_SCOPE_KEY, false))]
func cliquables(tab: String) -> Array[String]:
	var noms: Array[String] = []
	for bouton: Node in app.body.find_children("*", "Button", true, false):
		var nom := str(bouton.name)
		if not (bouton as Button).is_visible_in_tree() or (bouton as Button).disabled: continue
		for prefixe in PREFIXES:
			if nom.begins_with(prefixe) and not (tab == "budget" and nom == "FinanceVerdictLink"):
				noms.append(nom)
				break
	return noms

func run() -> void:
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await worker()
	await command("import", {"text":FileAccess.get_file_as_string(proof.path_join("career.json"))})
	await ContextualFlow.settle_club_meetings(app, self, check)
	var fenetres_avant := open_windows()
	# Verdict en mots + trésorerie, transferts et résultat prévu (barre d'onglets chiffrés) sur chaque onglet.
	for tab in TABS:
		await ouvrir(tab)
		var vue := app.find_child("ImmersiveFinance", true, false)
		check(vue != null and vue.is_visible_in_tree(), "Finances affichées · onglet " + tab)
		var mot := named("FinanceTabVerdict") as Label
		check(mot != null and mot.is_visible_in_tree() and mot.text in ["SAINE", "SOUS TENSION", "EN DANGER", "INDISPONIBLE"], "Verdict écrit en mots sur l'onglet %s : « %s »" % [tab, mot.text if mot != null else ""])
		for cle in ["cash", "transfers", "budget"]:
			var chiffre := named("FinanceTabValeur_" + cle) as Label
			check(chiffre != null and chiffre.is_visible_in_tree() and not chiffre.text.is_empty(), "Trésorerie, transferts et résultat prévu visibles · %s · %s" % [tab, cle])
		if tab == "summary":
			var grand := named("FinanceVerdictWord") as Label
			check(grand != null and mot != null and grand.text == mot.text, "Synthèse : même verdict dans le panneau et l'onglet")
			check(named("Info_Palier0") != null and named("Info_Palier2") != null and named("FinanceMetric1") != null and named("FinanceMetric2") != null, "Verdict, trésorerie, budget de transferts et marge visibles · " + tab)
		check(gold_used(vue) == 0, "Aucun aplat doré dans l'onglet " + tab+" (Continuer le porte seul)")
		check(open_windows() == fenetres_avant, "Aucune fenêtre ouverte par l'onglet " + tab)
		var verdict := Finance.verdict(app, app.model.get("finance", {}), U.strategy(app.model).get("finance", {}))
		check(int(verdict.palier) in [-1, 0, 1, 2], "Palier du verdict dans 0..2 (ou inconnu)")
	# Aucun texte coupé (points de suspension) dans la Synthèse, de 1280×720 à 2560×1440.
	var origine := root.size
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(2560, 1440)]:
		root.size = taille
		await ouvrir("summary")
		var coupes := textes_coupes(app.find_child("ImmersiveFinance", true, false))
		check(coupes.is_empty(), "Synthèse %d×%d : aucun texte coupé %s" % [taille.x, taille.y, str(coupes)])
	root.size = origine
	await ouvrir("summary")
	# Seuils du verdict (design/ux/17-finances.md §13) sur des valeurs posées.
	var seuils := [[{"weeklyIncome": 10, "weeklyCosts": 4, "baseForecast": 5}, 0], [{"weeklyIncome": 4, "weeklyCosts": 10, "baseForecast": 5}, 1], [{"weeklyIncome": 4, "weeklyCosts": 10, "baseForecast": -5}, 2]]
	for cas: Array in seuils:
		check(int(Finance.verdict(app, {"cash": 100}, cas[0]).palier) == int(cas[1]), "Verdict %d pour %s" % [cas[1], str(cas[0])])
	# Tout ce qui a l'air cliquable mène ailleurs, sans fenêtre.
	for tab in TABS:
		await ouvrir(tab)
		var noms := cliquables(tab)
		if tab == "summary":
			# Bandeau de tuiles (sans sous-tuile), puis lignes des trois colonnes : tout mène ailleurs.
			for tuile in ["FinanceProjectionEnd", "FinanceMetric2", "FinanceForecastWeeksLien"]: check(tuile in noms, "Synthèse : « %s » est cliquable" % tuile)
			check(not noms.filter(func(n: String): return n.begins_with("FinanceMarginIncome") or n.begins_with("FinanceMarginCosts")).is_empty(), "Synthèse : recettes et charges en lignes cliquables")
			check(not noms.filter(func(n: String): return n.begins_with("FinanceTransferRow")).is_empty(), "Synthèse : lignes du budget de transferts cliquables")
			check(not noms.filter(func(n: String): return n.begins_with("FinanceDueRow")).is_empty(), "Synthèse : échéances en lignes cliquables")
			check(named("FinanceSolde") != null, "Synthèse : courbe « Solde sur 12 mois » gardée")
			for ancien in ["FinanceMarginIncomeLien", "FinanceProjectionEndLien"]: check(named(ancien) == null, "Synthèse : plus de sous-tuile « %s »" % ancien)
		if tab == "summary": check(noms.size() >= 8, "La Synthèse offre au moins huit zones cliquables (%d)" % noms.size())
		for nom in noms:
			await ouvrir(tab)
			var bouton := named(nom) as Button
			if bouton == null: continue
			var avant := etat()
			bouton.pressed.emit()
			await settle()
			check(etat() != avant, "« %s » (onglet %s) mène ailleurs (%s)" % [nom, tab, etat()])
			check(open_windows() == fenetres_avant, "Aucune fenêtre ouverte par « %s » : %s" % [nom, str(open_windows())])
	# Transferts « mercato par poste » : une ligne par poste ; « Chercher » ouvre le Recrutement filtré sur la ligne.
	for i in Mercato.LIGNES.size():
		await ouvrir("transfers")
		var chercher := named("FinancePosteChercher%d" % i) as Button
		check(chercher != null and chercher.is_visible_in_tree(), "Transferts : « Chercher » de la ligne %s" % Mercato.LIGNES[i][1])
		if chercher == null: continue
		chercher.pressed.emit()
		await settle()
		check(app.route == "Recrutement" and str(app.management_ui.market.position) in Mercato.LIGNES[i][2], "« Chercher » %s : Recrutement filtré (%s, %s)" % [Mercato.LIGNES[i][1], app.route, str(app.management_ui.market.position)])
	# Avis du staff : lu dans les besoins du recrutement (besoin sans deux joueurs aptes = urgent).
	for cas: Array in [[[], "—"], [[{"slot": 0, "need": false, "healthy": 3}], "Couvert"], [[{"slot": 0, "need": true, "healthy": 2}], "À prévoir"], [[{"slot": 0, "need": false, "healthy": 3}, {"slot": 2, "need": true, "healthy": 1}], "Urgent"], [[{"slot": 1, "need": true, "healthy": 0}], "—"]]:
		check(str(Mercato.avis(cas[0], [0, 2])[0]) == str(cas[1]), "Avis du staff %s pour %s" % [cas[1], str(cas[0])])
	# Colonne « Mouv. » : une vente conclue compte comme un départ, comme un pré-contrat signé ; une approche non.
	var conclus: Dictionary = Mercato.accords({"squad": [{"id": "a", "pos": "Ailier", "preContract": {"state": "signe"}}, {"id": "b", "pos": "Centre", "sale": {"pending": {}}},
		{"id": "c", "pos": "Arrière", "preContract": {"state": "approche"}}, {"id": "d", "pos": "Talonneur", "sale": {"pending": null}}],
		"mutations": {"purchases": [{"playerId": "e", "pos": "Pilier droit"}]}})
	check(conclus.departs == ["Ailier", "Centre"] and conclus.arrivees == ["Pilier droit"], "Arrivées et départs conclus : %s" % str(conclus))
	# Ctrl+Tab : onglet suivant.
	await ouvrir("summary")
	var touche := InputEventKey.new()
	touche.keycode = KEY_TAB
	touche.ctrl_pressed = true
	touche.pressed = true
	app.get_viewport().push_input(touche)
	await settle()
	check(str(app.management_ui.get(Finance.KEY, "")) == "cash", "Ctrl+Tab ouvre l'onglet suivant")
	# Trésorerie : mouvements du journal paginés, Précédent / Suivant.
	await ouvrir("cash")
	check(named("FinanceLedger") != null and not app.find_children("FinanceLedgerRow_*", "Button", true, false).is_empty() or (app.model.get("finance", {}).get("ledger", []) as Array).is_empty(), "Journal des flux : lignes cliquables")
	# Salaires : noms de joueurs, clic = fiche complète.
	await ouvrir("wages")
	var noms_joueurs: Array = app.body.find_children("FinancePlayerName_*", "Button", true, false)
	check(noms_joueurs.size() > 0, "Salaires : noms de joueurs cliquables")
	if noms_joueurs.size() > 0:
		(noms_joueurs[0] as Button).pressed.emit()
		await settle()
		check(app.route == "Effectif" and open_windows() == fenetres_avant, "Un nom de joueur ouvre la fiche complète (%s)" % app.route)
	await echeancier(fenetres_avant)
	# Synthèse : deux pastilles du verdict (marge → Budget, autonomie → Trésorerie).
	for cas: Array in [["FinanceVerdictMarginLien", "budget"], ["FinanceVerdictAutonomyLien", "cash"]]:
		await ouvrir("summary")
		var pastille := named(cas[0]) as Button
		check(pastille != null or Finance.verdict(app, app.model.get("finance", {}), U.strategy(app.model).get("finance", {})).margin == null, "Verdict : pastille « %s » présente" % cas[0])
		if pastille == null: continue
		check(not (named(cas[0].trim_suffix("Lien") + "Texte") as Label).text.is_empty(), "Verdict : pastille « %s » écrite" % cas[0])
		pastille.pressed.emit()
		await settle()
		check(app.route == "Finances" and str(app.management_ui.get(Finance.KEY, "")) == cas[1], "« %s » ouvre l'onglet %s (%s)" % [cas[0], cas[1], etat()])
	# Solde sur 12 mois : une semaine par relevé, chaque semaine ouvre une petite fenêtre ; Échap, ✕ et clic à côté la ferment.
	await ouvrir("summary")
	var solde := named("FinanceSoldePlot")
	check(solde != null and named("FinanceLedgerPlot") == null, "Synthèse : « Solde sur 12 mois » remplace les 12 derniers mouvements")
	var semaines := Finance.solde_semaines(app, app.model.get("finance", {}))
	check(not semaines.is_empty() and semaines.size() <= 52, "Solde : semaines relevées (%d)" % semaines.size())
	# Avant-saison (aucune semaine de championnat close) : seul le solde du jour, rien d'inventé.
	if int(app.model.meta.get("week", 0)) == 0: check(semaines.size() == 1 and semaines[0].variation == null, "Solde : avant la première semaine, le seul point est la trésorerie du jour")
	else: check((app.model.get("finance", {}).get("cashHistory", []) as Array).size() > 0, "Moteur : historique de trésorerie hebdomadaire rempli")
	if solde != null: check((solde.get("semaines") as Array).size() == semaines.size() and solde.call("graduations").size() >= 2, "Solde : courbe et graduations")
	for i in range(1, semaines.size()):
		check(is_equal_approx(float(semaines[i].variation), float(semaines[i].cash) - float(semaines[i - 1].cash)), "Solde : variation de la semaine %d = écart de solde" % i)
	var fermetures := ["echap", "croix", "voile", "tresorerie"]
	for fermeture: String in fermetures:
		await ouvrir("summary")
		var semaine := named("FinanceSoldeSemaine_0") as Button
		check(semaine != null, "Solde : la semaine en cours est cliquable")
		if semaine == null: break
		var avant := etat()
		semaine.pressed.emit()
		await settle()
		var fenetre := named("FinanceSoldeFenetre")
		check(fenetre != null and fenetre.is_visible_in_tree() and etat() == avant, "Solde : un clic ouvre la petite fenêtre de la semaine sur place")
		check(named("FinanceSoldeFenetreSoldeValeur") != null and (named("FinanceSoldeFenetreSoldeValeur") as Label).text == U.amount(semaines.back().cash), "Petite fenêtre : solde de la semaine")
		check(open_windows() == fenetres_avant, "Petite fenêtre dessinée dans l'écran, sans fenêtre système")
		match fermeture:
			"echap":
				var echap := InputEventKey.new()
				echap.keycode = KEY_ESCAPE
				echap.physical_keycode = KEY_ESCAPE
				echap.pressed = true
				app.get_viewport().push_input(echap)
			"croix": (named("FinanceSoldeFenetreFermer") as Button).pressed.emit()
			"voile": (named("FinanceSoldeFenetreVoile") as Button).pressed.emit()
			"tresorerie": (named("FinanceSoldeFenetreTresorerieLien") as Button).pressed.emit()
		await settle()
		check(named("FinanceSoldeFenetre") == null, "Petite fenêtre fermée par " + fermeture)
		if fermeture == "tresorerie": check(str(app.management_ui.get(Finance.KEY, "")) == "cash", "Petite fenêtre : la pastille Trésorerie ouvre l'onglet")
		else: check(etat() == avant and app.route == "Finances", "Fermeture par %s : on reste sur la Synthèse (%s)" % [fermeture, etat()])
	# Trésorerie « courbe de la saison » : relevés réels, pointillés jusqu'à la seule prévision du moteur, familles, journal.
	await ouvrir("cash")
	var courbe := named("FinanceSaisonPlot")
	check(courbe != null and not (courbe.get("lignes") as Array).is_empty(), "Trésorerie : courbe des relevés de la saison")
	if courbe != null:
		var lue: Variant = app.model.get("clubLife", {}).get("clubStrategy", {}).get("finance", {}).get("previsionSaison")
		var montree: Variant = courbe.get("prevue")
		check(lue is Dictionary and montree != null and is_equal_approx(float(montree), float(lue.fin)), "Pointillés : la prévision du moteur (%s)" % [montree])
		if lue is Dictionary:
			check((courbe.get("chemin") as Array).size() == (lue.semaines as Array).size() and is_equal_approx(float((courbe.get("chemin") as Array).back()), float(lue.fin)), "Un point par semaine, jusqu'à la fin prévue")
			var lignes_lues: Array = courbe.get("lignes")
			check(absf(float(lignes_lues.back().cash) - float(lignes_lues.front().cash) - (float(lue.entrees) - float(lue.sorties))) <= 1.0, "La courbe colle aux entrées moins les sorties")
			var rendez_vous := app.find_children("FinanceRendezVous_*", "Button", true, false)
			check(not rendez_vous.is_empty() or (lue.rendezVous as Array).is_empty(), "Les rendez-vous de la prévision sont posés (%d)" % rendez_vous.size())
		check(named("FinanceSaisonEstimation") != null, "La prévision est dite estimation du staff")
		check(named("FinanceSaisonSemaine_0") != null, "Une semaine relevée est cliquable")
	var familles := app.find_children("FinanceFamille_*", "Button", true, false)
	check(not familles.is_empty() or (app.model.get("finance", {}).get("ledger", []) as Array).is_empty(), "D'où vient, où va l'argent : familles cliquables")
	(named("FinancePeriode_six") as Button).pressed.emit()
	await settle()
	check(named("FinanceSaisonPlot") != null and named("FinanceSaisonPlot").get("prevue") == null and (named("FinanceSaisonPlot").get("lignes") as Array).size() <= 6, "6 dernières semaines : sans prévision")
	(named("FinancePeriode_saison") as Button).pressed.emit()
	await settle()
	var sortie := OS.get_environment("CD_FINANCES_CAPTURE")
	if not sortie.is_empty() and DisplayServer.get_name() != "headless":
		for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
			# La fenêtre est redimensionnée avant puis après le dessin : la page doit être celle de cette taille.
			for essai in 3:
				if Vector2i(root.get_texture().get_size()) != taille:
					root.mode = Window.MODE_WINDOWED
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
					root.borderless = true
					root.size = taille
					DisplayServer.window_set_size(taille)
					await create_timer(0.5).timeout
				await ouvrir("cash")
			if is_instance_valid(app.coach):
				if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
				app.coach.close()
			await settle()
			await create_timer(1.0).timeout
			DirAccess.make_dir_recursive_absolute(sortie)
			root.get_texture().get_image().save_png(sortie.path_join("tresorerie-%d.png" % taille.x))
	# 1280 × 720 : aucun texte du bloc verdict (mot, palier, trois paliers) ni de la barre d'onglets n'en chevauche un autre.
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(root.size)
	for tab in ["summary", "cash"]:
		await ouvrir(tab)
		var bloc := named("FinanceVerdict" if tab == "summary" else "FinanceTab_summary")
		check(bloc != null, "Verdict présent à 1280 · " + tab)
		if bloc == null: continue
		var zones: Array = []
		for texte: Node in bloc.find_children("*", "Label", true, false):
			if not (texte as Label).is_visible_in_tree() or (texte as Label).text.strip_edges().is_empty(): continue
			zones.append([(texte as Label).text, Rect2((texte as Label).global_position, Vector2((texte as Label).size.x, (texte as Label).get_line_height()))])
		for a in zones.size():
			for b in range(a + 1, zones.size()):
				check(not (zones[a][1] as Rect2).grow(-1).intersects((zones[b][1] as Rect2).grow(-1)), "1280 · %s : « %s » chevauche « %s » %s %s" % [tab, zones[a][0], zones[b][0], str(zones[a][1]), str(zones[b][1])])
	await arrivees()
	if failures.is_empty(): print("OK finances-ecran : %d vérifications" % checks)
	else: printerr("ÉCHECS : %d / %d" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)

## Vue « Arrivées » : une ligne par joueur déjà engagé (vraies signatures), clic = sa fiche.
func arrivees() -> void:
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	# Carrière sans signature : la vue le dit.
	app.management_ui[Mercato.VUE] = "arrivees"
	await ouvrir("transfers")
	check(named("FinanceArrivalsEmpty") != null and named("FinanceArrivals") == null, "Sans signature : « Aucune arrivée »")
	await command("import", {"text":FileAccess.get_file_as_string(proof.path_join("arrivees.json"))})
	await ContextualFlow.settle_club_meetings(app, self, check)
	var venus: Array = Mercato.arrivants(app.model)
	check(venus.size() == 3, "Trois arrivées attendues : %s" % str(venus.map(func(j: Dictionary): return j.nom)))
	app.management_ui.erase(Mercato.VUE)
	await ouvrir("transfers")
	var onglet := named("FinanceTransferViewArrivals") as Button
	check(onglet != null and onglet.text == "ARRIVÉES · 3", "Onglet « Arrivées » chiffré")
	if onglet == null or venus.is_empty(): return
	onglet.pressed.emit()
	await settle()
	for joueur: Dictionary in venus:
		var ligne := named("FinanceArrival_" + str(joueur.id).validate_node_name()) as Button
		check(ligne != null and ligne.is_visible_in_tree(), "Ligne d'arrivée · " + str(joueur.nom))
		check(not (joueur.personne as Dictionary).is_empty() and str(joueur.pos) != "" and str(joueur.club) != "—" and str(joueur.arrivee) != "—", "Âge, poste, club d'origine et date connus : %s" % str([joueur.nom, joueur.pos, joueur.club, joueur.arrivee]))
	check(named("FinancePosteRow0") == null, "La vue « Arrivées » remplace le tableau par poste")
	var sortie := OS.get_environment("CD_FINANCES_CAPTURE")
	if not sortie.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(sortie)
		for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
			for essai in 3:
				if Vector2i(root.get_texture().get_size()) != taille:
					root.mode = Window.MODE_WINDOWED
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
					root.borderless = true
					root.size = taille
					DisplayServer.window_set_size(taille)
					await create_timer(0.5).timeout
				await ouvrir("transfers")
			for vue: String in ["arrivees", ""]:
				app.management_ui[Mercato.VUE] = vue
				await ouvrir("transfers")
				if is_instance_valid(app.coach):
					if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
					app.coach.close()
				await create_timer(1.0).timeout
				root.get_texture().get_image().save_png(sortie.path_join("%s-%d.png" % ["arrivees" if vue != "" else "par-poste", taille.x]))
		app.management_ui[Mercato.VUE] = "arrivees"
	await ouvrir("transfers")
	var premier := named("FinanceArrival_" + str(venus[0].id).validate_node_name()) as Button
	if premier != null:
		premier.pressed.emit()
		await settle()
		check(app.route != "Finances", "Un clic sur le nom ouvre sa fiche (%s)" % app.route)
		if not sortie.is_empty() and DisplayServer.get_name() != "headless":
			await create_timer(1.5).timeout
			root.get_texture().get_image().save_png(sortie.path_join("fiche-depuis-arrivees.png"))
	# Liste pleine et noms très longs, à 1280 × 720 : la liste défile dans le panneau, la page reste entière.
	var origine := root.size
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(root.size)
	var achats: Array = []
	for i in 30: achats.append({"playerId": "long%d" % i, "name": "Jean-Baptiste-Alexandre de la Fontaine-Beaumarchais %d" % i, "seller": "Association sportive des très grands clubs réunis", "date": "2027-07-01", "dateLabel": "1er juillet 2027"})
	app.model["mutations"] = {"available": true, "purchases": achats}
	app.management_ui[Mercato.VUE] = "arrivees"
	await ouvrir("transfers")
	var liste := named("FinanceArrivals") as ScrollContainer
	check(liste != null and liste.get_child(0).size.y > liste.size.y, "Trente arrivées : la liste défile")
	check(liste != null and root.get_visible_rect().encloses(liste.get_global_rect()), "La liste tient dans l'écran à 1280 × 720")
	root.size = origine
	DisplayServer.window_set_size(origine)
	app.management_ui.erase(Mercato.VUE)

## Salaires « Échéancier » (maquette B) : contrats rangés par année de fin, « Prolonger » sur ceux de la saison, tri à
## plat, masse qui se libère, cinq portes, et aucun défilement de la page à 1920 × 1080 comme à 1280 × 720.
func echeancier(fenetres_avant: Array[String]) -> void:
	var Echeancier: Script = load("res://ui/immersive08/finance_echeancier.gd")
	var cas := [{"id":"a","salary":100,"contractEnd":2}, {"id":"b","salary":300,"contractEnd":1}, {"id":"c","salary":200,"contractEnd":0}, {"id":"d","salary":50}, {"id":"e","salary":400,"contractEnd":2}]
	var ranges: Array = Echeancier.groupes(cas, 1)
	check(str(ranges.map(func(g: Dictionary): return [g.fin, g.joueurs.map(func(p: Dictionary): return p.id), g.total])) == str([[1, ["b", "c"], 500.0], [2, ["e", "a"], 500.0], [null, ["d"], 50.0]]), "Échéancier : années croissantes, du plus payé au moins payé, sans date en dernier (%s)" % str(ranges))
	check(Echeancier.groupes(cas, 1, true).map(func(g: Dictionary): return g.fin) == [2, 1, null], "Échéancier : tri inversé des années")
	app.management_ui.erase("finance_wage_sort")
	var squad: Array = app.model.get("squad", [])
	var saison := int(app.model.meta.get("season", 1))
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = taille
		DisplayServer.window_set_size(taille)
		app.management_ui.finance_wage_scroll = 0
		await ouvrir("wages")
		var rows := named("FinanceWageRows")
		check(rows.get_children().filter(func(n: Node): return n is Button and str(n.name).begins_with("FinancePlayer_")).size() == squad.size(), "%s : un contrat par joueur" % str(taille))
		var titres: Array = rows.get_children().filter(func(n: Node): return str(n.name).begins_with("FinanceWageGroup_"))
		check(titres.size() == Echeancier.groupes(squad, saison).size() and titres.size() > 0, "%s : un titre par année de fin (%d)" % [str(taille), titres.size()])
		# La page ne défile pas : seule la liste le peut, et tout le reste tient dans la fenêtre.
		var page: ScrollContainer = app.body_scroll
		check(page == null or not page.get_v_scroll_bar().visible, "%s : la page Salaires ne défile pas" % str(taille))
		var ecran := root.get_visible_rect().grow(1.0)
		for nom in ["FinanceSalaryTable", "FinanceWageScroll", "FinanceWagesFreed", "FinanceWagesDoors", "FinanceWagesGo_budget"]:
			var bloc := named(nom)
			check(bloc != null and ecran.encloses(bloc.get_global_rect()), "%s : %s tient dans l'écran (%s)" % [str(taille), nom, str(bloc.get_global_rect()) if bloc != null else "absent"])
		var liste := (named("FinanceWageScroll") as Control).get_global_rect().grow(1.0)
		var premier := rows.get_children().filter(func(n: Node): return n is Button and str(n.name).begins_with("FinancePlayer_"))[0] as Control
		check(premier.get_global_rect().position.x >= liste.position.x and premier.get_global_rect().end.x <= liste.end.x, "%s : « Contrat » entier dans la liste" % str(taille))
		var portes := (named("FinanceWagesDoors") as Control).get_global_rect().grow(1.0)
		check(portes.encloses((named("FinanceWagesGo_budget") as Control).get_global_rect()), "%s : les cinq portes tiennent dans leur cadre" % str(taille))
	var libres := 0.0
	for groupe: Dictionary in Echeancier.groupes(squad, saison):
		if groupe.fin != null: libres += float(groupe.total)
	var segments := named("FinanceWagesFreed").find_children("FinanceFreed_*", "Button", true, false)
	check(segments.size() == squad.filter(func(p: Dictionary): return p.get("contractEnd") != null).size() and libres > 0.0, "Masse qui se libère : un segment par contrat daté (%d)" % segments.size())
	# « Prolonger » : les contrats de la saison dont la négociation est ouverte, et eux seuls.
	var attendus := squad.filter(func(p: Dictionary): return p.get("contractEnd") != null and int(p.contractEnd) <= saison and bool(p.get("renewal", {}).get("available", false)))
	var prolonger: Array = named("FinanceWageRows").find_children("FinanceWageRenew_*", "Button", false, false)
	check(prolonger.size() == attendus.size(), "« Prolonger » sur les %d contrats ouverts de la saison (%d)" % [attendus.size(), prolonger.size()])
	if not prolonger.is_empty():
		(prolonger[0] as Button).pressed.emit()
		await settle()
		check(app.get_node_or_null("ContractOffer") != null, "« Prolonger » ouvre la négociation")
		app._clear_dialogs()
		await settle()
	# Tri par salaire : liste à plat, du plus payé au moins payé, la fin en colonne.
	await ouvrir("wages")
	(named("FinanceSort_salary") as Button).pressed.emit()
	await settle()
	var plat := named("FinanceWageRows")
	var ordre: Array = plat.get_children().filter(func(n: Node): return n is Button and str(n.name).begins_with("FinancePlayer_")).map(func(n: Node): return str(n.name))
	check(ordre == Finance.wage_rows(squad, "salary", true).map(func(p: Dictionary): return "FinancePlayer_" + str(p.id).replace(":", "_")), "Tri Salaire : du plus payé au moins payé")
	check(plat.get_children().filter(func(n: Node): return str(n.name).begins_with("FinanceWageGroup_")).is_empty(), "Tri Salaire : plus de titres d'année")
	(named("FinanceSort_contractEnd") as Button).pressed.emit()
	await settle()
	check(not named("FinanceWageRows").get_children().filter(func(n: Node): return str(n.name).begins_with("FinanceWageGroup_")).is_empty(), "Tri Fin : retour à l'échéancier")
	# Les cinq portes mènent à leur écran.
	for porte: Array in [["contrats", "Effectif"], ["effectif", "Effectif"], ["recrutement", "Recrutement"], ["formation", "Formation"], ["budget", "Finances"]]:
		app.management_ui.erase("finance_wage_sort")
		await ouvrir("wages")
		(named("FinanceWagesGo_" + porte[0]) as Button).pressed.emit()
		await settle()
		check(app.route == porte[1] and open_windows() == fenetres_avant, "Porte « %s » → %s (%s)" % [porte[0], porte[1], app.route])
		if porte[0] == "budget": check(str(app.management_ui.get(Finance.KEY, "")) == "budget", "Porte Budget : onglet Budget")
		if porte[0] == "effectif": check(int(app.management_ui.roster.immersive_tab) == 4, "Porte Effectif : profondeur par poste")
