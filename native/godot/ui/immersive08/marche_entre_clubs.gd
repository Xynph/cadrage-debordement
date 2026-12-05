extends RefCounted
## « Marché entre clubs » : catalogue des joueurs sous contrat ailleurs, en liste à lignes façon Effectif (visage, nom cliquable
## et (i), club, poste, âge, niveau en lettre, indemnité et salaire en chiffres colorés, pastilles d'état), tri par en-têtes,
## filtres en pastilles (poste, âge, fins de contrat, club) et par nom. Un clic direct partout : ligne ou nom = dossier complet,
## club = sa fiche, « Faire une offre » = écran A1 (transfert_kit.approcher), pastille « Pré-contrat » = vue du pré-contrat.
## Pré-contrat (décision du directeur D6 = A, 30/11/2026) : durée en pastilles, salaire en crans (prime affichée sur la carte),
## un clic sur un cran envoie `precontract_offer` (mêmes paramètres que l'ancienne fenêtre) ; l'état revient en pastille.
## L'affaire dédiée « précontrat » (sens prévu dans le moteur) viendra plus tard.
## Exemple : `Pages.ouvrir(app, "interclub", {"club_id": 7})` ou `{"nom": "Dupont"}` filtre la liste à l'entrée.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const G = preload("res://ui/carnet_skin.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const Staff = preload("res://ui/notation_staff.gd")

const LARGEUR := 2248.0
const LIGNE := 64.0
const HAUT_LISTE := 256.0
const PAR_LOT := 40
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
	T.bandeau_budget(app, cadre, Rect2(24, 18, LARGEUR - 48, 62))
	var racine := Control.new()
	racine.name = "InterclubMarket"
	racine.mouse_filter = Control.MOUSE_FILTER_PASS
	cadre.add_child(racine)
	D.place(racine, Rect2(0, 0, LARGEUR, 1000))
	# Vue du pré-contrat : posée sur la page courante (`precontrat` = id du joueur) ; revenir au Recrutement la referme.
	var pre := candidat(app, str(courant.get("precontrat", "")))
	if not pre.is_empty() and pre.get("preContract") is Dictionary:
		_vue_precontrat(app, racine, pre)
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
	elif p.get("clauseRequise", false):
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

## Salaire d'un cran (rang 0 : la demande exacte ; sinon au moins la demande, arrondi à la centaine supérieure, plafond du
## moteur 100 000 €/sem.). `rang` : place
## du cran (0 = demande) ; chaque cran passe au moins une centaine au-dessus du précédent, sans quoi une petite demande
## (1 000 € : +5 % et +10 % arrondis tous deux à 1 100 €) donnerait deux cartes au même salaire.
static func salaire_cran(pre: Dictionary, facteur: float, rang: int = 0) -> int:
	var demande := int(pre.get("salary", 1000))
	# Carte « Demande » : le chiffre exact du moteur (celui de la liste « Entre clubs »), sans arrondi à la centaine.
	if rang == 0: return mini(100000, demande)
	# Calcul entier (1 000 × 1,05 en flottant dépasse 1 050 d'un cheveu et l'arrondi supérieur sauterait une centaine).
	var arrondi := ceili(float(demande * roundi(facteur * 100.0)) / 10000.0) * 100
	var plancher := (demande if rang == 0 else ceili(demande / 100.0) * 100 + rang * 100)
	return mini(100000, maxi(maxi(demande, plancher), arrondi))

## Prime à la signature (même calcul que le moteur : arrondi supérieur(salaire × premiumWeeks, premiumStep)).
static func prime(pre: Dictionary, salaire: int) -> int:
	var pas := maxi(1, int(pre.get("premiumStep", 1000)))
	return int(ceil(float(salaire) * float(pre.get("premiumWeeks", 2)) / pas)) * pas

## Commande du pré-contrat, inchangée depuis l'ancienne fenêtre : {playerId, sellerId, salary, years, confirmed}.
static func proposer(app: Control, p: Dictionary, salaire: int, annees: int) -> bool:
	return T.envoyer(app, "precontract_offer", {"playerId": str(p.id), "sellerId": int(float(str(p.clubId))), "salary": salaire, "years": annees, "confirmed": true})

