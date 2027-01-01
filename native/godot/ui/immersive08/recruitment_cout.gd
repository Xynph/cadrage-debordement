extends "res://ui/immersive08/recruitment_filtres.gd"
## Écran Recrutement : bloc « Ce que coûte l'offre » de la piste choisie, observation payante (découpe de recruitment_canvas.gd, sans changement).

# --- Coût de l'offre --------------------------------------------------------------------------------------------

## « Ce que coûte l'offre » (maquette 3) : indemnité, salaire demandé, durée, effet sur le budget de transferts et la
## masse salariale de la piste choisie ; l'action principale de l'écran (ivoire plein) est ici et nulle part ailleurs.
## Approche fermée : mot court (clé de ui/ferme.gd) d’après la phrase du moteur.
func _cle_approche(player: Dictionary) -> String:
	var r := str(player.get("reason", ""))
	if not app._live().is_empty(): return "match"
	if r.contains("udget"): return "budget"
	if r.contains("résorerie"): return "tresorerie"
	if r.contains("plafond"): return "plafond"
	if r.contains("masse salariale"): return "masse"
	if r.contains("JIFF"): return "non_jiff"
	if r.contains("ffectif complet"): return "complet"
	if r.contains("prêt"): return "en_pret"
	if r.contains("aison terminée"): return "saison_finie"
	if r.contains("meilleure offre"): return "attend_mieux"
	if r.contains("jouer davantage"): return "veut_jouer"
	return "indisponible"

## Observation refusée : mot court (clé de ui/ferme.gd) d’après la phrase du moteur (player-knowledge.cjs).
func _cle_observation(r: String) -> String:
	if not app._live().is_empty(): return "match"
	if r.contains("en cours"): return "en_cours"
	if r.contains("aison terminée"): return "saison_finie"
	if r.contains("Quatre missions"): return "complet"
	if r.contains("résorerie"): return "tresorerie"
	return "indisponible"

