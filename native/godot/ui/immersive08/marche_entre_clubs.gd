extends RefCounted
## « Marché entre clubs » : catalogue des joueurs sous contrat ailleurs, en liste à lignes façon Effectif (visage, nom cliquable
## et (i), club, poste, âge, niveau en lettre, indemnité et salaire en chiffres colorés, pastilles d'état), tri par en-têtes,
## filtres en pastilles (poste, âge, fins de contrat, club) et par nom. Un clic direct partout : ligne ou nom = dossier complet,
## club = sa fiche, « Faire une offre » = écran A1 (transfert_kit.approcher), pastille « Pré-contrat » = vue du pré-contrat.
## Pré-contrat (décision du directeur D6 = A, 30/11/2026) : durée en pastilles, salaire en crans (prime affichée sur la carte),
## un clic sur un cran envoie `precontract_offer` (mêmes paramètres que l'ancienne fenêtre) ; l'état revient en pastille.
## L'affaire dédiée « précontrat » (sens prévu dans le moteur) viendra plus tard.
## Exemple : `Pages.ouvrir(app, "interclub", {"club_id": 7})` ou `{"nom": "Dupont"}` filtre la liste à l'entrée.
const Jauges = preload("res://ui/immersive08/jauges_reglement.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const G = preload("res://ui/carnet_skin.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const Staff = preload("res://ui/notation_staff.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Rapport = preload("res://ui/immersive08/rapport_recruteur.gd")
const Salaire = preload("res://ui/salary_display.gd")

const LARGEUR := 2248.0
const LIGNE := 64.0
const HAUT_LISTE := 256.0
const PAR_LOT := 40
## Vue du pré-contrat : haut de la vue dans la page (sous le retour) et hauteur minimale ; elle s'étire jusqu'au bas visible.
const HAUT_VUE := 56.0
const HAUTEUR_VUE := 1150.0
const CRANS := [[1.0, "Demande"], [1.05, "+5 %"], [1.10, "+10 %"]]
const AGES := [["tous", "Tous âges"], ["jeunes", "≤ 23"], ["coeur", "24-29"], ["anciens", "30 +"]]
## Colonnes [clé de tri, en-tête, x] (x dans la ligne, unités de la page 2248).
const COLONNES := [["nom", "Joueur", 84], ["club", "Club", 500], ["poste", "Poste", 860], ["age", "Âge", 1090], ["niveau", "Niv.", 1160], ["fee", "Indemnité", 1240], ["salary", "Salaire", 1460], ["fin", "Fin", 1650], ["", "État", 1750]]
## Groupes de poste en pastilles [mot, début du poste] (le moteur ne donne qu'un code de famille).
const GROUPES := [["Piliers", "Pilier"], ["Talons", "Talonneur"], ["2e ligne", "Deuxième"], ["3e ligne", "Troisième"], ["Demis", "Demi"], ["Centres", "Centre"], ["Ailes", "Ailier"], ["Arrières", "Arrière"]]

## État de la page (filtres, tri, vue du pré-contrat), gardé entre les rendus.
static func etat(app: Control) -> Dictionary:
	var e: Variant = app.management_ui.get("marche_entre_clubs")
	if not e is Dictionary:
		e = {"nom": "", "famille": "tous", "age": "tous", "fins": false, "club": -1, "tri": "fee", "desc": true, "limite": PAR_LOT, "annees": 1}
		app.management_ui["marche_entre_clubs"] = e
	return e

static func donnees(app: Control) -> Dictionary:
	var d: Variant = app.model.get("clubLife", {}).get("interclubMarket", {})
	return d if d is Dictionary else {}

static func candidats(app: Control) -> Array:
	var liste: Variant = donnees(app).get("candidates", [])
	return liste if liste is Array else []

static func candidat(app: Control, id: String) -> Dictionary:
	for p: Variant in candidats(app):
		if p is Dictionary and str(p.get("id", "")) == id: return p
	return {}

## La page demandée est-elle la vue du pré-contrat d'un joueur (retour et en-tête différents de la liste) ?
static func vue_ouverte(app: Control, courant: Dictionary) -> bool:
	return candidat(app, str(courant.get("precontrat", ""))).get("preContract") is Dictionary

static func construire(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	D.place(cadre, Rect2(0, 146, LARGEUR, 1000))
	titre.text = "MARCHÉ ENTRE CLUBS"
	var e := etat(app)
	# Filtre passé par l'entrée (fiche d'un club, nom d'un joueur) : appliqué une fois, puis la page garde la main.
	if courant.has("club_id") or courant.has("nom"):
		e.club = int(float(str(courant.get("club_id", -1))))
		e.nom = str(courant.get("nom", ""))
		e.famille = "tous"; e.age = "tous"; e.fins = false; e.limite = PAR_LOT
		courant.erase("club_id"); courant.erase("nom")
		if int(e.club) >= 0: load("res://ui/immersive08/club_sheet_canvas.gd").request(app, int(e.club))
	var fiche := vue_ouverte(app, courant)
	if not fiche: T.bandeau_budget(app, cadre, Rect2(24, 18, LARGEUR - 48, 62))
	var racine := Control.new()
	racine.name = "InterclubMarket"
	racine.mouse_filter = Control.MOUSE_FILTER_PASS
	cadre.add_child(racine)
	D.place(racine, Rect2(0, 0, LARGEUR, 1000))
	# Vue du pré-contrat : posée sur la page courante (`precontrat` = id du joueur), plein cadre sans le titre de la liste ;
	# « ← Marché entre clubs » (ou Échap) la referme.
	if fiche:
		titre.visible = false
		D.place(cadre, Rect2(0, HAUT_VUE, LARGEUR, HAUTEUR_VUE))
		cadre.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		cadre.clip_contents = false
		D.place(racine, Rect2(0, 0, LARGEUR, HAUTEUR_VUE))
		_vue_precontrat(app, racine, candidat(app, str(courant.precontrat)))
		return
	courant.erase("precontrat")
	_filtres(app, racine)
	_entete(app, racine)
	var defile := ScrollContainer.new()
	defile.name = "InterclubRows"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	racine.add_child(defile)
	D.place(defile, Rect2(24, HAUT_LISTE, LARGEUR - 48, 1000 - HAUT_LISTE - 16))
	var contenu := Control.new()
	contenu.name = "InterclubRowsContent"
	contenu.mouse_filter = Control.MOUSE_FILTER_PASS
	defile.add_child(contenu)
	_lignes(app, racine)

# --- Filtres --------------------------------------------------------------------------------------------------------------

static func _garde(p: Dictionary, e: Dictionary, sauf: String = "") -> bool:
	if sauf != "club" and int(e.club) >= 0 and int(float(str(p.get("clubId", -2)))) != int(e.club): return false
	if sauf != "famille" and str(e.famille) != "tous" and not str(p.get("pos", "")).begins_with(str(e.famille)): return false
	if sauf != "fins" and bool(e.fins) and not p.get("preContract") is Dictionary: return false
	if sauf != "age" and str(e.age) != "tous":
		var age := int(p.get("age", 0))
		if str(e.age) == "jeunes" and age > 23: return false
		if str(e.age) == "coeur" and (age < 24 or age > 29): return false
		if str(e.age) == "anciens" and age < 30: return false
	var terme := str(e.nom).strip_edges().to_lower()
	if sauf != "nom" and not terme.is_empty() and not (str(p.get("name", "")) + " " + str(p.get("club", "")) + " " + str(p.get("pos", ""))).to_lower().contains(terme): return false
	return true

## Pastille cliquable portée à 24 px affichés au moins (cible de clic à 720p), sans changer son dessin.
static func _cible(parent: Node, id: String) -> void:
	var bouton := (parent as Node).find_child(id + "Lien", true, false) as Control
	if bouton == null: return
	var manque := 24.0 - bouton.size.y
	if manque > 0:
		bouton.position.y -= manque / 2.0
		bouton.size.y = 24.0

static func _milliers(valeur: int) -> String:
	var chiffres := str(absi(valeur))
	var sortie := ""
	while chiffres.length() > 3:
		sortie = " " + chiffres.right(3) + sortie
		chiffres = chiffres.left(chiffres.length() - 3)
	return ("-" if valeur < 0 else "") + chiffres + sortie

## Nom de club tenant dans `largeur` (unités) à la taille `taille` : mots entiers retirés depuis la fin, jamais un mot coupé.
## Petite fenêtre : la colonne Club s'élargit jusqu'au nom complet le plus long (unités), prises sur les marges des
## colonnes Poste, Âge, Niv. et Indemnité (décalées d'autant) ; 0 à 1920/2560 quand tout tient dans les 300 unités.
const CLUB_L := 300.0
const CLUB_PLUS_MAX := 80.0
static func decalage_club(app: Control) -> float:
	var vus := {}
	var plus := 0.0
	for p: Variant in candidats(app):
		if not p is Dictionary: continue
		var nom := str(p.get("club", ""))
		if vus.has(nom): continue
		vus[nom] = true
		plus = maxf(plus, Kit.largeur(nom, 19) + 14.0 - CLUB_L)
	return clampf(ceilf(plus), 0.0, CLUB_PLUS_MAX)

## Petite fenêtre : colonne État décalée à gauche pour laisser au bouton « Faire une offre » la largeur qui le garde plus grand
## que les liens de la ligne (la colonne Fin est étroite). Sans effet à 1920 et 2560.
const X_ETAT_DENSE := 1714.0
static func _x_colonne(cle: String, x: float, d: float) -> float:
	if cle == "" and C.dense(): return X_ETAT_DENSE
	return x + d if cle in ["poste", "age", "niveau", "fee"] else x

static func nom_club_court(nom: String, largeur: float, taille: int) -> String:
	var mots := nom.split(" ", false)
	while mots.size() > 1 and Kit.largeur(" ".join(mots), taille) > largeur: mots.remove_at(mots.size() - 1)
	return " ".join(mots)

static func _pastille_filtre(app: Control, racine: Control, x: float, y: float, mot: String, actif: bool, id: String, action: Callable, forme: String = "") -> float:
	var largeur := T.pastille(racine, x, y, mot, Charte.IVOIRE if actif else Charte.IVOIRE_3, forme if not forme.is_empty() else ("check" if actif else ""), id, func():
		action.call()
		etat(app).limite = PAR_LOT
		app._render(false))
	var pilule := racine.find_child(id, false, false) as Control
	if pilule != null: pilule.set_meta("actif", actif)
	_cible(racine, id)
	return largeur

static func _filtres(app: Control, racine: Control) -> void:
	var e := etat(app)
	var tous := candidats(app)
	# Recherche par nom (joueur, club ou poste) : la liste se refait sans reconstruire la page (le champ garde le focus).
	var recherche := LineEdit.new()
	recherche.name = "InterclubSearch"
	recherche.placeholder_text = "Nom, club, poste"
	recherche.text = str(e.nom)
	recherche.clear_button_enabled = true
	recherche.add_theme_font_override("font", Charte.texte_moyen())
	recherche.add_theme_font_size_override("font_size", maxi(13, C.px(20)))
	recherche.add_theme_stylebox_override("normal", C.box(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PILULE, 6))
	recherche.add_theme_stylebox_override("focus", C.box(Charte.PANNEAU_3, Charte.IVOIRE_2, Charte.RAYON_PILULE, 6))
	recherche.add_theme_color_override("font_color", Charte.IVOIRE)
	recherche.add_theme_color_override("font_placeholder_color", Charte.IVOIRE_3)
	racine.add_child(recherche)
	D.place(recherche, Rect2(24, 96, 340, 44))
	recherche.text_changed.connect(func(valeur: String):
		e.nom = valeur
		e.limite = PAR_LOT
		_lignes(app, racine))
	var x := 384.0
	# Club choisi à l'entrée (fiche du club) : pastille active, un clic l'enlève.
	if int(e.club) >= 0:
		var nom_club := ""
		for p: Variant in tous:
			if p is Dictionary and int(float(str(p.get("clubId", -2)))) == int(e.club):
				nom_club = str(p.get("club", ""))
				break
		x += _pastille_filtre(app, racine, x, 101, (nom_club if not nom_club.is_empty() else "Club") + "  ×", true, "InterclubFiltreClub", func(): e.club = -1, "shield") + 10
		x += 16
	x += _pastille_filtre(app, racine, x, 101, "Tous postes", str(e.famille) == "tous", "InterclubFiltreFamille_tous", func(): e.famille = "tous") + 8
	for groupe: Array in GROUPES:
		var debut := str(groupe[1])
		x += _pastille_filtre(app, racine, x, 101, str(groupe[0]), str(e.famille) == debut, "InterclubFiltreFamille_" + debut.validate_node_name(), func(): e.famille = debut) + 8
	# Seconde rangée : âge, fins de contrat, période des mutations (à droite).
	x = 24.0
	for age: Array in AGES:
		x += _pastille_filtre(app, racine, x, 154, str(age[1]), str(e.age) == str(age[0]), "InterclubFiltreAge_" + str(age[0]), func(): e.age = str(age[0])) + 8
	x += 20
	var fins := tous.filter(func(p: Variant): return p is Dictionary and p.get("preContract") is Dictionary and _garde(p, e, "fins")).size()
	# Compteur de joueurs en fin de contrat (milliers séparés : « 2 052 » ne se lit pas comme une année).
	x += _pastille_filtre(app, racine, x, 154, "Fins de contrat · %s" % _milliers(fins), bool(e.fins), "InterclubPreContractFilter", func(): e.fins = not bool(e.fins), "calendar") + 8
	# Période des mutations (calendrier-mutations.cjs) : ouverte (vert) ou fermée (orange) ; la date est en infobulle.
	var periode: Dictionary = donnees(app).get("window", {}) if donnees(app).get("window") is Dictionary else {}
	if not periode.is_empty():
		var ouverte := bool(periode.get("open", false))
		var mot := "Mutations ouvertes" if ouverte else "Mutations fermées"
		var largeur := Pieces.largeur_pastille(mot, "calendar")
		T.pastille(racine, LARGEUR - 24 - largeur, 154, mot, Pieces.VERT if ouverte else Pieces.ORANGE, "calendar" if ouverte else "lock", "InterclubWindow", Callable(), str(periode.get("note", "")))

static func _entete(app: Control, racine: Control) -> void:
	var e := etat(app)
	var bande := D.rect(racine, Rect2(24, 206, LARGEUR - 48, 42), Charte.BANDEAU_ENTETE, Charte.RAYON_PETIT)
	bande.name = "InterclubEntete"
	var d := decalage_club(app)
	for col: Array in COLONNES:
		var cle := str(col[0])
		var x := _x_colonne(cle, float(col[2]), d)
		if cle.is_empty():
			T.legende(bande, x, 28, str(col[1]))
			continue
		var fleche := (" ▼" if bool(e.desc) else " ▲") if str(e.tri) == cle else ""
		var lien := Kit.lien(bande, Rect2(x - 6, maxf(0.0, (42.0 - C.reach(36.0)) / 2.0), Kit.largeur(str(col[1]).to_upper() + fleche, 18) + 16, maxf(36.0, C.reach(36.0))), str(col[1]).to_upper() + fleche, func():
			if str(e.tri) == cle: e.desc = not bool(e.desc)
			else:
				e.tri = cle
				e.desc = cle in ["fee", "salary", "niveau"]
			e.limite = PAR_LOT
			app._render(false), "InterclubTri_" + cle, 18)
		lien.add_theme_color_override("font_color", Charte.IVOIRE if str(e.tri) == cle else Charte.IVOIRE_3)

# --- Lignes ---------------------------------------------------------------------------------------------------------------

## Lettre du staff : le candidat porte son Niveau calculé (interclub-market.cjs, option « Précises ») ou sa fourchette
## d'observation ; la fiche du club vendeur, si elle est chargée, l'affine. Plus besoin de la fiche pour voir la lettre.
static func _personne_niveau(app: Control, p: Dictionary) -> Dictionary:
	# Copie légère du candidat enrichie de la fiche du club vendeur chargée (mêmes données que le dossier, sans chercher
	# la personne dans la liste pour chaque ligne : des milliers de candidats).
	var enrichi := p.duplicate()
	load("res://ui/prospect_profile.gd").enrichir_interclub(app, enrichi)
	return enrichi if _connu(enrichi) else p

static func _connu(q: Dictionary) -> bool:
	return q.get("niveauCalcule") is Dictionary or q.get("rating") != null or q.get("ratingRange") is Dictionary

static func _niveau(app: Control, p: Dictionary) -> String:
	var q := _personne_niveau(app, p)
	if not _connu(q): return "—"
	return Staff.texte_note(Staff.lettre_niveau(app.model, q, false))

## Valeur de tri de la colonne Niv. : le rang de la lettre AFFICHÉE (celle de `_niveau`, fiche du club vendeur comprise),
## jamais la valeur cachée ; inconnu en dernier. À lettre égale : le nom.
static func _niveau_tri(app: Control, p: Dictionary) -> float:
	var q := _personne_niveau(app, p)
	if not _connu(q): return -1.0
	return Staff.rang_lettre(Staff.lettre_niveau(app.model, q, false))

static func _valeur_tri(p: Dictionary, cle: String) -> Variant:
	match cle:
		"nom": return str(p.get("name", "")).to_lower()
		"club": return str(p.get("club", "")).to_lower()
		"poste": return str(p.get("pos", ""))
		"age": return int(p.get("age", 0))
		"fee": return int(p.get("clause", 0)) if p.get("clauseRequise", false) else int(p.get("fee", 0))
		"salary": return int(p.get("salary", 0))
		"fin": return int(p.get("contractEnd", 0))
	return 0

static func liste(app: Control) -> Array:
	var e := etat(app)
	var visibles := candidats(app).filter(func(p: Variant): return p is Dictionary and _garde(p, e))
	var cle := str(e.tri)
	var desc := bool(e.desc)
	if cle == "niveau":
		var niveaux := {}
		for p: Variant in visibles: niveaux[str(p.get("id", ""))] = _niveau_tri(app, p)
		visibles.sort_custom(func(a: Dictionary, b: Dictionary):
			var na := float(niveaux.get(str(a.get("id", "")), -1.0))
			var nb := float(niveaux.get(str(b.get("id", "")), -1.0))
			if na == nb: return Staff.nom_avant(a, b)
			return na > nb if desc else na < nb)
	else:
		visibles.sort_custom(func(a: Dictionary, b: Dictionary):
			var va: Variant = _valeur_tri(a, cle)
			var vb: Variant = _valeur_tri(b, cle)
			if va == vb: return Staff.nom_avant(a, b)
			return va > vb if desc else va < vb)
	return visibles

static func _lignes(app: Control, racine: Control) -> void:
	var defile := racine.get_node_or_null("InterclubRows") as ScrollContainer
	if defile == null: return
	var contenu := defile.get_node("InterclubRowsContent") as Control
	for enfant in contenu.get_children():
		contenu.remove_child(enfant)
		enfant.queue_free()
	var e := etat(app)
	var visibles := liste(app)
	var montrees := mini(visibles.size(), int(e.limite))
	# Tri par niveau : fait sur toute la liste (liste(), estimation du staff ; inconnu en dernier).
	var lot := visibles.slice(0, montrees)
	var largeur := LARGEUR - 48 - 24
	var budget := Budget.data(app.model)
	var d := decalage_club(app)
	for i in lot.size(): _ligne(app, contenu, lot[i], i, largeur, budget, d)
	var hauteur := lot.size() * LIGNE
	if visibles.size() > montrees:
		var reste := visibles.size() - montrees
		T.pastille(contenu, 0, hauteur + 14, "+ %d" % reste, Charte.IVOIRE_2, "people", "InterclubPlus", func():
			e.limite = int(e.limite) + PAR_LOT
			_lignes(app, racine))
		_cible(contenu, "InterclubPlus")
		hauteur += 64
	if visibles.is_empty():
		T.pastille(contenu, 0, 14, "Aucun joueur", Charte.IVOIRE_3, "people", "InterclubVide")
		hauteur = 64
	contenu.custom_minimum_size = Vector2(C.px(largeur), C.px(hauteur))
	racine.set_meta("page", {"total": candidats(app).size(), "visibles": visibles.size(), "lignes": lot.size()})

static func _ligne(app: Control, contenu: Control, p: Dictionary, rang: int, largeur: float, budget: Dictionary, d: float = 0.0) -> void:
	var id := str(p.get("id", ""))
	var cle := id.validate_node_name()
	var ligne := Button.new()
	ligne.name = "InterclubLigne_" + cle
	ligne.set_meta("player_id", id)
	ligne.accessibility_name = "%s · %s · %s" % [str(p.get("name", "")), str(p.get("club", "")), str(p.get("pos", ""))]
	Kit.styler_ligne(ligne, Color(Charte.IVOIRE, .03) if rang % 2 == 1 else Color.TRANSPARENT)
	contenu.add_child(ligne)
	D.place(ligne, Rect2(0, rang * LIGNE, largeur, LIGNE - 4))
	ligne.pressed.connect(func(): T.ouvrir_fiche(app, id))
	var base := {"nom": p.get("name", ""), "poste": p.get("pos", ""), "age": p.get("age", "")}
	T.visage(app, ligne, Rect2(16, 6, 48, 48), id, base)
	var nom := str(p.get("name", ""))
	var largeur_nom := minf(Kit.largeur(nom, 21) + 12, 380.0)
	T.nom(app, ligne, Rect2(84, 12, largeur_nom, 34), nom, id, "InterclubNom_" + cle, 21)
	# Club : écusson et nom cliquable (fiche du club), coupé à la largeur de la colonne.
	T.ecusson(app, ligne, Rect2(500, 12, 36, 36), p.get("clubId"), str(p.get("club", "")))
	var club_id: Variant = p.get("clubId")
	# Nom trop long pour la colonne (petite fenêtre) : mots entiers retirés depuis la fin, nom complet en infobulle.
	var nom_club := str(p.get("club", ""))
	var court := nom_club_court(nom_club, CLUB_L + d - 14.0, 19)
	var lien_club := Kit.lien(ligne, Rect2(546, 10, CLUB_L + d, 40), court, func(): T.ouvrir_club(app, club_id), "InterclubClub_" + cle, 19)
	if court != nom_club: lien_club.tooltip_text = nom_club
	lien_club.accessibility_name = nom_club
	lien_club.clip_text = true
	lien_club.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lien_club.add_theme_color_override("font_color", Charte.IVOIRE)
	T.texte(ligne, 860 + d, 38, str(p.get("pos", "—")), Charte.IVOIRE_2, 19, 220)
	T.texte(ligne, 1090 + d, 38, G.n(p.get("age", "—")), Charte.IVOIRE, 19, 70)
	var lettre := _niveau(app, p)
	T.chiffre(ligne, 1160 + d, 42, lettre, Charte.IVOIRE if lettre != "—" else Charte.IVOIRE_3, 26, 70).name = "InterclubNiveau_" + cle
	# Indemnité : vert dans le budget, rouge (cadenas) au-delà ; la clause libératoire seule libère un joueur « non vendable ».
	var montant := int(_valeur_tri(p, "fee"))
	var hors := not budget.is_empty() and montant > int(budget.get("disponible", 0))
	T.chiffre(ligne, 1240 + d, 42, G.euros(montant), Pieces.ROUGE if hors else Pieces.VERT, 28, 180.0 - minf(d, 50.0)).name = "InterclubIndemnite_" + cle
	if hors:
		var cadenas := C.icon("lock", 22, Pieces.ROUGE)
		cadenas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.add_child(cadenas)
		D.place(cadenas, Rect2(1212 + d, 20, 22, 22))
	T.texte(ligne, 1460, 38, G.salary(p.get("salary", 0)), Charte.IVOIRE_2, 18, 200)
	T.texte(ligne, 1650, 38, G.contract_year(p.get("contractEnd", 0)), Charte.IVOIRE_3 if p.get("preContract") == null else Pieces.ORANGE, 18, 90)
	_etat(app, ligne, p, cle)
	# « Faire une offre » : l'écran A1 refait (transfert_kit.approcher) ; grisé quand le joueur n'est pas achetable.
	# Petite fenêtre : les liens du nom et du club montent à la cible minimale (25 px) ; le bouton principal reste nettement plus haut
	# qu'eux (28 px, soit 56 unités sur la ligne de 60). Sans effet à 1920 et 2560.
	var offre_haut := 56.0 if C.dense() else 44.0
	var offre_large := 244.0 if C.dense() else 216.0
	var offre := T.action(ligne, Rect2(largeur - 10 - offre_large, 2 if C.dense() else 8, offre_large, offre_haut), "Faire une offre", "InterclubTransfertOffre", func(): T.approcher(app, id, {"kind": "interclub"}), true)
	offre.set_meta("player_id", id)
	offre.disabled = app.waiting or not p.get("available", false)
	# Grisé visible quand le joueur n'est pas achetable (la raison est dans la pastille d'état).
	if offre.disabled: offre.modulate.a = .4

## Pastille d'état : pré-contrat signé (vert), possible (violet, clic = vue du pré-contrat), fin de contrat (orange, raison
## en infobulle), clause seule (orange), indisponible (gris, raison en infobulle), sinon offre possible (vert).
static func _etat(app: Control, ligne: Control, p: Dictionary, cle: String) -> void:
	var pre: Dictionary = p.get("preContract", {}) if p.get("preContract") is Dictionary else {}
	var id := "InterclubEtat_" + cle
	var signe := pre.get("signed") is Dictionary or str(p.get("reason", "")).begins_with("Pré-contrat signé")
	# Toute pastille de pré-contrat (signé, possible, fermé) ouvre la vue du pré-contrat du joueur.
	var vue := func():
		ouvrir_precontrat(app, str(p.get("id", "")))
		etat(app).annees = int(pre.get("minYears", 1))
		app._render(false)
	if signe:
		T.pastille(ligne, X_ETAT_DENSE if C.dense() else 1750.0, 13, "Signé", Pieces.VERT, "check", id, vue if not pre.is_empty() else Callable(), str(pre.get("signed", {}).get("label", p.get("reason", ""))) if pre.get("signed") is Dictionary else str(p.get("reason", "")))
	elif pre.get("available", false):
		T.pastille(ligne, X_ETAT_DENSE if C.dense() else 1750.0, 13, "Pré-contrat", Charte.CONFIANCE, "calendar", id, vue)
	elif not pre.is_empty():
		T.pastille(ligne, X_ETAT_DENSE if C.dense() else 1750.0, 13, "Fin proche", Pieces.ORANGE, "calendar", id, vue, str(pre.get("reason", "")))
	elif p.get("clauseRequise", false) and not p.get("vedette", false):
		T.pastille(ligne, X_ETAT_DENSE if C.dense() else 1750.0, 13, "Clause", Pieces.ORANGE, "lock", id, Callable(), str(p.get("garde", "")))
	elif not p.get("available", false):
		T.pastille(ligne, X_ETAT_DENSE if C.dense() else 1750.0, 13, "Indisponible", Charte.IVOIRE_3, "lock", id, Callable(), str(p.get("reason", "")))
	else:
		# Demande au-delà de la marge salariale (offre encore possible plus bas) : avertissement en infobulle.
		T.pastille(ligne, X_ETAT_DENSE if C.dense() else 1750.0, 13, "Ouvert", Pieces.VERT, "check", id, Callable(), str(p.get("salaryWarning", "")))
	_cible(ligne, id)
	var pilule := ligne.find_child(id, false, false) as Control
	if pilule != null: pilule.set_meta("etat", "signe" if signe else "precontrat" if pre.get("available", false) else "fin" if not pre.is_empty() else "clause" if p.get("clauseRequise", false) else "indisponible" if not p.get("available", false) else "offre")

# --- Pré-contrat ----------------------------------------------------------------------------------------------------------

## Vue du pré-contrat d'un joueur sur la page du marché ("" : retour à la liste) ; l'appelant rend la page.
static func ouvrir_precontrat(app: Control, id: String) -> void:
	var courant: Variant = app.management_ui.get("recrutement_page")
	if not courant is Dictionary: return
	if id.is_empty(): courant.erase("precontrat")
	else: courant["precontrat"] = id

## Salaire d'un cran (rang 0 : la demande exacte ; sinon au moins la demande, arrondi à la centaine supérieure, maximum du
## moteur : `salaryMax` du devis, sinon 100 000 €/sem.). `rang` : place
## du cran (0 = demande) ; chaque cran passe au moins une centaine au-dessus du précédent, sans quoi une petite demande
## (1 000 € : +5 % et +10 % arrondis tous deux à 1 100 €) donnerait deux cartes au même salaire.
static func salaire_cran(pre: Dictionary, facteur: float, rang: int = 0) -> int:
	var demande := int(pre.get("salary", 1000))
	# Carte « Demande » : le chiffre exact du moteur (celui de la liste « Entre clubs »), sans arrondi à la centaine.
	var maximum := int(pre.get("salaryMax", 100000))
	if rang == 0: return mini(maximum, demande)
	# Calcul entier (1 000 × 1,05 en flottant dépasse 1 050 d'un cheveu et l'arrondi supérieur sauterait une centaine).
	var arrondi := ceili(float(demande * roundi(facteur * 100.0)) / 10000.0) * 100
	var plancher := (demande if rang == 0 else ceili(demande / 100.0) * 100 + rang * 100)
	return mini(maximum, maxi(maxi(demande, plancher), arrondi))

## Prime à la signature (même calcul que le moteur : arrondi supérieur(salaire × premiumWeeks, premiumStep)).
static func prime(pre: Dictionary, salaire: int) -> int:
	var pas := maxi(1, int(pre.get("premiumStep", 1000)))
	return int(ceil(float(salaire) * float(pre.get("premiumWeeks", 2)) / pas)) * pas

## Commande du pré-contrat, inchangée depuis l'ancienne fenêtre : {playerId, sellerId, salary, years, confirmed}.
static func proposer(app: Control, p: Dictionary, salaire: int, annees: int) -> bool:
	return T.envoyer(app, "precontract_offer", {"playerId": str(p.id), "sellerId": int(float(str(p.clubId))), "salary": salaire, "years": annees, "confirmed": true})

## Fiche cible (choix B de l'audit du 07/12/2026) : un écran par joueur, qui remplit la hauteur. Bandeau aux couleurs du
## club vendeur (portrait, écusson, nom cliquable, poste, âge, lettres du staff, chiffres exacts), carte « Calendrier des
## mutations » (compte à rebours, budget, frise lue dans le devis du moteur), crans de salaire quand la fenêtre est ouverte,
## rangée d'informations réelles (nos joueurs au poste, derniers matchs, transfert immédiat, termes signés) et les actions
## réelles en grands boutons. Rien d'inventé : alerte, suivi, comparaison, fourchettes, intérêt, rôle souhaité et
## concurrence n'existent pas pour un joueur d'un autre club et ne sont pas montrés.
static func _vue_precontrat(app: Control, racine: Control, p: Dictionary) -> void:
	var pre: Dictionary = p.preContract
	var est_signe := _est_signe(p)
	var ouvert := not est_signe and bool(pre.get("available", false))
	racine.set_meta("page", {"vue": "precontrat", "player_id": str(p.get("id", "")), "signe": est_signe, "etat": "signe" if est_signe else "ouvert" if ouvert else "ferme"})
	var vue := Control.new()
	vue.name = "PreContractVue"
	vue.mouse_filter = Control.MOUSE_FILTER_PASS
	racine.add_child(vue)
	D.place(vue, Rect2(0, 0, LARGEUR, HAUTEUR_VUE))
	_dessiner_vue(app, vue, p, HAUTEUR_VUE)
	_remplir.call_deferred(app, vue.get_instance_id(), p)

static func _est_signe(p: Dictionary) -> bool:
	return p.preContract.get("signed") is Dictionary or str(p.get("reason", "")).begins_with("Pré-contrat signé")

## La vue descend jusqu'au bas visible de l'espace de travail (connu une image après la pose) : redessinée une seule fois.
static func _remplir(app: Control, vue_id: int, p: Dictionary) -> void:
	var vue := instance_from_id(vue_id) as Control
	if vue == null or not vue.is_inside_tree(): return
	await vue.get_tree().process_frame
	vue = instance_from_id(vue_id) as Control
	if vue == null or not vue.is_inside_tree() or not is_instance_valid(app.body_scroll): return
	var echelle := vue.get_global_transform().get_scale().y * C.density
	if echelle <= 0.0: return
	var bas: float = (app.body_scroll as Control).get_global_rect().end.y
	var hauteur := floorf((bas - vue.get_global_rect().position.y) / echelle) - 4.0
	if hauteur <= HAUTEUR_VUE + 4.0: return
	for enfant in vue.get_children():
		vue.remove_child(enfant)
		enfant.queue_free()
	var racine := vue.get_parent() as Control
	D.place(vue, Rect2(0, 0, LARGEUR, hauteur))
	D.place(racine, Rect2(0, 0, LARGEUR, hauteur))
	D.place(racine.get_parent() as Control, Rect2(0, HAUT_VUE, LARGEUR, hauteur))
	_dessiner_vue(app, vue, p, hauteur)

static func _dessiner_vue(app: Control, vue: Control, p: Dictionary, hauteur: float) -> void:
	var pre: Dictionary = p.preContract
	var est_signe := _est_signe(p)
	var ouvert := not est_signe and bool(pre.get("available", false))
	var haut := roundf(clampf(hauteur * .30, 330.0, 400.0) if ouvert else clampf(hauteur * .34, 350.0, 440.0))
	_cible_heros(app, vue, Rect2(24, 0, LARGEUR - 48, haut), p, pre, est_signe, ouvert)
	var zone := Rect2(24, haut + 18, LARGEUR - 48, hauteur - haut - 18)
	var carte := D.rect(vue, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	carte.name = "PreContractCalendrier"
	# De bas en haut : actions, informations, crans (fenêtre ouverte) ; la frise prend tout le reste.
	var h_actions := 84.0 if ouvert else 96.0
	var h_infos := 108.0 if ouvert else 128.0
	var y_actions := zone.size.y - 24 - h_actions
	var y_infos := y_actions - 16 - h_infos
	var bas_frise := y_infos - 8
	if ouvert:
		var h_crans := 250.0
		bas_frise = y_infos - 16 - h_crans
		_etat_ouvert(app, vue, Rect2(zone.position.x + 28, zone.position.y + y_infos - 16 - h_crans, zone.size.x - 56, h_crans), p, pre, etat(app))
	_entete_calendrier(app, carte, zone.size.x, pre, est_signe, ouvert)
	_frise_mutations(app, carte, Rect2(0, 68, zone.size.x, bas_frise - 68), pre)
	_infos(app, carte, Rect2(28, y_infos, zone.size.x - 56, h_infos), p, pre, est_signe)
	_cible_actions(app, carte, Rect2(28, y_actions, zone.size.x - 56, h_actions), p, est_signe, ouvert)

## Couleur de fond du bandeau : celle du club vendeur, ramenée à une clarté où le texte ivoire reste lisible (un maillot
## blanc ou gris cède la place à la seconde couleur ; un maillot très sombre est un peu éclairci).
static func teinte_bandeau(teinte: Color, seconde: Color) -> Color:
	var base := seconde if teinte.s < .2 and seconde.s >= .2 else teinte
	var clarte := base.get_luminance()
	if clarte > .24: return base.darkened(1.0 - .24 / clarte)
	if clarte < .08: return base.lerp(Color(.36, .42, .48), .3)
	return base

## Fond du bandeau : un seul dégradé continu (couleur du club puis nuit) et des rayures diagonales, coins arrondis.
static func _fond_bandeau(parent: Control, taille: Vector2, couleur: Color) -> void:
	var fond := ColorRect.new()
	fond.name = "PreContractFond"
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform vec4 bord : source_color;
uniform vec4 club : source_color;
uniform vec4 nuit : source_color;
uniform vec2 taille;
uniform float rayon;
uniform float pas;
void fragment() {
	vec2 p = UV * taille;
	vec3 c = UV.x < 0.3 ? mix(bord.rgb, club.rgb, smoothstep(0.0, 0.3, UV.x)) : mix(club.rgb, nuit.rgb, smoothstep(0.3, 1.0, UV.x));
	float bande = abs(fract((p.x + p.y) / pas) - 0.5) * 2.0;
	c = mix(c, vec3(1.0), smoothstep(0.46, 0.54, bande) * 0.055);
	vec2 q = abs(p - taille * 0.5) - (taille * 0.5 - vec2(rayon));
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - rayon;
	COLOR = vec4(c, 1.0 - smoothstep(-0.8, 0.8, d));
}"""
	var matiere := ShaderMaterial.new()
	matiere.shader = shader
	matiere.set_shader_parameter("bord", couleur.darkened(.4))
	matiere.set_shader_parameter("club", couleur)
	matiere.set_shader_parameter("nuit", Charte.PANNEAU.lerp(couleur, .14))
	matiere.set_shader_parameter("taille", taille * C.density)
	matiere.set_shader_parameter("rayon", float(C.px(Charte.RAYON_PANNEAU)))
	matiere.set_shader_parameter("pas", 76.0 * C.density)
	fond.material = matiere
	parent.add_child(fond)
	D.place(fond, Rect2(Vector2.ZERO, taille))

## Bandeau aux couleurs du club vendeur : portrait, écusson (clic = fiche du club), club, état du pré-contrat, nom (clic =
## fiche complète, (i) = mini-fiche), poste, âge, lettres du staff, puis les chiffres exacts déjà connus du jeu.
static func _cible_heros(app: Control, racine: Control, zone: Rect2, p: Dictionary, pre: Dictionary, est_signe: bool, ouvert: bool) -> void:
	var id := str(p.get("id", ""))
	var club_id: Variant = p.get("clubId")
	var club_nom := str(p.get("club", ""))
	var teintes: Array[Color] = Tenue.couleurs(T.club_vue(app, club_id, club_nom))
	var teinte: Color = teintes[0] if not teintes.is_empty() else Charte.BANDEAU_ENTETE
	var claire: Color = teintes[1] if teintes.size() > 1 else teinte
	var couleur := teinte_bandeau(teinte, claire)
	var fond := D.rect(racine, zone, Color.TRANSPARENT)
	fond.name = "PreContractCible"
	fond.set_meta("teinte", couleur)
	_fond_bandeau(fond, zone.size, couleur)
	var cote := zone.size.y - 72.0
	var cadre := D.rect(fond, Rect2(40, 36, cote, cote), claire.lerp(couleur, .55), Charte.RAYON_PANNEAU)
	cadre.name = "PreContractPortraitCadre"
	cadre.clip_contents = true
	T.visage(app, cadre, Rect2(8, 8, cote - 16, cote - 16), id, {"nom": p.get("name", "")})
	T.ecusson_lien(app, fond, Rect2(40 + cote - 76, 36 + cote - 112, 124, 124), club_id, club_nom, "PreContractEcusson")
	var x0 := 40.0 + cote + 84.0
	var haut := (zone.size.y - 310.0) / 2.0
	var x := x0
	if club_id != null and not club_nom.is_empty():
		# Corps relevé en 1280 : 13 px réels au moins (26 unités à 0,5).
		x += Pieces.pastille(fond, x, haut, club_nom, "shield", "PreContractClub", "", Charte.IVOIRE, Charte.PANNEAU_3, func(): T.ouvrir_club(app, club_id), maxi(18, ceili(13.5 / C.density))) + 12
	if est_signe:
		var detail: Dictionary = pre.get("signed") if pre.get("signed") is Dictionary else {}
		Pieces.pastille(fond, x, haut, "Pré-contrat signé", "check", "PreContractStatus", str(detail.get("label", p.get("reason", ""))), Pieces.VERT, Charte.PANNEAU_3, Callable(), maxi(18, ceili(13.5 / C.density)))
	elif ouvert:
		Pieces.pastille(fond, x, haut, "Pré-contrat ouvert", "calendar", "PreContractOuvert", "", Charte.CONFIANCE, Charte.PANNEAU_3, Callable(), maxi(18, ceili(13.5 / C.density)))
	else:
		Pieces.pastille(fond, x, haut, "Pré-contrat fermé", "lock", "PreContractFerme", str(pre.get("reason", "")), Pieces.ORANGE, Charte.PANNEAU_3, Callable(), maxi(18, ceili(13.5 / C.density)))
	var nom_joueur := str(p.get("name", "—"))
	var largeur_nom := minf(Charte.TITRE_FICHE.get_string_size(nom_joueur, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, C.px(78))).x / C.density + 16.0, zone.size.x - x0 - 80)
	T.nom(app, fond, Rect2(x0, haut + 44, largeur_nom, 96), nom_joueur, id, "PreContractNom", 78, Charte.IVOIRE, Charte.TITRE_FICHE)
	# Poste, âge, Niveau et Potentiel (lettres du staff, jamais un chiffre du moteur).
	var ligne := haut + 182.0
	x = x0
	var poste := str(p.get("pos", "—"))
	T.texte(fond, x, ligne, poste, Charte.IVOIRE, 30, 0, HORIZONTAL_ALIGNMENT_LEFT, 700).name = "PreContractPoste"
	x += Kit.largeur(poste, 30) + 40
	var age := "%s ans" % G.n(p.get("age", "—"))
	T.texte(fond, x, ligne, age, Charte.IVOIRE, 30, 0, HORIZONTAL_ALIGNMENT_LEFT, 700).name = "PreContractAge"
	x += Kit.largeur(age, 30) + 48
	var q := T.personne(app, id)
	if not q.is_empty() and q.get("clubId") != null: load("res://ui/prospect_profile.gd").demander_qualites(app, q)
	var lu := q if not q.is_empty() else _personne_niveau(app, p)
	if _connu(lu) or not q.is_empty():
		T.legende(fond, x, ligne, "Niv.")
		Staff.pastille_note(fond, x + 58, ligne - 9, Staff.lettre_niveau(app.model, lu, false), 44, "PreContractNiveau")
		x += 146
		if not q.is_empty():
			T.legende(fond, x, ligne, "Pot.")
			Staff.pastille(fond, x + 62, ligne - 9, int(Staff.resume(app.model, q, false).potentiel), 44, "PreContractPotentiel")
	# Chiffres exacts du jeu : fin de contrat, salaire, indemnité (ou clause), demande du pré-contrat s'il est ouvert.
	var cases: Array = [["Fin de contrat", str(pre.get("endsLabel", G.contract_year(p.get("contractEnd", 0)))), Pieces.ORANGE, "PreContractFin"],
		["Salaire", G.salary(p.get("salary", 0)), Pieces.BLEU, "PreContractSalaireActuel"],
		["Clause" if p.get("clauseRequise", false) else "Indemnité", G.euros(int(_valeur_tri(p, "fee"))), Pieces.TURQUOISE, "PreContractIndemnite"]]
	if ouvert: cases.append(["Demande", Salaire.exact(pre.get("salary", 0)), Charte.CONFIANCE, "PreContractDemande"])
	var largeur := minf(zone.size.x - x0 - 40, 1500.0)
	var bande := D.rect(fond, Rect2(x0, haut + 214, largeur, 96), Color(0, 0, 0, .34), Charte.RAYON_CARTE)
	bande.name = "PreContractChiffres"
	var lc := largeur / cases.size()
	for i in cases.size():
		var c: Array = cases[i]
		if i > 0: D.rect(bande, Rect2(i * lc, 16, 1, 64), Color(Charte.IVOIRE, .12))
		T.legende(bande, i * lc + 28, 34, str(c[0]), lc - 40)
		T.chiffre(bande, i * lc + 28, 76, str(c[1]), c[2], 38, lc - 40).name = str(c[3])

## En-tête de la carte : titre, ce que vaut l'accord, puis à droite le compte à rebours (une seule fois) et le budget.
static func _entete_calendrier(app: Control, carte: Control, largeur: float, pre: Dictionary, est_signe: bool, ouvert: bool) -> void:
	var icone := C.icon("calendar", 28, Charte.DORE)
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(icone)
	D.place(icone, Rect2(28, 24, 28, 28))
	var titre := T.chiffre(carte, 68, 49, "CALENDRIER DES MUTATIONS", Charte.IVOIRE, 30, 0)
	titre.name = "PreContractCalendrierTitre"
	var x := 68.0 + Charte.TITRE_EXTRA_ITALIQUE.get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, C.px(30))).x / C.density + 36.0
	if ouvert or pre.has("arrivalLabel"):
		x += T.pastille(carte, x, 22, "Sans indemnité", Pieces.VERT, "shield", "PreContractSansIndemnite") + 10
		if not est_signe: x += T.pastille(carte, x, 22, "Prime à la signature", Pieces.ORANGE, "money", "PreContractPrimeMot") + 10
		# Sans frise (dates absentes), l'arrivée reste écrite ici.
		if _unix(pre.get("arrival")) < 0 or _unix(app.model.get("meta", {}).get("calendarToday", "")) < 0:
			T.pastille(carte, x, 22, "Arrivée · " + str(pre.get("arrivalLabel", "—")), Pieces.BLEU, "calendar", "PreContractArrivee")
	var droite: Array = []
	# Compte à rebours : ouverture (fermé), clôture (ouvert) ou arrivée (signé).
	var reste := T.jours_avant(app, pre.get("arrival") if est_signe else pre.get("ends") if ouvert else pre.get("opens"))
	if reste > 0: droite.append([("Arrivée · " if est_signe else "Clôture · " if ouvert else "") + "J-%d" % reste, Pieces.VERT if est_signe else Charte.CONFIANCE if ouvert else Charte.DORE, "calendar", "PreContractCompte"])
	var budget := Budget.data(app.model)
	if budget.is_empty():
		var caisse: Variant = app.model.get("finance", {}).get("cash")
		if caisse is int or caisse is float: droite.append(["Trésorerie " + G.euros(caisse), Pieces.TURQUOISE, "money", "PreContractBudget"])
	else:
		droite.append(["Budget %s / %s" % [G.euros(int(budget.get("disponible", 0))), G.euros(Budget.season_total(budget))], Pieces.TURQUOISE, "money", "PreContractBudget"])
		var ferme := Budget.extension_closed(budget)
		var epuisee := int(budget.get("demandes", 0)) >= int(budget.get("rallongeMax", 2)) and int(budget.get("rallongeMax", 2)) > 0
		var mot := "Rallonge fermée · " + ferme if not ferme.is_empty() else "Rallonge épuisée" if epuisee else "Rallonge possible"
		droite.append([mot, Pieces.ORANGE if not ferme.is_empty() else Charte.IVOIRE_3 if epuisee else Charte.CONFIANCE, "renew" if ferme.is_empty() and not epuisee else "lock", "PreContractRallonge"])
	var fin := largeur - 24.0
	for i in range(droite.size() - 1, -1, -1):
		var d: Array = droite[i]
		fin -= Pieces.largeur_pastille(str(d[0]), str(d[2]))
		T.pastille(carte, fin, 22, str(d[0]), d[1], str(d[2]), str(d[3]))
		fin -= 12

## Frise des mutations (lecture seule du devis : opens, ends, arrival ; aujourd'hui = date du calendrier de la carrière).
static func _frise_mutations(app: Control, carte: Control, zone: Rect2, pre: Dictionary) -> void:
	var t0 := _unix(app.model.get("meta", {}).get("calendarToday", ""))
	var t_ouv := _unix(pre.get("opens"))
	var t_fin := _unix(pre.get("ends"))
	var t_arr := _unix(pre.get("arrival"))
	if t0 < 0 or t_arr < 0: return
	var debut := _debut_mois(mini(t0, t_ouv if t_ouv >= 0 else t0))
	var fin := _mois_suivant(t_arr)
	var ax := 50.0
	var aw := zone.size.x - 100.0
	# La frise grandit avec la place : fenêtre plus haute et repères plus écartés.
	var g := clampf((zone.size.y - 180.0) / 150.0, 0.0, 1.0)
	var demi := lerpf(28.0, 58.0, g)
	var dessus := demi + lerpf(38.0, 58.0, g)
	var mois_y := demi + lerpf(28.0, 38.0, g)
	var date_y := mois_y + lerpf(34.0, 44.0, g)
	var y := roundf(zone.position.y + dessus + maxf(0.0, zone.size.y - dessus - date_y - 8.0) / 2.0)
	var px := func(t: int) -> float: return ax + aw * clampf(float(t - debut) / float(maxi(1, fin - debut)), 0.0, 1.0)
	D.rect(carte, Rect2(ax, y - 5, aw, 10), Charte.PANNEAU_3, Charte.RAYON_PILULE).name = "PreContractAxe"
	# Mois : trait de début et nom au milieu du mois.
	var m := debut
	while m < fin:
		var suivant := _mois_suivant(m)
		var xm: float = px.call(m)
		D.rect(carte, Rect2(xm, y - 14, 1, 28), Color(Charte.IVOIRE, .18))
		var mois := int(Time.get_datetime_dict_from_unix_time(m).month)
		var l := (float(px.call(suivant)) - xm)
		D.text(carte, xm + l / 2.0, y + mois_y, str(T.MOIS[mois - 1]).to_upper(), 22, Charte.IVOIRE_2 if m >= _debut_mois(t0) else Charte.IVOIRE_3, 700, l, HORIZONTAL_ALIGNMENT_CENTER)
		m = suivant
	# Fenêtre du pré-contrat (ouverture → fin de contrat), hachurée en doré.
	if t_ouv >= 0 and t_fin > t_ouv:
		var x1: float = px.call(t_ouv)
		var x2: float = px.call(t_fin)
		var fenetre := D.rect(carte, Rect2(x1, y - demi, maxf(8.0, x2 - x1), demi * 2.0), Color(Charte.DORE, .10), 14, Charte.DORE)
		fenetre.name = "PreContractFenetre"
		_hachures(fenetre, Color(Charte.DORE, .11))
		if x2 - x1 > 300: D.text(fenetre, 20, 28, "FENÊTRE DE PRÉ-CONTRAT", 22, Charte.DORE, 800, x2 - x1 - 28)
		# Ouverture déjà passée : la date reste écrite sous le début de la fenêtre, sans sortir de la carte.
		_date_frise(carte, x1, y + date_y, zone.size.x, "Ouverture " + str(pre.get("opensLabel", "")), Charte.DORE, "PreContractOuverture")
	# Écoulé : d'aujourd'hui au début de la frise, en turquoise ; repère « Aujourd'hui ».
	var xt: float = px.call(t0)
	D.rect(carte, Rect2(ax, y - 5, maxf(0.0, xt - ax), 10), Pieces.TURQUOISE, Charte.RAYON_PILULE)
	D.rect(carte, Rect2(xt - 1.5, y - dessus + 26, 3, dessus - 26 + demi * .8), Charte.IVOIRE).name = "PreContractAujourdhui"
	var lj := Kit.largeur("AUJOURD’HUI", 19) + 36.0
	var pilule := D.rect(carte, Rect2(clampf(xt - lj / 2.0, 16, zone.size.x - lj - 16), y - dessus - 8, lj, 34), Charte.IVOIRE, Charte.RAYON_PILULE)
	D.text(pilule, lj / 2.0, 24, "AUJOURD’HUI", 19, Charte.PANNEAU, 800, lj, HORIZONTAL_ALIGNMENT_CENTER).name = "PreContractAujourdhuiMot"
	# Arrivée au club : fin de contrat, point vert et date.
	var xa: float = px.call(t_arr)
	D.rect(carte, Rect2(xa - 18, y - 18, 36, 36), Pieces.VERT, 18).name = "PreContractPointArrivee"
	var lf := Pieces.largeur_pastille("Fin de contrat", "hourglass")
	T.pastille(carte, minf(xa - lf / 2.0, zone.size.x - lf - 24), y - dessus - 8, "Fin de contrat", Pieces.ORANGE, "hourglass", "PreContractFinFrise")
	_date_frise(carte, xa, y + date_y, zone.size.x, "Arrivée " + str(pre.get("arrivalLabel", "")), Pieces.VERT, "PreContractArriveeTexte")

## Date sous la frise, centrée sur son repère sans sortir de la carte (capitales à l'affichage seulement).
static func _date_frise(carte: Control, x: float, base: float, largeur: float, mot: String, couleur: Color, nom: String) -> void:
	var etiquette := D.text(carte, clampf(x, 232, largeur - 232), base, mot, 26, couleur, 800, 440, HORIZONTAL_ALIGNMENT_CENTER)
	etiquette.uppercase = true
	etiquette.name = nom

## Hachures diagonales d'une zone (rognées par elle).
static func _hachures(parent: Control, couleur: Color) -> void:
	var trame := Control.new()
	trame.name = "PreContractHachures"
	trame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trame.clip_contents = true
	parent.add_child(trame)
	trame.position = Vector2.ONE * 3.0
	trame.size = parent.size - Vector2.ONE * 6.0
	trame.draw.connect(func():
		var pas := maxf(10.0, 34.0 * C.density)
		var x := -trame.size.y
		while x < trame.size.x:
			trame.draw_line(Vector2(x, trame.size.y), Vector2(x + trame.size.y, 0), couleur, pas * .42, true)
			x += pas)
	trame.queue_redraw()

static func _unix(iso: Variant) -> int:
	if iso == null or str(iso).length() < 10: return -1
	return int(Time.get_unix_time_from_datetime_string(str(iso).left(10) + "T00:00:00"))

static func _debut_mois(t: int) -> int:
	var d := Time.get_datetime_dict_from_unix_time(t)
	return int(Time.get_unix_time_from_datetime_string("%04d-%02d-01T00:00:00" % [int(d.year), int(d.month)]))

static func _mois_suivant(t: int) -> int:
	var d := Time.get_datetime_dict_from_unix_time(t)
	var mois := int(d.month) + 1
	var annee := int(d.year) + (1 if mois > 12 else 0)
	return int(Time.get_unix_time_from_datetime_string("%04d-%02d-01T00:00:00" % [annee, 1 if mois > 12 else mois]))

## Rangée d'informations réelles : termes signés, raison du jeu quand le pré-contrat est fermé hors attente de l'ouverture,
## nos joueurs au poste (lettres du staff, du meilleur au moins bon), derniers matchs du joueur, transfert immédiat.
static func _infos(app: Control, carte: Control, zone: Rect2, p: Dictionary, pre: Dictionary, est_signe: bool) -> void:
	var rangee := D.rect(carte, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE, Color(Charte.IVOIRE, .10))
	rangee.name = "PreContractSigne" if est_signe else "PreContractFermeCarte" if not bool(pre.get("available", false)) else "PreContractInfos"
	var base := zone.size.y / 2.0 + 30.0
	var haut := zone.size.y / 2.0 - 22.0
	# [clé, largeur relative]
	var cases: Array = []
	var detail: Dictionary = pre.get("signed") if pre.get("signed") is Dictionary else {}
	if est_signe:
		cases.append(["arrivee", 1.3])
		if detail.has("salary"): cases.append(["salaire", 1.0])
		if detail.has("years") or detail.has("premium"): cases.append(["termes", 1.4])
		if detail.is_empty(): cases.append(["raison", 1.6])
	if not est_signe and not bool(pre.get("available", false)) and T.jours_avant(app, pre.get("opens")) <= 0: cases.append(["raison", 2.0])
	cases.append(["poste", 1.9])
	var forme: Dictionary = load("res://ui/interclub_market_view.gd").forme_recente(p, {})
	if not est_signe and not forme.is_empty(): cases.append(["forme", 1.1])
	if not est_signe: cases.append(["transfert", 1.0])
	var total := 0.0
	for c: Array in cases: total += float(c[1])
	var x := 0.0
	for i in cases.size():
		var l := zone.size.x * float(cases[i][1]) / total
		if i > 0: D.rect(rangee, Rect2(x, 1, 1, zone.size.y - 2), Color(Charte.IVOIRE, .10))
		var xc := x + 28.0
		var lc := l - 44.0
		match str(cases[i][0]):
			"arrivee":
				T.legende(rangee, xc, haut, "Arrivée", lc)
				T.chiffre(rangee, xc, base, str(detail.get("dateLabel", pre.get("arrivalLabel", "—"))), Pieces.VERT, 40, lc).name = "PreContractArriveeSignee"
			"salaire":
				T.legende(rangee, xc, haut, "Salaire", lc)
				T.chiffre(rangee, xc, base, Salaire.exact(detail.salary), Charte.IVOIRE, 40, lc).name = "PreContractSalaireSigne"
			"termes":
				T.legende(rangee, xc, haut, "Contrat", lc)
				var xt := xc
				if detail.has("years"): xt += T.pastille(rangee, xt, base - 28, "%d saison%s" % [int(detail.years), "s" if int(detail.years) > 1 else ""], Charte.IVOIRE_2, "calendar", "PreContractAnneesSigne") + 10
				if detail.has("premium"): T.pastille(rangee, xt, base - 28, "Prime ▼ " + G.euros(detail.premium), Pieces.ROUGE, "money", "PreContractPrimePayee")
			"raison":
				T.legende(rangee, xc, haut, "Pré-contrat", lc)
				var raison := str(p.get("reason", "")) if est_signe else str(pre.get("reason", ""))
				T.texte(rangee, xc, base - 6, raison, Charte.IVOIRE, 24, lc).name = "PreContractRaison"
			"poste":
				var cellule := D.rect(rangee, Rect2(x, 0, l, zone.size.y), Color.TRANSPARENT)
				cellule.name = "PreContractAuPoste"
				T.legende(cellule, 28, haut, str(p.get("pos", "Poste")) + " chez nous", lc)
				var nos := _nos_au_poste(app, p)
				if nos.is_empty(): T.pastille(cellule, 28, base - 28, "Aucun", Charte.IVOIRE_3, "people", "PreContractAuPosteVide")
				var xn := 28.0
				for n in mini(nos.size(), clampi(int((l - 40.0) / 128.0), 1, 5)):
					var j: Dictionary = nos[n].joueur
					var jid := str(j.get("id", ""))
					var porte := D.rect(cellule, Rect2(xn, base - 36, 112, 52), Color.TRANSPARENT)
					porte.name = "PreContractNotre_%d" % n
					T.visage(app, porte, Rect2(0, 2, 48, 48), jid, j)
					Staff.pastille_note(porte, 56, 26, nos[n].lettre, 40)
					Pieces.rendre_cliquable(porte, Vector2(112, 52), func(): T.ouvrir_fiche(app, jid), "PreContractNotre_%dLien" % n, str(j.get("name", "")), str(j.get("name", "")), Charte.RAYON_CARTE)
					xn += 128
			"forme":
				T.legende(rangee, xc, haut, "Derniers matchs", lc)
				var matchs: Array = forme.matchs
				var xf := xc
				for n in mini(matchs.size(), clampi(int(lc / 74.0), 1, 5)):
					var note := float(matchs[matchs.size() - 1 - n].note)
					var pion := D.rect(rangee, Rect2(xf, base - 30, 64, 40), Charte.couleur_note(note), Charte.RAYON_PILULE)
					pion.name = "PreContractForme_%d" % n
					D.text(pion, 32, 29, ("%.1f" % note).replace(".", ","), 22, Charte.encre_note(note), 800, 60, HORIZONTAL_ALIGNMENT_CENTER)
					xf += 74
			"transfert":
				T.legende(rangee, xc, haut, "Transfert immédiat", lc)
				if p.get("available", false): T.pastille(rangee, xc, base - 28, "Possible", Pieces.VERT, "check", "PreContractTransfert")
				elif p.get("clauseRequise", false): T.pastille(rangee, xc, base - 28, "Clause", Pieces.ORANGE, "lock", "PreContractTransfert", Callable(), str(p.get("garde", "")))
				else: T.pastille(rangee, xc, base - 28, "Indisponible", Charte.IVOIRE_3, "lock", "PreContractTransfert", Callable(), str(p.get("reason", "")))
		x += l

## Nos joueurs au poste du joueur visé. Le catalogue entre clubs donne parfois la seule famille (« Troisième ligne ») :
## sans ce détour la case disait « Aucun » à tort, et un demi d'ouverture était comparé à nos demis de mêlée.
static func _nos_au_poste(app: Control, p: Dictionary) -> Array:
	var poste := str(p.get("pos", "")).replace("'", "’")
	var numeros: Array = []
	var principaux: Variant = p.get("primaryPositions")
	if principaux is Array and not principaux.is_empty(): numeros = [int(Rapport._poste(p))]
	elif poste in Rapport.POSTES: numeros = [Rapport.POSTES.find(poste) + 1]
	elif poste.begins_with("Deuxième"): numeros = [4]
	elif poste.begins_with("Troisième"): numeros = [6, 8]
	else: numeros = [int(Rapport._poste(p))]
	var liste: Array = []
	var vus := {}
	for numero: int in numeros:
		if numero < 1: continue
		for ligne: Dictionary in Rapport.comparaison(app, numero):
			var id := str(ligne.joueur.get("id", ""))
			if vus.has(id): continue
			vus[id] = true
			liste.append(ligne)
	liste.sort_custom(func(a: Dictionary, b: Dictionary):
		if float(a.note) != float(b.note): return float(a.note) > float(b.note)
		return str(a.joueur.get("name", "")) < str(b.joueur.get("name", "")))
	return liste

## Les actions réelles, en grands boutons sur toute la largeur : l'offre de transfert (dorée quand le pré-contrat n'est pas
## la voie ouverte), le dossier, la fiche du club.
static func _cible_actions(app: Control, carte: Control, zone: Rect2, p: Dictionary, est_signe: bool, ouvert: bool) -> void:
	var id := str(p.get("id", ""))
	var actions: Array = []
	var dispo := bool(p.get("available", false)) and not est_signe
	if dispo: actions.append(["Faire une offre", "PreContractOffre", func(): T.approcher(app, id, {"kind": "interclub"}), not ouvert, "money"])
	actions.append(["Dossier complet", "PreContractDossier", func(): T.ouvrir_fiche(app, id), not dispo and not ouvert and not est_signe, "people"])
	if p.get("clubId") != null: actions.append(["Fiche du club", "PreContractFicheClub", func(): T.ouvrir_club(app, p.get("clubId")), false, "shield"])
	var lb := (zone.size.x - 18.0 * (actions.size() - 1)) / actions.size()
	for i in actions.size():
		var a: Array = actions[i]
		var cadre := Rect2(zone.position.x + i * (lb + 18), zone.position.y, lb, zone.size.y)
		var b := T.action(carte, cadre, str(a[0]), str(a[1]), a[2])
		b.disabled = app.waiting
		if bool(a[3]): C.style_bouton_ivoire_plein(b, 30)
		else: b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(30)))
		D.place(b, cadre)
		var mot := b.get_theme_font("font").get_string_size(b.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x / C.density
		var icone := C.icon(str(a[4]), 30, Charte.PANNEAU if bool(a[3]) else Charte.IVOIRE_2)
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(icone)
		D.place(icone, Rect2(maxf(20.0, (lb - mot) / 2.0 - 48.0), (zone.size.y - 30.0) / 2.0, 30, 30))

## Ouvert : durée en pastilles (1 à maxYears saisons, un clic choisit, rien n'est envoyé) ; salaire en crans : chaque carte
## montre le salaire et la prime (budget du manager, chiffres exacts) ; un clic envoie `precontract_offer`.
static func _etat_ouvert(app: Control, racine: Control, zone: Rect2, p: Dictionary, pre: Dictionary, e: Dictionary) -> void:
	e.annees = clampi(int(e.annees), int(pre.get("minYears", 1)), int(pre.get("maxYears", 1)))
	# La barre montre « avant › après » pour la demande et la durée choisie (arrivée à la saison suivante).
	Jauges.apres_signature(app, float(salaire_cran(pre, 1.0)), int(e.annees), Jauges.local_de(app, str(p.id)), true)
	T.legende(racine, zone.position.x, zone.position.y + 28, "Durée")
	var xa := zone.position.x + 126.0
	for n in range(int(pre.get("minYears", 1)), int(pre.get("maxYears", 1)) + 1):
		var annees := n
		var mot := "%d saison%s" % [n, "s" if n > 1 else ""]
		xa += _pastille_filtre(app, racine, xa, zone.position.y, mot, int(e.annees) == n, "PreContractAnnees_%d" % n, func(): e.annees = annees) + 10
	var budget := Budget.data(app.model)
	var lc := (zone.size.x - 2 * 20.0) / CRANS.size()
	for i in CRANS.size():
		var salaire := salaire_cran(pre, float(CRANS[i][0]), i)
		var cout := prime(pre, salaire)
		var hors := not budget.is_empty() and cout > int(budget.get("disponible", 0))
		var cadre := Rect2(zone.position.x + i * (lc + 20), zone.position.y + 66, lc, zone.size.y - 66)
		# Montant exact : celui que le clic envoie (jamais « 1 300 € » pour 1 250 €).
		var carte := T.carte_palier(racine, cadre, Salaire.exact(salaire), "PreContractCran_%d" % i, "", "", func():
			if app.waiting: return
			proposer(app, p, salaire, int(e.annees)), hors, str(CRANS[i][1]) if i == 0 else "+%d %%" % roundi((salaire - salaire_cran(pre, 1.0)) * 100.0 / salaire_cran(pre, 1.0)))
		carte.set_meta("salaire", salaire)
		carte.set_meta("prime", cout)
		if not hors: T.pastille(carte, 18, cadre.size.y - 52, "Prime " + G.euros(cout), Pieces.ORANGE, "money", "PreContractCran_%d_prime" % i)