static func _vue_precontrat(app: Control, racine: Control, p: Dictionary) -> void:
	var e := etat(app)
	var pre: Dictionary = p.preContract
	var id := str(p.get("id", ""))
	var signe: Variant = pre.get("signed")
	var est_signe := signe is Dictionary or str(p.get("reason", "")).begins_with("Pré-contrat signé")
	racine.set_meta("page", {"vue": "precontrat", "player_id": id, "signe": est_signe})
	Kit.lien(racine, Rect2(24, 100, 0, 36), "← Joueurs", func():
		ouvrir_precontrat(app, "")
		app._render(false), "PreContractRetour", 20)
	T.bandeau_joueur(app, racine, Rect2(24, 146, LARGEUR - 48, 124), id, {"nom": p.get("name", ""), "poste": p.get("pos", ""), "age": p.get("age", ""), "contratFin": p.get("contractEnd")}, p.get("clubId"), str(p.get("club", "")))
	# Enjeu visible avant le clic : arrivée, sans indemnité pour le club, prime payée maintenant.
	if pre.get("available", false) or pre.has("arrivalLabel"):
		var x := 24.0
		x += T.pastille(racine, x, 290, "Arrivée · " + str(pre.get("arrivalLabel", "—")), Pieces.BLEU, "calendar", "PreContractArrivee") + 10
		x += T.pastille(racine, x, 290, "Sans indemnité", Pieces.VERT, "shield", "PreContractSansIndemnite") + 10
		T.pastille(racine, x, 290, "Prime à la signature", Pieces.ORANGE, "money", "PreContractPrimeMot")
	if est_signe:
		var detail: Dictionary = signe if signe is Dictionary else {}
		var y := 360.0
		T.pastille(racine, 24, y, "Pré-contrat signé", Pieces.VERT, "check", "PreContractStatus", Callable(), str(detail.get("label", p.get("reason", ""))))
		if detail.has("premium"): T.pastille(racine, 300, y, "▼ " + G.euros(detail.premium), Pieces.ROUGE, "money", "PreContractPrimePayee")
		if detail.has("salary"): T.chiffre(racine, 24, y + 110, G.salary(detail.salary), Charte.IVOIRE, 40, 600).name = "PreContractSalaireSigne"
		if detail.has("years"): T.pastille(racine, 24, y + 140, "%d saison%s" % [int(detail.years), "s" if int(detail.years) > 1 else ""], Charte.IVOIRE_2, "calendar", "PreContractAnneesSigne")
		return
	if not pre.get("available", false):
		T.pastille(racine, 24, 360, "Pré-contrat fermé", Pieces.ORANGE, "lock", "PreContractFerme", Callable(), str(pre.get("reason", "")))
		return
	# Durée en pastilles (1 à maxYears saisons) : un clic choisit, rien n'est envoyé.
	e.annees = clampi(int(e.annees), int(pre.get("minYears", 1)), int(pre.get("maxYears", 1)))
	T.legende(racine, 24, 386, "Durée")
	var xa := 150.0
	for n in range(int(pre.get("minYears", 1)), int(pre.get("maxYears", 1)) + 1):
		var annees := n
		var mot := "%d saison%s" % [n, "s" if n > 1 else ""]
		xa += _pastille_filtre(app, racine, xa, 360, mot, int(e.annees) == n, "PreContractAnnees_%d" % n, func(): e.annees = annees) + 10
	e.annees = clampi(int(e.annees), int(pre.get("minYears", 1)), int(pre.get("maxYears", 1)))
	# Salaire en crans : chaque carte montre le salaire et la prime (budget du manager, chiffres exacts) ; un clic envoie.
	T.legende(racine, 24, 452, "Salaire")
	var budget := Budget.data(app.model)
	for i in CRANS.size():
		var salaire := salaire_cran(pre, float(CRANS[i][0]), i)
		var cout := prime(pre, salaire)
		var hors := not budget.is_empty() and cout > int(budget.get("disponible", 0))
		var zone := Rect2(24 + i * 420, 470, 400, 210)
		var carte := T.carte_palier(racine, zone, G.salary(salaire), "PreContractCran_%d" % i, "", "", func():
			if app.waiting: return
			proposer(app, p, salaire, int(e.annees)), hors, str(CRANS[i][1]))
		carte.set_meta("salaire", salaire)
		carte.set_meta("prime", cout)
		if not hors: T.pastille(carte, 18, 160, "Prime " + G.euros(cout), Pieces.ORANGE, "money", "PreContractCran_%d_prime" % i)
