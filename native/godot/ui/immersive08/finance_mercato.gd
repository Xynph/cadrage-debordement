extends RefCounted
## Finances › Transferts « Mercato par poste » (choix 16 de Léo, 07/12) : un bandeau (budget, solde du mercato, fins de
## contrat, marché) puis une ligne par poste, façon Effectif ; « Chercher » ouvre le Recrutement filtré sur le poste.
## L'avis du staff vient des besoins du recrutement du moteur (decisions.recruitment.needs), jamais d'un calcul d'écran.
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
const Journal = preload("res://ui/immersive08/finance_journal.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Visuel = preload("res://ui/immersive08/centre_visuel.gd")
const Decisions = preload("res://ui/decision_views.gd")

## [numéros, nom, postes du moteur, emplacements du XV (0 = n° 1)].
const LIGNES := [
	["1 · 3", "Piliers", ["Pilier gauche", "Pilier droit"], [0, 2]],
	["2", "Talonneurs", ["Talonneur"], [1]],
	["4 · 5", "Deuxième ligne", ["Deuxième ligne"], [3, 4]],
	["6 · 7 · 8", "Troisième ligne", ["Troisième ligne", "Numéro 8"], [5, 6, 7]],
	["9", "Demis de mêlée", ["Demi de mêlée"], [8]],
	["10", "Ouvreurs", ["Demi d’ouverture"], [9]],
	["12 · 13", "Centres", ["Centre"], [11, 12]],
	["11 · 14 · 15", "Ailiers · arrière", ["Ailier", "Arrière"], [10, 13, 14]],
]
const BANDEAU_H := 176.0
## Vue du tableau : "" = par poste ; "arrivees" = la liste nominative des joueurs déjà engagés.
const VUE := "finance_mercato_vue"
const LIGNE_ARRIVEE := 62.0

static func _mercato(app: Control, canvas: Control, zone: Rect2, ledger: Array) -> void:
	_bandeau(app, canvas, Rect2(zone.position.x, zone.position.y, zone.size.x, BANDEAU_H))
	_tableau(app, canvas, Rect2(zone.position.x, zone.position.y + BANDEAU_H + 24.0, zone.size.x, zone.size.y - BANDEAU_H - 24.0), ledger)

# ---- Bandeau -------------------------------------------------------------------------------------------------------

static func _bandeau(app: Control, canvas: Control, zone: Rect2) -> void:
	var bandeau := Brique._panneau(canvas, zone, "", "FinanceTransferActions")
	var vers_recrutement := func(): app._navigate("Recrutement")
	var transfert := Budget.data(app.model)
	var market: Array = app.model.get("market", [])
	var accessibles := market.filter(func(joueur: Dictionary): return joueur.get("available", false)).size()
	var x := 0.0
	if not transfert.is_empty():
		var disponible := float(transfert.get("disponible", 0))
		var total := float(transfert.get("enveloppe", 0)) + float(transfert.get("report", 0)) + float(transfert.get("rallonge", 0)) + float(transfert.get("reconstitue", 0))
		var teinte := Charte.REPOS if disponible > 0.0 else Charte.PERTE
		Brique._zone(bandeau, Rect2(8, 8, 584, zone.size.y - 16), vers_recrutement, "FinanceTransferLeft", LF.libelle("budget_transferts") + " disponible · ouvrir le Recrutement")
		_etiquette(bandeau, 28, 38, LF.libelle("budget_transferts"), 360)
		var rallonge := _rallonge(transfert)
		var l := Pieces.largeur_pastille(rallonge[0], "money")
		Pieces.pastille(bandeau, 580 - l, 16, rallonge[0], "money", "FinanceTransferExtension", "Rallonge du conseil : se demande au Recrutement, sur une offre hors budget", rallonge[1])
		var montant := _grand(bandeau, 28, 112, G.euros(disponible), 60, teinte)
		montant.name = "FinanceTransferAvailable"
		var tx := 28.0 + montant.size.x / C.density + 16.0
		var detail := "/ %s · engagé %s" % [G.euros(total), G.euros(Budget.engaged(transfert))]
		if C.BODY.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(20))).x / C.density > 590.0 - tx: detail = "/ " + G.euros(total)
		Brique._texte(bandeau, tx, 110, detail, 20, Charte.IVOIRE_2, 590.0 - tx)
		D.bar(bandeau, Rect2(28, 134, 552, 12), disponible * 100.0 / total if total > 0.0 else 0.0, teinte)
		_separer(bandeau, 600, zone.size.y)
		var ventes := float(transfert.get("reconstitue", 0))
		var depenses := float(transfert.get("depense", 0))
		var solde := ventes - depenses
		Brique._zone(bandeau, Rect2(608, 8, 444, zone.size.y - 16), func(): F._ouvrir_onglet(app, "cash"), "FinanceTransferBalance", "Solde net du mercato · ouvrir la Trésorerie")
		_etiquette(bandeau, 628, 38, "Solde net du mercato", 410)
		_grand(bandeau, 628, 104, ("+" if solde > 0.0 else "−" if solde < 0.0 else "") + G.euros(absf(solde)), 52, Charte.GAIN if solde > 0.0 else Charte.PERTE if solde < 0.0 else Charte.IVOIRE)
		# Indemnités et ventes : les mots passent en bulle quand les montants ne tiennent plus dans la case.
		var textes := ["Indemnités %s" % G.euros(depenses), "Ventes %s" % G.euros(ventes)]
		if Pieces.largeur_pastille(textes[0]) + Pieces.largeur_pastille(textes[1]) + 8.0 > 420.0: textes = ["−" + G.euros(depenses), "+" + G.euros(ventes)]
		var px := 628.0
		px += Pieces.pastille(bandeau, px, 122, textes[0], "", "FinanceTransferFees", "Indemnités payées", Charte.PERTE if depenses > 0.0 else Charte.IVOIRE_2) + 8.0
		Pieces.pastille(bandeau, px, 122, textes[1], "", "FinanceTransferSales", "Ventes encaissées", Charte.GAIN if ventes > 0.0 else Charte.IVOIRE_2)
		_separer(bandeau, 1060, zone.size.y)
		x = 1060.0
	# Fins de contrat : le chiffre de la saison, la suivante, et un carré par joueur de l'effectif.
	var comptes := P.contract_counts(app.model)
	var finissants := int(comptes.end_of_season)
	var suivants := int(comptes.by_horizon) - finissants
	var large := 400.0
	Brique._zone(bandeau, Rect2(x + 8, 8, large - 16, zone.size.y - 16), func(): F._open_wages(app, true), "FinanceTransferEnding", "Contrats qui finissent cette saison · ouvrir les Salaires")
	_etiquette(bandeau, x + 20, 38, "Fins de contrat", large - 40)
	var chiffre := _grand(bandeau, x + 20, 106, str(finissants), 58, Pieces.ORANGE if finissants > 0 else Charte.IVOIRE)
	# La suite se dit plus court quand elle toucherait le filet de droite (12 px réels en 1280 × 720).
	var suite_x := 34.0 + chiffre.size.x / C.density
	var suite := "cette saison · %d la suivante" % suivants
	for court: String in ["cette saison · %d ensuite" % suivants, "saison · %d ensuite" % suivants]:
		if C.BODY.get_string_size(suite, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(20))).x / C.density > large - 8.0 - suite_x: suite = court
	Brique._texte(bandeau, x + suite_x, 104, suite, 20, Charte.IVOIRE_2, large - 60)
	var effectif: Array = app.model.get("squad", [])
	var pas := minf(14.0, (large - 40.0) / maxf(1.0, effectif.size()))
	for i in effectif.size():
		D.rect(bandeau, Rect2(x + 20 + i * pas, 132, pas - 3.0, 14), Pieces.ORANGE if i < finissants else Charte.PANNEAU_3, 3)
	_separer(bandeau, x + large, zone.size.y)
	x += large + 8.0
	# Marché et masse des joueurs.
	Brique._zone(bandeau, Rect2(x, 8, 160, zone.size.y - 16), vers_recrutement, "FinanceTransferReachable", "Joueurs accessibles sur le marché · ouvrir le Recrutement")
	_etiquette(bandeau, x + 12, 56, "Accessibles", 148)
	var n := _grand(bandeau, x + 12, 118, str(accessibles), 52, Charte.MORAL if accessibles > 0 else Charte.IVOIRE)
	Brique._texte(bandeau, x + 20 + n.size.x / C.density, 116, "/ %d" % market.size(), 20, Charte.IVOIRE_2, 90).name = "FinanceTransferMarket"
	x += 166.0
	var payroll := P.payroll(app.model)
	var masse := Control.new()
	masse.name = "FinanceTransferPayroll"
	masse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Brique._zone(bandeau, Rect2(x, 8, 240, zone.size.y - 16), func(): F._open_wages(app, false), "FinanceTransferPayrollLien", "Salaires des joueurs, hors cotisations · ouvrir les Salaires")
	bandeau.add_child(masse)
	D.place(masse, Rect2(x, 0, 240, zone.size.y))
	_etiquette(masse, 12, 56, LF.libelle("salaires_joueurs"), 224)
	_grand(masse, 12, 112, LF.montant_paie_de(payroll, "paid"), 42, Charte.CONFIANCE)
	Brique._texte(masse, 12, 144, G.salary_period(true), 20, Charte.IVOIRE_2, 200)
	var bouton := Brique._bouton(bandeau, Rect2(zone.size.x - 232, (zone.size.y - 68) * .5, 214, 68), "RECRUTEMENT", vers_recrutement, "ivoire", "search", "FinanceRecruitment")
	bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
	bouton.add_theme_font_size_override("font_size", C.font_px(28))

