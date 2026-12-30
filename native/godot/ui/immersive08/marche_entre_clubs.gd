extends RefCounted
## « Marché entre clubs » : variante C « Par besoin de poste » (choix de Léo du 08/12/2026). À gauche « Nos postes » (huit
## postes : nombre et lettres du staff de nos joueurs, besoin ▲▲ / ▲ / = calculé sur l'effectif, le Numéro 8 en 3e ligne) et
## le filtre d'âge ; à droite le poste choisi en sections : « Dans le budget », « Libres l'été prochain · pré-contrat »,
## « Hors budget » et « Indisponibles » repliés ; pied « Indemnité maximale » et rallonge du conseil. Chaque ligne : visage,
## nom cliquable et (i), club, âge, Niveau et Potentiel estimés (lettres du staff), indemnité, salaire, fin, état, « Faire une
## offre », ☆ suivre (commande `interclub_follow`), comparer. Un clic direct partout : ligne ou nom = dossier complet,
## club = sa fiche, « Faire une offre » = écran A1 (transfert_kit.approcher), « Pré-contrat » = vue du pré-contrat.
## Pré-contrat (décision du directeur D6 = A, 30/11/2026) : durée en pastilles, salaire en crans (prime affichée sur la carte),
## un clic sur un cran envoie `precontract_offer` (mêmes paramètres que l'ancienne fenêtre) ; l'état revient en pastille.
## L'affaire dédiée « précontrat » (sens prévu dans le moteur) viendra plus tard.
## Exemple : `Pages.ouvrir(app, "interclub", {"club_id": 7})` ou `{"nom": "Dupont"}` filtre la liste à l'entrée.
const LF = preload("res://ui/libelles_finance.gd")
const Ferme = preload("res://ui/ferme.gd")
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
const LIGNE := 62.0
const PAR_LOT := 40
## Vue du pré-contrat : haut de la vue dans la page (sous le retour) et hauteur minimale ; elle s'étire jusqu'au bas visible.
const HAUT_VUE := 56.0
const HAUTEUR_VUE := 1150.0
const CRANS := [[1.0, "Demande"], [1.05, "+5 %"], [1.10, "+10 %"]]
const AGES := [["tous", "Tous âges"], ["jeunes", "≤ 23"], ["coeur", "24-29"], ["anciens", "30 +"]]
## Mise en page « Par besoin de poste » (variante C choisie par Léo le 08/12/2026), unités de la page 2248 : bandeau du
## budget en haut, « Nos postes » à gauche, le poste choisi à droite (sections, liste défilante, pied de l'indemnité).
const BAS := 1000.0
const HAUT_PANNEAUX := 80.0
const GAUCHE_L := 410.0
const DROITE_X := 430.0
const DROITE_L := LARGEUR - DROITE_X
const LIGNE_L := DROITE_L - 48.0
const Y_ENTETE := 70.0
const Y_LISTE := 120.0
const H_PIED := 78.0
## Colonnes [clé de tri, en-tête, x] (x dans la ligne ; « Indemnité » : x = bord droit, comme les montants).
const COLONNES := [["nom", "Joueur", 66], ["club", "Club", 372], ["age", "Âge", 640], ["niveau", "Niv.", 699], ["potentiel", "Pot.", 750], ["fee", "Indemnité", 962], ["salary", "Salaire", 986], ["fin", "Fin", 1156]]
## Nos postes : [mot, clé, débuts du poste chez les autres clubs (le moteur donne parfois la seule famille), nos numéros].
## Le Numéro 8 compte en 3e ligne ; minimum : deux joueurs aptes par maillot (seuil de « Équilibre par poste »).
const GROUPES := [["Piliers", "Pilier", ["Pilier"], [1, 3]], ["Talonneurs", "Talonneur", ["Talonneur"], [2]],
	["2e ligne", "Deuxième", ["Deuxième"], [4, 5]], ["3e ligne", "Troisième", ["Troisième", "Numéro 8", "3e ligne"], [6, 7, 8]],
	["Demis", "Demi", ["Demi", "Ouvreur"], [9, 10]], ["Centres", "Centre", ["Centre"], [12, 13]],
	["Ailes", "Ailier", ["Ailier"], [11, 14]], ["Arrières", "Arrière", ["Arrière"], [15]]]
const BESOINS := ["=", "▲", "▲▲"]

## État de la page (poste choisi, filtres, tri, sections dépliées, vue du pré-contrat), gardé entre les rendus.
## `famille` : clé du poste choisi (« tous » : le poste au plus fort besoin) ; `vue` : « poste » ou « suivis ».
static func etat(app: Control) -> Dictionary:
	var e: Variant = app.management_ui.get("marche_entre_clubs")
	if not e is Dictionary:
		e = {"nom": "", "famille": "tous", "age": "tous", "fins": false, "club": -1, "tri": "fee", "desc": true, "limite": PAR_LOT, "annees": 1}
		app.management_ui["marche_entre_clubs"] = e
	for cle: String in ["vue", "hors", "indispos"]:
		if not e.has(cle): e[cle] = "poste" if cle == "vue" else false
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

## Joueurs d'autres clubs suivis (commande `interclub_follow`), dans l'ordre du suivi.
static func suivis(app: Control) -> Array:
	var l: Variant = donnees(app).get("followed", [])
	return (l as Array).map(func(v: Variant) -> String: return str(v)) if l is Array else []

## La page demandée est-elle la vue du pré-contrat d'un joueur (retour et en-tête différents de la liste) ?
static func vue_ouverte(app: Control, courant: Dictionary) -> bool:
	return candidat(app, str(courant.get("precontrat", ""))).get("preContract") is Dictionary

static func construire(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	D.place(cadre, Rect2(0, 146, LARGEUR, BAS))
	titre.text = "MARCHÉ ENTRE CLUBS"
	var e := etat(app)
	# Filtre passé par l'entrée (fiche d'un club, nom d'un joueur) : appliqué une fois, puis la page garde la main.
	if courant.has("club_id") or courant.has("nom"):
		e.club = int(float(str(courant.get("club_id", -1))))
		e.nom = str(courant.get("nom", ""))
		e.age = "tous"; e.fins = false; e.limite = PAR_LOT; e.vue = "poste"
		courant.erase("club_id"); courant.erase("nom")
		if int(e.club) >= 0: load("res://ui/immersive08/club_sheet_canvas.gd").request(app, int(e.club))
	var fiche := vue_ouverte(app, courant)
	var racine := Control.new()
	racine.name = "InterclubMarket"
	racine.mouse_filter = Control.MOUSE_FILTER_PASS
	cadre.add_child(racine)
	D.place(racine, Rect2(0, 0, LARGEUR, BAS))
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
	cadre.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var groupes := postes(app)
	if groupe(str(e.famille)).is_empty(): e.famille = plus_urgent(groupes)
	var rangees := sections(app)
	# Bandeau dans la page (InterclubMarket) : la période des transferts s'y trouve avec le reste.
	T.bandeau_budget(app, racine, Rect2(0, 0, LARGEUR, 62), rallonge(app, rangees))
	_periode(app, racine.get_child(racine.get_child_count() - 1) as Control)
	_entete_page(app, titre, e)
	_nos_postes(app, racine, groupes, e)
	_panneau(app, racine, e)
	_lignes(app, racine)

# --- Nos postes -----------------------------------------------------------------------------------------------------------

static func groupe(cle: String) -> Array:
	for g: Array in GROUPES:
		if str(g[1]) == cle: return g
	return []

static func dans_groupe(p: Dictionary, cle: String) -> bool:
	var poste := str(p.get("pos", ""))
	var g := groupe(cle)
	if g.is_empty(): return false
	for debut: Variant in g[2]:
		if poste.begins_with(str(debut)): return true
	return false

## Nos joueurs par poste, calculé sur l'effectif : nombre, lettres du staff (de la meilleure à la moins bonne) et besoin
## (2 = ▲▲ : moins d'aptes que deux par maillot ; 1 = ▲ : il en manquerait sans les fins de contrat ; 0 = « = »).
static func postes(app: Control) -> Array:
	var Socle: Script = load("res://ui/immersive08/squad_socle.gd")
	var U: Script = load("res://ui/management_state.gd")
	var saison := int(app.model.get("meta", {}).get("season", 1))
	var sortie: Array = []
	for g: Array in GROUPES:
		var numeros: Array = g[3]
		var notes: Array = []
		var aptes := 0
		var restants := 0
		for p: Variant in app.model.get("squad", []):
			if not p is Dictionary: continue
			var siens: Array = Socle.primary_numbers(p)
			if not numeros.any(func(n: Variant) -> bool: return int(n) in siens): continue
			notes.append(Staff.lettre_niveau(app.model, p, true))
			if str(U.indisponibilite(p)).is_empty():
				aptes += 1
				if not (p.get("contractEnd") != null and int(p.contractEnd) <= saison): restants += 1
		notes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Staff.rang_lettre(a) > Staff.rang_lettre(b))
		var minimum := numeros.size() * 2
		var besoin := 2 if aptes < minimum else 1 if restants < minimum else 0
		var lettres: Array = notes.slice(0, 6).map(func(l: Dictionary) -> String: return Staff.texte_note(l))
		sortie.append({"mot": str(g[0]), "cle": str(g[1]), "n": notes.size(), "lettres": " ".join(PackedStringArray(lettres)) + (" …" if notes.size() > 6 else ""), "besoin": besoin})
	return sortie

