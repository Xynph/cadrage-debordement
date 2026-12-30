extends Control
## Recrutement › Base des joueurs (maquette du 16/12/2026) : tous les joueurs en une liste (affichée par paquets),
## recherche libre, panneau « Filtres », puces des filtres actifs, « Au recruteur » qui préremplit la recherche ciblée.
## Un clic sur une ligne ouvre la fiche. Données et filtres : recrutement_base_donnees.gd.
const LF = preload("res://ui/libelles_finance.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Esp = preload("res://ui/espacements.gd")
const G = preload("res://ui/game_skin.gd")
const B = preload("res://ui/immersive08/recrutement_briques.gd")
const Donnees = preload("res://ui/immersive08/recrutement_base_donnees.gd")
const Curseur = preload("res://ui/immersive08/recrutement_curseur.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Etoile = preload("res://ui/immersive08/etoile_suivi.gd")
const Ferme = preload("res://ui/ferme.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const Jauges = preload("res://ui/immersive08/jauges_reglement.gd")
const Vues = preload("res://ui/squad_views_socle.gd")
const Onglets = preload("res://ui/immersive08/recrutement_onglets.gd")
const Plan = preload("res://ui/immersive08/planificateur.gd")
const PlanPage = preload("res://ui/immersive08/recrutement_plan_page.gd")

const LARGEUR := 2248.0
## Lignes construites à l'ouverture ; ensuite, seulement celles qui entrent dans la fenêtre, avec RESERVE lignes de chaque côté.
const PAQUET := 40
const RESERVE := 4
## Titre, onglets, bande de filtres, en-têtes, lignes et cartes de gauche : communs à l'Effectif et aux Contrats.
const Commun = preload("res://ui/immersive08/tableau_commun.gd")
const X_TABLE := Commun.COLONNE + Commun.GOUTTIERE
const L_TABLE := LARGEUR - X_TABLE
const MARGE := 16.0
const L_RECHERCHE := 320.0
## Colonnes : [clé de tri, titre, x, largeur, alignement].
const COLONNES := [["nom", "JOUEUR", 112.0, 290.0, 0], ["", "CLUB", 410.0, 280.0, 0], ["", "POSTE", 700.0, 215.0, 0], ["age", "ÂGE", 915.0, 55.0, 2],
	["niveau", "NIV.", 985.0, 100.0, 1], ["pot", "POT.", 1106.0, 94.0, 1], ["salaire", "SAL. /SEM.", 1216.0, 104.0, 2], ["prix", "INDEMNITÉ", 1340.0, 130.0, 2], ["", "STATUT", 1495.0, 235.0, 0]]
## Petite fenêtre : le corps, relevé à 12 px, élargit les textes : noms et clubs entiers, poste écrit en court.
const SERREES := {"JOUEUR": [112.0, 352.0], "CLUB": [472.0, 366.0], "POSTE": [846.0, 150.0], "ÂGE": [974.0, 52.0], "NIV.": [1045.0, 96.0], "POT.": [1167.0, 94.0], "SAL. /SEM.": [1264.0, 106.0], "INDEMNITÉ": [1374.0, 112.0], "STATUT": [1500.0, 230.0]}

var app: Control
var bas := 1290.0
var trouves: Array = []
var _liste: Control
var _barre: Control
var _volet: Control
var _lignes: Control
## Rangs déjà construits, dans l'ordre de la liste.
var _construits := PackedInt32Array()
var _defile: ScrollContainer

static func construire(page: Control, application: Control) -> void:
	var vue: Control = load("res://ui/immersive08/recrutement_base_page.gd").new()
	vue.name = "BasePage"
	vue.app = application
	vue.bas = PlanPage.hauteur(application)
	# Couvre toute la page : ne doit pas prendre les clics destinés à la rangée des onglets dessinée dessous.
	vue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(vue)
	D.place(vue, Rect2(0, 0, LARGEUR, vue.bas))
	vue._dessiner()

func _etat() -> Dictionary:
	return app.management_ui.market

func _f() -> Dictionary:
	return Donnees.filtres(app)

func _bloc(nom: String) -> Control:
	var c := Control.new()
	c.name = nom
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	D.place(c, Rect2(0, 0, LARGEUR, bas))
	return c

static func _vider(noeud: Node) -> void:
	for enfant: Node in noeud.get_children():
		noeud.remove_child(enfant)
		enfant.queue_free()

func _dessiner() -> void:
	Commun.bande(_bloc("BaseBande"), X_TABLE, L_TABLE)
	var champ := LineEdit.new()
	champ.name = "BaseRecherche"
	champ.placeholder_text = "Joueur, club…"
	champ.accessibility_name = "Rechercher un joueur, un club"
	champ.text = str(_f().q)
	Commun.habiller_champ(champ)
	champ.text_changed.connect(func(v: String):
		_f().q = v
		_etat().focus = "BaseRecherche"
		_etat().base_scroll = 0
		_actualiser())
	add_child(champ)
	D.place(champ, C.reach_rect(Rect2(X_TABLE + MARGE, Commun.Y_FILTRES, L_RECHERCHE, Commun.HAUT_FILTRE)))
	_liste = _bloc("BaseListe")
	_barre = _bloc("BaseBarre")
	_cartes()
	_volet = _bloc("BaseVolet")
	_actualiser()
	_dessiner_volet()

## Liste filtrée, puces et compte : sans toucher au champ de recherche (la frappe garde le curseur).
func _actualiser() -> void:
	trouves = Donnees.liste(app, _f(), str(_etat().get("base_tri", "niveau")), bool(_etat().get("base_croissant", false)))
	_dessiner_barre()
	_dessiner_table()

func _appliquer(focus: String) -> void:
	_etat().focus = focus
	_etat().base_scroll = 0
	_actualiser()
	_dessiner_volet()
	_reprendre(focus)

func _reprendre(nom: String) -> void:
	var cible := find_child(nom, true, false) as Control
	if cible != null and cible.is_inside_tree(): cible.grab_focus()

# ---------------------------------------------------------------- barre du haut

func _dessiner_barre() -> void:
	_vider(_barre)
	var f := _f()
	var lu := Donnees.feuille(app)
	var puces := Donnees.puces(f, lu)
	var ouvert := bool(_etat().get("base_panneau", false))
	var y := Commun.Y_FILTRES
	# À droite de la bande : observés, mission, comparateur, vue détaillée.
	var droite := LARGEUR - MARGE
	var boutons: Array = [
		["BaseVueDetaillee", "Vue détaillée", false, func(): Onglets.aller(app, 1, "MarketSearch")],
		["BaseComparer", "Comparer", false, func(): load("res://ui/immersive08/comparateur_canvas.gd").ouvrir(app)],
		["BaseMission", "Mission", false, func(): PlanPage.ouvrir_recherche(app, 0, "")],
		["BaseObserves", "Observés", bool(f.observes), func():
			_f().observes = not _f().observes
			_appliquer("BaseObserves")],
	]
	for b: Array in boutons:
		droite -= Commun.largeur(str(b[1])) + 34.0
		Commun.puce(_barre, droite, y, str(b[1]), str(b[0]), b[3], bool(b[2]))
		droite -= Esp.LIGNE
	# Étoiles fermées (liste de suivi pleine, match en cours) : dit une fois ici, cadenas seul sur les lignes.
	if not Etoile.motif(app).is_empty():
		droite -= 230.0
		Ferme.entete(_barre, Rect2(droite, y, 230, Commun.HAUT_FILTRE), Etoile.motif(app), "BaseSuiviFerme")
		droite -= Esp.LIGNE
	var x := X_TABLE + MARGE + L_RECHERCHE + Esp.CARTE
	x += Commun.puce(_barre, x, y, "Filtres" + ("  ·  %d" % puces.size() if not puces.is_empty() else ""), "BaseFiltres", func():
		_etat().base_panneau = not ouvert
		_appliquer("BaseFiltres" if ouvert else "BaseFiltresFermer"), ouvert) + Esp.CARTE
	var l_suite := Commun.largeur("+99") + 34.0 + Esp.LIGNE
	for i in puces.size():
		var puce: Array = puces[i]
		var libelle := "%s  ✕" % puce[0]
		var large := Commun.largeur(libelle) + 34.0
		if x + large + (l_suite if i < puces.size() - 1 else 0.0) > droite:
			Commun.puce(_barre, x, y, "+%d" % (puces.size() - i), "BasePucesSuite", func():
				_etat().base_panneau = true
				_appliquer("BaseFiltresFermer"))
			break
		x += Commun.puce(_barre, x, y, libelle, "BasePuce_%d" % i, func():
			Donnees.retirer(_f(), str(puce[1]), puce[2])
			_appliquer("BaseFiltres")) + Esp.LIGNE
	# En haut à droite de la page : budget, fenêtre des joueurs libres, compte de la liste.
	var n := trouves.size()
	var cases: Array = []
	var budget := Budget.data(app.model)
	if not budget.is_empty(): cases.append([LF.libelle("budget_transferts"), Budget.remaining(budget), Charte.IVOIRE, "BaseCaseBudget", _vers_finances])
	cases.append(["Joueur" + ("s" if n > 1 else ""), _milliers(n), Charte.IVOIRE, "BaseCompte", func():
		_etat().base_panneau = true
		_appliquer("BaseFiltresFermer")])
	Commun.cases_chiffres(_barre, cases)

func _vers_finances() -> void:
	app.navigation_controller.open_entity({"kind": "finance", "id": "transfers"})

static func _milliers(n: int) -> String:
	return G.euros(n).trim_suffix(" €")

# ---------------------------------------------------------------- la liste

func _dessiner_table() -> void:
	_vider(_liste)
	var tri := str(_etat().get("base_tri", "niveau"))
	var croissant := bool(_etat().get("base_croissant", false))
	var h_entete := Commun.HAUT_ENTETE
	var fond := Control.new()
	fond.name = "BaseTableau"
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_liste.add_child(fond)
	D.place(fond, Rect2(X_TABLE, Commun.Y_ENTETE, L_TABLE, bas - Commun.Y_ENTETE))
	for colonne: Array in colonnes():
		var cle := str(colonne[0])
		var libelle := str(colonne[1])
		var aligne: HorizontalAlignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][colonne[4]]
		var actif := cle == tri and not cle.is_empty()
		var ancre: float = colonne[2] + (0.0 if colonne[4] == 0 else colonne[3] / 2.0 if colonne[4] == 1 else colonne[3])
		var titre := libelle + ((" ▲" if croissant else " ▼") if actif else "")
		if not cle.is_empty():
			B.zone_ligne(fond, C.reach_rect(Rect2(colonne[2] - 8, 2, colonne[3] + 16, h_entete - 4)), "BaseTri_" + cle, "Trier · " + libelle, func():
				if str(_etat().get("base_tri", "niveau")) == cle: _etat().base_croissant = not bool(_etat().get("base_croissant", false))
				else:
					_etat().base_tri = cle
					_etat().base_croissant = cle in ["nom", "age", "prix"]
				_appliquer("BaseTri_" + cle))
		B.texte(fond, ancre, 26, titre, Commun.CORPS_ENTETE, Charte.IVOIRE if actif else Charte.IVOIRE_2, 700, colonne[3] + 10.0, aligne).name = "BaseTriTexte_" + (cle if not cle.is_empty() else libelle)
	_defile = ScrollContainer.new()
	_defile.name = "BaseDefile"
	_defile.follow_focus = true
	_defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fond.add_child(_defile)
	D.place(_defile, Rect2(0, h_entete + 8, L_TABLE, bas - Commun.Y_ENTETE - h_entete - 12))
	Commun.fond_liste(_defile)
	_lignes = Control.new()
	_lignes.name = "BaseLignes"
	_lignes.mouse_filter = Control.MOUSE_FILTER_PASS
	_defile.add_child(_lignes)
	var h := _h_ligne()
	_lignes.custom_minimum_size = Vector2(0, C.px(h * trouves.size()))
	_construits.clear()
	var garde := int(_etat().get("base_scroll", 0))
	if garde > 0: _montrer(garde)
	else: _construire(0, PAQUET)
	var barre := _defile.get_v_scroll_bar()
	barre.value_changed.connect(func(v: float):
		_etat().base_scroll = int(v)
		_montrer(v))
	if garde > 0: _defile.set_deferred("scroll_vertical", garde)
	if trouves.is_empty(): B.texte(fond, L_TABLE / 2.0, 200, "Aucun joueur", 40, B.ORANGE, 800, L_TABLE, HORIZONTAL_ALIGNMENT_CENTER).name = "BaseVide"

static func _petite() -> bool:
	return C.density < .7

static func colonnes() -> Array:
	if not _petite(): return COLONNES
	return COLONNES.map(func(c: Array): return c if not SERREES.has(c[1]) else [c[0], c[1], SERREES[c[1]][0], SERREES[c[1]][1], c[4]])

static func _h_ligne() -> float:
	return Commun.ligne() + Commun.ECART_LIGNE

## Construit les lignes visibles quand la liste est défilée à `v` pixels, où que le saut ait mené.
func _montrer(v: float) -> void:
	var pas := C.density * _h_ligne()
	_construire(floori(v / pas) - RESERVE, ceili((v + _defile.size.y) / pas) + RESERVE)

## Construit les lignes manquantes de `debut` à `fin` (exclu) : la liste entière compte des milliers de joueurs. Chaque ligne
## prend son rang parmi ses sœurs : la touche Tab suit l'ordre de la liste, même après un retour en arrière.
func _construire(debut: int, fin: int) -> void:
	var h := _h_ligne()
	for i in range(maxi(0, debut), mini(fin, trouves.size())):
		var place := _construits.bsearch(i)
		if place < _construits.size() and _construits[place] == i: continue
		_construits.insert(place, i)
		_ligne(trouves[i], i, h)
		if place < _construits.size() - 1: _lignes.move_child(_lignes.get_child(-1), place)

func _ligne(e: Dictionary, i: int, h: float) -> void:
	var id: String = e.id
	var cle := id.replace(":", "_")
	var conteneur := Control.new()
	conteneur.name = "BaseRang_%d" % i
	conteneur.mouse_filter = Control.MOUSE_FILTER_PASS
	_lignes.add_child(conteneur)
	D.place(conteneur, Rect2(0, i * h, L_TABLE - 14, h))
	var l := B.zone_ligne(conteneur, Rect2(0, 1, L_TABLE - 14, h - 2), "BaseJoueur_" + cle, str(e.nom), _ouvrir.bind(id, bool(e.notre)), Color.TRANSPARENT)
	load("res://ui/survol_ligne.gd").rayer_ligne(l, i)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	l.set_meta("joueur", id)
	if not e.notre: Etoile.poser(app, conteneur, id, str(e.nom), "cibles", Rect2(6, 0, 52, h))
	var base := h / 2.0 + 7.0
	var cote := minf(h - 4.0, 40.0)
	load("res://ui/immersive08/recruitment_socle.gd")._portrait(l, Rect2(66, (h - 2 - cote) / 2.0, cote, cote), e.p, id)
	var cols := colonnes()
	var x: Array = cols.map(func(c: Array): return float(c[2]) + (0.0 if c[4] == 0 else float(c[3]) / 2.0 if c[4] == 1 else float(c[3])))
	var note := h - 5.0
	_mot(l, x[0], base, str(e.nom), Commun.CORPS_NOM, Charte.IVOIRE, cols[0][3])
	_mot(l, x[1], base, str(e.club), Commun.CORPS_TEXTE, Charte.IVOIRE_2, cols[1][3])
	_mot(l, x[2], base, Vues.position_label(str(e.pos), true) if _petite() else str(e.pos), Commun.CORPS_TEXTE, Charte.IVOIRE_2, cols[2][3])
	_mot(l, x[3], base, str(e.age) if e.age > 0 else "—", Commun.CORPS_TEXTE, Charte.IVOIRE_2, 55, HORIZONTAL_ALIGNMENT_RIGHT)
	# Jamais observé : aucune note, un simple tiret (comme FM).
	if e.niveau >= 0: Notation.pastille_centree(l, x[4], h / 2.0 - 1, e.niveau_note, note, "BaseNiveau")
	else: _mot(l, x[4], base, "—", Commun.CORPS_TEXTE, Charte.IVOIRE_3, 44, HORIZONTAL_ALIGNMENT_CENTER).name = "BaseSansNote"
	if e.pot >= 0: Notation.pastille_centree(l, x[5], h / 2.0 - 1, e.pot_note, note, "BasePot")
	else: _mot(l, x[5], base, "—", Commun.CORPS_TEXTE, Charte.IVOIRE_3, 44, HORIZONTAL_ALIGNMENT_CENTER)
	_mot(l, x[6], base, G.euros(e.salaire) if e.salaire >= 0 else "—", Commun.CORPS_TEXTE, Charte.IVOIRE, 104, HORIZONTAL_ALIGNMENT_RIGHT)
	_mot(l, x[7], base, "—" if e.notre else "Libre" if e.prix <= 0 else Plan_argent(e.prix), Commun.CORPS_TEXTE, Charte.IVOIRE, 130, HORIZONTAL_ALIGNMENT_RIGHT)
	var statut := "Mon club" if e.notre else "En cours · %d sem." % e.semaines if e.semaines >= 0 else "Observé" if e.observe else "Non observé"
	var couleur := Charte.IVOIRE if e.notre or e.observe else Charte.IVOIRE_3
	if e.semaines >= 0: couleur = B.ORANGE
	if float(e.blesse) > 0.0:
		statut = "Blessé"
		couleur = Plan.ROUGE_FRANC
	_mot(l, x[8], base, statut, Commun.CORPS_TEXTE, couleur, 225).name = "BaseStatut"

static func _mot(parent: Node, x: float, base: float, valeur: String, taille: int, couleur: Color, large: float, aligne: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, base, valeur, taille, couleur, 500, large, aligne, true)
	l.tooltip_text = ""
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func Plan_argent(montant: int) -> String:
	if montant >= 1000000: return ("%.1f M€" % (montant / 1000000.0)).replace(".", ",")
	if montant >= 10000: return "%d k€" % roundi(montant / 1000.0)
	return G.euros(montant)

func _ouvrir(id: String, notre: bool) -> void:
	_etat().focus = "BaseJoueur_" + id.replace(":", "_")
	if notre: Plan.ouvrir_nom(app, id, false)
	else: load("res://ui/immersive08/transfert_kit.gd").ouvrir_fiche(app, id)

# ---------------------------------------------------------------- cartes de gauche

## Marché (dates, et les accès de l'ancien tableau : offres reçues, marché entre clubs, fins de contrat, relève), budgets,
## postes recommandés par le recruteur. Le nombre à traiter est en orange.
func _cartes() -> void:
	var colonne := VBoxContainer.new()
	colonne.name = "BaseCartes"
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_theme_constant_override("separation", C.px(12))
	add_child(colonne)
	D.place(colonne, Rect2(0, Commun.Y_BANDE, Commun.COLONNE, bas - Commun.Y_BANDE - 4))
	var offres := (load("res://ui/player_sales_view.gd").sales(app.model).get("offers", []) as Array).size()
	var fins: int = (app.model.get("decisions", {}).get("recruitment", {}).get("expiring", []) as Array).size()
	var releve: int = (load("res://ui/immersive08/recruitment_releve.gd").donnees(app).get("candidates", []) as Array).size()
	var marche := Commun.carte(colonne, "Marché", "BaseMarche")
	var calendrier: Dictionary = app.model.get("mutations", {}) if app.model.get("mutations") is Dictionary else {}
	if calendrier.get("available", false):
		var libres: Dictionary = calendrier.get("freeAgents", {}) if calendrier.get("freeAgents") is Dictionary else {}
		var court: String = load("res://ui/immersive08/recruitment_entete.gd").fenetre_courte(str(calendrier.get("summary", "")))
		Commun.ligne_carte(marche, "Libres", court, B.VERT if libres.get("open", true) else Plan.ROUGE_FRANC, "BaseLibres")
	var clubs: Dictionary = app.model.get("clubLife", {}).get("interclubMarket", {}).get("window", {})
	# L'été d'une montée (fenetre-promu.cjs) : achats immédiats jusqu'à une date, écrite ici.
	var promu: Dictionary = clubs.get("promoted", {}) if clubs.get("promoted") is Dictionary else {}
	var ouverture := "›" if clubs.is_empty() else "Jusqu’au " + str(promu.get("shortLabel", "")) if not promu.is_empty() else "Ouvert" if clubs.get("open", false) else "%s" % clubs.get("reopensLabel", "—")
	Commun.ligne_carte(marche, "Marché entre clubs", ouverture, B.VERT if clubs.get("open", false) else Charte.IVOIRE, "BaseMarcheClubs", func(): load("res://ui/immersive08/recruitment_pages.gd").ouvrir(app, "interclub"))
	Commun.ligne_carte(marche, "Offres reçues", str(offres), B.ORANGE if offres > 0 else Charte.IVOIRE, "BaseOffres", func(): load("res://ui/immersive08/transfert_kit.gd").ouvrir_liste(app, "vente"))
	if fins > 0: Commun.ligne_carte(marche, "Fins de contrat", str(fins), B.ORANGE, "BaseFins", _vers_fins)
	Commun.ligne_carte(marche, "Relève", str(releve), Charte.IVOIRE, "BaseReleve", _vers_releve)

	# Le budget de transferts est en haut à droite de la page.
	var budgets := Commun.carte(colonne, "Budgets", "BaseBudgets")
	Commun.ligne_carte(budgets, LF.libelle("tresorerie"), G.euros(app.model.get("club", {}).get("cash")), Charte.IVOIRE, "BaseTresorerie", _vers_finances)
	# Ce que le budget salaires du conseil laisse libre, puis le plafond de la compétition.
	var salaires := Budget.salaries(app.model)
	if not salaires.is_empty(): Commun.ligne_carte(budgets, "Salaires libres", G.salary(maxi(0, int(salaires.get("reste", 0)))), Charte.IVOIRE, "BaseSalairesLibres", _vers_finances)
	# Achats et pré-contrats arrivent au 1er juillet : ce que les contrats signés laissent libre la saison suivante.
	var suivante := Budget.next_season(salaires)
	if not suivante.is_empty(): Commun.ligne_carte(budgets, "Libres " + str(suivante[0]), G.salary(maxi(0, int(suivante[1]))), Charte.IVOIRE, "BaseSalairesSuivants", _vers_finances)
	var vue := Jauges.donnees(app)
	if Jauges.a_masse(vue):
		var masse := float(vue.seasons[0].wageBill)
		var plafond := float(vue.seasons[0].cap)
		var ligne := Commun.ligne_carte(budgets, LF.libelle("masse_plafond"), "%s / %s M€" % [("%.1f" % (masse / 1000000.0)).replace(".", ","), ("%.1f" % (plafond / 1000000.0)).replace(".", ",")], Plan.ROUGE_FRANC if masse > plafond else B.ORANGE, "BaseMassePlafond")
		_sur_deux_lignes_si_serre(ligne)

	var conseils := Commun.carte(colonne, "Le recruteur recommande", "BaseBesoins")
	(conseils.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	var vus: Array = []
	for besoin: Variant in app.model.get("decisions", {}).get("recruitment", {}).get("needs", []):
		if not besoin is Dictionary or str(besoin.get("pos", "")) in vus or vus.size() >= 6: continue
		var poste := str(besoin.get("pos", ""))
		var index := -1
		for k in Donnees.POSTES.size():
			if poste in Donnees.POSTES[k][1]: index = k
		if index < 0: continue
		vus.append(poste)
		Commun.ligne_carte(conseils, poste, "›", B.ORANGE, "BaseBesoin_%d" % (vus.size() - 1), func():
			_f().postes = [index]
			_f().cote = poste if (Donnees.POSTES[index][1] as Array).size() > 1 else ""
			_appliquer("BaseFiltres"))

## Le libellé et le montant ne tiennent pas côte à côte (720p) : le montant passe dessous, à droite. Rien ne change s'ils tiennent.
static func _sur_deux_lignes_si_serre(ligne: Control) -> void:
	var mot: Label = ligne.get_meta("mot")
	var valeur: Label = ligne.get_meta("valeur")
	var tailles: Array = [mot, valeur].map(func(l: Label) -> Vector2: return l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")))
	# Marges de la carte et de la ligne, des deux côtés, puis l'écart entre les deux textes.
	if tailles[0].x + tailles[1].x + C.px(12) * 5 <= C.px(Commun.COLONNE): return
	var rang := mot.get_parent()
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.add_theme_constant_override("separation", 0)
	ligne.add_child(pile)
	pile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pile.offset_left = C.px(12)
	pile.offset_right = -C.px(12)
	mot.reparent(pile, false)
	valeur.reparent(pile, false)
	rang.queue_free()
	valeur.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ligne.custom_minimum_size.y = ceilf(tailles[0].y) + ceilf(tailles[1].y) + C.px(12)

func _vers_releve() -> void:
	var etat := _etat()
	etat.source = "releve"
	etat.position = "Tous"
	etat.position_libre = true
	etat.immersive_tab = 1
	etat.followed = false
	etat.navigation_id = ""
	etat.page = 0
	etat.scroll = 0
	etat.focus = "OpenRegenScouting"
	app._render(false)

func _vers_fins() -> void:
	var lecture: Dictionary = app.management_ui.roster
	lecture.immersive_tab = 2
	lecture.sort = "Échéance"
	lecture.descending = false
	app.roster_sort = "Échéance"
	app._navigate("Effectif")

# ---------------------------------------------------------------- panneau des filtres

func _fermer() -> void:
	_etat().base_panneau = false
	_appliquer("BaseFiltres")

func _input(event: InputEvent) -> void:
	if not bool(_etat().get("base_panneau", false)) or not event.is_action_pressed("ui_cancel"): return
	get_viewport().set_input_as_handled()
	_fermer()

func _dessiner_volet() -> void:
	_vider(_volet)
	if not bool(_etat().get("base_panneau", false)): return
	var f := _f()
	var lu := Donnees.feuille(app)
	# Un voile sur la liste, un sur les cartes : la recherche de la bande reste utilisable.
	for zone_voile: Array in [["BaseVoile", Rect2(X_TABLE, Commun.Y_ENTETE, 1288 - X_TABLE, bas - Commun.Y_ENTETE)], ["BaseVoileCartes", Rect2(0, Commun.Y_BANDE, Commun.COLONNE, bas - Commun.Y_BANDE)]]:
		var voile := B.zone_ligne(_volet, zone_voile[1], zone_voile[0], "Fermer les filtres", _fermer, Color(0, 0, 0, .45), 14)
		voile.add_theme_stylebox_override("hover", C.box(Color(0, 0, 0, .45), Color.TRANSPARENT, 14, 0))
		voile.focus_mode = Control.FOCUS_NONE
	var zone := Rect2(1288, Onglets.HAUT, LARGEUR - 1288, bas - Onglets.HAUT)
	var fond := D.rect(_volet, zone, Charte.PANNEAU_2, Charte.RAYON_PANNEAU, Charte.FILET)
	fond.name = "BaseFiltresPanneau"
	fond.mouse_filter = Control.MOUSE_FILTER_STOP
	B.texte(fond, 36, 64, "FILTRES", 44, Charte.IVOIRE, 900, 400)
	B.pilule(fond, Rect2(zone.size.x - 90, 26, 58, 52), "✕", "BaseFiltresFermer", _fermer, false, 28, Color.TRANSPARENT)
	var defile := ScrollContainer.new()
	defile.name = "BaseFiltresDefile"
	defile.follow_focus = true
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fond.add_child(defile)
	D.place(defile, Rect2(14, 88, zone.size.x - 24, zone.size.y - 88 - 108))
	var corps := Control.new()
	corps.mouse_filter = Control.MOUSE_FILTER_PASS
	defile.add_child(corps)
	var x := 22.0
	var large := zone.size.x - 24 - 56
	var y := 0.0

	B.intertitre(corps, x, y + 24, "Poste")
	var choix: Array = []
	for i in Donnees.POSTES.size():
		var actif: bool = i in f.postes
		choix.append([Donnees.POSTES[i][0], "BaseFiltrePoste_%d" % i, actif, func():
			_f().cote = ""
			if i in _f().postes: _f().postes.erase(i)
			else: _f().postes.append(i)
			_appliquer("BaseFiltrePoste_%d" % i)])
	y = B.rangee(corps, x, y + 36, large, choix, 25, 52)

	y = _curseur(corps, x, y + 14, large, "Âge", "BaseFiltreAge", [Donnees.AGE_MIN, Donnees.AGE_MAX, 1, f.age_max, f.age_min],
		func(a: float, b: float): return "Tous" if int(a) <= Donnees.AGE_MIN and int(b) >= Donnees.AGE_MAX else "%d – %d ans" % [int(a), int(b)],
		func(a: float, b: float):
			_f().age_min = int(a)
			_f().age_max = int(b))

	B.intertitre(corps, x, y + 36, "Niveau au moins")
	y = B.rangee(corps, x, y + 48, large, _paliers(Donnees.NIVEAUX, "niveau", "BaseFiltreNiveau_"), 25, 52)
	B.intertitre(corps, x, y + 36, "Potentiel au moins · observés")
	y = B.rangee(corps, x, y + 48, large, _paliers(Donnees.POTENTIELS, "pot", "BaseFiltrePot_"), 25, 52)

	y = _curseur(corps, x, y + 14, large, "Salaire /sem. maximum", "BaseFiltreSalaire", [1000, Donnees.SALAIRE_MAX, 500, f.salaire],
		func(_a: float, b: float): return "Sans limite" if int(b) >= Donnees.SALAIRE_MAX else G.euros(int(b)),
		func(_a: float, b: float): _f().salaire = int(b))
	y = _curseur(corps, x, y + 14, large, "Indemnité maximale", "BaseFiltrePrix", [0, Donnees.PRIX_MAX, 50000, f.prix],
		func(_a: float, b: float): return "Sans limite" if int(b) >= Donnees.PRIX_MAX else "Libre" if int(b) == 0 else G.euros(int(b)),
		func(_a: float, b: float): _f().prix = int(b))

	B.intertitre(corps, x, y + 36, "Fin de contrat")
	var annee := 2026 + int(app.model.get("meta", {}).get("season", 1))
	var fins: Array = []
	for fin: Array in [["", "Toutes"], [str(annee), str(annee)], [str(annee + 1), str(annee + 1)], ["libre", "Déjà libre"]]:
		var valeur := str(fin[0])
		var nom := "BaseFiltreFin_" + (valeur if not valeur.is_empty() else "toutes")
		fins.append([fin[1], nom, f.fin == valeur, func():
			_f().fin = valeur
			_appliquer(nom)])
	y = B.rangee(corps, x, y + 48, large, fins, 25, 52)

	var listes: Array = []
	for d: Array in [["championnat", "Championnat", "championnats", "Tous", "BaseFiltreChampionnat"], ["nation", "Nationalité", "nations", "Toutes", "BaseFiltreNation"]]:
		var valeurs: Dictionary = lu.get(d[2], {}) if lu.get(d[2]) is Dictionary else {}
		if not valeurs.is_empty(): listes.append([d, valeurs])
	if not listes.is_empty():
		var demi := (large - 20) / 2.0
		for k in listes.size():
			var d: Array = listes[k][0]
			var valeurs: Dictionary = listes[k][1]
			var options: Array = valeurs.keys().map(func(c: Variant): return [str(c), str(valeurs[c])])
			options.sort_custom(func(a: Array, b: Array): return Donnees.plier(a[1]) < Donnees.plier(b[1]))
			options.push_front(["", d[3]])
			B.intertitre(corps, x + k * (demi + 20), y + 36, str(d[1]))
			B.deroulante(corps, Rect2(x + k * (demi + 20), y + 50, demi, 60), str(d[4]), options, str(f[d[0]]), func(v: String):
				_f()[d[0]] = v
				_appliquer(str(d[4])))
		y += 50 + C.reach(60)

	B.intertitre(corps, x, y + 36, "Statut")
	var statuts: Array = [["suivis", "Suivis"], ["observes", "Observés"]]
	if not lu.is_empty(): statuts.append_array([["apte", "Sans blessure"], ["jiff", "JIFF"]])
	var choix_statut: Array = []
	for s: Array in statuts:
		var cle := str(s[0])
		choix_statut.append([s[1], "BaseFiltre_" + cle, f[cle], func():
			_f()[cle] = not _f()[cle]
			_appliquer("BaseFiltre_" + cle)])
	y = B.rangee(corps, x, y + 48, large, choix_statut, 25, 52)
	corps.custom_minimum_size = Vector2(0, C.px(y + 20))
	var garde := int(_etat().get("base_volet_scroll", 0))
	defile.get_v_scroll_bar().value_changed.connect(func(v: float): _etat().base_volet_scroll = int(v))
	if garde > 0: defile.set_deferred("scroll_vertical", garde)

	var bas_volet := zone.size.y - 86
	D.rect(fond, Rect2(2, bas_volet - 18, zone.size.x - 4, 2), Charte.FILET)
	var tiers := (zone.size.x - 72 - 24) / 3.0
	B.pilule(fond, Rect2(36, bas_volet, tiers, 62), "Tout effacer", "BaseEffacer", func():
		_etat().base = Donnees.filtres_vides()
		_appliquer("BaseEffacer"), false, 29, Color.TRANSPARENT, Charte.IVOIRE, Charte.FILET)
	B.pilule(fond, Rect2(36 + tiers + 12, bas_volet, tiers, 62), "Au recruteur", "BaseAuRecruteur", _au_recruteur, false, 29, Color.TRANSPARENT, Charte.IVOIRE, Charte.FILET)
	B.pilule(fond, Rect2(36 + (tiers + 12) * 2, bas_volet, tiers, 62), "Voir %s joueur%s" % [_milliers(trouves.size()), "s" if trouves.size() > 1 else ""], "BaseVoir", _fermer, true, 29)

func _paliers(valeurs: Array, cle: String, prefixe: String) -> Array:
	var out: Array = []
	for v: int in valeurs:
		var libelle := "Tous"
		if v >= 0: libelle = Notation.texte_lettre(v)
		if v in [4, 7, 13, 16] or (cle == "pot" and v == 10): libelle = libelle.trim_suffix("-")
		out.append([libelle, prefixe + str(v), int(_f()[cle]) == v, func():
			_f()[cle] = v
			_appliquer(prefixe + str(v))])
	return out

## Intertitre, curseur et valeur écrite à droite ; `reglage` : [mini, maxi, pas, haut, (bas)].
func _curseur(parent: Control, x: float, y: float, large: float, titre: String, id: String, reglage: Array, lire: Callable, poser: Callable) -> float:
	B.intertitre(parent, x, y + 24, titre)
	var h := C.reach(44.0)
	var curseur: Control = Curseur.new()
	curseur.name = id
	parent.add_child(curseur)
	D.place(curseur, Rect2(x, y + 34, large - 230, h))
	curseur.regler(reglage[0], reglage[1], reglage[2], reglage[3], reglage[4] if reglage.size() > 4 else NAN)
	var valeur := B.texte(parent, x + large - 210, y + 34 + h / 2.0 + 10, lire.call(curseur.bas, curseur.haut), 30, Charte.IVOIRE, 800, 210)
	valeur.name = id + "Valeur"
	curseur.glisse.connect(func(a: float, b: float): valeur.text = lire.call(a, b))
	curseur.change.connect(func(a: float, b: float):
		poser.call(a, b)
		_appliquer(id))
	return y + 34 + h

## Les critères des filtres préremplissent une nouvelle recherche du recruteur.
func _au_recruteur() -> void:
	var f := _f()
	var brouillon := {}
	if not (f.postes as Array).is_empty():
		var poste: int = Donnees.POSTES[f.postes[0]][2]
		brouillon.maillot = int(Plan.POSTES[poste].n[0])
	brouillon.age_min = int(f.age_min)
	brouillon.age_max = int(f.age_max)
	brouillon.niveau = int(f.niveau)
	brouillon.pot = int(f.pot)
	if int(f.salaire) < Donnees.SALAIRE_MAX: brouillon.salaire = int(f.salaire)
	if int(f.prix) < Donnees.PRIX_MAX: brouillon.prix = int(f.prix)
	if not str(f.nation).is_empty(): brouillon.pays = str(f.nation)
	if f.jiff: brouillon.origine = "jiff"
	_etat().base_panneau = false
	_etat().recherche_brouillon = brouillon
	_etat().recherche_fenetre = true
	Onglets.aller(app, Onglets.RECHERCHES, "RechercheFermer")