static func _rallonge(transfert: Dictionary) -> Array:
	var ferme := Budget.extension_closed(transfert)
	if ferme != "": return ["Rallonge fermée", Pieces.ORANGE]
	if int(transfert.get("rallongesAccordees", 0)) >= int(transfert.get("rallongeMax", 0)): return ["%d / %d rallonges" % [int(transfert.get("rallongesAccordees", 0)), int(transfert.get("rallongeMax", 0))], Charte.IVOIRE]
	if int(transfert.get("caisseLibre", 0)) <= int(transfert.get("reste", 0)): return ["Caisse trop juste", Pieces.ORANGE]
	return ["Rallonge possible", Pieces.VIOLET]

static func _etiquette(parent: Control, x: float, base: float, texte: String, largeur: float) -> void:
	D.text(parent, x, base, texte.to_upper(), 18, Charte.IVOIRE_2, 700, largeur)

static func _grand(parent: Control, x: float, base: float, texte: String, taille: int, couleur: Color) -> Label:
	var label := D.text(parent, x, base, texte, taille, couleur, 800)
	label.add_theme_font_override("font", Charte.TITRE_EXTRA)
	label.size.x = Charte.TITRE_EXTRA.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x + 4.0
	return label

static func _separer(parent: Control, x: float, h: float) -> void:
	D.rect(parent, Rect2(x, 18, 2, h - 36), Charte.FILET)