## Poste au plus fort besoin (le premier dans l'ordre du terrain à égalité).
static func plus_urgent(groupes: Array) -> String:
	var choix: Dictionary = groupes[0]
	for g: Dictionary in groupes:
		if int(g.besoin) > int(choix.besoin): choix = g
	return str(choix.cle)

static func _couleur_poste(i: int) -> Color:
	return [Pieces.ORANGE, Pieces.ORANGE, Charte.DORE, Pieces.VERT, Charte.CONFIANCE, Pieces.TURQUOISE, Pieces.BLEU, Pieces.BLEU][clampi(i, 0, 7)]

static func _couleur_besoin(besoin: int) -> Color:
	return Pieces.ROUGE if besoin == 2 else Pieces.ORANGE if besoin == 1 else Charte.IVOIRE_3

## Recherche, club choisi ou joueurs suivis : la liste couvre tous les postes.
static func large(e: Dictionary) -> bool:
	return not str(e.nom).strip_edges().is_empty() or int(e.club) >= 0 or str(e.vue) == "suivis"

static func _nos_postes(app: Control, racine: Control, groupes: Array, e: Dictionary) -> void:
	var panneau := D.rect(racine, Rect2(0, HAUT_PANNEAUX, GAUCHE_L, BAS - HAUT_PANNEAUX), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "InterclubNosPostes"
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	var icone := C.icon("people", 26, Charte.IVOIRE_2)
	panneau.add_child(icone)
	D.place(icone, Rect2(24, 24, 26, 26))
	Kit.titre(panneau, 58, 46, "Nos postes", 28, 240).name = "InterclubNosPostesTitre"
	T.legende(panneau, GAUCHE_L - 24, 44, "Besoin", 108, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := 70.0
	for i in groupes.size():
		var g: Dictionary = groupes[i]
		var choisi := not large(e) and str(e.famille) == str(g.cle)
		var zone := Rect2(14, y, GAUCHE_L - 28, 80)
		var fond := D.rect(panneau, zone, Charte.PANNEAU_3 if choisi else Color.TRANSPARENT, Charte.RAYON_CARTE)
		fond.name = "InterclubPoste_" + str(g.cle).validate_node_name()
		fond.set_meta("besoin", int(g.besoin))
		fond.set_meta("joueurs", int(g.n))
		fond.set_meta("choisi", choisi)
		D.rect(fond, Rect2(10, 12, 6, 56), _couleur_poste(i), 3).mouse_filter = Control.MOUSE_FILTER_IGNORE
		Kit.titre(fond, 24, 36, str(g.mot), 26, zone.size.x - 120).name = "InterclubPosteNom"
		T.texte(fond, 24, 66, "%d · %s" % [int(g.n), str(g.lettres)] if int(g.n) > 0 else "0", Charte.IVOIRE_2, 18, zone.size.x - 120).name = "InterclubPosteLettres"
		var signe := D.text(fond, zone.size.x - 16, 52,BESOINS[int(g.besoin)], 26, _couleur_besoin(int(g.besoin)), 800, 80, HORIZONTAL_ALIGNMENT_RIGHT)
		signe.name = "InterclubPosteBesoin"
		var cle := str(g.cle)
		var choisir := func():
			e.famille = cle
			e.vue = "poste"
			e.nom = ""
			e.club = -1
			e.hors = false
			e.indispos = false
			e.limite = PAR_LOT
			app._render(false)
		Pieces.rendre_cliquable(fond, zone.size, choisir, fond.name + "Lien", "%s · %d" % [str(g.mot), int(g.n)], "", Charte.RAYON_CARTE)
		y += 84.0
	# Âge : sous les postes (à la ligne si la place manque).
	var x := 16.0
	y += 14.0
	for age: Array in AGES:
		var largeur := Pieces.largeur_pastille(str(age[1]), "check" if str(e.age) == str(age[0]) else "")
		if x + largeur > GAUCHE_L - 14:
			x = 16.0
			y += 44.0
		x += _pastille_filtre(app, panneau, x, y, str(age[1]), str(e.age) == str(age[0]), "InterclubFiltreAge_" + str(age[0]), func(): e.age = str(age[0])) + 8

# --- En-tête de la page, bandeau ------------------------------------------------------------------------------------------

## Sous-titre (poste et nombre de joueurs) à droite du titre, liens d'en-tête à droite : affaires, suivis, Effectif,
## Recherche ciblée.
static func _entete_page(app: Control, titre: Label, e: Dictionary) -> void:
	var page := titre.get_parent() as Control
	if page == null: return
	var g := groupe(str(e.famille))
	var x := Charte.TITRE_FICHE.get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(38))).x / C.density + 26.0
	T.texte(page, x, 96, sous_titre(app), Charte.IVOIRE_2, 22, 420).name = "InterclubSousTitre"
	var droite := LARGEUR
	var ouvertes := T.affaires(app).filter(func(a: Variant) -> bool: return a is Dictionary and str(a.get("statut", "")) in ["a_traiter", "en_attente", "reserve"]).size()
	var n_suivis := suivis(app).filter(func(id: String) -> bool: return not candidat(app, id).is_empty()).size()
	var recherche := func(): load("res://ui/immersive08/recherche_ciblee.gd").demander(app, str(g[0]) if not g.is_empty() else "")
	var effectif := func(): app._navigate("Effectif")
	var bascule_suivis := func():
		e.vue = "poste" if str(e.vue) == "suivis" else "suivis"
		e.nom = ""
		e.club = -1
		e.limite = PAR_LOT
		app._render(false)
	var affaires := func(): T.ouvrir_liste(app, "tous")
	var liens: Array = [["Recherche ciblée →", "InterclubLienRecherche", recherche], ["Effectif →", "InterclubLienEffectif", effectif],
		["Joueurs suivis %d →" % n_suivis, "InterclubLienSuivis", bascule_suivis], ["Affaires en cours %d →" % ouvertes, "InterclubLienAffaires", affaires]]
	for lien: Array in liens:
		var b := Kit.lien(page, Rect2(droite, 70, 0, 38), str(lien[0]), lien[2], str(lien[1]), 20, true)
		C.style_bouton_lien(b, 20)
		droite = b.position.x / C.density - 28.0