func _cout() -> void:
	_clear(cost)
	D.rect(cost, Rect2(0, 0, WIDTH, 172), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	var player := _selected if tab != 3 else _market_player(str(_selected.get("playerId", "")))
	var report: Dictionary = _selected if tab == 3 else report_by_player.get(str(_selected.get("id", "")), {})
	if tab == 3 and player.is_empty() and (data.get("reports", []) as Array).is_empty():
		# Aucun rapport : ceux qui les écrivent, et la porte vers leurs missions.
		Kit.etiquette(cost, 24, 34, "Tes recruteurs", 330)
		Vides.recruteurs(app, cost, Rect2(20, 48, 1900, 112), true)
		_pastille(cost, 1990, 86, "Missions", "target", "OpenEmptyRecruitmentNeeds", Charte.IVOIRE_2, func(): _recherche())
		return
	Kit.etiquette(cost, 24, 34, "Ce que coûte l’offre", 330)
	if player.is_empty():
		# Aucune piste choisie : pas de phrase, une pastille vers les besoins, missions et rapports.
		_pastille(cost, 24, 70, "Missions", "target", "OpenEmptyRecruitmentNeeds", Charte.IVOIRE_2, func(): _recherche())
		return
	var player_id := str(player.get("id", ""))
	var nom := D.text(cost, 24, 82, str(player.get("name", "—")).to_upper(), 36, Charte.IVOIRE, 800, 420)
	nom.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
	nom.name = "RecruitmentCostName"
	var bouton_nom := _reading_area(cost, Rect2(24, 44, 422, 50), {"kind":"market", "id":player_id}, "RecruitmentNameLink", str(player.get("name", "Dossier")))
	var info_nom := CarteSurvol.lier_info(app, bouton_nom, player_id, "market") if bouton_nom != null else null
	if info_nom != null:
		# Le lien se resserre sur le nom réellement affiché (police du Label, taille posée, coupe à 420 unités) : le (i) le suit
		# de près à toutes les tailles et s'arrête avant la barre du budget (x = 500).
		var t := maxf(info_nom.size.x, info_nom.custom_minimum_size.x)
		if C.dense():
			# (i) porté à 24 px affichés au moins à 720p (C.reach), centré sur la hauteur du nom ; il reste juste à droite.
			t = float(C.px(C.reach(24.0)))
			info_nom.custom_minimum_size = Vector2(t, t)
			info_nom.size = Vector2(t, t)
			var centrer := func(): if is_instance_valid(info_nom) and is_instance_valid(bouton_nom): info_nom.position.y = (bouton_nom.size.y - t) / 2.0
			bouton_nom.resized.connect(centrer)
		var largeur_nom := nom.get_theme_font("font").get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nom.get_theme_font_size("font_size")).x / C.density
		bouton_nom.size.x = C.px(minf(430.0, minf(minf(largeur_nom, 420.0) + 8.0, 474.0 - (t + 4.0) / C.density)))
		if C.dense(): info_nom.position.y = (bouton_nom.size.y - t) / 2.0
	var statut: String = {"counter":"contre-offre reçue", "withdrawn":"discussion rompue", "signed":"contrat signé"}.get(str(player.get("negotiation", {}).get("status", "")) if player.get("negotiation") is Dictionary else "", "avant négociation")
	# Joueur libre : la rupture vit dans les affaires et le devis, plus dans l'ancienne « négociation ».
	var rompue: bool = load("res://ui/immersive08/transfert_kit.gd").rompue_libre(app, player_id)
	if rompue: statut = "discussion rompue"
	var detail := "%s · %s ans · %s" % [str(player.get("pos", "—")), G.n(player.get("age", "—")), statut]
	# Poste long à petite taille : « avant négociation » (l'état par défaut) s'efface plutôt que de couper la ligne.
	if statut == "avant négociation" and Kit.largeur(detail, 18 if C.density >= .75 else 16) > 466.0:
		detail = "%s · %s ans" % [str(player.get("pos", "—")), G.n(player.get("age", "—"))]
	Kit.texte(cost, 24, 116, detail, Charte.IVOIRE_2, 470, 18 if C.density >= .75 else 16)
	# Budget de transferts : déjà engagé, cette indemnité, reste.
	var budget := Budget.data(app.model)
	var fee: Variant = player.get("fee")
	var fee_known: bool = fee is int or fee is float
	if not budget.is_empty():
		var total := Budget.season_total(budget)
		var depense := Budget.engaged(budget)
		Kit.etiquette(cost, 500, 34, LF.libelle("budget_transferts") + " · %s alloués" % G.euros(total), 520)
		var barre := Rect2(500, 52, 700, 20)
		D.rect(cost, barre, Charte.PANNEAU_3, Charte.RAYON_PILULE)
		if total > 0:
			var largeur_depense := 700.0 * clampf(float(depense) / total, 0, 1)
			var largeur_offre := 700.0 * clampf(float(fee if fee_known else 0) / total, 0, 1 - largeur_depense / 700.0)
			if largeur_depense > 0: D.rect(cost, Rect2(500, 52, largeur_depense, 20), Charte.IVOIRE_3, Charte.RAYON_PILULE)
			if largeur_offre > 0: D.rect(cost, Rect2(500 + largeur_depense, 52, largeur_offre, 20), Charte.IVOIRE, Charte.RAYON_PILULE)
			D.rect(cost, Rect2(500 + largeur_depense + largeur_offre, 52, maxf(0, 700 - largeur_depense - largeur_offre), 20), Color.TRANSPARENT, Charte.RAYON_PILULE, Charte.IVOIRE_3)
		var reste := int(budget.get("disponible", 0)) - (int(fee) if fee_known else 0)
		# 720p (texte au plancher) : libellés courts, la légende reste à gauche des tuiles du contrat.
		var court := C.plancher > C.px(17)
		var legende := [[LF.libelle("transferts_engage"), G.euros(depense), Charte.IVOIRE_3, true]]
		if fee_known: legende.append(["Prime" if court else LF.libelle("prime_signature"), G.euros(fee), Charte.IVOIRE, true])
		legende.append(["Reste", G.euros(reste), Charte.IVOIRE_3, false])
		var lx := 500.0
		for element: Array in legende:
			D.rect(cost, Rect2(lx, 92, 14, 14), element[2] if element[3] else Color.TRANSPARENT, 4, Charte.IVOIRE_3 if not element[3] else Color.TRANSPARENT)
			var texte := "%s %s" % [element[0], element[1]]
			Kit.texte(cost, lx + 22, 104, texte, Charte.IVOIRE_2, 300, 17)
			lx += Kit.largeur(texte, 17) + 50
		if fee_known and reste < 0:
			Pieces.pastille(cost, 500, 124, "Hors budget", "warning", "RecruitmentCostOverBudget", "Le conseil peut accorder une rallonge si la caisse le permet.", Pieces.ROUGE, Charte.PANNEAU_3, func(): _vers_finances("transfers"))
	else:
		var cash: Variant = app.model.get("finance", {}).get("cash")
		Kit.etiquette(cost, 500, 34, LF.libelle("tresorerie"), 520)
		Kit.texte(cost, 500, 82, G.euros(cash) if cash is int or cash is float else "—", Charte.IVOIRE, 400, 30)
	# Pistes sans club : prime à la signature (jamais une indemnité), salaire, durée.
	var quote := player
	Kit.texte(cost, 1290, 34, LF.libelle("prime_signature"), Charte.IVOIRE_2, 330, 17)
	var montant := D.text(cost, 1290, 84, _money(quote.get("fee", quote.get("price"))), 40, Charte.IVOIRE, 800, 330)
	montant.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
	montant.name = "RecruitmentCostFee"
	var max_years := int(player.get("maxYears", 0))
	var annees := "%s–%s" % [G.n(player.get("minYears", 1)), G.n(max_years)] if max_years > 1 else "1" if max_years == 1 else "—"
	var negociation: Variant = player.get("negotiation")
	var reprise: bool = rompue or (negociation is Dictionary and str(negociation.get("status", "")) == "withdrawn")
	var offre_ouverte: bool = not (app.waiting or (not player.get("available", false) and not reprise) or not app._live().is_empty())
	var vers_offre := Callable(self, "_approcher").bind(player) if offre_ouverte else Callable()
	# Coût de l'offre en tuiles : salaire demandé, durée, masse salariale sur la durée, frais d'observation.
	var tuile_y := 98.0
	Pieces.tuile(cost, Rect2(1290, tuile_y, 112, 62), G.salary_amount(quote.get("salary")), G.salary_period(C.density < .75), Pieces.BLEU if offre_ouverte else Charte.IVOIRE, "RecruitmentCostSalary", 24, "Salaire demandé", "", false, vers_offre)
	Pieces.tuile(cost, Rect2(1408, tuile_y, 112, 62), annees, "ans" if max_years != 1 else "an", Pieces.VIOLET if offre_ouverte else Charte.IVOIRE, "RecruitmentCostYears", 24, "Durée du contrat", "", false, vers_offre)
	if (quote.get("salary") is int or quote.get("salary") is float) and max_years > 0:
		var total_salaire := int(quote.salary) * WEEKS_PER_YEAR * max_years
		Pieces.tuile(cost, Rect2(1526, tuile_y, 112, 62), "+" + _compact(total_salaire), "sur %d %s" % [max_years, "an" if max_years == 1 else "ans"], Pieces.ORANGE, "RecruitmentCostPayroll", 24, "Salaire sur la durée du contrat : %s" % G.euros(total_salaire), "", true, func(): _vers_finances("wages"))
	# Observation (frais et délai) lue sur le joueur, jamais inventée.
	var scouting: Dictionary = player.get("scouting", {}) if player.get("scouting") is Dictionary else {}
	var frais_valeur := ""
	var frais_delai := ""
	if not scouting.is_empty() and not scouting.get("pending", false) and scouting.has("cost"):
		frais_valeur = _compact(int(scouting.get("cost", 0)))
		var cycles := int(scouting.get("workCycles", 0))
		frais_delai = "%d %s" % [cycles, "sem." if scouting.get("workUnit") == "week" else "cycles"]
	if not frais_valeur.is_empty():
		var tuile_observation := Pieces.tuile(cost, Rect2(1644, tuile_y, 112, 62), frais_valeur, frais_delai, Pieces.TURQUOISE, "RecruitmentCostObservation", 24, "", "search")
		tuile_observation.tooltip_text = "Observer : %s · %s" % [G.euros(scouting.get("cost", 0)), frais_delai]
	# Actions : principale (ivoire plein, un seul aplat par écran hors « Continuer »), puis pastilles icône + mot court.
	var consultation := reprise
	var observable := player.get("scouting") is Dictionary and not Observation.reason(app, player) == "Joueur de ton club"
	var principal := Kit.bouton_ivoire(cost, C.reach_rect(Rect2(1790, 14, 410, 44)), "Consulter la discussion" if consultation else "Approcher le joueur", func(): _approcher(player), "OfferRecruitment")
	principal.set_meta("player_id", player_id)
	Ferme.si(principal, (not player.get("available", false) and not consultation) or not app._live().is_empty(), _cle_approche(player), str(player.get("reason", "")))
	Ferme.occupe(principal, app.waiting)
	principal.tooltip_text = str(player.get("reason", "")) if not player.is_empty() else ""
	# Approche bloquée : la pilule est grisée, la raison est derrière le « i » (pas de phrase à l'écran).
	if principal.disabled and not str(player.get("reason", "")).is_empty():
		Pieces.info(cost, 2210, 23, str(player.get("reason", "")), "RecruitmentCostBlocked")
	var pastilles: Array = []
	if observable:
		# Observation payante en clic direct (règle du 23/11) : l'enjeu (frais, délai) est sur la pastille AVANT le clic ;
		# en cours, la pastille dit les semaines restantes.
		var suivi_obs: Dictionary = player.get("scouting", {})
		var refus := Observation.reason(app, player)
		var texte_obs := Observation.caption(player)
		var icone_obs := "search"
		if suivi_obs.get("pending", false):
			icone_obs = "hourglass"
			var job: Variant = suivi_obs.get("job")
			texte_obs = "En cours" + (" · %s sem." % G.n(job.remainingWeeks) if job is Dictionary and job.get("remainingWeeks") != null else "")
		elif not frais_valeur.is_empty():
			texte_obs += " · " + frais_valeur
		var bulle_obs := refus if not refus.is_empty() else "%s · %s" % [G.euros(suivi_obs.get("cost", 0)), Observation.delay(suivi_obs)]
		pastilles.append([texte_obs, icone_obs, "ObserveRecruitment", Charte.REPOS, func(): _observer(player), not refus.is_empty(), bulle_obs, "" if app.waiting else _cle_observation(refus)])
	pastilles.append(["Recruteur", "rating", "OpenRecruiterReport", Charte.IVOIRE_2, func(): Pages.ouvrir(app, "recruteur", {"player_id": player_id}), false, "Rapport du recruteur"])
	pastilles.append(["Agent", "people", "OpenAgentTalk", Charte.IVOIRE_2, func(): Pages.ouvrir(app, "recruteur", {"player_id": player_id, "agent": true}), false, "Parler à l’agent"])
	pastilles.append(["Fiche", "flag", "OpenRecruitmentPlayer", Charte.IVOIRE_2, func(): app.navigation_controller.open_entity({"kind":"market", "id":player_id}), false, "Fiche complète"])
	var context_suivi: Variant = app.model.get("clubLife", {}).get("managerCareer", {}).get("context")
	var peut_suivre: bool = not app.waiting and app._live().is_empty() and app.model.meta.get("phase", "") != "ended" and context_suivi is Dictionary
	var suivi: bool = player_id in app.management_ui.shortlist
	pastilles.append(["Suivie" if suivi else "Suivre", "star", "Follow" + player_id.replace(":", "_"), Charte.IVOIRE if suivi else Charte.IVOIRE_2, func(): app._command("manager_recruitment_watch", {"context": context_suivi.duplicate(true), "playerId": player_id}), not peut_suivre, "Retirer du suivi" if suivi else "Suivre cette piste", "" if app.waiting else Ferme.periode(app) if Ferme.periode(app) != "ferme" else "indisponible"])
	if tab == 3 or not report.is_empty(): pastilles.append(["Rapport", "mail", "OpenScoutReport", Charte.IVOIRE_2, func(): _report_page(report), false, "Rapport d’observation complet"])
	var h_pastille := _h_pastille()
	var px2 := 1790.0
	var py := 68.0 + (h_pastille - 34.0) / 2.0
	for p: Array in pastilles:
		var largeur := _largeur_pastille(str(p[0]), true)
		# Pastille fermée : cadenas et mot court à sa place (observation en cours : son texte le dit déjà).
		var ferme: String = str(p[7]) if p.size() > 7 and p[5] else ""
		if not ferme.is_empty() and ferme != "en_cours": largeur = maxf(largeur, _largeur_pastille(Ferme.mot(ferme), true))
		if px2 + largeur > 2240 and px2 > 1790:
			px2 = 1790.0
			py += h_pastille + 6.0
		var bouton := _pastille(cost, px2, py, str(p[0]), str(p[1]), str(p[2]), p[3], p[4])
		bouton.tooltip_text = str(p[6])
		Ferme.si(bouton, not ferme.is_empty(), ferme, str(p[6]), Ferme.ECRAN if ferme == "en_cours" else Ferme.MOT)
		Ferme.occupe(bouton, p[5])
		bouton.accessibility_name = "%s · %s" % [str(p[6]), str(p[0])]
		if str(p[2]).begins_with("Follow"): bouton.set_meta("follow_id", player_id)
		px2 += largeur + 8.0
	# La tuile des frais d'observation est cliquable comme la pastille « Observer » : même clic direct.
	var tuile_observation := cost.find_child("RecruitmentCostObservation", false, false) as Control
	if tuile_observation != null and observable and Observation.reason(app, player).is_empty():
		var clic := Button.new()
		clic.name = "ObserveCostTile"
		clic.flat = true
		clic.focus_mode = Control.FOCUS_ALL
		clic.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		clic.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		# Voile de survol posé sur la tuile (déjà ombrée) : pas d'ombre propre, comme les autres liens de tuile.
		var voile := C.box(Color(Charte.IVOIRE, .08), Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
		voile.shadow_size = 0
		clic.add_theme_stylebox_override("hover", voile)
		var focus_clic := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE, 0)
		focus_clic.set_border_width_all(2)
		clic.add_theme_stylebox_override("focus", focus_clic)
		clic.accessibility_name = "Observer %s" % str(player.get("name", ""))
		clic.tooltip_text = tuile_observation.tooltip_text
		clic.pressed.connect(func(): _observer(player))
		tuile_observation.add_child(clic)
		D.place(clic, Rect2(0, 0, 112, 62))

## Observation payante en clic direct (règle de Léo du 23/11) : les frais et le délai sont sur la pastille et sur la
## tuile avant le clic ; le clic lance la mission, la pastille passe « En cours · n sem. ».
func _observer(player: Dictionary) -> void:
	if Observation.reason(app, player) != "" or not player.get("scouting") is Dictionary: return
	var context: Variant = player.scouting.get("context")
	if not context is Dictionary: return
	app._command("observe_player", {"playerId": Observation.player_id(player), "confirmed": true, "context": context.duplicate(true)})