# ---- Tableau par poste ---------------------------------------------------------------------------------------------

## Avis du staff sur un groupe : « Urgent » (besoin avec moins de deux joueurs aptes), « À prévoir » (besoin), « Couvert ».
static func avis(besoins: Array, emplacements: Array) -> Array:
	var lus := besoins.filter(func(besoin: Dictionary): return int(besoin.get("slot", -1)) in emplacements)
	if lus.is_empty(): return ["—", Charte.IVOIRE_2, ""]
	var actifs := lus.filter(func(besoin: Dictionary): return bool(besoin.get("need", false)))
	if actifs.is_empty(): return ["Couvert", Pieces.VERT, ""]
	var raisons: Array = actifs[0].get("reasons", [])
	var bulle := " · ".join(PackedStringArray(raisons))
	if actifs.any(func(besoin: Dictionary): return int(besoin.get("healthy", 2)) < 2): return ["Urgent", Pieces.ROUGE, bulle]
	return ["À prévoir", Pieces.ORANGE, bulle]

## Poste filtré par « Chercher » : celui du groupe que le staff juge le plus en besoin (le Recrutement filtre un poste).
static func poste_cherche(besoins: Array, postes: Array) -> String:
	var meilleur: String = postes[0]
	var score := -1.0
	for besoin: Dictionary in besoins:
		if str(besoin.get("pos", "")) in postes and float(besoin.get("score", 0)) > score:
			score = float(besoin.get("score", 0))
			meilleur = str(besoin.pos)
	return meilleur