## « Centres · 738 joueurs » ; « 12 joueurs » quand une recherche ou un club filtre tous les postes ; « Joueurs suivis ».
static func sous_titre(app: Control) -> String:
	var e := etat(app)
	if str(e.vue) == "suivis": return "Joueurs suivis"
	suivis_cache = suivis(app)
	var n := candidats(app).filter(func(p: Variant) -> bool: return p is Dictionary and _garde(p, e)).size()
	var compte := "%s joueur%s" % [_milliers(n), "s" if n > 1 else ""]
	var g := groupe(str(e.famille))
	return compte if large(e) or g.is_empty() else "%s · %s" % [str(g[0]), compte]

## Frappe dans la recherche : sous-titre, titre du panneau et poste marqué à gauche suivent sans refaire la page.
static func _suivre_la_recherche(app: Control, racine: Control) -> void:
	var e := etat(app)
	var sous := app.root_content.find_child("InterclubSousTitre", true, false) as Label
	if sous != null: sous.text = sous_titre(app)
	var poste := racine.find_child("InterclubPosteChoisi", true, false) as Control
	if poste != null: poste.visible = not large(e)
	for g: Array in GROUPES:
		var fond := racine.find_child("InterclubPoste_" + str(g[1]).validate_node_name(), true, false) as Panel
		if fond == null: continue
		var choisi := not large(e) and str(e.famille) == str(g[1])
		fond.set_meta("choisi", choisi)
		var style := (fond.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
		style.bg_color = Charte.PANNEAU_3 if choisi else Color.TRANSPARENT
		fond.add_theme_stylebox_override("panel", style)

## Période des transferts dans le bandeau du budget : ouverte (vert) ou fermée (orange), la date en infobulle. Pas de
## compte des jours : le moteur ne le donne pas.
static func _periode(app: Control, bandeau: Control) -> void:
	var periode: Dictionary = donnees(app).get("window", {}) if donnees(app).get("window") is Dictionary else {}
	if bandeau == null or periode.is_empty(): return
	var ouverte := bool(periode.get("open", false))
	var promu: Dictionary = periode.get("promoted", {}) if periode.get("promoted") is Dictionary else {}
	var mot := "Achats ouverts jusqu’au " + str(promu.get("shortLabel", "")) if not promu.is_empty() else "Transferts ouverts" if ouverte else "Transferts fermés"
	var forme := "calendar" if ouverte else "lock"
	# Jamais contre la pastille de la rallonge (à droite) : la période recule, et la barre du budget avec elle au besoin.
	var x := 1530.0
	var voisine := bandeau.get_node_or_null("Transfert_commun_rallonge") as Control
	if voisine != null: x = minf(x, voisine.position.x / C.density - 12.0 - Pieces.largeur_pastille(mot, forme))
	var barre := bandeau.get_node_or_null("Transfert_commun_budget_barre") as Control
	if barre != null and x < 1512.0:
		var avant := barre.size.x
		barre.size.x = maxf(C.px(120), C.px(x - 12.0 - 1200.0))
		for plein in barre.get_children():
			if plein is Control: (plein as Control).size.x *= barre.size.x / avant
	T.pastille(bandeau, x, 13, mot, Pieces.VERT if ouverte else Pieces.ORANGE, forme, "InterclubWindow", Callable(), T.sans_mutations(str(periode.get("note", ""))))

# --- Filtres --------------------------------------------------------------------------------------------------------------

static func _age_ok(p: Dictionary, e: Dictionary) -> bool:
	var age := int(p.get("age", 0))
	match str(e.age):
		"jeunes": return age <= 23
		"coeur": return age >= 24 and age <= 29
		"anciens": return age >= 30
	return true

static func _garde(p: Dictionary, e: Dictionary, sauf: String = "") -> bool:
	if sauf != "club" and int(e.club) >= 0 and int(float(str(p.get("clubId", -2)))) != int(e.club): return false
	if str(e.vue) == "suivis":
		if not str(p.get("id", "")) in suivis_cache: return false
	# Poste inconnu (« tous », liste lue avant le premier rendu) : aucun filtre de poste.
	elif sauf != "famille" and not large(e) and not groupe(str(e.famille)).is_empty() and not dans_groupe(p, str(e.famille)): return false
	if sauf != "age" and not _age_ok(p, e): return false
	var terme := str(e.nom).strip_edges().to_lower()
	if sauf != "nom" and not terme.is_empty() and not (str(p.get("name", "")) + " " + str(p.get("club", "")) + " " + str(p.get("pos", ""))).to_lower().contains(terme): return false
	return true

## Suivis lus une fois par liste (des milliers de candidats passent par _garde).
static var suivis_cache: Array = []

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

static func _pastille_filtre(app: Control, racine: Control, x: float, y: float, mot: String, actif: bool, id: String, action: Callable, forme: String = "") -> float:
	var largeur := T.pastille(racine, x, y, mot, Charte.IVOIRE if actif else Charte.IVOIRE_3, forme if not forme.is_empty() else ("check" if actif else ""), id, func():
		action.call()
		etat(app).limite = PAR_LOT
		app._render(false))
	var pilule := racine.find_child(id, false, false) as Control
	if pilule != null: pilule.set_meta("actif", actif)
	_cible(racine, id)
	return largeur

# --- Panneau du poste choisi ----------------------------------------------------------------------------------------------

static func _panneau(app: Control, racine: Control, e: Dictionary) -> void:
	var hauteur := BAS - HAUT_PANNEAUX
	var panneau := D.rect(racine, Rect2(DROITE_X, HAUT_PANNEAUX, DROITE_L, hauteur), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "InterclubPanneau"
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	# Haut : ce que montre la liste (poste, club, suivis, recherche) et la recherche par nom à droite.
	var g := groupe(str(e.famille))
	var x := 24.0
	if int(e.club) >= 0:
		var nom_club := ""
		for p: Variant in candidats(app):
			if p is Dictionary and int(float(str(p.get("clubId", -2)))) == int(e.club):
				nom_club = str(p.get("club", ""))
				break
		x += _pastille_filtre(app, panneau, x, 20, (nom_club if not nom_club.is_empty() else "Club") + "  ×", true, "InterclubFiltreClub", func(): e.club = -1, "shield") + 12
	elif str(e.vue) == "suivis":
		x += _pastille_filtre(app, panneau, x, 20, "Joueurs suivis  ×", true, "InterclubFiltreSuivis", func(): e.vue = "poste", "star") + 12
	elif not g.is_empty():
		var poste := Kit.titre(panneau, x, 50, str(g[0]), 30, 600)
		poste.name = "InterclubPosteChoisi"
		poste.visible = not large(e)
	var recherche := LineEdit.new()
	recherche.name = "InterclubSearch"
	recherche.placeholder_text = "Nom, club"
	recherche.text = str(e.nom)
	recherche.clear_button_enabled = true
	recherche.add_theme_font_override("font", Charte.texte_moyen())
	recherche.add_theme_font_size_override("font_size", maxi(13, C.px(20)))
	recherche.add_theme_stylebox_override("normal", C.box(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PILULE, 6))
	recherche.add_theme_stylebox_override("focus", C.box(Charte.PANNEAU_3, Charte.IVOIRE_2, Charte.RAYON_PILULE, 6))
	recherche.add_theme_color_override("font_color", Charte.IVOIRE)
	recherche.add_theme_color_override("font_placeholder_color", Charte.IVOIRE_3)
	panneau.add_child(recherche)
	D.place(recherche, Rect2(DROITE_L - 24 - 380, 16, 380, 44))
	# La liste se refait sans reconstruire la page (le champ garde le focus) ; une recherche couvre tous les postes.
	recherche.text_changed.connect(func(valeur: String):
		e.nom = valeur
		e.limite = PAR_LOT
		_lignes(app, racine)
		_suivre_la_recherche(app, racine))
	_entete(app, panneau)
	var defile := ScrollContainer.new()
	defile.name = "InterclubRows"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panneau.add_child(defile)
	D.place(defile, Rect2(24, Y_LISTE, LIGNE_L, hauteur - Y_LISTE - H_PIED - 6))
	var contenu := Control.new()
	contenu.name = "InterclubRowsContent"
	contenu.mouse_filter = Control.MOUSE_FILTER_PASS
	defile.add_child(contenu)
	var pied := Control.new()
	pied.name = "InterclubPied"
	pied.mouse_filter = Control.MOUSE_FILTER_PASS
	panneau.add_child(pied)
	D.place(pied, Rect2(24, hauteur - H_PIED, LIGNE_L, H_PIED - 10))

## Colonne « Fin » : à 720p (texte au plancher), le salaire « 1 000 € /sem. » remplit sa case ; l'année s'écarte.
static func _x_fin() -> float:
	return 1180.0 if C.plancher > C.px(18) else 1156.0

static func _entete(app: Control, panneau: Control) -> void:
	var e := etat(app)
	var bande := D.rect(panneau, Rect2(24, Y_ENTETE, LIGNE_L, 42), Charte.BANDEAU_ENTETE, Charte.RAYON_PETIT)
	bande.name = "InterclubEntete"
	for col: Array in COLONNES:
		var cle := str(col[0])
		var x := _x_fin() if cle == "fin" else float(col[2])
		# Titres au plancher de 12 px : « Niv. » et « Pot. » s'écartent pour ne pas se toucher.
		if C.plancher > C.px(18): x += {"niveau": 6.0, "potentiel": 14.0}.get(cle, 0.0)
		var large_mot := Kit.largeur(str(col[1]).to_upper(), 18)
		if cle == "fee": x -= large_mot + 4.0
		var lien := Kit.lien(bande, Rect2(x - 6, maxf(0.0, (42.0 - C.reach(36.0)) / 2.0), large_mot + 16, maxf(36.0, C.reach(36.0))), str(col[1]).to_upper(), func():
			if str(e.tri) == cle: e.desc = not bool(e.desc)
			else:
				e.tri = cle
				e.desc = cle in ["fee", "salary", "niveau", "potentiel"]
			e.limite = PAR_LOT
			app._render(false), "InterclubTri_" + cle, 18)
		lien.add_theme_color_override("font_color", Charte.IVOIRE if str(e.tri) == cle else Charte.IVOIRE_3)
		# Sens du tri sous le titre : à côté, la flèche élargissait « Niv. » jusque sur « Pot. » (10/12/2026).
		if str(e.tri) == cle:
			var sens := SensTri.new()
			sens.name = "InterclubSens"
			sens.descendant = bool(e.desc)
			sens.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bande.add_child(sens)
			D.place(sens, Rect2(x - 6 + (large_mot + 16) / 2.0 - 8, 33, 16, 8))

## Triangle du sens de tri : pointe en bas pour un tri décroissant.
class SensTri extends Control:
	var descendant := false
	func _draw() -> void:
		var points := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x / 2.0, size.y)]) if descendant 			else PackedVector2Array([Vector2(size.x / 2.0, 0), Vector2(size.x, size.y), Vector2(0, size.y)])
		draw_colored_polygon(points, Charte.IVOIRE)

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

