extends RefCounted
## Finances › Salaires « Échéancier » (maquette B choisie par Léo, 08/12) : les contrats rangés par année de fin, façon
## Effectif (visage, lettres du staff, « Prolonger » sur ceux qui finissent cette saison) ; à droite les jauges du
## championnat (plafond, JIFF), la masse qui se libère chaque année et cinq portes vers les écrans voisins.
## Un tri par salaire, poste ou nom met toute la liste à plat (la fin de contrat devient alors une colonne).
## Lecture seule : « Prolonger » ouvre la négociation existante.
const C = preload("res://ui/immersive08/components.gd")
const Ferme = preload("res://ui/ferme.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const LF = preload("res://ui/libelles_finance.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Link = preload("res://ui/entity_link.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Visuel = preload("res://ui/immersive08/centre_visuel.gd")
const Decisions = preload("res://ui/decision_views.gd")
const F = preload("res://ui/immersive08/finance_canvas.gd")
const Brique = preload("res://ui/immersive08/finance_briques.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const Listes = preload("res://ui/immersive08/finance_listes.gd")

## [famille, couleur, postes du moteur] : anneau des visages et segments de « Masse qui se libère ».
const FAMILLES := [
	["1re ligne", Pieces.ORANGE, ["Pilier gauche", "Talonneur", "Pilier droit"]],
	["2e ligne", Charte.ATTRIBUT_55, ["Deuxième ligne"]],
	["3e ligne", Pieces.VERT, ["Troisième ligne", "Numéro 8"]],
	["Charnière", Pieces.VIOLET, ["Demi de mêlée", "Demi d’ouverture"]],
	["Centres", Pieces.TURQUOISE, ["Centre"]],
	["Ailes · arrière", Pieces.BLEU, ["Ailier", "Arrière"]],
]
## Hauteur d'une ligne ; en petite fenêtre, plus haute pour que ses boutons restent cliquables.
const LIGNE_H := 40.0
const LIGNE_H_ETROIT := 50.0
const GROUPE_H := 42.0
const ECART := 16.0
## Années détaillées dans « Masse qui se libère » ; au-delà, la dernière rangée réunit le reste.
const RANGEES := 4

static func couleur_poste(poste: String) -> Color:
	for famille: Array in FAMILLES:
		if poste in famille[2]: return famille[1]
	return Charte.IVOIRE_2

## Orange : le contrat finit cette saison ; citron : la suivante ; vert : plus tard.
static func couleur_annee(fin: Variant, saison: int) -> Color:
	if fin == null: return Charte.IVOIRE_2
	return Pieces.ORANGE if int(fin) <= saison else Charte.ATTRIBUT_55 if int(fin) == saison + 1 else Pieces.VERT

## Contrats rangés par saison de fin : [{fin, joueurs (du plus payé au moins payé), total hebdomadaire}]. Un contrat déjà
## échu compte avec ceux de la saison ; sans date, en dernier. `descendant` : la fin la plus lointaine d'abord.
static func groupes(joueurs: Array, saison: int, descendant: bool = false) -> Array:
	var par_fin := {}
	var sans_date: Array = []
	for joueur: Dictionary in joueurs:
		# Emprunté : son contrat n'est pas à renouveler chez nous.
		if joueur.get("pretEntrant") is Dictionary: continue
		var fin: Variant = joueur.get("contractEnd")
		if fin == null:
			sans_date.append(joueur)
			continue
		var cle := maxi(int(fin), saison)
		if not par_fin.has(cle): par_fin[cle] = []
		par_fin[cle].append(joueur)
	var cles := par_fin.keys()
	cles.sort()
	if descendant: cles.reverse()
	var resultat: Array = []
	for cle: int in cles: resultat.append(_groupe(cle, par_fin[cle]))
	if not sans_date.is_empty(): resultat.append(_groupe(null, sans_date))
	return resultat

static func _groupe(fin: Variant, joueurs: Array) -> Dictionary:
	var total := 0.0
	for joueur: Dictionary in joueurs: total += float(joueur.get("salary", 0))
	return {"fin": fin, "joueurs": F.wage_rows(joueurs, "salary", true), "total": total}

static func construire(app: Control, canvas: Control, zone: Rect2, finance: Dictionary) -> void:
	var etroit := Brique._etroit()
	var droite := 640.0 if etroit else 590.0
	var gauche := zone.size.x - droite - ECART
	_liste(app, canvas, Rect2(zone.position, Vector2(gauche, zone.size.y)), etroit)
	_colonne(app, canvas, Rect2(zone.position.x + gauche + ECART, zone.position.y, droite, zone.size.y), finance)

# ---- Échéancier ----------------------------------------------------------------------------------------------------

static func _tri(app: Control) -> Dictionary:
	return app.management_ui.get("finance_wage_sort", {"key": "contractEnd", "descending": false})

static func _trier(app: Control, cle: String) -> void:
	# L'ordre de départ est l'échéancier : le premier clic part de lui, puis le tri commun des salaires.
	if not app.management_ui.has("finance_wage_sort"): app.management_ui.finance_wage_sort = _tri(app)
	Listes._wage_sort(app, cle)

static func _fleche(tri: Dictionary, cle: String) -> String:
	if str(tri.key) != cle: return ""
	return " ▼" if tri.descending else " ▲"

static func _liste(app: Control, canvas: Control, zone: Rect2, etroit: bool) -> void:
	var largeur := zone.size.x
	var panneau := Brique._panneau(canvas, zone, "", "FinanceSalaryTable")
	var tous: Array = app.model.get("squad", [])
	var echeances_seules: bool = app.management_ui.get(F.WAGES_SCOPE_KEY, false)
	var joueurs: Array = P.contracts(app.model) if echeances_seules else tous.duplicate()
	var saison := int(app.model.get("meta", {}).get("season", 1))
	var tri := _tri(app)
	U.icon(panneau, "calendar", Vector2(20, 18), Charte.IVOIRE, 26)
	var nom_titre := "ÉCHÉANCIER" if echeances_seules else "ÉCHÉANCIER DES CONTRATS"
	var titre := Brique._titre(panneau, 58, 41, nom_titre, 28, Charte.IVOIRE, Pieces.largeur_titre(nom_titre, 28) + 8.0)
	titre.name = "CardTitle"
	var x := 58.0 + Pieces.largeur_titre(nom_titre, 28) + 24.0
	if echeances_seules:
		var horizon := "Jusqu’à la fin de %s" % G.season_label(saison + 1)
		x += Pieces.pastille(panneau, x, 15, P.plural(joueurs.size(), "échéance", "échéances"), "calendar", "FinanceWagesScope", horizon, Pieces.BLEU, Charte.PANNEAU_3, func(): F._vers_contrats(app)) + 8.0
		x += Pieces.pastille(panneau, x, 15, "%d en fin de saison" % P.contract_counts(app.model).end_of_season, "", "FinanceWagesSeasonEnd", "", Pieces.ORANGE, Charte.PANNEAU_3, func(): F._vers_contrats(app)) + 8.0
		Brique._bouton(panneau, Rect2(x, 13, 290, 38), "Tous les %d joueurs" % tous.size(), func(): F._open_wages(app, false), "lien", "arrow", "FinanceWagesAll")
	else:
		Pieces.pastille(panneau, x, 15, P.plural(joueurs.size(), "joueur", "joueurs"), "people", "FinanceWagesCount", "", Pieces.BLEU, Charte.PANNEAU_3, func(): app._navigate("Effectif"))
	# Tris : « Fin » range par année ; « Salaire » et « Poste » mettent toute la liste à plat.
	var pilules := [["Trier : fin", "contractEnd", "FinanceSort_contractEnd", 190.0], ["Salaire", "salary", "FinanceSortPill_salary", 136.0], ["Poste", "pos", "FinanceSortPill_pos", 120.0]]
	var droite := largeur - 14.0
	for i in range(pilules.size() - 1, -1, -1):
		var pilule: Array = pilules[i]
		droite -= float(pilule[3])
		var choisie := str(tri.key) == str(pilule[1])
		var bouton := Brique._bouton(panneau, Rect2(droite, 13, pilule[3], 38), str(pilule[0]) + _fleche(tri, pilule[1]), _trier.bind(app, str(pilule[1])), "onglet", "", pilule[2], choisie)
		if not choisie: bouton.add_theme_stylebox_override("normal", Brique._pilule(Color.TRANSPARENT, Charte.FILET))
		droite -= 6.0
	var rangee := largeur - 38.0
	# Colonnes (repère des lignes) ; en 1280, l'âge disparaît.
	var col := {"nom": 56.0, "pos": 470.0, "age": 760.0, "notes": 800.0, "fin": 920.0, "salaire": rangee - 524.0, "prolonger": rangee - 308.0, "contrat": rangee - 142.0}
	if etroit: col.merge({"pos": 444.0, "notes": 752.0, "fin": 872.0}, true)
	var a_plat := str(tri.key) != "contractEnd"
	Brique._bloc(panneau, Rect2(12, 62, largeur - 24, 38), Charte.PANNEAU_2)
	var entetes := [["JOUEUR", "name", col.nom, 240.0], ["POSTE", "pos", col.pos, 200.0], [G.salary_period().to_upper(), "salary", col.salaire - 28.0, 252.0]]
	for entete: Array in entetes:
		var bouton := Brique._bouton(panneau, Rect2(float(entete[2]), 63, entete[3], 36), str(entete[0]) + (_fleche(tri, entete[1]) if str(tri.key) == str(entete[1]) else " ↕"), _trier.bind(app, str(entete[1])), "lien", "", "FinanceSort_" + str(entete[1]))
		bouton.alignment = HORIZONTAL_ALIGNMENT_RIGHT if entete[1] == "salary" else HORIZONTAL_ALIGNMENT_LEFT
	if not etroit: Brique._etiquette(panneau, 12 + col.age, 87, "Âge", 60, HORIZONTAL_ALIGNMENT_RIGHT)
	Brique._etiquette(panneau, 12 + col.notes, 87, "Niv. · Pot.", 110)
	if a_plat: Brique._etiquette(panneau, 12 + col.fin, 87, "Fin", 100)
	var defilement := ScrollContainer.new()
	defilement.name = "FinanceWageScroll"
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defilement.mouse_force_pass_scroll_events = false
	panneau.add_child(defilement)
	D.place(defilement, Rect2(12, 102, largeur - 24, zone.size.y - 112))
	var lignes := Control.new()
	lignes.name = "FinanceWageRows"
	lignes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lignes.mouse_filter = Control.MOUSE_FILTER_PASS
	var salaire_max := 1.0
	for joueur: Dictionary in joueurs: salaire_max = maxf(salaire_max, float(joueur.get("salary", 0)))
	var y := 0.0
	var h := LIGNE_H_ETROIT if etroit else LIGNE_H
	if a_plat:
		for joueur: Dictionary in F.wage_rows(joueurs, str(tri.key), bool(tri.descending)):
			_ligne(app, lignes, y, joueur, col, saison, salaire_max, etroit, true)
			y += h
	else:
		for groupe: Dictionary in groupes(joueurs, saison, bool(tri.descending)):
			_titre_groupe(lignes, y, rangee, groupe, saison)
			y += GROUPE_H
			for joueur: Dictionary in groupe.joueurs:
				_ligne(app, lignes, y, joueur, col, saison, salaire_max, etroit, false)
				y += h
	lignes.custom_minimum_size = Vector2(C.px(rangee), C.px(maxf(LIGNE_H, y)))
	defilement.add_child(lignes)
	defilement.set_deferred("scroll_vertical", int(app.management_ui.get("finance_wage_scroll", 0)))
	defilement.get_v_scroll_bar().value_changed.connect(func(valeur): app.management_ui["finance_wage_scroll"] = int(valeur))
	if joueurs.is_empty():
		var vide := "Aucun contrat à anticiper d’ici cette échéance." if echeances_seules else "Aucun joueur sous contrat dans cette carrière."
		Brique._titre(panneau, 24, 153, vide, 28, Charte.IVOIRE_2, largeur - 48)

static func _titre_groupe(lignes: Control, y: float, largeur: float, groupe: Dictionary, saison: int) -> void:
	var fin: Variant = groupe.fin
	var teinte := couleur_annee(fin, saison)
	var bande := Brique._bloc(lignes, Rect2(0, y + 2, largeur, GROUPE_H - 4), Charte.PANNEAU_2.lerp(teinte, .12))
	bande.name = "FinanceWageGroup_%s" % ("sans" if fin == null else str(fin))
	D.rect(bande, Rect2(14, 13, 12, 12), teinte, Charte.RAYON_PILULE)
	var annee := Brique._titre(bande, 36, 27, "SANS DATE" if fin == null else "FIN %s" % G.contract_year(fin), 23, teinte, 160)
	annee.name = "FinanceWageGroupTitle"
	var detail := "%s · %s %s" % [P.plural(groupe.joueurs.size(), "contrat", "contrats"), LF.montant_somme(groupe.total), G.salary_period(true)]
	var texte := D.text(bande, 190, 26, detail.to_upper(), 18, Charte.IVOIRE_2, 700, largeur - 210)
	texte.name = "FinanceWageGroupTotal"

static func _ligne(app: Control, lignes: Control, y: float, joueur: Dictionary, col: Dictionary, saison: int, salaire_max: float, etroit: bool, a_plat: bool) -> void:
	var id := str(joueur.get("id", ""))
	var nom := str(joueur.get("name", "—"))
	var largeur := float(col.contrat) + 142.0
	var h := LIGNE_H_ETROIT if etroit else LIGNE_H
	var milieu := y + h * .5
	var bouton_h := 48.0 if etroit else 34.0
	var haut := milieu - bouton_h * .5
	var contrat := func(): Listes._open_player(app, id)
	Brique._zone(lignes, Rect2(0, y, largeur, h - 1), contrat, "FinanceWageRow_" + id.validate_node_name(), "Consulter le contrat · " + nom, true)
	D.line(lignes, Vector2(0, y + h - 1), Vector2(largeur, y + h - 1), Color(Charte.FILET, .6))
	Visuel.portrait(lignes, Rect2(10, milieu - 17, 34, 34), joueur, couleur_poste(str(joueur.get("pos", ""))), true)
	var majuscules := nom.to_upper()
	var naturel := Charte.TITRE_GRAS.get_string_size(majuscules, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(20)).x / C.density + 28.0
	var cadre := Rect2(float(col.nom) - 12, haut, minf(naturel, float(col.pos) - float(col.nom) - 36), bouton_h)
	var lien := Brique._bouton(lignes, cadre, majuscules, func(): pass, "lien", "", "FinancePlayerName_" + id.validate_node_name())
	lien.alignment = HORIZONTAL_ALIGNMENT_LEFT
	lien.add_theme_font_override("font", Charte.TITRE_GRAS)
	lien.add_theme_font_size_override("font_size", C.font_px(20))
	_poser(lien, cadre)
	Link.bind(lien, app, {"kind": "player", "id": id, "section": "contract"}, "Consulter le contrat · " + nom)
	CarteSurvol.lier_info(app, lien, id, "squad", Callable(), false)
	var base := milieu + 6.0
	D.text(lignes, col.pos, base, joueur.get("pos", "—"), 18, Charte.IVOIRE_2, 500, float(col.notes) - float(col.pos) - (14.0 if etroit else 80.0), HORIZONTAL_ALIGNMENT_LEFT, true)
	if not etroit:
		D.text(lignes, col.age, base, G.n(joueur.age) if joueur.get("age") != null else "—", 19, Charte.IVOIRE, 600, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	Notation.pastille_note(lignes, col.notes, milieu, Notation.lettre_niveau(app.model, joueur, true), 30, "FinanceWageNiveau_" + id.validate_node_name())
	Notation.pastille_note(lignes, float(col.notes) + 36.0, milieu, Notation.lettre_champ(joueur, "potential", true, app.model), 30, "FinanceWagePotentiel_" + id.validate_node_name())
	# Échéance et salaire : mêmes pièces que les listes des Finances (gabarit d'une ligne de 33).
	if a_plat: Listes._echeance(lignes, col.fin, milieu - 16.5, joueur, saison)
	Listes._salaire(lignes, col.salaire, milieu - 16.5, float(joueur.get("salary", 0)), salaire_max)
	var fin: Variant = joueur.get("contractEnd")
	if fin != null and int(fin) <= saison: _prolongation(app, lignes, Rect2(col.prolonger, haut, 156, bouton_h), joueur, etroit)
	var cadre_voir := Rect2(col.contrat, haut, 136, bouton_h)
	var voir := Brique._bouton(lignes, cadre_voir, "Contrat", contrat, "ivoire", "arrow", "FinancePlayer_" + id.replace(":", "_"))
	_habiller(voir, cadre_voir, etroit)

## Bouton de ligne : texte centré, dessin aminci en petite fenêtre (la zone de clic garde toute la hauteur).
static func _habiller(bouton: Button, cadre: Rect2, etroit: bool) -> void:
	bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
	bouton.add_theme_font_size_override("font_size", C.font_px(19))
	if etroit:
		for etat: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			var style := bouton.get_theme_stylebox(etat).duplicate() as StyleBoxFlat
			if style == null: continue
			style.expand_margin_top = -C.px(7)
			style.expand_margin_bottom = -C.px(7)
			bouton.add_theme_stylebox_override(etat, style)
	_poser(bouton, cadre)

## Une commande posée avant d'entrer dans l'arbre prend la hauteur du thème par défaut : on la repose ensuite.
## En différé sur le bouton lui-même : si l'écran est reconstruit entre-temps, l'appel tombe sans erreur.
static func _poser(bouton: Control, cadre: Rect2) -> void:
	bouton.set_deferred("position", cadre.position * C.density)
	bouton.set_deferred("size", cadre.size * C.density)

## Contrat qui finit cette saison : « Prolonger » ouvre la négociation ; fermée, un cadenas et le motif en un mot.
static func _prolongation(app: Control, lignes: Control, zone: Rect2, joueur: Dictionary, etroit: bool) -> void:
	var id := str(joueur.get("id", ""))
	var devis: Dictionary = joueur.get("renewal", {}) if joueur.get("renewal") is Dictionary else {}
	if not bool(devis.get("available", false)) or not app._live().is_empty():
		var motif := str(devis.get("reason", ""))
		var cle := "match" if not app._live().is_empty() else "part_libre" if motif.contains("pré-contrat") else "nego_close" if motif.contains("close") else "en_pret" if joueur.get("pretEntrant") != null else str(load("res://ui/immersive08/fiche_temps_jeu.gd").motif_prolongation(app, joueur))
		Ferme.etiquette(lignes, zone, cle, "FinanceWageClosed_" + id.validate_node_name(), motif)
		return
	var bouton := Brique._bouton(lignes, zone, "Prolonger", func():
		app.selected_player = id
		app.SquadViews.contract(app, joueur, false), "ivoire", "renew", "FinanceWageRenew_" + id.validate_node_name())
	# Aplat orange (la couleur des fins de saison) : le doré reste à Continuer.
	for etat: Array in [["normal", .34], ["hover", .52], ["pressed", .52], ["hover_pressed", .52]]:
		var style := Brique._pilule(Charte.PANNEAU_2.lerp(Pieces.ORANGE, etat[1]), Pieces.ORANGE)
		style.content_margin_left = C.px(12)
		style.content_margin_right = C.px(12)
		bouton.add_theme_stylebox_override(etat[0], style)
	_habiller(bouton, zone, etroit)

# ---- Colonne de droite ---------------------------------------------------------------------------------------------

static func _colonne(app: Control, canvas: Control, zone: Rect2, finance: Dictionary) -> void:
	var y := zone.position.y
	y = _budget_conseil(app, canvas, Rect2(zone.position.x, y, zone.size.x, 196))
	y = _plafond(app, canvas, Rect2(zone.position.x, y, zone.size.x, 104), finance)
	y = _quota(app, canvas, Rect2(zone.position.x, y, zone.size.x, 104))
	y = _liberee(app, canvas, Vector2(zone.position.x, y), zone.size.x)
	_portes(app, canvas, Rect2(zone.position.x, y, zone.size.x, zone.end.y - y))

## Budget des salaires du conseil : engagé sur le budget, et deux virements avec le budget de transferts.
static func _budget_conseil(app: Control, canvas: Control, zone: Rect2) -> float:
	var budget := Budget.salaries(app.model)
	if budget.is_empty(): return zone.position.y
	var total := float(budget.get("budget", 0))
	var engage := float(budget.get("engage", 0))
	var pas := int(budget.get("pas", 0))
	var cout := G.euros(int(budget.get("coutPas", 0)))
	var panneau := Brique._panneau(canvas, zone, "", "FinanceWagesBudgetPanel")
	var largeur := zone.size.x
	D.text(panneau, 24, 34, "BUDGET SALAIRES", 19, Charte.IVOIRE_2, 700, largeur * .4)
	var reste := total - engage
	var chiffre := D.text(panneau, largeur - 24, 36, ("Reste " + G.salary(int(reste))) if reste >= 0.0 else ("Dépassé de " + G.salary(int(-reste))), 24, Pieces.VERT if reste >= 0.0 else Pieces.ROUGE, 800, largeur * .6 - 20, HORIZONTAL_ALIGNMENT_RIGHT)
	chiffre.name = "FinanceWagesBudgetValue"
	D.bar(panneau, Rect2(24, 52, largeur - 48, 12), clampf(engage / maxf(1.0, total), 0.0, 1.0) * 100.0, Pieces.VERT if reste >= 0.0 else Pieces.ROUGE)
	var legende := D.text(panneau, 24, 90, "Conseil %s · engagé %s" % [G.salary(int(total)), G.salary(int(engage))], 17, Charte.IVOIRE_2, 600, largeur - 40)
	legende.name = "FinanceWagesBudgetDetail"
	var suivante := Budget.next_season(budget)
	if not suivante.is_empty():
		var a_venir := int(suivante[1])
		legende.text = "Conseil %s · %s : %s %s" % [G.salary_amount(int(total)), suivante[0], "reste" if a_venir >= 0 else "dépassé de", G.salary(absi(a_venir))]
		legende.tooltip_text = "Engagé cette saison : %s. Saison %s : contrats, arrivées et prolongations signés ; fins de contrat et départs conclus déduits." % [G.salary(int(engage)), suivante[0]]
	var demi := (largeur - 56.0) * .5
	var plus := Brique._bouton(panneau, Rect2(24, 102, demi, 38), "Salaires + %s" % G.salary(pas), Budget.shift_salaries.bind(app, pas), "ivoire", "", "FinanceWagesBudgetUp")
	Ferme.si(plus, not bool(budget.get("peutMonter", false)), "match" if Ferme.periode(app) == "match" else "budget")
	var moins := Brique._bouton(panneau, Rect2(32 + demi, 102, demi, 38), "Transferts + %s" % cout, Budget.shift_salaries.bind(app, -pas), "ivoire", "", "FinanceWagesBudgetDown")
	Ferme.si(moins, not bool(budget.get("peutBaisser", false)), "match" if Ferme.periode(app) == "match" else "engage")
	var voulu := int(budget.get("demande", 0))
	var ferme := Budget.salary_closed(budget)
	if ferme != "":
		var mot := D.text(panneau, 24, 174, ferme, 17, Pieces.ORANGE, 700, largeur - 48)
		mot.name = "FinanceWagesBudgetClosed"
	else:
		var rallonge := Brique._bouton(panneau, Rect2(24, 148, largeur - 48, 38), Budget.salary_request_button(voulu), Budget.ask_salaries.bind(app, voulu), "ivoire", "", "FinanceWagesBudgetAsk")
		Ferme.si(rallonge, Ferme.periode(app) == "match", "match")
	var reponse := Budget.salary_answer(app)
	if reponse != "":
		legende.text = reponse
		legende.tooltip_text = reponse
	return zone.end.y + ECART

## Jauge d'un repère du championnat. Renvoie l'ordonnée libre sous elle.
static func _jauge(canvas: Control, zone: Rect2, id: String, titre: String, valeur: String, couleur: Color, detail: String, part: float, repere: float, bulle: String, action: Callable) -> float:
	var panneau := Brique._panneau(canvas, zone, "", id + "Panel")
	Brique._zone(panneau, Rect2(4, 4, zone.size.x - 8, zone.size.y - 8), action, id, bulle)
	var largeur := zone.size.x
	var etiquette := D.text(panneau, 24, 34, titre.to_upper(), 19, Charte.IVOIRE_2, 700, largeur * .5)
	etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chiffre := D.text(panneau, largeur - 24, 36, valeur, 24, couleur, 800, largeur * .5 - 20, HORIZONTAL_ALIGNMENT_RIGHT)
	chiffre.name = id + "Value"
	chiffre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.bar(panneau, Rect2(24, 52, largeur - 48, 12), clampf(part, 0.0, 1.0) * 100.0, couleur)
	if repere > 0.0: D.rect(panneau, Rect2(24 + (largeur - 48) * clampf(repere, 0.0, 1.0) - 2, 47, 4, 22), Charte.IVOIRE, 2)
	var legende := D.text(panneau, 24, 90, detail, 17, Charte.IVOIRE_2, 600, largeur - 40)
	legende.name = id + "Detail"
	legende.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return zone.end.y + ECART

## Plafond de la ligue, ou à défaut la limite à 52 % des recettes ; aucun des deux : pas de cadre.
static func _plafond(app: Control, canvas: Control, zone: Rect2, finance: Dictionary) -> float:
	var budget: Variant = finance.get("budget")
	if not budget is Dictionary: return zone.position.y
	var plafond: bool = budget.get("plafondSalarial") != null
	if not plafond and budget.get("limiteRecettes") == null: return zone.position.y
	var limite := float(budget.get("plafondSalarial" if plafond else "limiteRecettes"))
	var marge := float(budget.get("margePlafond" if plafond else "margeRecettes", 0))
	var masse := float(budget.get("masseSalariale", limite - marge))
	return _jauge(canvas, zone, "FinanceWagesCap", LF.libelle("plafond") if plafond else "Limite 52 % recettes",
		LF.marge_ligue(marge) if plafond else "Reste " + LF.montant_ligue(marge), Pieces.VERT if marge >= 0.0 else Pieces.ROUGE,
		"%s %s · joueurs %s %s" % ["Plafond" if plafond else "Limite", LF.montant_ligue(limite), LF.montant_ligue(masse), LF.unite("plafond")],
		masse / maxf(1.0, limite), 0.0, "Salaires des joueurs et plafond de la ligue" if plafond else "Salaires des joueurs et limite de la ligue",
		func(): F._ouvrir_onglet(app, "budget"))

## Joueurs formés localement (JIFF / EQP) : moyenne de la saison, ou la feuille tant qu'aucun match n'est joué.
static func _quota(app: Control, canvas: Control, zone: Rect2) -> float:
	var quota: Variant = app.model.get("clubLife", {}).get("jiff", {})
	if not quota is Dictionary or not bool(quota.get("applies", false)): return zone.position.y
	var moyenne: Variant = quota.get("average")
	var valeur := float(moyenne) if moyenne != null else float(int(quota.get("currentSheet", 0)) + int(quota.get("doublon", 0)))
	var cible := float(quota.get("target", 16))
	# Feuille encore vide avant le premier match : un tiret, pas un zéro.
	var vide := moyenne == null and valeur <= 0.0
	var texte: String = "—" if vide else app.SquadViews.quota_cible(snappedf(valeur, .1))
	return _jauge(canvas, zone, "FinanceWagesQuota", str(quota.get("label", "JIFF")),
		"%s / %s" % [texte, app.SquadViews.quota_cible(cible)], Charte.IVOIRE_2 if vide else Pieces.ROUGE if bool(quota.get("alert", false)) else Pieces.VERT,
		"Moyenne de la saison" if moyenne != null else "Sur la feuille", valeur / 23.0, cible / 23.0, app.SquadViews.quota_line(quota),
		func(): app._navigate("Composition"))

static func _liberee(app: Control, canvas: Control, origine: Vector2, largeur: float) -> float:
	var saison := int(app.model.get("meta", {}).get("season", 1))
	var annees: Array = groupes(app.model.get("squad", []), saison).filter(func(groupe: Dictionary): return groupe.fin != null)
	var au_dela := annees.size() > RANGEES
	if au_dela:
		var reste: Array = []
		for groupe: Dictionary in annees.slice(RANGEES - 1): reste.append_array(groupe.joueurs)
		var reunion := _groupe(annees[RANGEES - 1].fin, reste)
		annees = annees.slice(0, RANGEES - 1) + [reunion]
	var hauteur := 62.0 + maxi(1, annees.size()) * 48.0 + 76.0
	var panneau := Brique._panneau(canvas, Rect2(origine, Vector2(largeur, hauteur)), "", "FinanceWagesFreed")
	U.icon(panneau, "rating", Vector2(20, 18), Charte.IVOIRE, 26)
	var titre := Brique._titre(panneau, 58, 41, "MASSE QUI SE LIBÈRE", 26, Charte.IVOIRE, largeur - 78)
	titre.name = "CardTitle"
	var debut := 124.0
	var bande := largeur - debut - 162.0
	for i in annees.size():
		var groupe: Dictionary = annees[i]
		var y := 62.0 + i * 48.0
		D.line(panneau, Vector2(24, y), Vector2(largeur - 24, y), Charte.FILET)
		var annee := G.contract_year(groupe.fin) + (" +" if au_dela and i == annees.size() - 1 else "")
		Brique._titre(panneau, 24, y + 33, annee, 26, couleur_annee(groupe.fin, saison), debut - 28).name = "FinanceFreedYear%d" % i
		var total := maxf(1.0, float(groupe.total))
		var jour := 2.0 if groupe.joueurs.size() <= 14 else 1.0
		var place: float = bande - jour * maxi(0, groupe.joueurs.size() - 1)
		var x := debut
		for joueur: Dictionary in groupe.joueurs:
			var part := maxf(2.0, place * float(joueur.get("salary", 0)) / total)
			_segment(app, panneau, Rect2(x, y + 12, part, 26), joueur)
			x += part + jour
		var somme := D.text(panneau, largeur - 24, y + 33, LF.montant_somme(groupe.total), 25, Charte.IVOIRE, 800, 136, HORIZONTAL_ALIGNMENT_RIGHT)
		somme.name = "FinanceFreedTotal%d" % i
	var bas := 62.0 + maxi(1, annees.size()) * 48.0 + 12.0
	var colonne := (largeur - 40.0) / 3.0
	for i in FAMILLES.size():
		var x := 20.0 + (i % 3) * colonne
		var y := bas + floorf(i / 3.0) * 28.0
		D.rect(panneau, Rect2(x, y + 5, 14, 14), FAMILLES[i][1], 3)
		D.text(panneau, x + 22, y + 18, str(FAMILLES[i][0]).to_upper(), 16, Charte.IVOIRE_2, 700, colonne - 26)
	return origine.y + hauteur + ECART

## Un joueur de la rangée : largeur à la mesure de son salaire ; survol = nom et montant, clic = contrat.
static func _segment(app: Control, panneau: Control, zone: Rect2, joueur: Dictionary) -> void:
	var id := str(joueur.get("id", ""))
	var segment := Button.new()
	segment.name = "FinanceFreed_" + id.validate_node_name()
	segment.focus_mode = Control.FOCUS_ALL
	segment.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	segment.tooltip_text = "%s · %s" % [joueur.get("name", "—"), G.salary(joueur.get("salary", 0))]
	segment.accessibility_name = segment.tooltip_text
	var teinte := couleur_poste(str(joueur.get("pos", "")))
	for etat: Array in [["normal", teinte], ["hover", teinte.lerp(Charte.IVOIRE, .5)], ["pressed", Charte.IVOIRE]]:
		var style := StyleBoxFlat.new()
		style.bg_color = etat[1]
		style.set_corner_radius_all(2)
		segment.add_theme_stylebox_override(etat[0], style)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Charte.IVOIRE
	focus.set_border_width_all(2)
	segment.add_theme_stylebox_override("focus", focus)
	segment.pressed.connect(func(): Listes._open_player(app, id))
	panneau.add_child(segment)
	D.place(segment, zone)

# ---- Portes vers les écrans ----------------------------------------------------------------------------------------

static func _portes(app: Control, canvas: Control, zone: Rect2) -> void:
	var panneau := Brique._panneau(canvas, zone, "", "FinanceWagesDoors")
	var saison := int(app.model.get("meta", {}).get("season", 1))
	var finissants := int(P.contract_counts(app.model).end_of_season)
	var libres: int = app.model.get("market", []).size()
	var espoirs: Array = app.model.get("decisions", {}).get("development", {}).get("academy", [])
	var a_signer := espoirs.filter(func(espoir: Dictionary): return (espoir.get("contractEnd") is int or espoir.get("contractEnd") is float) and int(espoir.contractEnd) <= saison).size()
	# [id, icône, libellé, pastille, couleur, action]
	var portes := [
		["contrats", "folder", "Contrats à anticiper", "%d · %s" % [finissants, G.contract_year(saison)] if finissants > 0 else "0", Pieces.ORANGE if finissants > 0 else Charte.IVOIRE, func(): F._vers_contrats(app)],
		["effectif", "people", "Effectif · profondeur par poste", "", Charte.IVOIRE, func(): _vers_profondeur(app)],
		["recrutement", "search", "Recrutement · joueurs libres", str(libres), Pieces.VERT if libres > 0 else Charte.IVOIRE, func(): Decisions.open_market_position(app, "Tous")],
		["formation", "school", "Formation · espoirs à signer", str(a_signer), Pieces.ORANGE if a_signer > 0 else Charte.IVOIRE, func(): _vers_espoirs(app, a_signer > 0)],
		["budget", "money", "Budget · enveloppe salaires", "", Charte.IVOIRE, func(): F._ouvrir_onglet(app, "budget")],
	]
	var h := minf(84.0, (zone.size.y - 16.0) / portes.size())
	for i in portes.size():
		var porte: Array = portes[i]
		var y := 8.0 + i * h
		var cy := y + h * .5
		Brique._zone(panneau, Rect2(8, y + 1, zone.size.x - 16, h - 2), porte[5], "FinanceWagesGo_" + str(porte[0]), porte[2])
		if i > 0: D.line(panneau, Vector2(24, y), Vector2(zone.size.x - 24, y), Charte.FILET)
		U.icon(panneau, porte[1], Vector2(24, cy - 13), Charte.IVOIRE, 26)
		var droite := zone.size.x - 58.0
		if not str(porte[3]).is_empty():
			var l := Pieces.largeur_pastille(porte[3])
			droite -= l
			Pieces.pastille(panneau, droite, cy - 17, porte[3], "", "FinanceWagesDoorCount_" + str(porte[0]), "", porte[4])
		var libelle := D.text(panneau, 66, cy + 8, porte[2], 23, Charte.IVOIRE, 700, droite - 74)
		libelle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		U.icon(panneau, "arrow", Vector2(zone.size.x - 46, cy - 11), Charte.IVOIRE, 22)

## Effectif, onglet Planificateur : qui occupe chaque poste, saison par saison.
static func _vers_profondeur(app: Control) -> void:
	var lecture: Dictionary = app.management_ui.roster
	lecture.immersive_tab = 4
	lecture.sort = "Poste"
	lecture.descending = false
	app.roster_sort = "Poste"
	app._navigate("Effectif")

## Formation, filtrée sur les contrats d'espoir à trancher quand il y en a.
static func _vers_espoirs(app: Control, filtrer: bool) -> void:
	var etat: Dictionary = app.management_ui.get("immersive_academy", {}) if app.management_ui.get("immersive_academy") is Dictionary else {}
	etat.merge({"club": app.model.get("club", {}).get("id"), "tab": 0, "table_scroll": 0, "status": "decide" if filtrer else ""}, true)
	app.management_ui.immersive_academy = etat
	app._navigate("Formation")