## Arrivées et départs déjà conclus, par poste. Arrivées : pré-contrats et accords d'achat (calendrier des mutations). Départs :
## les joueurs de l'effectif qui ont signé ailleurs (`preContract`, hors simple approche) ou dont la vente est conclue
## (`sale.pending`), y compris conclue avant l'arrivée du manager.
static func accords(model: Dictionary) -> Dictionary:
	var postes := {}
	for joueur: Dictionary in model.get("squad", []) + model.get("market", []): postes[str(joueur.get("id", ""))] = str(joueur.get("pos", ""))
	var arrivees: Array = []
	var departs: Array = []
	for joueur: Dictionary in arrivants(model):
		arrivees.append(str(joueur.pos) if str(joueur.pos) != "" else str(postes.get(str(joueur.id), "")))
	for joueur: Dictionary in model.get("squad", []):
		var signe: Dictionary = joueur.get("preContract") if joueur.get("preContract") is Dictionary else {}
		var vente: Dictionary = joueur.get("sale") if joueur.get("sale") is Dictionary else {}
		if (not signe.is_empty() and str(signe.get("state", "")) != "approche") or vente.get("pending") is Dictionary:
			departs.append(str(joueur.get("pos", "")))
	return {"arrivees": arrivees, "departs": departs}

## Joueurs déjà engagés pour le club (pré-contrats signés et achats conclus, ceux d'avant le manager compris), par date
## puis nom. L'âge, le poste et la fiche de Niveau viennent du marché entre clubs, où le joueur est encore à son club.
static func arrivants(model: Dictionary) -> Array:
	var mutations: Dictionary = model.get("mutations", {}) if model.get("mutations") is Dictionary else {}
	var pre: Dictionary = mutations.get("preContracts", {}) if mutations.get("preContracts") is Dictionary else {}
	var lignes: Array = []
	for item: Dictionary in pre.get("arrivals", []):
		if str(item.get("state", "")) == "approche": continue
		lignes.append({"id": str(item.get("playerId", "")), "nom": str(item.get("name", "—")), "pos": str(item.get("pos", "")),
			"club": str(item.get("club", "—")), "date": str(item.get("arrival", "")), "arrivee": str(item.get("arrivalLabel", "—")), "personne": {}})
	for item: Dictionary in mutations.get("purchases", []):
		lignes.append({"id": str(item.get("playerId", "")), "nom": str(item.get("name", "—")), "pos": str(item.get("pos", "")),
			"club": str(item.get("seller", "—")), "date": str(item.get("date", "")), "arrivee": str(item.get("dateLabel", "—")), "personne": {}})
	if lignes.is_empty(): return lignes
	var cherches := {}
	for ligne: Dictionary in lignes: cherches[ligne.id] = ligne
	var marche: Variant = model.get("clubLife", {}).get("interclubMarket", {})
	for p: Variant in (marche.get("candidates", []) if marche is Dictionary else []):
		if not p is Dictionary or not cherches.has(str(p.get("id", ""))): continue
		var ligne: Dictionary = cherches[str(p.get("id", ""))]
		ligne.personne = p
		if ligne.pos == "": ligne.pos = str(p.get("pos", ""))
	lignes.sort_custom(func(a: Dictionary, b: Dictionary): return a.nom < b.nom if a.date == b.date else a.date < b.date)
	return lignes