static func _lettre_niveau(app: Control, p: Dictionary) -> Dictionary:
	var q := _personne_niveau(app, p)
	if not _connu(q): return {"bas": -1, "haut": -1}
	return Staff.lettre_niveau(app.model, q, false)

## Lettre du Niveau (« ? » si le staff ne sait rien) : jamais un chiffre du moteur.
static func _niveau(app: Control, p: Dictionary) -> String:
	return Staff.texte_note(_lettre_niveau(app, p))

## Potentiel estimé : même estimation et même incertitude que la fiche du joueur (notation_staff.resume, données du dossier :
## candidat enrichi de la fiche du club vendeur chargée) ; -1 (« ? ») si le staff ne sait rien.
static func _potentiel(app: Control, p: Dictionary) -> int:
	return int(Staff.resume(app.model, _personne_niveau(app, p), false).potentiel)

## Valeur de tri de la colonne Niv. : le rang de la lettre AFFICHÉE (celle de `_niveau`, fiche du club vendeur comprise),
## jamais la valeur cachée ; inconnu en dernier. À lettre égale : le nom.
static func _niveau_tri(app: Control, p: Dictionary) -> float:
	return Staff.rang_lettre(_lettre_niveau(app, p))

## Argent d'une ligne de pré-contrat : la prime à la signature (celle du devis, ou celle de l'accord signé), jamais la valeur
## de transfert (un pré-contrat se fait sans indemnité) ; -1 quand le moteur n'en annonce pas (fermé).
static func prime_pre(p: Dictionary) -> int:
	var pre: Dictionary = p.get("preContract") if p.get("preContract") is Dictionary else {}
	var signe: Dictionary = pre.get("signed") if pre.get("signed") is Dictionary else {}
	if signe.has("premium"): return int(signe.premium)
	if bool(pre.get("available", false)) and pre.has("premium"): return int(pre.premium)
	return -1

## Montant écrit dans la colonne « Indemnité » de la liste : la prime pour un pré-contrat (« — » si rien), sinon l'indemnité.
static func texte_indemnite(p: Dictionary) -> String:
	var montant := int(_valeur_tri(p, "fee"))
	return "—" if montant < 0 else G.euros(montant)

static func _valeur_tri(p: Dictionary, cle: String) -> Variant:
	match cle:
		"nom": return str(p.get("name", "")).to_lower()
		"club": return str(p.get("club", "")).to_lower()
		"poste": return str(p.get("pos", ""))
		"age": return int(p.get("age", 0))
		"fee": return prime_pre(p) if p.get("preContract") is Dictionary else int(p.get("clause", 0)) if p.get("clauseRequise", false) else int(p.get("fee", 0))
		"salary": return int(p.get("salary", 0))
		"fin": return int(p.get("contractEnd", 0))
	return 0

static func liste(app: Control) -> Array:
	var e := etat(app)
	suivis_cache = suivis(app)
	var visibles := candidats(app).filter(func(p: Variant): return p is Dictionary and _garde(p, e))
	var cle := str(e.tri)
	var desc := bool(e.desc)
	if cle in ["niveau", "potentiel"]:
		var rangs := {}
		for p: Variant in visibles: rangs[str(p.get("id", ""))] = _niveau_tri(app, p) if cle == "niveau" else float(_potentiel(app, p))
		visibles.sort_custom(func(a: Dictionary, b: Dictionary):
			var na := float(rangs.get(str(a.get("id", "")), -1.0))
			var nb := float(rangs.get(str(b.get("id", "")), -1.0))
			if na == nb: return Staff.nom_avant(a, b)
			return na > nb if desc else na < nb)
	else:
		visibles.sort_custom(func(a: Dictionary, b: Dictionary):
			var va: Variant = _valeur_tri(a, cle)
			var vb: Variant = _valeur_tri(b, cle)
			if va == vb: return Staff.nom_avant(a, b)
			return va > vb if desc else va < vb)
	return visibles

## La liste visible rangée en sections : dans le budget (offre possible), libres l'été prochain (pré-contrat), hors budget
## (seul le budget les retient), indisponibles (le moteur refuse l'offre pour une autre raison).
static func sections(app: Control) -> Dictionary:
	var budget := Budget.data(app.model)
	var dispo := int(budget.get("disponible", 0)) if not budget.is_empty() else -1
	var s := {"budget": [], "libres": [], "hors": [], "indispos": []}
	for p: Dictionary in liste(app):
		var montant := int(_valeur_tri(p, "fee"))
		var refus_budget := str(p.get("reason", "")).begins_with(Budget.REFUSAL)
		if p.get("preContract") is Dictionary: s.libres.append(p)
		elif dispo >= 0 and montant > dispo and (p.get("available", false) or refus_budget): s.hors.append(p)
		elif not p.get("available", false): s.indispos.append(p)
		else: s.budget.append(p)
	return s

