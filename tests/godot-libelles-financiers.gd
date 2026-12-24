extends SceneTree
## « Un libellé = un chiffre » (lot du 22/12/2026) : le glossaire ui/libelles_finance.gd donne UN libellé et UNE unité à chaque
## grandeur d'argent. Échoue si deux grandeurs partagent un libellé, si un libellé du glossaire n'est lu par aucun écran, si un
## libellé écrit en dur remplace le glossaire sur les écrans audités, ou si un écran répète un libellé de grandeur
## (trésorerie, budget de transferts… affichés deux fois). Carrière world-champ préparée par le .cjs ; les textes vus de
## chaque écran sont écrits dans le dossier de preuves (textes-<écran>.txt) : c'est l'inventaire de la PR.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const LF = preload("res://ui/libelles_finance.gd")
const Finance = preload("res://ui/immersive08/finance_canvas.gd")
const SalaryDisplay = preload("res://ui/salary_display.gd")
const P = preload("res://ui/immersive08/projection.gd")
const BoardView = preload("res://ui/contextual/board_room_view.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const Accord = preload("res://ui/immersive08/transfert_accord.gd")
const Negotiation = preload("res://ui/contract_negotiation.gd")
## Paie (décisions de Léo, 22/12/2026 : « il ne doit pas y avoir d'écart », puis « tout en base 52 semaines ») : Salaires
## joueurs, Cotisations et Masse totale sont lus sur chaque écran avec leur montant ; une seule semaine (total de la saison
## ÷ 52), Masse totale = Salaires joueurs + Cotisations à 1 € près, semaine × 52 = an et mois × 12 = an dans les Réglages.
## Écrans qui doivent les montrer :
const PAIE := ["salaires_joueurs", "cotisations", "masse_totale"]
const PAIE_ATTENDUE := {"bureau": ["salaires_joueurs"], "club-overview": ["masse_totale"], "club-direction": ["masse_totale"],
	"finances-summary": ["salaires_joueurs", "cotisations", "masse_totale"], "finances-budget": ["salaires_joueurs"], "conseil": ["masse_totale"]}
## Libellés nus interdits comme intitulé de grandeur sur les écrans audités (ils désignaient deux chiffres).
const INTERDITS := ["caisse", "salaires", "salaires et cotisations", "transferts restants", "salaires · semaine", "revenus / sem.", "coûts / sem.",
	"prime signature", "cette prime", "prime classement", "prime d’acquisition", "budget alloué", "trésorerie du club", "prix", "masse salariale"]
## Flux hebdomadaires montrés deux fois à dessein dans la Synthèse (échéances de la semaine, puis répartition) : même grandeur.
const MAX_PAR_ECRAN := {"masse_totale": 2, "recettes": 2, "charges": 2}
var app: Control
var checks := 0
var failures: Array[String] = []
var proof := OS.get_environment("CD_LIBELLES_ARTIFACTS")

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

## Textes visibles de l'écran courant (étiquettes, boutons), dans l'ordre de lecture.
func _dans_barre_onglets(noeud: Node) -> bool:
	var n := noeud
	while n != null and n != app.body:
		if str(n.name).begins_with("FinanceTab"): return true
		n = n.get_parent()
	return false

func textes_visibles(hors_barre: bool = false) -> Array[String]:
	var sortie: Array[String] = []
	for t: Array in textes_places(app.body, hors_barre): sortie.append(str(t[2]))
	return sortie

## [ligne, x, texte] des textes visibles sous `racine`, dans l'ordre de lecture (ligne de 12 px, puis gauche à droite).
func textes_places(racine: Node, hors_barre: bool = false) -> Array:
	var trouves: Array = []
	for noeud: Node in racine.find_children("*", "Control", true, false):
		var c := noeud as Control
		if not c.is_visible_in_tree(): continue
		if hors_barre and _dans_barre_onglets(c): continue
		var t := ""
		if c is Label: t = (c as Label).text
		elif c is Button: t = (c as Button).text
		elif c is RichTextLabel: t = (c as RichTextLabel).get_parsed_text()
		t = t.strip_edges()
		if t.is_empty(): continue
		var r := c.get_global_rect()
		trouves.append([snappedf(r.position.y, 12.0), r.position.x, t.replace("\n", " "), r.get_center().y])
	trouves.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	return trouves

func ecran(nom: String, ouvrir: Callable) -> void:
	await ouvrir.call()
	await settle()
	var textes := textes_visibles()
	if not proof.is_empty():
		var f := FileAccess.open(proof.path_join("textes-%s.txt" % nom), FileAccess.WRITE)
		f.store_string("\n".join(PackedStringArray(textes)))
		f.close()
	check(not textes.is_empty(), "%s : textes lus" % nom)
	paie_ecran(nom, textes_places(app.body))
	# Barre d'onglets chiffrés (Finances) : index de navigation, un libellé par onglet ; le corps ne le répète pas.
	var formes: Array[String] = []
	for t: String in textes_visibles(true): formes.append(LF.forme(t))
	for id: String in LF.ids():
		var cible := LF.forme(LF.libelle(id))
		var n := formes.count(cible)
		check(n <= int(MAX_PAR_ECRAN.get(id, 1)), "%s : le libellé « %s » (%s) n'apparaît qu'une fois (%d)" % [nom, LF.libelle(id), id, n])
	for interdit: String in INTERDITS:
		check(not formes.has(LF.forme(interdit)), "%s : libellé ambigu « %s » absent" % [nom, interdit])

	mots(nom, textes)

## « Un mot = un chiffre », la fin (24/12/2026) : une marge dit laquelle, le plafond salarial est toujours celui de la saison.
func mots(nom: String, textes: Array) -> void:
	for t: String in textes:
		var f := LF.forme(t)
		check(not f.begins_with("marge") or f.begins_with("marge courante") or f.begins_with("marge salariale"), "%s : « %s » dit quelle marge" % [nom, t])
		check(not (t.to_lower().contains("plafond") and t.contains("/sem.")), "%s : « %s » : jamais de plafond par semaine" % [nom, t])

## Plafond de la ligue attendu à l'écran, calculé sans le glossaire (« 10,7 M€ ») ; vide sans règle de plafond.
func plafond_attendu() -> String:
	var saison: Dictionary = app.model.clubLife.jauges.seasons[0]
	return ("%.1f M€" % (float(saison.cap) / 1000000.0)).replace(".", ",") if saison.get("cap") != null else ""

func textes_sous(noeud: Node) -> Array:
	return textes_places(noeud).map(func(t: Array) -> String: return str(t[2])) if noeud != null else []

func dit(lieu: String, noeud: Node, voulu: String) -> void:
	var lus := textes_sous(noeud)
	check(lus.any(func(t: String) -> bool: return t.to_lower().contains(voulu.to_lower())), "%s (%s) : « %s » dans %s" % [lieu, SalaryDisplay.period, voulu, " · ".join(PackedStringArray(lus))])

## Recrutement après un achat et une vente : Alloué − Engagé = Restant (l'engagé déduit les ventes, comme la Synthèse).
func engage_net() -> void:
	var budget: Variant = app.model.finance.get("transferBudget")
	check(budget is Dictionary and bool(budget.get("actif", false)), "Recrutement : budget de transferts actif")
	if not budget is Dictionary: return
	var garde: Dictionary = budget.duplicate()
	budget.merge({"depense": 120000, "reconstitue": 40000, "disponible": int(budget.enveloppe) + int(budget.report) + int(budget.rallonge) - 80000}, true)
	await ouvrir_route("Recrutement").call()
	await settle()
	var recherche: Dictionary = app.management_ui.market.duplicate(true)
	app.management_ui.market.immersive_tab = 0
	app._render(false)
	await settle()
	var lus: Array = []
	for id: String in ["RecruitmentBudgetAllocated", "RecruitmentBudgetSpent", "RecruitmentTransferBudget"]:
		var valeurs := textes_sous(app.find_child(id, true, false)).filter(func(t: String) -> bool: return not montant(t).is_empty())
		check(not valeurs.is_empty(), "Recrutement : montant de %s" % id)
		if not valeurs.is_empty(): lus.append(float(montant(valeurs[0])[0]))
	check(lus.size() == 3 and lus[1] == 80000.0 and lus[0] - lus[1] == lus[2], "Recrutement : Alloué − Engagé = Restant (%s)" % str(lus))
	app.model.finance.transferBudget = garde
	app.management_ui.market = recherche

## Montant lu dans un texte (« −310 000 € », « 221 k€ », « 1,25 M€ ») : [euros, demi-pas d'arrondi de l'affichage], [] sinon.
func montant(texte: String) -> Array:
	var re := RegEx.new()
	re.compile("([0-9][0-9 \u00a0\u202f]*(?:,[0-9]+)?)\\s*(k€|M€|€)")
	var m := re.search(texte)
	if m == null: return []
	var brut := m.get_string(1).replace(" ", "").replace("\u00a0", "").replace("\u202f", "")
	var decimales := brut.get_slice(",", 1).length() if brut.contains(",") else 0
	var echelle := 1000.0 if m.get_string(2) == "k€" else 1000000.0 if m.get_string(2) == "M€" else 1.0
	return [float(brut.replace(",", ".")) * echelle, 0.5 * echelle / pow(10.0, decimales) if echelle > 1.0 else 0.0]

## Montant affiché à droite d'un libellé de la paie, sur la même ligne (centres à moins de 20 px).
func paie_lue(places: Array) -> Dictionary:
	var lu := {}
	for etiquette: Array in places:
		for id: String in PAIE:
			if LF.forme(str(etiquette[2])) != LF.forme(LF.libelle(id)): continue
			var meilleur: Array = []
			var ecart := INF
			for autre: Array in places:
				if autre == etiquette or float(autre[1]) <= float(etiquette[1]) or absf(float(autre[3]) - float(etiquette[3])) > 20.0: continue
				var m := montant(str(autre[2]))
				if not m.is_empty() and float(autre[1]) - float(etiquette[1]) < ecart:
					ecart = float(autre[1]) - float(etiquette[1])
					meilleur = m
			if not meilleur.is_empty():
				if not lu.has(id): lu[id] = []
				(lu[id] as Array).append(meilleur)
	return lu

## Masse totale = Salaires joueurs + Cotisations, même semaine de paie, mêmes montants sur tous les écrans.
func paie_ecran(nom: String, places: Array) -> void:
	var paie := P.payroll(app.model)
	var ref := {"salaires_joueurs": float(paie.paid_weekly), "cotisations": float(paie.contributions_weekly), "masse_totale": float(paie.charge_weekly)}
	var lu := paie_lue(places)
	var ecran_nom := nom
	nom = str(app.model.get("club", {}).get("name", "")) + " › " + nom
	for id: String in PAIE_ATTENDUE.get(ecran_nom, []):
		check(lu.has(id), "%s : %s affiché avec son montant" % [nom, LF.libelle(id)])
	for id: String in lu:
		for m: Array in lu[id]:
			check(absf(float(m[0]) - float(ref[id])) <= float(m[1]) + 1.0, "%s : %s %.0f € = %.0f € (saison ÷ 52)" % [nom, LF.libelle(id), float(m[0]), float(ref[id])])
	if lu.has("masse_totale") and lu.has("salaires_joueurs"):
		var masse: Array = lu.masse_totale[0]
		var salaires: Array = lu.salaires_joueurs[0]
		check(float(masse[0]) + float(masse[1]) >= float(salaires[0]) - float(salaires[1]), "%s : Masse totale ≥ Salaires joueurs" % nom)
		if lu.has("cotisations"):
			var cotisations: Array = lu.cotisations[0]
			check(absf(float(masse[0]) - float(salaires[0]) - float(cotisations[0])) <= 1.0 + float(masse[1]) + float(salaires[1]) + float(cotisations[1]),
				"%s : Masse totale − Salaires joueurs = Cotisations affichées (%.0f − %.0f ≠ %.0f)" % [nom, float(masse[0]), float(salaires[0]), float(cotisations[0])])

## Les trois chiffres : une seule base, la semaine = le total de la saison ÷ 52 (ce que le moteur débite vraiment sur la
## saison, réparti sur 52 semaines) ; différence = cotisations, au taux du budget ; flux de la semaine sur la même base.
func paie_modele(club: String) -> void:
	var paie := P.payroll(app.model)
	var semaines := int(paie.weeks)
	var taux := float(paie.contributions)
	check(semaines > 0 and taux > 0.0, "%s : budget de saison actif (cotisations)" % club)
	check(float(paie.charge_weekly) >= float(paie.paid_weekly), "%s : Masse totale ≥ Salaires joueurs" % club)
	check(absf(float(paie.charge_weekly) - float(paie.paid_weekly) - float(paie.contributions_weekly)) <= 1.0, "%s : Masse totale − Salaires joueurs = Cotisations" % club)
	var annuel := float(paie.players_weekly) * 52.0
	check(absf(float(paie.paid_weekly) * 52.0 - annuel) <= 50.0 * 52.0, "%s : Salaires joueurs × 52 = salaires des contrats sur la saison (%.0f)" % [club, annuel])
	check(absf(float(paie.contributions_weekly) * 52.0 - annuel * taux) <= 100.0 * 52.0, "%s : Cotisations × 52 = cotisations de la saison au taux du budget" % club)
	var finance: Variant = app.model.get("clubLife", {}).get("clubStrategy", {}).get("finance")
	check(finance is Dictionary and finance.has("budget"), "%s : finances de la stratégie avec budget de saison" % club)
	if not (finance is Dictionary and finance.has("budget")): return
	check(int(finance.get("weeksPerSeason", 0)) == semaines, "%s : semaines de la saison = semaines de paie du moteur" % club)
	# Ce que le moteur débite sur toute la saison (weeklyWages à chaque semaine de jeu) = Masse totale × 52.
	check(absf(float(finance.weeklyWages) * semaines - float(paie.charge_weekly) * 52.0) <= 100.0 * (semaines + 52),
		"%s : Masse totale × 52 = masse débitée sur la saison (%.0f × 52 ≠ %.0f × %d)" % [club, float(paie.charge_weekly), float(finance.weeklyWages), semaines])
	# Recettes, charges et masse de la semaine affichée : même base (saison ÷ 52), charges = masse + autres charges.
	var vue := P.finance_affichee(app.model, finance)
	check(absf(float(vue.weeklyWages) - float(paie.charge_weekly)) <= 1.0, "%s : Masse totale des flux = Masse totale de la paie" % club)
	check(absf(float(vue.weeklyIncome) * 52.0 - float(finance.weeklyIncome) * semaines) <= 50.0 * 52.0, "%s : Recettes /sem. × 52 = recettes de la saison" % club)
	check(absf(float(vue.weeklyCosts) * 52.0 - float(finance.weeklyCosts) * semaines) <= 150.0 * (semaines + 52), "%s : Charges /sem. × 52 = charges de la saison" % club)
	check(float(vue.weeklyCosts) >= float(vue.weeklyWages), "%s : Charges /sem. ≥ Masse totale" % club)

## Réglages (semaine, mois, an), décision de Léo du 22/12/2026 (« je suis ta recommandation ») : l'an affiché = la somme
## exacte de la saison à 1 € près (contrats × 52, cotisations au taux du budget) ; le mois = an ÷ 12 à l'euro (mois × 12 =
## an à quelques euros) ; la semaine = an ÷ 52 à la centaine ; Masse totale − Salaires joueurs = Cotisations dans chaque
## période (à 1 €, 2 € au mois : trois montants arrondis à l'euro).
func periodes(club: String) -> void:
	var lus := {}
	for periode: String in SalaryDisplay.PERIODS:
		SalaryDisplay.configure(periode)
		for ecran_nom: String in ["bureau", "finances-budget"]:
			await (ouvrir_route("Bureau") if ecran_nom == "bureau" else ouvrir_finances("budget")).call()
			await settle()
			var lu := paie_lue(textes_places(app.body))
			if lu.has("salaires_joueurs"):
				var cle := ecran_nom + " › Salaires joueurs"
				if not lus.has(cle): lus[cle] = {}
				lus[cle][periode] = lu.salaires_joueurs[0]
		app.management_ui["immersive08_strategy_tab"] = 0
		await ouvrir_route("Stratégie").call()
		for attente in 3: await settle()
		var tuile: Node = app.body.find_child("DirectionLien_Salaires", true, false)
		if tuile != null:
			for t: Array in textes_places(tuile):
				var m := montant(str(t[2]))
				if m.is_empty(): continue
				if not lus.has("strategie › Masse totale"): lus["strategie › Masse totale"] = {}
				lus["strategie › Masse totale"][periode] = m
				break
	SalaryDisplay.configure("weekly")
	var paie := P.payroll(app.model)
	var annuel := {"Salaires joueurs": float(paie.paid_annual), "Masse totale": float(paie.charge_annual)}
	for cle: String in ["bureau › Salaires joueurs", "finances-budget › Salaires joueurs", "strategie › Masse totale"]:
		var v: Dictionary = lus.get(cle, {})
		check(v.size() == 3, "%s › %s : lu par semaine, par mois et par an (%d)" % [club, cle, v.size()])
		if v.size() < 3: continue
		var sem: Array = v.weekly
		var mois: Array = v.monthly
		var an: Array = v.annual
		var exact: float = annuel[cle.get_slice(" › ", 1)]
		check(absf(float(an[0]) - exact) <= 1.0 + float(an[1]), "%s › %s : an = somme exacte de la saison (%.0f ≠ %.0f)" % [club, cle, float(an[0]), exact])
		check(absf(float(mois[0]) - exact / 12.0) <= 1.0 + float(mois[1]), "%s › %s : mois = an ÷ 12 à l'euro (%.0f ≠ %.0f ÷ 12)" % [club, cle, float(mois[0]), exact])
		check(absf(float(mois[0]) * 12.0 - float(an[0])) <= 12.0 + float(mois[1]) * 12.0 + float(an[1]),
			"%s › %s : mois × 12 = an à quelques euros (%.0f × 12 ≠ %.0f)" % [club, cle, float(mois[0]), float(an[0])])
		check(absf(float(sem[0]) - roundf(exact / 52.0 / 100.0) * 100.0) <= 100.0 + float(sem[1]), "%s › %s : semaine = an ÷ 52 (%.0f ≠ %.0f ÷ 52)" % [club, cle, float(sem[0]), exact])
	var masse: Dictionary = lus.get("strategie › Masse totale", {})
	var salaires: Dictionary = lus.get("finances-budget › Salaires joueurs", {})
	for periode: String in SalaryDisplay.PERIODS:
		if not (masse.has(periode) and salaires.has(periode)): continue
		var cotisations := float(paie.contributions_weekly) if periode == "weekly" else float(paie.contributions_annual) / (12.0 if periode == "monthly" else 1.0)
		check(absf(float(masse[periode][0]) - float(salaires[periode][0]) - cotisations) <= (2.0 if periode == "monthly" else 1.0) + float(masse[periode][1]) + float(salaires[periode][1]),
			"%s : Masse totale − Salaires joueurs = Cotisations (%s : %.0f − %.0f ≠ %.0f)" % [club, periode, float(masse[periode][0]), float(salaires[periode][0]), cotisations])

## Total attendu à l'écran pour une somme de salaires hebdomadaires de contrats : calcul indépendant des écrans.
func total_attendu(hebdo: float) -> float:
	match SalaryDisplay.period:
		"monthly": return roundf(hebdo * 52.0 / 12.0)
		"annual": return roundf(hebdo * 52.0)
	return roundf(hebdo / 100.0) * 100.0

func lire_total(lieu: String, noeud: Node, hebdo: float) -> void:
	var lu: Array = []
	if noeud is Label or noeud is Button: lu = montant(str(noeud.text))
	check(not lu.is_empty(), "%s (%s) : montant lu" % [lieu, SalaryDisplay.period])
	if not lu.is_empty():
		check(absf(float(lu[0]) - total_attendu(hebdo)) <= 1.0, "%s (%s) : %.0f € = total exact %.0f €" % [lieu, SalaryDisplay.period, float(lu[0]), total_attendu(hebdo)])

func titre_lu(lieu: String, racine: Node, id: String) -> void:
	var trouve := false
	if racine != null:
		for l: Node in racine.find_children("*", "Label", true, false):
			var texte := l as Label
			if texte.text.to_lower() != LF.intitule(id).to_lower(): continue
			trouve = true
			var police := texte.get_theme_font("font")
			var large := police.get_string_size(texte.text, HORIZONTAL_ALIGNMENT_LEFT, -1, texte.get_theme_font_size("font_size")).x
			check(large <= texte.size.x + 1.0, "%s (%s) : « %s » entier (%.0f px dans %.0f)" % [lieu, SalaryDisplay.period, texte.text, large, texte.size.x])
	check(trouve, "%s (%s) : libellé « %s »" % [lieu, SalaryDisplay.period, LF.intitule(id)])

func prolongeable() -> Dictionary:
	for p: Dictionary in app.model.get("squad", []):
		if p.get("renewal", {}).get("available", false): return p
	return {}

func piste() -> Dictionary:
	for p: Dictionary in app.model.get("market", []):
		if bool(p.get("available", false)) and float(p.get("salary", 0)) > 0.0: return p
	return {}

## Contrats, tuile de l'Effectif, offre à un joueur, accord et prolongation : même total que les Finances dans les trois
## périodes ; le total APRÈS signature porte son propre libellé (« Salaires après signature »).
func contrats_et_offre(club: String) -> void:
	var joueurs := float(P.payroll(app.model).players_weekly)
	var recrue := piste()
	var sortant := prolongeable()
	check(not recrue.is_empty(), "%s : une piste du marché pour l'écran d'offre" % club)
	for periode: String in SalaryDisplay.PERIODS:
		SalaryDisplay.configure(periode)
		await effectif_ensemble()
		lire_total(club + " › Effectif", valeur_tuile(), joueurs)
		var onglet := app.find_child("RosterTab2", true, false) as Button
		check(onglet != null, "%s : onglet Contrats" % club)
		if onglet != null:
			onglet.pressed.emit()
			await settle()
			lire_total(club + " › Contrats", app.find_child("ContractReviewWage", true, false), joueurs)
			titre_lu(club + " › Contrats", app.find_child("ContractReviewStatWages", true, false), "salaires_joueurs")
		if not recrue.is_empty():
			app._clear_dialogs()
			# L’écran d’offre qui montre la masse (transfert_contrat.gd) ; la négociation donnant-donnant n’en montre pas.
			Pages.ouvrir(app, "contrat_agent", {"player_id": str(recrue.id), "libre": true})
			for essai in 20:
				await worker()
				if app.find_child("Transfert_contrat_masse_montant", true, false) != null: break
			lire_total(club + " › Offre", app.find_child("Transfert_contrat_masse_montant", true, false), joueurs)
			titre_lu(club + " › Offre", app.find_child("Transfert_contrat_masse", true, false), "salaires_joueurs")
			if not plafond_attendu().is_empty(): dit(club + " › Offre", app.find_child("Transfert_contrat_masse", true, false), "Marge salariale ")
			for t: Array in textes_places(app.body): check(not str(t[2]).to_lower().begins_with("masse salariale"), "%s › Offre : ancien titre absent (« %s »)" % [club, str(t[2])])
		var fond := Control.new()
		root.add_child(fond)
		Accord._masse(app, fond, 0.0, {"masseApres": joueurs + 1230.0, "salaire": 1230})
		await settle()
		lire_total(club + " › Accord", fond.find_child("Transfert_accord_masse_apres", true, false), joueurs + 1230.0)
		fond.queue_free()
		if not sortant.is_empty():
			await ouvrir_route("Effectif").call()
			Negotiation.open(app, sortant, false)
			await settle()
			var fenetre := app.get_node_or_null("ContractOffer")
			var champ: SpinBox = fenetre.find_child("OfferSalary", true, false) as SpinBox if fenetre != null else null
			check(champ != null, "%s › Prolongation ouverte (%s)" % [club, periode])
			if champ != null:
				var apres := joueurs + float(SalaryDisplay.input_weekly(champ)) - float(sortant.get("salary", 0))
				lire_total(club + " › Prolongation", fenetre.find_child("NegoMasseApres", true, false), apres)
				titre_lu(club + " › Prolongation", fenetre.find_child("NegoMasse", true, false), "salaires_apres")
				dit(club + " › Prolongation", fenetre.find_child("NegoTransferts", true, false), "Trésorerie après prime")
				if not plafond_attendu().is_empty(): dit(club + " › Prolongation", fenetre.find_child("NegoMasse", true, false), "plafond " + plafond_attendu())
				mots(club + " › Prolongation", textes_sous(fenetre))
			app._clear_dialogs()
			await settle()
	# 1280 × 720, montants à l'an : la rangée des tuiles de l'Effectif reste entière dans l'écran, à 12 px au moins.
	SalaryDisplay.configure("annual")
	var origine := root.size
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(root.size)
	await settle()
	await effectif_ensemble()
	var rangee := app.find_child("RosterTuilesTotaux", true, false) as Control
	check(rangee != null, "%s › Effectif 1280 × 720 : rangée des tuiles" % club)
	if rangee != null:
		for tuile: Node in rangee.get_children():
			var c := tuile as Control
			if c == null: continue
			var bord := c.get_global_rect().end.x
			check(bord <= minf(rangee.get_global_rect().end.x, 1280.0) + 1.0, "%s › Effectif 1280 × 720 : %s dans l'écran (%.0f px)" % [club, c.name, bord])
			for l: Node in c.find_children("*", "Label", true, false):
				check((l as Label).get_theme_font_size("font_size") >= 12, "%s › Effectif 1280 × 720 : « %s » à 12 px au moins" % [club, (l as Label).text])
	SalaryDisplay.configure("weekly")
	root.size = origine
	DisplayServer.window_set_size(origine)
	await settle()
	app._navigate("Bureau")
	await settle()

## Effectif, onglet « Vue d’ensemble » (l’onglet choisi est gardé d’une visite à l’autre).
func effectif_ensemble() -> void:
	await ouvrir_route("Effectif").call()
	await settle()
	var onglet := app.find_child("RosterTab0", true, false) as Button
	if onglet != null: onglet.pressed.emit()
	await settle()

func valeur_tuile() -> Node:
	var tuile := app.find_child("TotalTuile_Masse", true, false)
	return tuile.find_child("TuileValeur", true, false) if tuile != null else null

## Salle du conseil (« Les moyens ») : la vraie vue du rendez-vous, montée sur le modèle de la carrière.
class DirecteurConseil extends Node:
	var app: Control
	func command(_nom: String, _payload: Dictionary = {}) -> void: pass
	func close_room() -> void: pass
	func _refresh_controls() -> void: pass

func salle_du_conseil() -> void:
	app._clear_dialogs()
	var directeur := DirecteurConseil.new()
	directeur.app = app
	root.add_child(directeur)
	var vue := BoardView.new()
	vue.director = directeur
	vue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(vue)
	vue.update_frame(app.model, {"meetingId": "board:libelles", "completed": true})
	await settle()
	var places := textes_places(vue)
	if not proof.is_empty():
		var lignes: PackedStringArray = []
		for t: Array in places: lignes.append(str(t[2]))
		var f := FileAccess.open(proof.path_join("textes-conseil.txt"), FileAccess.WRITE)
		f.store_string("\n".join(lignes))
		f.close()
	paie_ecran("conseil", places)
	vue.queue_free()
	directeur.queue_free()
	await settle()

func ouvrir_finances(tab: String, echeances: bool = false) -> Callable:
	return func() -> void:
		app._clear_dialogs()
		app.management_ui[Finance.KEY] = tab
		app.management_ui[Finance.WAGES_SCOPE_KEY] = echeances
		app._navigate("Bureau")
		await settle()
		app._navigate("Finances")

func ouvrir_route(route: String, cle_onglet: String = "", onglet: String = "") -> Callable:
	return func() -> void:
		app._clear_dialogs()
		if not cle_onglet.is_empty(): app.management_ui[cle_onglet] = onglet
		app._navigate("Bureau")
		await settle()
		app._navigate(route)

func glossaire() -> void:
	var vus := {}
	for id: String in LF.ids():
		var d: Dictionary = LF.GRANDEURS[id]
		check(not str(d.libelle).is_empty() and d.has("unite") and not str(d.get("def", "")).is_empty(), "Glossaire : %s a libellé, unité et définition" % id)
		var f := LF.forme(str(d.libelle))
		check(not vus.has(f), "Glossaire : « %s » (%s) ne répète pas le libellé de %s" % [d.libelle, id, str(vus.get(f, ""))])
		vus[f] = id
		check(str(d.unite) in ["", "periode", "/sem.", "/saison"], "Glossaire : unité connue pour %s" % id)
	# Période des salaires : l'unité suit Réglages, jamais mélangée.
	for p: String in SalaryDisplay.PERIODS:
		SalaryDisplay.configure(p)
		check(LF.intitule("salaires_joueurs").ends_with(SalaryDisplay.period_label(true)), "Glossaire : Salaires joueurs en %s" % p)
		check(LF.intitule_hebdo("masse_totale").ends_with("/sem."), "Glossaire : flux hebdomadaire toujours /sem. (%s)" % p)
	SalaryDisplay.configure("weekly")

## Chaque libellé du glossaire est lu par au moins un écran ; aucun écran audité n'écrit en dur un libellé du glossaire.
func usage() -> void:
	var fichiers: Array[String] = []
	_lister("res://ui", fichiers)
	var sources := {}
	for chemin: String in fichiers:
		if chemin.ends_with("libelles_finance.gd"): continue
		sources[chemin] = FileAccess.get_file_as_string(chemin)
	var motif := RegEx.new()
	motif.compile("LF\\.(?:libelle|intitule|intitule_hebdo|intitule_saison|unite)\\(\"([a-z_]+)\"\\)|LF\\.GRANDEURS\\[\"([a-z_]+)\"\\]")
	var utilises := {}
	for chemin: String in sources:
		for m: RegExMatch in motif.search_all(str(sources[chemin])):
			utilises[m.get_string(1) if not m.get_string(1).is_empty() else m.get_string(2)] = chemin
	for id: String in LF.ids():
		check(utilises.has(id), "Glossaire : « %s » est utilisé par un écran" % id)
	for id: String in utilises:
		check(LF.GRANDEURS.has(id), "Écran : grandeur « %s » connue du glossaire" % id)
	# Libellés écrits en dur : seules les écritures « Trésorerie »/« Budget de transferts » comme intitulé entier d'étiquette.
	for chemin: String in ["res://ui/immersive08/office_bureau_gauche.gd", "res://ui/immersive08/club_conseil.gd", "res://ui/immersive08/finance_synthese.gd", "res://ui/immersive08/finance_onglets.gd", "res://ui/immersive08/finance_mercato.gd"]:
		var texte: String = str(sources.get(chemin, ""))
		for litteral: String in ["\"Caisse\"", "\"Salaires et cotisations\"", "\"TRANSFERTS RESTANTS\"", "\"Salaires · semaine\"", "\"Budget de transferts\"", "\"MARGE COURANTE\""]:
			check(not texte.contains(litteral), "%s : plus de libellé écrit en dur %s" % [chemin.get_file(), litteral])

	# Réglages : plus de bulle d'arrondi ni de règle de calcul ; l'accord ne nomme jamais « Salaires joueurs » le total après signature.
	for interdit: String in ["hebdomadaire × 52", "arrondis à la centaine", "base 52", "semaine de paie"]:
		var fautifs: Array[String] = []
		for chemin: String in sources:
			if not str(sources[chemin]).contains(interdit): continue
			for ligne: String in str(sources[chemin]).split("\n"):
				if not ligne.strip_edges().begins_with("#") and ligne.get_slice(" # ", 0).contains(interdit): fautifs.append(chemin.get_file())
		check(fautifs.is_empty(), "Texte « %s » absent des écrans %s" % [interdit, str(fautifs)])
	check(not str(sources.get("res://ui/immersive08/transfert_accord.gd", "LF.libelle(\"salaires_joueurs\")")).contains("LF.libelle(\"salaires_joueurs\")"), "Accord : le total après signature a son propre libellé")

func _lister(dossier: String, sortie: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dossier):
		if f.ends_with(".gd"): sortie.append(dossier.path_join(f))
	for d: String in DirAccess.get_directories_at(dossier): _lister(dossier.path_join(d), sortie)

func run() -> void:
	glossaire()
	usage()
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await worker()
	await command("import", {"text":FileAccess.get_file_as_string(proof.path_join("career.json"))})
	await ContextualFlow.settle_club_meetings(app, self, check)
	await ecran("bureau", ouvrir_route("Bureau"))
	for onglet: String in ["overview", "jeu", "direction", "infrastructure", "staff", "organigramme", "history"]:
		await ecran("club-" + onglet, ouvrir_route("Club", "immersive08_club_tab", onglet))
	for tab: String in ["summary", "cash", "wages", "transfers", "budget", "clubs"]:
		await ecran("finances-" + tab, ouvrir_finances(tab))
	await ecran("finances-echeances", ouvrir_finances("wages", true))
	await ecran("recrutement", ouvrir_route("Recrutement"))
	await ecran("selections", ouvrir_route("Sélections"))
	await ecran("reception", ouvrir_route("Réception"))
	await ecran("effectif", ouvrir_route("Effectif"))
	await ecran("travail-du-club", ouvrir_route("Travail du club"))
	await ecran("strategie", ouvrir_route("Stratégie"))
	paie_modele(str(app.model.get("club", {}).get("name", "club 1")))
	await periodes(str(app.model.get("club", {}).get("name", "club 1")))
	await contrats_et_offre(str(app.model.get("club", {}).get("name", "club 1")))
	await engage_net()
	await salle_du_conseil()
	# Autres clubs : la paie sur le Bureau, le Club, les Finances et la salle du conseil.
	for rang in range(1, int(OS.get_environment("CD_LIBELLES_CARRIERES"))):
		await command("import", {"text":FileAccess.get_file_as_string(proof.path_join("career-%d.json" % rang))})
		await ContextualFlow.settle_club_meetings(app, self, check)
		var club := str(app.model.get("club", {}).get("name", "club %d" % (rang + 1)))
		paie_modele(club)
		await periodes(club)
		await contrats_et_offre(club)
		await ecran("bureau", ouvrir_route("Bureau"))
		for onglet: String in ["overview", "direction"]:
			await ecran("club-" + onglet, ouvrir_route("Club", "immersive08_club_tab", onglet))
		for tab: String in ["summary", "wages", "transfers", "budget"]:
			await ecran("finances-" + tab, ouvrir_finances(tab))
		await salle_du_conseil()
	var rapport := {"checks": checks, "failures": failures}
	if not proof.is_empty():
		var f := FileAccess.open(proof.path_join("rapport.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(rapport, "  "))
		f.close()
	print("LIBELLES_FINANCIERS %d contrôles, %d échec(s)" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