static func _tableau(app: Control, canvas: Control, zone: Rect2, ledger: Array) -> void:
	var largeur := zone.size.x
	var panneau := Brique._panneau(canvas, zone, "Mercato" if str(app.management_ui.get(VUE, "")) == "arrivees" else "Mercato par poste", "FinanceTransferPositions")
	var mouvements := ledger.filter(func(entree: Dictionary): return Journal._category(str(entree.get("title", "")))[0] == "Contrat").size()
	var texte := P.plural(mouvements, "mouvement enregistré", "mouvements enregistrés")
	var droite := largeur - 24.0
	Brique._bouton(panneau, Rect2(droite - 190, 12, 190, 40), "Contrats", func(): F._open_wages(app, false), "lien", "arrow", "FinanceTransferContracts")
	droite -= 206.0 + Pieces.largeur_pastille(texte, "renew")
	Pieces.pastille(panneau, droite, 15, texte, "renew", "FinanceTransferMoves", "Contrats et transferts passés en caisse", Charte.IVOIRE, Charte.PANNEAU_3, func(): F._ouvrir_onglet(app, "cash"))
	var etroit := Brique._etroit()
	var venus := arrivants(app.model)
	var vue := str(app.management_ui.get(VUE, ""))
	var onglets := [["", "PAR POSTE", "FinanceTransferViewPositions"], ["arrivees", "ARRIVÉES · %d" % venus.size(), "FinanceTransferViewArrivals"]]
	for i in onglets.size():
		var onglet: Array = onglets[i]
		Brique._bouton(panneau, Rect2(440 + i * 232, 12, 220, 40), onglet[1], func(): U.select(app, VUE, onglet[0], onglet[2]), "onglet", "", onglet[2], vue == onglet[0])
	if vue == "arrivees":
		_arrivees(app, panneau, Vector2(largeur, zone.size.y), venus)
		return
	# Colonnes : en 1280, « Mouv. » et « Staff » passent en pastilles sous le nom du poste.
	var col := {"numero": 24.0, "poste": 190.0, "effectif": 500.0, "niveau": 860.0, "fins": 950.0, "mouv": 1460.0, "marche": 1610.0, "staff": 1880.0, "chercher": 2052.0}
	if etroit: col = {"numero": 24.0, "poste": 190.0, "effectif": 560.0, "niveau": 950.0, "fins": 1060.0, "marche": 1690.0, "chercher": 2030.0}
	var saison := int(app.model.get("meta", {}).get("season", 1))
	var titres := {"numero": "N°", "poste": "Poste", "effectif": "Effectif", "niveau": "Niv.", "fins": "Fin de contrat %s" % G.contract_year(saison), "mouv": "Mouv.", "marche": "Accessibles au marché", "staff": "Staff"}
	Brique._bloc(panneau, Rect2(8, 64, largeur - 16, 34), Charte.PANNEAU_2)
	for cle: String in titres:
		if col.has(cle): D.text(panneau, col[cle], 87, str(titres[cle]).to_upper(), 16, Charte.IVOIRE_2, 700, 420)
	var voir_arrivees := func(): U.select(app, VUE, "arrivees", "FinanceTransferViewArrivals")
	var besoins: Array = app.model.get("decisions", {}).get("recruitment", {}).get("needs", [])
	var conclus := accords(app.model)
	var market: Array = app.model.get("market", [])
	var plus_grand := 1
	var par_ligne: Array = []
	for ligne: Array in LIGNES:
		var nombre := market.filter(func(joueur: Dictionary): return joueur.get("available", false) and str(joueur.get("pos", "")) in ligne[2]).size()
		par_ligne.append(nombre)
		plus_grand = maxi(plus_grand, nombre)
	var h := floorf((zone.size.y - 108.0) / LIGNES.size())
	for i in LIGNES.size():
		var ligne: Array = LIGNES[i]
		var y := 102.0 + i * h
		var cy := y + h * .5
		var poste := poste_cherche(besoins, ligne[2])
		var chercher := func(): Decisions.open_market_position(app, poste)
		Brique._rayer(panneau, Rect2(8, y, largeur - 16, h), i)
		Brique._zone(panneau, Rect2(8, y, largeur - 16, h - 2), chercher, "FinancePosteRow%d" % i, "Chercher au Recrutement · " + poste, true)
		var numero := D.rect(panneau, Rect2(col.numero, cy - 24, 130, 48), Charte.PANNEAU_3, 10)
		D.text(numero, 65, 33, ligne[0], 24, Charte.IVOIRE_2, 800, 126, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(panneau, col.poste, cy + (-2 if etroit else 10), str(ligne[1]).to_upper(), 28, Charte.IVOIRE, 800, col.effectif - col.poste - 10)
		var groupe: Array = app.model.get("squad", []).filter(func(joueur: Dictionary): return str(joueur.get("pos", "")) in ligne[2])
		# Effectif : visages qui se chevauchent puis le nombre ; Niveau : la meilleure lettre du staff au poste.
		var meilleur := -1
		for joueur: Dictionary in groupe: meilleur = maxi(meilleur, int(Notation.lettre_niveau(app.model, joueur, true).bas))
		var montres := mini(groupe.size(), 6)
		for j in montres:
			Visuel.portrait(panneau, Rect2(col.effectif + j * 34.0, cy - 23, 46, 46), groupe[j], Charte.PANNEAU, true)
		var nx: float = col.effectif + (montres * 34.0 + 26.0 if montres > 0 else 0.0)
		D.text(panneau, nx, cy + 10, str(groupe.size()), 28, Charte.IVOIRE if groupe.size() >= ligne[3].size() * 2 else Pieces.ORANGE, 800)
		if meilleur >= 0: Notation.pastille(panneau, col.niveau, cy, meilleur, 46, "FinancePosteNiveau%d" % i)
		else: D.text(panneau, col.niveau + 14, cy + 8, "—", 22, Charte.IVOIRE_2, 600)
		_fins(app, panneau, groupe, saison, col.fins, cy, (col.mouv if col.has("mouv") else col.marche) - col.fins - 16.0, i)
		var entrees := (conclus.arrivees as Array).filter(func(p: String): return p in ligne[2]).size()
		var sorties := (conclus.departs as Array).filter(func(p: String): return p in ligne[2]).size()
		var avis_staff := avis(besoins, ligne[3])
		if etroit:
			var px: float = col.poste
			px += Pieces.pastille(panneau, px, cy + 4, avis_staff[0], "", "FinancePosteStaff%d" % i, avis_staff[2], avis_staff[1]) + 6.0
			if entrees + sorties > 0: Pieces.pastille(panneau, px, cy + 4, "+%d −%d" % [entrees, sorties], "", "FinancePosteMouv%d" % i, "Arrivées et départs déjà conclus", Charte.IVOIRE,
				Charte.PANNEAU_3, voir_arrivees if entrees > 0 else Callable())
		else:
			if entrees > 0: Brique._zone(panneau, Rect2(col.mouv - 8, cy - 22, 62, 44), voir_arrivees, "FinancePosteArrivees%d" % i, "Voir les arrivées")
			var mouv := D.text(panneau, col.mouv, cy + 8, "↓ %d" % entrees, 22, Charte.GAIN if entrees > 0 else Charte.IVOIRE_2, 700, 60)
			mouv.name = "FinancePosteMouv%d" % i
			D.text(panneau, col.mouv + 62, cy + 8, "↑ %d" % sorties, 22, Charte.PERTE if sorties > 0 else Charte.IVOIRE_2, 700, 60)
			Pieces.pastille(panneau, col.staff, cy - 17, avis_staff[0], "", "FinancePosteStaff%d" % i, avis_staff[2], avis_staff[1])
		D.bar(panneau, Rect2(col.marche, cy - 6, 180, 12), par_ligne[i] * 100.0 / plus_grand, Charte.MORAL)
		D.text(panneau, col.marche + 196, cy + 10, str(par_ligne[i]), 28, Charte.MORAL if par_ligne[i] > 0 else Charte.IVOIRE_2, 800, 70)
		Brique._bouton(panneau, Rect2(col.chercher, cy - 24, largeur - col.chercher - 22.0, 48), "CHERCHER", chercher, "ivoire", "search", "FinancePosteChercher%d" % i).alignment = HORIZONTAL_ALIGNMENT_CENTER

## Les arrivées une par une, façon Effectif : clic sur la ligne = fiche du joueur.
static func _arrivees(app: Control, panneau: Control, taille: Vector2, venus: Array) -> void:
	var largeur := taille.x
	var colonnes := {"visage": 24.0, "nom": 96.0, "poste": largeur * .30, "age": largeur * .46, "niveau": largeur * .53, "club": largeur * .61, "arrivee": largeur * .82}
	var titres := {"nom": "Joueur", "poste": "Poste", "age": "Âge", "niveau": "Niv.", "club": "Club d’origine", "arrivee": "Arrivée"}
	Brique._bloc(panneau, Rect2(8, 64, largeur - 16, 34), Charte.PANNEAU_2)
	for cle: String in titres: D.text(panneau, colonnes[cle], 87, str(titres[cle]).to_upper(), 16, Charte.IVOIRE_2, 700, 300)
	if venus.is_empty():
		D.text(panneau, colonnes.nom, 146, "Aucune arrivée", 24, Charte.IVOIRE_2, 600).name = "FinanceArrivalsEmpty"
		return
	# La lettre du staff vient de la fiche du club d'origine (lecture seule), une par une : la réponse redessine la page.
	var Prospect: Script = load("res://ui/prospect_profile.gd")
	for joueur: Dictionary in venus:
		var vu: Dictionary = joueur.personne
		if not vu.is_empty() and not Prospect.qualites_chargees(app, vu):
			Prospect.demander_qualites(app, vu)
			break
	var defilement := ScrollContainer.new()
	defilement.name = "FinanceArrivals"
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defilement.follow_focus = true
	panneau.add_child(defilement)
	D.place(defilement, Rect2(8, 102, largeur - 16, taille.y - 110))
	var liste := Control.new()
	liste.custom_minimum_size = Vector2(0, venus.size() * LIGNE_ARRIVEE * C.density)
	liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	liste.mouse_filter = Control.MOUSE_FILTER_PASS
	defilement.add_child(liste)
	var Marche: Script = load("res://ui/immersive08/marche_entre_clubs.gd")
	var Kit: Script = load("res://ui/immersive08/transfert_kit.gd")
	for i in venus.size():
		var joueur: Dictionary = venus[i]
		var y := i * LIGNE_ARRIVEE
		var cy := y + LIGNE_ARRIVEE * .5
		var id: String = joueur.id
		Brique._rayer(liste, Rect2(0, y, largeur - 16, LIGNE_ARRIVEE), i)
		var zone := Brique._zone(liste, Rect2(0, y, largeur - 16, LIGNE_ARRIVEE - 2), func(): Kit.ouvrir_fiche(app, id), "FinanceArrival_" + id.validate_node_name(), "Fiche · " + str(joueur.nom), true)
		zone.mouse_filter = Control.MOUSE_FILTER_PASS
		var personne: Dictionary = joueur.personne
		Visuel.portrait(liste, Rect2(colonnes.visage - 8, cy - 23, 46, 46), personne, Charte.PANNEAU, true)
		D.text(liste, colonnes.nom - 8, cy + 9, str(joueur.nom), 26, Charte.IVOIRE, 800, colonnes.poste - colonnes.nom - 12, HORIZONTAL_ALIGNMENT_LEFT, true)
		D.text(liste, colonnes.poste - 8, cy + 8, str(joueur.pos), 22, Charte.IVOIRE_2, 600, colonnes.age - colonnes.poste - 12, HORIZONTAL_ALIGNMENT_LEFT, true)
		D.text(liste, colonnes.age - 8, cy + 8, G.n(personne.get("age", "—")), 24, Charte.IVOIRE, 700, 90)
		if personne.is_empty(): D.text(liste, colonnes.niveau - 8, cy + 8, "—", 22, Charte.IVOIRE_2, 600)
		else: Notation.pastille_note(liste, colonnes.niveau - 8, cy, Marche._lettre_niveau(app, personne), 42, "FinanceArrivalLevel%d" % i)
		D.text(liste, colonnes.club - 8, cy + 8, str(joueur.club), 22, Charte.IVOIRE, 600, colonnes.arrivee - colonnes.club - 12, HORIZONTAL_ALIGNMENT_LEFT, true)
		D.text(liste, colonnes.arrivee - 8, cy + 8, str(joueur.arrivee), 22, Charte.IVOIRE_2, 600, largeur - colonnes.arrivee - 20, HORIZONTAL_ALIGNMENT_LEFT, true)

static func _nom_court(joueur: Dictionary) -> String:
	var nom := str(joueur.get("name", "—"))
	return nom.substr(nom.find(" ") + 1) if nom.contains(" ") else nom

static func _largeur_nom(joueur: Dictionary) -> float:
	return C.BODY.get_string_size(_nom_court(joueur), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(19))).x / C.density