## Rallonge à demander pour le moins cher des joueurs hors budget (0 : rien à demander) ; même calcul que le moteur.
static func rallonge(app: Control, s: Dictionary) -> int:
	var budget := Budget.data(app.model)
	var moins := -1
	for p: Dictionary in s.hors:
		var montant := int(_valeur_tri(p, "fee"))
		if moins < 0 or montant < moins: moins = montant
	return Budget.extension_amount(budget, moins) if moins > 0 else 0

static func _lignes(app: Control, racine: Control) -> void:
	var defile := racine.find_child("InterclubRows", true, false) as ScrollContainer
	if defile == null: return
	var contenu := defile.get_node("InterclubRowsContent") as Control
	for enfant in contenu.get_children():
		contenu.remove_child(enfant)
		enfant.queue_free()
	var e := etat(app)
	var s := sections(app)
	var budget := Budget.data(app.model)
	var suivis_ids := suivis(app)
	var y := 0.0
	var lignes := 0
	var visibles := 0
	for cle: String in ["budget", "libres", "hors", "indispos"]:
		var liste_section: Array = s[cle]
		visibles += liste_section.size()
		if liste_section.is_empty(): continue
		var replie := (cle == "hors" and not bool(e.hors)) or (cle == "indispos" and not bool(e.indispos))
		y = _titre_section(app, racine, contenu, y, cle, liste_section.size(), replie)
		if replie:
			y = _bande(app, racine, contenu, y, cle, liste_section)
			continue
		var montrees := mini(liste_section.size(), int(e.limite))
		for i in montrees:
			_ligne(app, contenu, liste_section[i], y, i, budget, liste_section[i].get("id", "") in suivis_ids)
			y += LIGNE
		lignes += montrees
		if liste_section.size() > montrees:
			var nom := "InterclubPlus" if cle == "budget" else "InterclubPlus_" + cle
			T.pastille(contenu, 0, y + 10, "+ %d" % (liste_section.size() - montrees), Charte.IVOIRE_2, "people", nom, func():
				e.limite = int(e.limite) + PAR_LOT
				_lignes(app, racine))
			_cible(contenu, nom)
			y += 54.0
		y += 14.0
	if visibles == 0:
		T.pastille(contenu, 0, 14, "Aucun joueur", Charte.IVOIRE_3, "people", "InterclubVide")
		y = 64.0
	contenu.custom_minimum_size = Vector2(C.px(LIGNE_L), C.px(y))
	racine.set_meta("page", {"total": candidats(app).size(), "visibles": visibles, "lignes": lignes, "budget": s.budget.size(), "libres": s.libres.size(), "hors": s.hors.size(), "indispos": s.indispos.size()})
	_pied(app, racine, s)

const SECTIONS := {"budget": ["Dans le budget", "VERT"], "libres": ["Libres l’été prochain · pré-contrat", "BLEU"], "hors": ["Hors budget", "ROUGE"], "indispos": ["Indisponibles", "GRIS"]}

static func _couleur_section(cle: String) -> Color:
	match cle:
		"budget": return Pieces.VERT
		"libres": return Pieces.BLEU
		"hors": return Pieces.ROUGE
	return Charte.IVOIRE_3

## Titre de section : carré de couleur, nom, nombre ; « Replier » pour une section repliable dépliée.
static func _titre_section(app: Control, racine: Control, contenu: Control, y: float, cle: String, n: int, replie: bool) -> float:
	var titre := Control.new()
	titre.name = "InterclubSection_" + cle
	titre.mouse_filter = Control.MOUSE_FILTER_PASS
	titre.set_meta("n", n)
	titre.set_meta("replie", replie)
	contenu.add_child(titre)
	D.place(titre, Rect2(0, y, LIGNE_L, 48))
	var couleur := _couleur_section(cle)
	D.rect(titre, Rect2(6, 16, 16, 16), couleur, 3).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mot := Kit.titre(titre, 36, 34, str(SECTIONS[cle][0]), 24, 900)
	mot.add_theme_color_override("font_color", couleur)
	mot.name = "InterclubSectionMot"
	var x := 36.0 + Charte.TITRE_GRAS.get_string_size(mot.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(24))).x / C.density + 14.0
	T.chiffre(titre, x, 34, str(n), Charte.IVOIRE_2, 22, 120).name = "InterclubSectionNombre"
	# Pré-contrat : la colonne d'argent est la prime à la signature (sans indemnité), pas l'indemnité des autres sections.
	if cle == "libres": T.legende(titre, 962, 33, "Prime à la signature", 240, HORIZONTAL_ALIGNMENT_RIGHT).name = "InterclubSectionPrime"
	if cle in ["hors", "indispos"] and not replie:
		var e := etat(app)
		Kit.lien(titre, Rect2(LIGNE_L - 8, 6, 0, 38), "Replier ▲", func():
			e[cle] = false
			_lignes(app, racine), "InterclubReplier_" + cle, 18, true)
	return y + 50.0

## Section repliée : une bande de pastilles (lettre, nom cliquable, indemnité) et « +N → » qui la déplie.
static func _bande(app: Control, racine: Control, contenu: Control, y: float, cle: String, liste_section: Array) -> float:
	var e := etat(app)
	var couleur := _couleur_section(cle)
	var bande := D.rect(contenu, Rect2(0, y, LIGNE_L, 62), Color(couleur, .06), Charte.RAYON_CARTE, Color(couleur, .38))
	bande.name = "InterclubBande_" + cle
	bande.mouse_filter = Control.MOUSE_FILTER_PASS
	var x := 18.0
	var fin := LIGNE_L - 150.0
	var montres := 0
	for p: Dictionary in liste_section:
		var id := str(p.get("id", ""))
		var nom := str(p.get("name", ""))
		var somme := G.euros(int(_valeur_tri(p, "fee")))
		var l_nom := Kit.largeur(nom, 19) + 12.0
		var l_somme := Charte.TITRE_EXTRA_ITALIQUE.get_string_size(somme, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(22))).x / C.density + 8.0
		# Place du (i) que `T.nom` pose après le nom : sans elle, il recouvrait le début du prix (10/12/2026).
		var l_info := (maxf(14.0, C.px(18)) + 4.0) / C.density + 6.0
		var largeur := 40.0 + l_nom + l_info + (l_somme if cle == "hors" else 0.0) + 20.0
		if x + largeur > fin: break
		Staff.pastille_note(bande, x, 31, _lettre_niveau(app, p), 32)
		T.nom(app, bande, Rect2(x + 40, 13, l_nom, 36), nom, id, "InterclubBandeNom_" + id.validate_node_name(), 19)
		if cle == "hors": T.chiffre(bande, x + 40 + l_nom + l_info, 41, somme, Pieces.ROUGE, 22, l_somme)
		x += largeur
		montres += 1
	var reste := liste_section.size() - montres
	var plus := Kit.lien(bande, Rect2(LIGNE_L - 14, 12, 0, 38), ("+%d →" % reste) if reste > 0 else "→", func():
		e[cle] = true
		_lignes(app, racine), "InterclubDeplier_" + cle, 20, true)
	plus.accessibility_name = "%s · %d" % [str(SECTIONS[cle][0]), liste_section.size()]
	return y + 76.0

