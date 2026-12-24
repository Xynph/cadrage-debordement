extends RefCounted
## Finances › Budget « De la recette au résultat » (choix 12 de Léo, 07/12) : une cascade de la saison (les recettes
## montent, les charges descendent, le résultat prévu tombe au bout), puis trois décisions. Les montants viennent de la
## prévision du moteur (finance.budget.cascade, club-budget.cjs) ; sans budget de saison, la même cascade à la semaine.
const LF = preload("res://ui/libelles_finance.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const F = preload("res://ui/immersive08/finance_canvas.gd")
const Brique = preload("res://ui/immersive08/finance_briques.gd")

const PANNEAU_H := 874.0
const DECISION_H := 142.0
const HAUT_COURBE := 168.0
const BAS_COURBE := 718.0

static func _budget(app: Control, canvas: Control, zone: Rect2, finance: Dictionary) -> void:
	var panneau := Brique._panneau(canvas, Rect2(zone.position.x, zone.position.y, zone.size.x, PANNEAU_H), "", "FinanceCommitments")
	_icone(panneau, Rect2(24, 20, 30, 30), "rating", Charte.IVOIRE_2)
	var titre := D.text(panneau, 66, 46, "DE LA RECETTE AU RÉSULTAT", 32, Charte.IVOIRE, 700, 620)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.name = "CardTitle"
	_entete_pastilles(app, panneau, finance, zone.size.x)
	var colonnes := _colonnes(app, finance)
	_cascade(app, panneau, finance, colonnes, zone.size.x)
	_decisions(app, canvas, Rect2(zone.position.x, zone.position.y + PANNEAU_H + 16.0, zone.size.x, DECISION_H), finance)

# ---- En-tête : état de la saison et repères de la ligue -----------------------------------------------------------

static func _entete_pastilles(app: Control, panneau: Panel, finance: Dictionary, largeur: float) -> void:
	var restantes := int(finance.get("remainingWeeks", 0))
	var semaines := "%d sem. restantes / %d" % [restantes, int(finance.get("weeksPerSeason", 0))]
	var payroll := P.payroll(app.model)
	var montant := LF.montant_paie_de(payroll, "paid") + " " + G.salary_period(true)
	var l_masse := Pieces.largeur_pastille(LF.libelle("salaires_joueurs") + " " + montant, "people") + 6.0
	var x := largeur - 22.0 - l_masse
	_pastille_masse(app, panneau, x, 16.0, l_masse, montant)
	x -= Pieces.largeur_pastille(semaines, "clock") + 10.0
	Pieces.pastille(panneau, x, 16, semaines, "clock", "FinanceForecastWeeks", "", Charte.IVOIRE_2, Charte.PANNEAU_3, func(): F._vers(app, "budget"))
	var levers: Variant = finance.get("levers")
	if levers is Dictionary: _levers(panneau, levers, x - 10.0, 16.0, app)
	# Seconde ligne : propriétaire, plafonds de la ligue, charges et marge de la semaine.
	var reperes: Array = []
	var budget: Variant = finance.get("budget")
	if budget is Dictionary:
		var owner: Dictionary = budget.get("proprietaire", {})
		var enveloppe := float(owner.get("enveloppe", 0))
		var libelle := str(owner.get("libelle", "—"))
		reperes.append([libelle + (" · comble %s" % U.amount(enveloppe) if enveloppe > 0.0 else " · 0 € comblé"), "shield", "FinanceSeasonBudgetOwner",
			"%s : comble jusqu’à %s de pertes cette saison" % [libelle, U.amount(enveloppe)], Charte.CONFIANCE, func(): F._vers(app, "cash")])
		if budget.get("plafondSalarial") != null:
			reperes.append(["Plafond %s · marge %s" % [G.salary(F._annual_to_weekly(budget.plafondSalarial)), G.salary_gap(F._annual_to_weekly(budget.get("margePlafond")))], "shield", "FinanceSeasonBudgetCap",
				"Plafond salarial de la ligue", Pieces.VERT if float(budget.get("margePlafond", 0)) >= 0.0 else Pieces.ROUGE, func(): F._vers(app, "cash")])
		if budget.get("limiteRecettes") != null:
			reperes.append(["Limite 52 %% · marge %s" % G.salary_gap(F._annual_to_weekly(budget.get("margeRecettes"))), "shield", "FinanceSeasonBudgetRevenueLimit",
				"Limite salariale à 52 %% des recettes : %s" % G.salary(F._annual_to_weekly(budget.limiteRecettes)), Pieces.VERT if float(budget.get("margeRecettes", 0)) >= 0.0 else Pieces.ROUGE, func(): F._vers(app, "cash")])
		reperes.append([LF.intitule_saison("charges") + " %s" % U.amount(budget.get("chargesPrevues")), "arrow", "FinanceSeasonBudgetCosts", "Charges prévues sur la saison", Pieces.ROUGE, func(): F._vers(app, "cash")])
		var soutien := float(budget.get("apportPrevu", 0))
		if soutien > 0.0:
			reperes.append(["Soutien prévu +%s" % U.amount(soutien), "money", "FinanceSeasonBudgetSupport", "Apport attendu du propriétaire en fin de saison", Charte.CONFIANCE, func(): F._vers(app, "cash")])
	if finance.has("weeklyIncome") and finance.has("weeklyCosts"):
		var marge := float(finance.weeklyIncome) - float(finance.weeklyCosts)
		reperes.append([("▲ +" if marge > 0.0 else "▼ " if marge < 0.0 else "") + U.amount(marge) + " " + LF.unite("marge"), "", "FinanceMarginWeek", "Recettes régulières moins charges de la semaine, hors guichet", Pieces.ROUGE if marge < 0.0 else Pieces.VERT, func(): F._vers(app, "budget")])
	var gauche := 24.0
	for repere: Array in reperes:
		if gauche + Pieces.largeur_pastille(repere[0], repere[1]) > largeur - 22.0: break
		gauche += Pieces.pastille(panneau, gauche, 64, repere[0], repere[1], repere[2], repere[3], repere[4], Charte.PANNEAU_3, repere[5]) + 10.0

## Masse des joueurs (hors cotisations), cliquable vers les Salaires.
static func _pastille_masse(app: Control, panneau: Panel, x: float, y: float, largeur: float, montant: String) -> void:
	var pilule := D.rect(panneau, Rect2(x, y, largeur, 34), Charte.PANNEAU_3.lerp(Pieces.BLEU, .16), Charte.RAYON_PILULE)
	pilule.name = "FinanceSeasonBudgetPayroll"
	var contenu := Control.new()
	contenu.name = "FinancePlayersPayroll"
	contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pilule.add_child(contenu)
	D.place(contenu, Rect2(0, 0, largeur, 34))
	_icone(contenu, Rect2(11, 8, 18, 18), "people", Pieces.BLEU)
	var mot := D.text(contenu, 37, 24, LF.libelle("salaires_joueurs"), 18, Pieces.BLEU, 600, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
	D.text(contenu, 37 + mot.size.x / C.density + 7.0, 24, montant, 18, Pieces.BLEU, 700, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
	Pieces.rendre_cliquable(pilule, Vector2(largeur, 34), func(): F._open_wages(app, false), "FinanceSeasonBudgetPayrollLien", "Salaires des joueurs, hors cotisations", "Salaires des joueurs, hors cotisations", Charte.RAYON_PILULE)

# Leviers de redressement (consultatifs) : le verdict du directeur financier, puis une pastille courte par levier (icône
# et un mot, aucun montant : aucun effet exact avant d'agir) ; un clic ouvre l'écran où agir. Posées de droite à gauche.
static func _levers(card: Panel, levers: Dictionary, droite: float, haut: float, app: Control = null) -> void:
	var items: Array = levers.get("leviers", [])
	var etat := str(levers.get("etat", ""))
	var verdict: Array = ["Saison financée", "check", Charte.GAIN] if etat == "serein" else ["Vigilance", "warning", Charte.IVOIRE] if etat == "vigilance" else ["Perte", "warning", Charte.PERTE]
	var pieces: Array = []
	var largeur: float = Pieces.largeur_pastille(verdict[0], verdict[1])
	for i in items.size():
		var levier := _levier(app, str((items[i] as Dictionary).get("cle", "")))
		var l := Pieces.largeur_pastille(levier[0], levier[1])
		if droite - largeur - l - 10.0 < 720.0: break
		pieces.append(levier)
		largeur += l + 10.0
	var x := droite - largeur
	x += Pieces.pastille(card, x, haut, verdict[0], verdict[1], "FinanceLeversVerdict", str(levers.get("conclusion", "")), verdict[2]) + 10.0
	for i in pieces.size():
		x += Pieces.pastille(card, x, haut, pieces[i][0], pieces[i][1], "FinanceLever%d" % i, "", Charte.IVOIRE, Charte.PANNEAU_3, pieces[i][2]) + 10.0

## Levier du moteur → [mot, icône, écran où agir]. Sans `app` (aperçu isolé), la pastille n'est pas cliquable.
static func _levier(app: Control, cle: String) -> Array:
	var action := Callable()
	var entree: Array
	match cle:
		"amende": entree = [LF.libelle("masse_totale"), "people"]
		"salaires": entree = [LF.libelle("masse_totale"), "people"]
		"formation": entree = ["Formation", "school"]
		"installations": entree = ["Installations", "settings"]
		_: entree = ["Levier", "warning"]
	if app != null:
		match cle:
			"amende", "salaires": action = func(): F._open_wages(app, false)
			"formation": action = func(): app._navigate("Formation")
			_: action = func(): F._strategy(app)
	return [entree[0], entree[1], action]

# ---- Cascade -------------------------------------------------------------------------------------------------------

## Colonnes de la cascade : {id, nom, icone, couleur, genre (« plus », « moins », « total », « resultat »), valeur, action,
## bulle, poste (rang dans la répartition hebdomadaire des charges, -1 sinon)}.
static func _colonnes(app: Control, finance: Dictionary) -> Array:
	var colonnes: Array = []
	var budget: Variant = finance.get("budget")
	var detail: Variant = budget.get("cascade") if budget is Dictionary else null
	var vers_tresorerie := func(): F._vers(app, "cash")
	var staff := func(): F._strategy(app)
	var salaires := func(): F._open_wages(app, false)
	var formation := func(): F._vers_formation_ou_budget(app)
	if detail is Dictionary:
		colonnes.append(_col("FinanceCascadeLigue", "Ligue · partenaires", "money", Charte.GAIN, "plus", detail.ligue, vers_tresorerie, "Versement de la ligue, partenaires, subventions et aides de la saison"))
		colonnes.append(_col("FinanceCascadePublic", "Guichet · abonnés", "home", Charte.REPOS, "plus", detail.public, vers_tresorerie, "Abonnements, billetterie et buvettes de la saison"))
		colonnes.append(_col("FinanceSeasonBudgetBonus", "Prime classement", "trophy", Charte.ATTRIBUT_55, "plus", detail.prime, func(): app._navigate("Classements"), "Prime de classement attendue au rang actuel"))
		colonnes.append(_col("FinanceSeasonBudgetIncome", LF.intitule_saison("recettes"), "arrow", Charte.GAIN, "total", detail.recettes, vers_tresorerie, "Recettes prévues sur la saison"))
		colonnes.append(_col("FinanceAllocationRow2", "Staff et fonctionnement", "settings", Charte.PERTE, "moins", detail.fonctionnement, staff, "Staff, cotisations, fonctionnement et travaux courants de la saison", 2))
		colonnes.append(_col("FinanceAllocationRow0", LF.intitule_saison("masse_totale"), "people", Charte.INTENSIF, "moins", detail.salaires, salaires, "Salaires des joueurs et cotisations de la saison", 0))
		colonnes.append(_col("FinanceAllocationRow1", "Formation", "school", Charte.MORAL, "moins", detail.formation, formation, "Centre de formation sur la saison", 1))
		var hors := float(detail.horsBudget)
		if absf(hors) >= 1.0:
			colonnes.append(_col("FinanceCascadeHorsBudget", "Transferts · travaux", "renew", Charte.CONFIANCE, "plus" if hors > 0.0 else "moins", absf(hors), vers_tresorerie, "Transferts, primes de signature et travaux déjà passés"))
		if float(detail.amende) > 0.0:
			colonnes.append(_col("FinanceSeasonBudgetFine", "Amende ligue", "warning", Charte.PERTE, "moins", detail.amende, salaires, "Amende de la ligue encourue"))
		if float(detail.apport) > 0.0:
			colonnes.append(_col("FinanceCascadeApport", "Apport actionnaire", "shield", Charte.CONFIANCE, "moins", detail.apport, vers_tresorerie, "Apport de l’actionnaire déjà versé, retiré du résultat"))
		colonnes.append(_col("FinanceSeasonBudgetResult", LF.intitule("budget"), "check", Pieces.VERT if float(detail.resultat) >= 0.0 else Pieces.ROUGE, "resultat", detail.resultat, vers_tresorerie, "Recettes moins charges prévues de la saison"))
		return colonnes
	# Carrière sans budget de saison : la semaine type, avec les mêmes postes que la répartition des charges.
	var postes := F._weekly(finance)
	var recettes := float(finance.get("weeklyIncome", 0))
	colonnes.append(_col("FinanceCascadeRecettes", "Recettes", "money", Charte.GAIN, "total", recettes, vers_tresorerie, "Recettes de la semaine"))
	var teintes := [Charte.INTENSIF, Charte.MORAL, Charte.PERTE]
	var actions := [salaires, formation, staff]
	var charges := 0.0
	for i in [2, 0, 1]:
		var valeur := float(postes[i][2]) if postes[i][2] != null else 0.0
		charges += valeur
		colonnes.append(_col("FinanceAllocationRow%d" % i, str(postes[i][0]), str(postes[i][1]), teintes[i], "moins", valeur, actions[i], "Charge de la semaine", i))
	var marge := recettes - charges
	colonnes.append(_col("FinanceCascadeResultat", LF.intitule("marge"), "check", Pieces.VERT if marge >= 0.0 else Pieces.ROUGE, "resultat", marge, vers_tresorerie, "Recettes moins charges de la semaine"))
	return colonnes

static func _col(id: String, nom: String, icone: String, couleur: Color, genre: String, valeur: Variant, action: Callable, bulle: String, poste: int = -1) -> Dictionary:
	return {"id": id, "nom": nom, "icone": icone, "couleur": couleur, "genre": genre, "valeur": float(valeur), "action": action, "bulle": bulle, "poste": poste}

static func _cascade(app: Control, panneau: Panel, finance: Dictionary, colonnes: Array, largeur: float) -> void:
	# Niveaux : bas et haut de chaque barre dans l'unité des montants.
	var niveau := 0.0
	var plus_bas := 0.0
	var plus_haut := 1.0
	for colonne: Dictionary in colonnes:
		var v: float = colonne.valeur
		match str(colonne.genre):
			"plus":
				colonne.bas = niveau
				niveau += v
				colonne.haut = niveau
			"moins":
				colonne.haut = niveau
				niveau -= v
				colonne.bas = niveau
			"total":
				if is_zero_approx(niveau): niveau = v
				colonne.bas = minf(0.0, v)
				colonne.haut = maxf(0.0, v)
			_:
				colonne.bas = minf(0.0, v)
				colonne.haut = maxf(0.0, v)
		colonne.suite = niveau
		plus_bas = minf(plus_bas, colonne.bas)
		plus_haut = maxf(plus_haut, colonne.haut)
	var echelle := (BAS_COURBE - HAUT_COURBE) / (plus_haut - plus_bas)
	var y := func(v: float) -> float: return BAS_COURBE - (v - plus_bas) * echelle
	var pas := (largeur - 48.0) / colonnes.size()
	var barre_w := minf(150.0, pas * .64)
	# Part hebdomadaire des charges (ancienne « répartition des charges connues »), sous les colonnes de charges.
	var postes := F._weekly(finance)
	var total_hebdo := float(finance.get("weeklyCosts", 0))
	var repartition := Control.new()
	repartition.name = "FinanceAllocation"
	repartition.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in colonnes.size():
		var colonne: Dictionary = colonnes[i]
		var cx := 24.0 + pas * (i + .5)
		var zone := Brique._zone(panneau, Rect2(cx - pas * .5 + 6, 110, pas - 12, PANNEAU_H - 118), colonne.action, str(colonne.id), str(colonne.bulle))
		zone.accessibility_name = "%s %s. %s" % [colonne.nom, U.amount(colonne.valeur), colonne.bulle]
	D.line(panneau, Vector2(34, y.call(0.0)), Vector2(largeur - 34, y.call(0.0)), Charte.IVOIRE_3)
	panneau.add_child(repartition)
	D.place(repartition, Rect2(0, 0, largeur, PANNEAU_H))
	for i in colonnes.size():
		var colonne: Dictionary = colonnes[i]
		var cx := 24.0 + pas * (i + .5)
		var couleur: Color = colonne.couleur
		var genre := str(colonne.genre)
		var haut: float = y.call(colonne.haut)
		var h := maxf(6.0, float(y.call(colonne.bas)) - haut)
		if genre == "total":
			D.rect(panneau, Rect2(cx - barre_w * .5, haut, barre_w, h), Charte.PANNEAU.lerp(couleur, .2), 10, couleur)
		else:
			if genre == "resultat": D.rect(panneau, Rect2(cx - barre_w * .5 - 6, haut - 6, barre_w + 12, h + 12), Color(couleur, .25), 12)
			D.rect(panneau, Rect2(cx - barre_w * .5, haut, barre_w, h), couleur, 10)
		# Report du niveau vers la colonne suivante, en pointillé.
		if i < colonnes.size() - 1:
			var report: float = y.call(colonne.suite)
			var depart := cx + barre_w * .5 + 3.0
			while depart < cx + pas - barre_w * .5 - 6.0:
				D.rect(panneau, Rect2(depart, report - 1, 7, 2), Color(Charte.IVOIRE, .35))
				depart += 13.0
		var texte := U.amount(colonne.valeur)
		if genre == "plus" or (genre == "resultat" and float(colonne.valeur) > 0.0): texte = "+" + texte
		elif genre == "moins": texte = "−" + texte
		var resultat := genre == "resultat"
		var montant := D.text(panneau, cx, haut - (16.0 if resultat else 10.0), texte, 52 if resultat else 32, couleur if genre != "total" else Charte.IVOIRE, 800, pas + (60.0 if resultat else -6.0), HORIZONTAL_ALIGNMENT_CENTER)
		montant.add_theme_font_override("font", Charte.TITRE_EXTRA)
		montant.name = str(colonne.id) + "Valeur"
		_icone(panneau, Rect2(cx - 13, BAS_COURBE + 16, 26, 26), str(colonne.icone), couleur)
		var poste: int = colonne.poste
		var parent: Control = repartition if poste >= 0 else panneau
		var nom := C.wrap(colonne.nom, 20, Charte.IVOIRE if genre in ["total", "resultat"] else Charte.IVOIRE_2, true, 700)
		nom.uppercase = true
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nom.max_lines_visible = 2
		nom.add_theme_constant_override("line_spacing", 0)
		parent.add_child(nom)
		# Case presque aussi large que la colonne : « STAFF ET FONCTIONNEMENT » tient sur une ligne au plancher de 12 px (1280 × 720).
		D.place(nom, Rect2(cx - pas * .5 + 2, BAS_COURBE + 46, pas - 4, 56))
		if poste >= 0:
			var hebdo: Variant = postes[poste][2]
			var ligne := BAS_COURBE + 124.0
			D.text(parent, cx - 4, ligne, "—" if hebdo == null else ("−" + G.euros(hebdo) if float(hebdo) > 0.0 else G.euros(hebdo)), 20, couleur, 700, pas * .7, HORIZONTAL_ALIGNMENT_RIGHT)
			D.text(parent, cx, ligne + 26, "%d %%" % roundi(float(hebdo) * 100.0 / total_hebdo) if hebdo != null and total_hebdo > 0.0 else "—", 20, Charte.IVOIRE, 700, pas - 16, HORIZONTAL_ALIGNMENT_CENTER)
			D.text(parent, cx + 2, ligne, "/ sem.", 17, Charte.IVOIRE_2, 600, pas * .4)
		elif genre == "total" and finance.has("weeklyIncome"):
			D.text(panneau, cx - 4, BAS_COURBE + 124.0, "+" + G.euros(finance.weeklyIncome), 20, Charte.GAIN, 700, pas * .7, HORIZONTAL_ALIGNMENT_RIGHT)
			D.text(panneau, cx + 2, BAS_COURBE + 124.0, "/ sem.", 17, Charte.IVOIRE_2, 600, pas * .4)

# ---- Trois décisions ------------------------------------------------------------------------------------------------

static func _decisions(app: Control, canvas: Control, zone: Rect2, finance: Dictionary) -> void:
	var boutons_w := 440.0
	var largeur := (zone.size.x - boutons_w - 48.0) / 3.0
	var formation := [["−%s / sem." % G.euros(F.formation_weekly(finance)) if F.formation_weekly(finance) != null else "—", Pieces.BLEU]]
	if finance.get("budget") is Dictionary and float(finance.get("academyInvestment", 0)) > 0.0:
		formation.append(["dont %s en plus" % U.amount(finance.get("academyInvestment")), Charte.IVOIRE])
	var travaux: Array = []
	var devis: Variant = finance.get("facility")
	if not devis is Dictionary: travaux.append(["0 devis", Charte.IVOIRE])
	elif bool(devis.get("atMaximum", false)): travaux.append(["Niveau %s / 10" % G.n(devis.level), Pieces.VERT])
	else:
		if bool(devis.get("used", false)): travaux.append(["Travaux faits", Pieces.VERT])
		else: travaux.append(["Devis %s" % U.amount(devis.cost), Pieces.ORANGE if devis.get("affordable", true) != false else Pieces.ROUGE])
		travaux.append(["Niv. %s → %s" % [G.n(devis.level), G.n(devis.get("nextLevel", int(devis.level) + 1))], Charte.IVOIRE])
	var cartes := [
		["Centre de formation", "school", Charte.MORAL, formation, func(): app._navigate("Formation"), "Ouvrir · Formation"],
		["Installations", "home", Charte.INTENSIF, travaux, func(): F._strategy(app), "Ouvrir · Infrastructures"],
	]
	var transfert := Budget.data(app.model)
	if transfert.is_empty():
		cartes.append(["Recettes régulières", "money", Charte.GAIN, [["+%s / sem." % G.euros(finance.get("weeklyIncome", 0)), Pieces.VERT]], func(): F._ouvrir_onglet(app, "cash"), "Ouvrir · Trésorerie"])
	else:
		cartes.append(["Rallonge du conseil", "money", Charte.CONFIANCE, [_rallonge(transfert)], func():
			# La demande part d'une offre : on arrive sur le tableau et ses pistes, pas sur la Base.
			if app.management_ui.get("market") is Dictionary: app.management_ui.market.immersive_tab = 0
			app._navigate("Recrutement"), "Ouvrir · Recrutement : la demande se fait sur une offre hors budget"])
	for i in cartes.size():
		var carte: Array = cartes[i]
		var x := zone.position.x + i * (largeur + 16.0)
		var fond := D.rect(canvas, Rect2(x, zone.position.y, largeur, zone.size.y), Charte.PANNEAU, Charte.RAYON_PANNEAU, Charte.FILET)
		fond.name = "FinanceCommitment%d" % i
		Brique._zone(fond, Rect2(0, 0, largeur, zone.size.y), carte[4], "FinanceCommitmentLink%d" % i, str(carte[5]))
		var teinte: Color = carte[2]
		D.rect(fond, Rect2(22, (zone.size.y - 72) * .5, 72, 72), Charte.PANNEAU.lerp(teinte, .2), 16)
		_icone(fond, Rect2(40, (zone.size.y - 36) * .5, 36, 36), str(carte[1]), teinte)
		D.text(fond, 114, 56, str(carte[0]).to_upper(), 28, Charte.IVOIRE, 800, largeur - 170).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var px := 114.0
		for pastille: Array in carte[3]:
			px += Pieces.pastille(fond, px, 80, pastille[0], "", "FinanceDecision%d_%d" % [i, int(px)], "", pastille[1]) + 8.0
		_icone(fond, Rect2(largeur - 48, (zone.size.y - 28) * .5, 28, 28), "arrow", Charte.IVOIRE_2)
	var bx := zone.position.x + zone.size.x - boutons_w
	var principal := Brique._bouton(canvas, Rect2(bx, zone.position.y + 8, boutons_w, 66), "AJUSTER LE BUDGET", func(): F._strategy(app), "ivoire", "arrow", "FinanceAdjustBudget")
	principal.add_theme_font_size_override("font_size", C.font_px(28))
	principal.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var second := Brique._bouton(canvas, Rect2(bx, zone.position.y + 86, boutons_w, 48), "Décisions financières", func(): F._strategy(app), "lien", "arrow", "FinanceBudgetDecisions")
	second.alignment = HORIZONTAL_ALIGNMENT_CENTER

## État de la rallonge de transferts (budget-transferts.cjs) : la demande se fait au Recrutement, sur une offre refusée.
static func _rallonge(transfert: Dictionary) -> Array:
	var ferme := Budget.extension_closed(transfert)
	if ferme != "": return ["Fermé jusqu’au " + ferme, Pieces.ORANGE]
	if int(transfert.get("rallongesAccordees", 0)) >= int(transfert.get("rallongeMax", 0)): return ["%d / %d accordées" % [int(transfert.get("rallongesAccordees", 0)), int(transfert.get("rallongeMax", 0))], Charte.IVOIRE]
	if int(transfert.get("caisseLibre", 0)) <= int(transfert.get("reste", 0)): return ["Caisse trop juste", Pieces.ORANGE]
	return ["Possible", Pieces.VIOLET]

static func _icone(parent: Control, zone: Rect2, id: String, couleur: Color) -> void:
	var image := C.icon(id, int(zone.size.x), couleur)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)