## Contrats du poste qui finissent cette saison : visage et nom, clic = contrat ; « +N » mène aux Salaires.
static func _fins(app: Control, panneau: Control, groupe: Array, saison: int, x: float, cy: float, place: float, rang: int) -> void:
	var finissants := groupe.filter(func(joueur: Dictionary): return not joueur.get("pretEntrant") is Dictionary and joueur.get("contractEnd") != null and int(joueur.contractEnd) <= saison)
	if finissants.is_empty():
		D.text(panneau, x, cy + 8, "—", 22, Charte.IVOIRE_2, 600)
		return
	var gauche := x
	# Au plancher de 12 px (1280 × 720), les noms élargis se serrent (portraits et écarts) avant qu'un seul ne passe en « +N ».
	var visage := 40.0
	var besoin := 0.0
	for joueur: Dictionary in finissants: besoin += 46.0 + _largeur_nom(joueur) + 14.0 + 8.0
	var serre := C.dense() and besoin - 8.0 > place
	if serre: visage = 32.0
	for i in finissants.size():
		var joueur: Dictionary = finissants[i]
		var nom := str(joueur.get("name", "—"))
		var court := _nom_court(joueur)
		var l := visage + 6.0 + _largeur_nom(joueur) + (2.0 if serre else 14.0)
		var reste := finissants.size() - i
		if gauche + l > x + place - (74.0 if reste > 1 else 0.0):
			Pieces.pastille(panneau, gauche, cy - 17, "+%d" % reste, "", "FinancePosteFins%d" % rang, "", Pieces.ORANGE, Charte.PANNEAU_3, func(): F._open_wages(app, true))
			return
		var id := str(joueur.get("id", ""))
		Brique._zone(panneau, Rect2(gauche - 4, cy - 24, l, 48), func(): app.navigation_controller.open_entity({"kind": "player", "id": id, "section": "contract"}), "FinancePosteJoueur_" + id.validate_node_name(), "Consulter le contrat · " + nom)
		Visuel.portrait(panneau, Rect2(gauche, cy - visage / 2.0, visage, visage), joueur, Pieces.ORANGE, true)
		D.text(panneau, gauche + visage + (4.0 if serre else 8.0), cy + 7, court, 19, Charte.IVOIRE, 600, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
		gauche += l + (4.0 if serre else 8.0)