## Offre possible : le moteur l'accepte, et la clause qui seule libère le joueur tient dans le disponible (le moteur juge
## le budget sur l'indemnité demandée, plus basse que la clause).
## Motif d’une offre fermée, en clé du vocabulaire commun (ui/ferme.gd), d’après la phrase du moteur.
static func _motif_offre(p: Dictionary) -> String:
	var r := str(p.get("reason", ""))
	if p.get("available", false): return "budget"  # clause au-delà du budget disponible
	if r.begins_with(Budget.REFUSAL): return "budget"
	if r.contains("prêt"): return "en_pret"
	if r.contains("résorerie"): return "tresorerie"
	if r.contains("plafond"): return "plafond"
	if r.contains("hors match"): return "match"
	if r.contains("achève"): return "part_libre"
	if r.contains("majeur"): return "trop_jeune"
	if r.contains("Accord conclu") or r.contains("Pré-contrat signé"): return "signe"
	return "indisponible"

## Motif d’un pré-contrat fermé (clé ou mot de ui/ferme.gd), d’après la phrase du moteur (calendrier-mutations.cjs).
static func _motif_precontrat(pre: Dictionary) -> String:
	var r := str(pre.get("reason", ""))
	var jour := str(pre.get("opens", "")) if pre.get("opens") is String else ""
	if r.contains("à partir du"): return "Dès le %s/%s" % [jour.substr(8, 2), jour.substr(5, 2)] if jour.length() >= 10 and jour[4] == "-" and jour[7] == "-" else "trop_tot"
	if r.contains("échéance"): return "trop_tard"
	if r.contains("arrêtera sa carrière"): return "retraite"
	if r.contains("déjà signé"): return "quota"
	if r.begins_with(Budget.REFUSAL) or r.contains("udget"): return "budget"
	if r.contains("résorerie"): return "tresorerie"
	if r.contains("plafond"): return "plafond"
	if r.contains("ffectif") or r.contains("place"): return "complet"
	if r.contains("pré-contrat") or r.contains("signé"): return "part_libre"
	return "ferme"

static func offre_possible(app: Control, p: Dictionary) -> bool:
	if not p.get("available", false): return false
	var budget := Budget.data(app.model)
	return budget.is_empty() or not p.get("clauseRequise", false) or int(p.get("clause", 0)) <= int(budget.get("disponible", 0))

static func _ligne(app: Control, contenu: Control, p: Dictionary, y: float, rang: int, budget: Dictionary, suivi: bool) -> void:
	var id := str(p.get("id", ""))
	var cle := id.validate_node_name()
	var ligne := Button.new()
	ligne.name = "InterclubLigne_" + cle
	ligne.set_meta("player_id", id)
	ligne.accessibility_name = "%s · %s · %s" % [str(p.get("name", "")), str(p.get("club", "")), str(p.get("pos", ""))]
	Kit.styler_ligne(ligne, Color.TRANSPARENT)
	contenu.add_child(ligne)
	D.place(ligne, Rect2(0, y, LIGNE_L, LIGNE - 4))
	ligne.pressed.connect(func(): T.ouvrir_fiche(app, id))
	T.visage(app, ligne, Rect2(12, 7, 44, 44), id, {"nom": p.get("name", ""), "poste": p.get("pos", ""), "age": p.get("age", "")})
	var nom := str(p.get("name", ""))
	var lien_nom := T.nom(app, ligne, Rect2(66, 11, minf(Kit.largeur(nom, 20) + 12, 262.0), 34), nom, id, "InterclubNom_" + cle, 20)
	# Un nom très long est abrégé : le (i) qui le suit reste avant l'écusson.
	lien_nom.clip_text = true
	lien_nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lien_nom.size.x = C.px(minf(Kit.largeur(nom, 20) + 12, 262.0))
	if Kit.largeur(nom, 20) + 12 > 262.0: lien_nom.tooltip_text = nom
	# Club : écusson et nom cliquable (fiche du club), mots entiers retirés si la colonne est trop étroite.
	T.ecusson(app, ligne, Rect2(372, 14, 30, 30), p.get("clubId"), str(p.get("club", "")))
	var club_id: Variant = p.get("clubId")
	var nom_club := str(p.get("club", ""))
	var long := Kit.largeur(nom_club, 19) > 208.0
	var lien_club := Kit.lien(ligne, Rect2(410, 2 if long else 9, 222, 54 if long else 40), nom_club, func(): T.ouvrir_club(app, club_id), "InterclubClub_" + cle, 16 if long else 19)
	lien_club.accessibility_name = nom_club
	lien_club.clip_text = true
	if long:
		# Deux lignes au plus : au-delà (nom très long au plancher de 12 px), les derniers mots tombent ; le nom entier reste au clic.
		var police := Charte.texte_moyen()
		var corps := maxi(C.plancher, C.px(16))
		var mots := nom_club.split(" ", false)
		while mots.size() > 1 and police.get_multiline_string_size(" ".join(mots), HORIZONTAL_ALIGNMENT_LEFT, C.px(212), corps).y > police.get_height(corps) * 2.5: mots.remove_at(mots.size() - 1)
		lien_club.text = " ".join(mots)
		# Sans marges : deux lignes tiennent dans la rangée, même à 1280.
		for etat_bouton: String in ["normal", "hover", "pressed", "focus"]:
			var style := lien_club.get_theme_stylebox(etat_bouton).duplicate() as StyleBox
			style.content_margin_top = 0
			style.content_margin_bottom = 0
			style.content_margin_left = 0
			style.content_margin_right = 0
			lien_club.add_theme_stylebox_override(etat_bouton, style)
		lien_club.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# Fenêtre étroite : deux lignes restent moins hautes que « Faire une offre ».
		lien_club.add_theme_constant_override("line_spacing", -7 if C.dense() else -3)
		D.place(lien_club, Rect2(416, 2, 216, 54))
		var haut_nom := lien_club.get_combined_minimum_size().y
		if haut_nom > C.px(54): lien_club.position.y = maxf(0.0, (C.px(LIGNE - 4) - haut_nom) / 2.0)
	else: lien_club.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lien_club.add_theme_color_override("font_color", Charte.IVOIRE)
	T.texte(ligne, 640, 37, G.n(p.get("age", "—")), Charte.IVOIRE, 19, 50)
	var niveau := _lettre_niveau(app, p)
	Staff.pastille_note(ligne, 699, 29, niveau, 32, "InterclubNiveau_" + cle)
	Staff.pastille(ligne, 750, 29, _potentiel(app, p), 32, "InterclubPotentiel_" + cle)
	# Indemnité : vert dans le budget, rouge au-delà ; la clause libératoire seule libère un joueur « non vendable ».
	var montant := int(_valeur_tri(p, "fee"))
	var hors := not budget.is_empty() and montant > int(budget.get("disponible", 0))
	T.chiffre(ligne, 962, 40, texte_indemnite(p), Charte.IVOIRE_2 if montant < 0 else Pieces.ROUGE if hors else Pieces.VERT, 24, 150, HORIZONTAL_ALIGNMENT_RIGHT).name = "InterclubIndemnite_" + cle
	T.texte(ligne, 986, 37, G.salary(p.get("salary", 0)), Charte.IVOIRE_2, 18, 170).name = "InterclubSalaire_" + cle
	var pre_fin := p.get("preContract") is Dictionary
	T.texte(ligne, _x_fin(), 37, G.contract_year(p.get("contractEnd", 0)), Pieces.ORANGE if pre_fin else Charte.IVOIRE_2, 18, 70, HORIZONTAL_ALIGNMENT_LEFT, 700).name = "InterclubFin_" + cle
	# Actions à droite : comparer, suivre, « Faire une offre » (grisé quand le moteur refuse), puis l'état (pré-contrat,
	# clause, indisponible) à sa gauche.
	var x := LIGNE_L - 8.0
	x -= 44.0
	_bouton_rond(ligne, Rect2(x, 7, 44, 44), "rating", Charte.IVOIRE_2, Color.TRANSPARENT, "InterclubComparer_" + cle, "Comparer · " + nom, func(): load("res://ui/immersive08/comparateur_canvas.gd").ouvrir(app, id))
	x -= 52.0
	var bouton_suivi := _bouton_rond(ligne, Rect2(x, 7, 44, 44), "star", Charte.PANNEAU if suivi else Charte.IVOIRE_2, Charte.DORE if suivi else Color.TRANSPARENT, "InterclubSuivre_" + cle, ("Ne plus suivre · " if suivi else "Suivre · ") + nom, func():
		if app.waiting: return
		T.envoyer(app, "interclub_follow", {"playerId": id, "follow": not suivi}))
	bouton_suivi.set_meta("suivi", suivi)
	var offre_large := 224.0 if C.dense() else 216.0
	x -= 10.0 + offre_large
	var offre := T.action(ligne, Rect2(x, 1 if C.dense() else 7, offre_large, 56 if C.dense() else 44), "Faire une offre", "InterclubTransfertOffre", func(): T.approcher(app, id, {"kind": "interclub"}), true)
	offre.set_meta("player_id", id)
	if app.waiting: offre.disabled = true
	else: Ferme.si(offre, not offre_possible(app, p), _motif_offre(p), T.sans_mutations(str(p.get("reason", ""))))
	_etat(app, ligne, p, cle, x - 10.0)

## Petit bouton rond à icône (suivre, comparer) ; `fond` transparent : contour seul.
static func _bouton_rond(parent: Control, zone: Rect2, icone: String, encre: Color, fond: Color, id: String, libelle: String, action: Callable) -> Button:
	var rond := D.rect(parent, zone, fond, Charte.RAYON_PILULE, Color(Charte.IVOIRE, .28) if fond.a == 0.0 else Color.TRANSPARENT)
	rond.name = id + "Fond"
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image := C.icon(icone, 22, encre)
	rond.add_child(image)
	D.place(image, Rect2((zone.size.x - 22) / 2.0, (zone.size.y - 22) / 2.0, 22, 22))
	return Pieces.rendre_cliquable(rond, zone.size, action, id, libelle, libelle, Charte.RAYON_PILULE)

## État posé à gauche de l'offre (`droite` : bord droit) : pré-contrat (signé, ouvert, ou date d'ouverture grisée), clause,
## indisponible (raison du moteur en infobulle). Rien pour un joueur simplement achetable.
static func _etat(app: Control, ligne: Control, p: Dictionary, cle: String, droite: float) -> void:
	var pre: Dictionary = p.get("preContract", {}) if p.get("preContract") is Dictionary else {}
	var id := "InterclubEtat_" + cle
	var signe := pre.get("signed") is Dictionary or str(p.get("reason", "")).begins_with("Pré-contrat signé")
	var vue := func():
		ouvrir_precontrat(app, str(p.get("id", "")))
		etat(app).annees = int(pre.get("minYears", 1))
		app._render(false)
	var mot := ""
	var couleur := Charte.IVOIRE_3
	var forme := "lock"
	var action := Callable()
	var bulle := ""
	var genre := ""
	if signe:
		mot = "Signé"; couleur = Pieces.VERT; forme = "check"; action = vue; genre = "signe"
		bulle = str(pre.get("signed", {}).get("label", p.get("reason", ""))) if pre.get("signed") is Dictionary else str(p.get("reason", ""))
	elif p.get("pending") is Dictionary:
		# Accord conclu, transfert pas encore effectué : un mot, ni offre ni négociation (défaut du 11/12/2026).
		mot = "Accord"; couleur = Pieces.VERT; forme = "check"; genre = "accord"
	elif pre.get("available", false):
		mot = "Pré-contrat"; couleur = Charte.CONFIANCE; forme = "calendar"; action = vue; genre = "precontrat"
	elif not pre.is_empty() and T.jours_avant(app, pre.get("opens")) > 0:
		# Pas encore ouvert (1er janvier) : bouton grisé avec la date seule (la section dit déjà « pré-contrat », et la place
		# est celle de la colonne Fin).
		mot = T.date_courte(pre.get("opens")); forme = "calendar"; genre = "fin"
	elif not pre.is_empty():
		# Fermé : le motif en un mot, avec le cadenas (la section dit déjà « pré-contrat »).
		mot = Ferme.mot(_motif_precontrat(pre)); genre = "fin"; bulle = T.sans_mutations(str(pre.get("reason", "")))
	elif p.get("clauseRequise", false) and not p.get("vedette", false):
		mot = "Clause"; couleur = Pieces.ORANGE; genre = "clause"; bulle = T.sans_mutations(str(p.get("garde", "")))
	elif not p.get("available", false) and not str(p.get("reason", "")).begins_with(Budget.REFUSAL):
		return  # le bouton d’offre fermé porte déjà le motif (ui/ferme.gd)
	else:
		# Demande au-delà de la marge salariale (offre encore possible plus bas) : avertissement sur la ligne.
		if not str(p.get("salaryWarning", "")).is_empty(): ligne.tooltip_text = T.sans_mutations(str(p.salaryWarning))
		return
	var largeur := Pieces.largeur_pastille(mot, forme)
	T.pastille(ligne, droite - largeur, 13, mot, couleur, forme, id, action, bulle)
	_cible(ligne, id)
	var pilule := ligne.find_child(id, false, false) as Control
	if pilule != null: pilule.set_meta("etat", genre)

## Pied du panneau : indemnité maximale (le disponible du budget, en barre) et la rallonge du conseil (commande existante)
## pour le moins cher des joueurs hors budget.
static func _pied(app: Control, racine: Control, s: Dictionary) -> void:
	var pied := racine.find_child("InterclubPied", true, false) as Control
	if pied == null: return
	for enfant in pied.get_children():
		pied.remove_child(enfant)
		enfant.queue_free()
	var budget := Budget.data(app.model)
	if budget.is_empty(): return
	var total := Budget.season_total(budget)
	var dispo := int(budget.get("disponible", 0))
	var montant := rallonge(app, s)
	var ferme := Budget.extension_closed(budget)
	var epuisee := int(budget.get("demandes", 0)) >= int(budget.get("rallongeMax", 2)) and int(budget.get("rallongeMax", 2)) > 0
	var mot := "Rallonge · " + G.euros(montant)
	var couleur := Charte.CONFIANCE
	var forme := "renew"
	var action := Callable()
	if not ferme.is_empty():
		mot = "Rallonge · " + ferme; couleur = Pieces.ORANGE; forme = "lock"
	elif epuisee:
		mot = "Rallonge épuisée"; couleur = Charte.IVOIRE_3; forme = "lock"
	elif montant <= 0:
		mot = "Rallonge"; couleur = Charte.IVOIRE_3
	else:
		action = func(): Budget.send_extension(app, montant, func(): pass)
	var l_rallonge := Pieces.largeur_pastille(mot, forme)
	T.pastille(pied, LIGNE_L - l_rallonge, 18, mot, couleur, forme, "InterclubRallonge", action)
	_cible(pied, "InterclubRallonge")
	var somme := G.euros(dispo)
	var l_somme := Charte.TITRE_EXTRA_ITALIQUE.get_string_size(somme, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(28))).x / C.density
	T.chiffre(pied, LIGNE_L - l_rallonge - 24 - l_somme, 46, somme, Pieces.VERT if dispo > 0 else Pieces.ROUGE, 28, l_somme + 8).name = "InterclubIndemniteMax"
	T.legende(pied, 0, 42, "Indemnité maximale", 280)
	var l_barre := LIGNE_L - l_rallonge - 24 - l_somme - 24 - 290
	var barre := D.rect(pied, Rect2(290, 30, maxf(40.0, l_barre), 10), Charte.PANNEAU_3, Charte.RAYON_PILULE)
	barre.name = "InterclubIndemniteBarre"
	if total > 0 and dispo > 0: D.rect(barre, Rect2(0, 0, maxf(10.0, maxf(40.0, l_barre) * clampf(float(dispo) / float(total), 0.0, 1.0)), 10), Pieces.VERT, Charte.RAYON_PILULE)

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

## Prime à la signature (même calcul que le moteur : arrondi supérieur(salaire × premiumWeeks, premiumStep), jamais sous
## premiumMin, le plancher lié à la valeur du joueur).
static func prime(pre: Dictionary, salaire: int) -> int:
	var pas := maxi(1, int(pre.get("premiumStep", 1000)))
	return maxi(int(pre.get("premiumMin", 0)), int(ceil(float(salaire) * float(pre.get("premiumWeeks", 2)) / pas)) * pas)

## Commande du pré-contrat, inchangée depuis l'ancienne fenêtre : {playerId, sellerId, salary, years, confirmed}.
static func proposer(app: Control, p: Dictionary, salaire: int, annees: int) -> bool:
	return T.envoyer(app, "precontract_offer", {"playerId": str(p.id), "sellerId": int(float(str(p.clubId))), "salary": salaire, "years": annees, "confirmed": true})

## Fiche cible (choix B de l'audit du 07/12/2026) : un écran par joueur, qui remplit la hauteur. Bandeau aux couleurs du
## club vendeur (portrait, écusson, nom cliquable, poste, âge, lettres du staff, chiffres exacts), carte « Calendrier des
## transferts » (compte à rebours, budget, frise lue dans le devis du moteur), crans de salaire quand la fenêtre est ouverte,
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
		# Pastille (et non mot gris) : le bandeau du joueur est coloré, le gris s’y lirait mal.
		Ferme.entete(fond, Rect2(x, haut, 0, 34), _motif_precontrat(pre), "PreContractFerme", T.sans_mutations(str(pre.get("reason", ""))))
	var nom_joueur := str(p.get("name", "—"))
	var largeur_nom := minf(Charte.TITRE_FICHE.get_string_size(nom_joueur, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(78))).x / C.density + 16.0, zone.size.x - x0 - 80)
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
	var cases := chiffres_cible(p, pre, est_signe, ouvert)
	var largeur := minf(zone.size.x - x0 - 40, 1500.0)
	var bande := D.rect(fond, Rect2(x0, haut + 214, largeur, 96), Color(0, 0, 0, .34), Charte.RAYON_CARTE)
	bande.name = "PreContractChiffres"
	var lc := largeur / cases.size()
	for i in cases.size():
		var c: Array = cases[i]
		if i > 0: D.rect(bande, Rect2(i * lc, 16, 1, 64), Color(Charte.IVOIRE, .12))
		T.legende(bande, i * lc + 28, 34, str(c[0]), lc - 40)
		T.chiffre(bande, i * lc + 28, 76, str(c[1]), Charte.IVOIRE_2 if str(c[1]) == "—" else c[2], 38, lc - 40).name = str(c[3])

## Cases du bandeau [légende, texte, couleur, nom du nœud] : fin de contrat, salaire, prime à la signature, demande ouverte.
## Un pré-contrat se fait sans indemnité (le calendrier le dit) : le seul argent est la prime, celle du devis (ouvert) ou
## celle réellement débitée (signé) ; « — » quand le moteur n'en annonce pas (fermé). Jamais la valeur de transfert du joueur.
static func chiffres_cible(p: Dictionary, pre: Dictionary, est_signe: bool, ouvert: bool) -> Array:
	var prime := "—"
	var signe: Dictionary = pre.get("signed") if pre.get("signed") is Dictionary else {}
	if est_signe and signe.has("premium"): prime = G.euros(int(signe.premium))
	elif ouvert and pre.has("premium"): prime = G.euros(int(pre.premium))
	var cases: Array = [["Fin de contrat", str(pre.get("endsLabel", G.contract_year(p.get("contractEnd", 0)))), Pieces.ORANGE, "PreContractFin"],
		["Salaire", G.salary(p.get("salary", 0)), Pieces.BLEU, "PreContractSalaireActuel"],
		["Prime à la signature", prime, Pieces.TURQUOISE, "PreContractPrimeCase"]]
	if ouvert: cases.append(["Demande", Salaire.exact(pre.get("salary", 0)), Charte.CONFIANCE, "PreContractDemande"])
	return cases

## En-tête de la carte : titre, ce que vaut l'accord, puis à droite le compte à rebours (une seule fois) et le budget.
static func _entete_calendrier(app: Control, carte: Control, largeur: float, pre: Dictionary, est_signe: bool, ouvert: bool) -> void:
	var icone := C.icon("calendar", 28, Charte.DORE)
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(icone)
	D.place(icone, Rect2(24, 24, 28, 28))
	var titre := T.chiffre(carte, 68, 49, "CALENDRIER DES TRANSFERTS", Charte.IVOIRE, 30, 0)
	titre.name = "PreContractCalendrierTitre"
	var x := 68.0 + Charte.TITRE_EXTRA_ITALIQUE.get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(30))).x / C.density + 36.0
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
		droite.append([LF.libelle("budget_transferts") + " %s / %s" % [G.euros(int(budget.get("disponible", 0))), G.euros(Budget.season_total(budget))], Pieces.TURQUOISE, "money", "PreContractBudget"])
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

## Frise des transferts (lecture seule du devis : opens, ends, arrival ; aujourd'hui = date du calendrier de la carrière).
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
		if x2 - x1 > 300: D.text(fenetre, 24, 28, "FENÊTRE DE PRÉ-CONTRAT", 22, Charte.DORE, 800, x2 - x1 - 28)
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
	if not est_signe and not bool(pre.get("available", false)) and T.jours_avant(app, pre.get("opens")) <= 0: cases.append(["raison", 5.0])
	cases.append(["poste", 1.9])
	var forme: Dictionary = load("res://ui/interclub_market_view.gd").forme_recente(p, {})
	# Une raison de refus affichée prend la place des derniers matchs (elle tient alors sur 2 lignes sans toucher la légende).
	var raison_affichee := false
	for c0: Array in cases:
		if str(c0[0]) == "raison": raison_affichee = true
	if not est_signe and not forme.is_empty() and not raison_affichee: cases.append(["forme", 1.1])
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
				T.legende(rangee, xc, haut - 14.0, "Pré-contrat", lc)
				var raison := str(p.get("reason", "")) if est_signe else str(pre.get("reason", ""))
				# Raison longue : deux lignes coupées aux mots (taille réduite au besoin), jamais de points de suspension.
				# Le texte occupe la place sous la légende : bas de la rangée fixé avant l'ajustement, hauteur limitée à ce qui reste.
				var etiquette := T.texte(rangee, xc, base - 6, T.sans_mutations(raison), Charte.IVOIRE, 24, lc)
				etiquette.name = "PreContractRaison"
				var bas := zone.size.y - 8.0
				etiquette.position.y = C.px(bas) - etiquette.size.y
				D.fit_title(etiquette, lc, bas - (haut + 2.0), 3, 13)
			"poste":
				var cellule := D.rect(rangee, Rect2(x, 0, l, zone.size.y), Color.TRANSPARENT)
				cellule.name = "PreContractAuPoste"
				T.legende(cellule, 24, haut, str(p.get("pos", "Poste")) + " chez nous", lc)
				var nos := _nos_au_poste(app, p)
				if nos.is_empty(): T.pastille(cellule, 24, base - 28, "Aucun", Charte.IVOIRE_3, "people", "PreContractAuPosteVide")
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
				elif p.get("clauseRequise", false): T.pastille(rangee, xc, base - 28, "Clause", Pieces.ORANGE, "lock", "PreContractTransfert", Callable(), T.sans_mutations(str(p.get("garde", ""))))
				else: Ferme.etiquette(rangee, Rect2(xc, base - 28, 0, 34), _motif_offre(p), "PreContractTransfert", T.sans_mutations(str(p.get("reason", ""))))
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
		if not hors: T.pastille(carte, 16, cadre.size.y - 52, "Prime " + G.euros(cout), Pieces.ORANGE, "money", "PreContractCran_%d_prime" % i)
