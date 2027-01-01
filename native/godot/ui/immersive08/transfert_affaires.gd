extends RefCounted
## « Affaires en cours » : la liste des négociations de transfert, au style des listes de l'Effectif (lignes denses, visage,
## nom cliquable et (i), pastilles de sens et d'état en couleur, étape en pastilles). Un clic sur une ligne ouvre la page de
## l'étape de l'affaire. Tri du moteur (à traiter d'abord, puis la date) ; filtres en pastilles. Maquette opt-1 écran 0.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const Vides = preload("res://ui/immersive08/recrutement_etats_vides.gd")
const Onglets = preload("res://ui/immersive08/recrutement_onglets.gd")

const LIGNE := 96.0
const HAUT_LISTE := 186.0
const MAX_LIGNES := 8
const COULEUR_STATUT := {"a_traiter": Pieces.BLEU, "en_attente": Charte.IVOIRE_2, "reserve": Pieces.ORANGE, "conclu": Pieces.VERT, "perdu": Charte.PERTE, "refuse": Pieces.ROUGE, "abandonne": Charte.IVOIRE_3}
## Perdu (un rival a pris le joueur) : drapeau plein, forme propre (ni la croix du refus ni celle de l'abandon).
const FORME_STATUT := {"a_traiter": "clock", "en_attente": "hourglass", "reserve": "glyphe:~", "conclu": "check", "perdu": "flag-solid", "refuse": "glyphe:×", "abandonne": "glyphe:×"}

## Texte court de l'affaire : qui a la main et avec quel club (aucune explication).
static func resume(a: Dictionary) -> String:
	var club: Dictionary = a.get("club", {}) if a.get("club") is Dictionary else {}
	var nom_club := str(club.get("nom", "—"))
	var statut := str(a.get("statut", ""))
	var etape := int(a.get("etape", 1))
	if statut == "abandonne": return "Abandonnée"
	if statut == "perdu": return "Rejoint " + str(T.rival_de(a).get("nom", "—"))
	if T.rival_en_lice(a): return "Rival · " + str(T.rival_de(a).get("nom", "—"))
	if T.vente(a):
		if statut == "conclu": return "Vendu à " + nom_club
		return "Offre de " + nom_club if etape <= 1 else "Réponse de " + nom_club
	if statut == "conclu":
		# Même mot que l'écran Accord : « Arrivée immédiate » ou « Arrivée au 1er juillet ».
		var accord: Variant = a.get("accord")
		var arrivee := str(accord.get("arrivee", "")) if accord is Dictionary else ""
		if arrivee.is_empty(): return "Arrivé au club"
		return "Arrivée immédiate" if arrivee == "immediate" else "Arrivée au " + arrivee
	if statut == "refuse": return "Refus de " + nom_club if etape <= 2 else "Rupture avec l’agent"
	match etape:
		1: return "Offre envoyée à " + nom_club
		2: return "Réponse de " + nom_club
		3:
			var prop: Dictionary = a.get("propositions", {"n": 0, "max": 3}) if a.get("propositions") is Dictionary else {"n": 0, "max": 3}
			return "Agent · %d sur %d" % [int(prop.get("n", 0)), int(prop.get("max", 3))]
		_: return "Accord à signer"

static func _garde(a: Dictionary, sens: String, etat: String) -> bool:
	if sens != "tous" and str(a.get("sens", "achat")) != sens: return false
	var statut := str(a.get("statut", ""))
	if etat == "tous": return true
	if etat == "ouvertes": return statut in ["a_traiter", "en_attente", "reserve"]
	return statut == etat

static func construire(app: Control, cadre: Control, titre: Label, _courant: Dictionary) -> void:
	var maximum := MAX_LIGNES + int(T.poser_cadre(app, cadre) / LIGNE)
	titre.text = "AFFAIRES EN COURS"
	T.bandeau_budget(app, cadre, Rect2(24, 18, T.LARGEUR - 48, 62))
	var toutes := T.affaires(app)
	var etat := T.cache(app)
	var sens: String = etat.sens
	var statut: String = etat.etat
	_filtres(app, cadre, toutes, sens, statut)
	var visibles := toutes.filter(func(a: Variant): return a is Dictionary and _garde(a, sens, statut))
	cadre.set_meta("page", {"etape": "affaires", "total": toutes.size(), "visibles": visibles.size()})
	if visibles.is_empty():
		_vide(app, cadre, sens)
		return
	_entete(cadre)
	for i in mini(visibles.size(), maximum): _ligne(app, cadre, visibles[i], i)
	if visibles.size() > maximum: T.pastille(cadre, 24, HAUT_LISTE + maximum * LIGNE + 12, "+ %d autres" % (visibles.size() - maximum), Charte.IVOIRE_2, "", "Transfert_affaires_reste")

## Rien en cours : des libres aux postes à renforcer (achats) ou nos joueurs en vente et en fin de contrat (offres reçues), puis les
## portes vers le marché. Sans piste, les postes à renforcer et leur recherche.
static func _vide(app: Control, cadre: Control, sens: String) -> void:
	var haut := T.hauteur - 150.0 - 24.0
	var large := T.LARGEUR - 48.0
	var vide := D.rect(cadre, Rect2(24, 150, large, haut), Color.TRANSPARENT, 0)
	vide.name = "Transfert_affaires_vide"
	var ventes := sens == "vente"
	var mot := "Aucune offre reçue" if ventes else "Aucune affaire"
	T.pastille(vide, large - Pieces.largeur_pastille(mot, "mail"), 8, mot, Charte.IVOIRE_2, "mail", "Transfert_affaires_vide_pastille")
	var place := Rect2(0, 64, large, haut - 64 - 100)
	var liste := Vides.partants(app, 4) if ventes else Vides.pistes(app, 4)
	var titre := "Tes joueurs en vente ou en fin de contrat" if ventes else "Des joueurs libres pour tes postes à renforcer"
	if not liste.is_empty(): Vides.lignes_joueurs(app, vide, place, liste, "fiche" if ventes else "approcher")
	elif Vides.lignes_besoins(app, vide, place) > 0: titre = "Tes postes à renforcer"
	else: titre = mot
	D.text(vide, 4, 42, titre.to_upper(), 36, Charte.IVOIRE, 800, 1700).name = "Transfert_affaires_vide_titre"
	var y := haut - 76.0
	var premier := not liste.is_empty()
	Vides.bouton(vide, Rect2(0, y, 420, 68), "Marché entre clubs", "Transfert_affaires_marche", premier, func(): load("res://ui/immersive08/recruitment_pages.gd").ouvrir(app, "interclub"))
	Vides.bouton(vide, Rect2(436, y, 420, 68), "Lancer une recherche", "Transfert_affaires_recherche", false, func(): Onglets.aller(app, Onglets.RECHERCHES, "MarketTabRecherches"))
	Vides.bouton(vide, Rect2(872, y, 420, 68), "Base des joueurs", "Transfert_affaires_base", false, func(): Onglets.aller(app, Onglets.BASE, "MarketTabBase"))

## Filtres en pastilles : sens (tous, achats, ventes) puis état (tous, à traiter, en attente, conclues) ; chacun avec son compte.
static func _filtres(app: Control, cadre: Control, toutes: Array, sens: String, statut: String) -> void:
	var etat := T.cache(app)
	var x := 24.0
	var groupes := [
		["sens", [["tous", "Tous"], ["achat", "Achats"], ["vente", "Ventes"]]],
		["etat", [["tous", "Tous états"], ["a_traiter", "À traiter"], ["en_attente", "En attente"], ["conclu", "Conclues"]]],
	]
	for groupe: Array in groupes:
		for choix: Array in groupe[1]:
			var cle: String = choix[0]
			var actif: bool = (sens if groupe[0] == "sens" else statut) == cle
			var compte := toutes.filter(func(a: Variant): return a is Dictionary and _garde(a, cle if groupe[0] == "sens" else sens, statut if groupe[0] == "sens" else cle)).size()
			var mot := "%s %d" % [choix[1], compte]
			var largeur := T.pastille(cadre, x, 96, mot, Pieces.BLEU if actif else Charte.IVOIRE_2, "", "Transfert_affaires_filtre_%s_%s" % [groupe[0], cle], func():
				etat[groupe[0]] = cle
				app._render(false))
			x += largeur + 10
		x += 36

static func _entete(cadre: Control) -> void:
	var bande := D.rect(cadre, Rect2(24, 144, T.LARGEUR - 48, 40), Charte.BANDEAU_ENTETE, Charte.RAYON_PETIT)
	bande.name = "Transfert_affaires_entete"
	for colonne: Array in [["Joueur", 96], ["Sens", 640], ["Étape", 840], ["Affaire", 1200], ["Échéance", 1760], ["État", 1990]]:
		T.legende(bande, float(colonne[1]) - 24.0, 27, colonne[0])

static func _ligne(app: Control, cadre: Control, a: Dictionary, rang: int) -> void:
	var id := str(a.get("id", ""))
	var y := HAUT_LISTE + rang * LIGNE
	var ligne := Button.new()
	ligne.name = "Transfert_affaires_ligne_%s" % id.validate_node_name()
	ligne.set_meta("affaire", id)
	ligne.set_meta("statut", str(a.get("statut", "")))
	ligne.set_meta("etape", int(a.get("etape", 1)))
	ligne.accessibility_name = "%s · %s" % [str(a.get("nom", "")), resume(a)]
	Kit.styler_ligne(ligne, Color.TRANSPARENT)
	cadre.add_child(ligne)
	D.place(ligne, Rect2(24, y, T.LARGEUR - 48, LIGNE - 4))
	ligne.pressed.connect(func(): T.ouvrir_affaire(app, a, {"kind": "affaires"}))
	var joueur: Dictionary = a.get("joueur", {}) if a.get("joueur") is Dictionary else {}
	var base := {"nom": a.get("nom", joueur.get("nom", "")), "poste": a.get("poste", ""), "age": a.get("age", "")}
	var identifiant := str(a.get("playerId", ""))
	T.visage(app, ligne, Rect2(18, 12, 68, 68), identifiant, base)
	var nom_joueur := Kit.casse(str(base.nom))
	var largeur := minf(Kit.largeur(nom_joueur, 24) + 12, 420.0)
	T.nom(app, ligne, Rect2(102, 14, largeur, 34), nom_joueur, identifiant, "Transfert_affaires_nom_%s" % id.validate_node_name(), 24)
	T.texte(ligne, 104, 72, ("%s · %d ans" % [str(a.get("poste", "")), int(a.get("age", 0))]).to_upper(), Charte.IVOIRE_3, 16, 460, HORIZONTAL_ALIGNMENT_LEFT, 600)
	# Sens : achat (vert), vente (orange).
	var achat := not T.vente(a)
	T.pastille(ligne, 616, 29, "Achat" if achat else "Vente", Pieces.VERT if achat else Pieces.ORANGE, "arrow", "Transfert_affaires_sens_%s" % id.validate_node_name())
	_etapes(ligne, 820, a)
	# Affaire : écusson du club et résumé ; joueur libre (sans club) : pastille « Libre » à la place de l'écusson.
	var club: Dictionary = a.get("club", {}) if a.get("club") is Dictionary else {}
	var x_resume := 1230.0
	if T.libre(a): x_resume = 1176.0 + T.pastille(ligne, 1176, 29, "Libre", Pieces.TURQUOISE, "people", "Transfert_affaires_libre_%s" % id.validate_node_name()) + 14.0
	elif str(a.get("statut", "")) == "perdu" and not T.rival_de(a).is_empty():
		# Perdue : l'écusson du club qui a pris le joueur, avec « Rejoint … ».
		T.ecusson(app, ligne, Rect2(1176, 28, 40, 40), T.rival_de(a).get("clubId"), str(T.rival_de(a).get("nom", "")))
	else: T.ecusson(app, ligne, Rect2(1176, 28, 40, 40), a.get("clubId", club.get("id")), str(club.get("nom", "")))
	T.texte(ligne, x_resume, 56, resume(a), Charte.IVOIRE, 20, 500, HORIZONTAL_ALIGNMENT_LEFT, 600).name = "Transfert_affaires_resume_%s" % id.validate_node_name()
	# Échéance.
	var echeance: Variant = a.get("reponseJour", a.get("echeanceJour"))
	var texte := "—"
	var teinte: Color = Charte.IVOIRE_3
	if echeance != null and not str(echeance).is_empty():
		var jours := T.jours_avant(app, echeance)
		texte = "dans %d j" % jours if jours > 0 else "aujourd’hui" if jours == 0 else T.date_courte(echeance)
		teinte = Pieces.ORANGE if jours <= 2 else Charte.IVOIRE
	elif T.vente(a) and str(a.get("statut", "")) in ["a_traiter", "en_attente", "reserve"]:
		# Vente : le moteur ne donne pas de jour d'échéance, seulement les semaines restantes de l'offre (« Valable 2 sem. » sur l'écran de l'offre).
		var offre: Dictionary = load("res://ui/immersive08/transfert_vente.gd").offre_de(app, a)
		if not offre.is_empty() and offre.get("weeksLeft") != null:
			var semaines := int(offre.get("weeksLeft", 0))
			texte = "Dernière semaine" if semaines <= 0 else "%d sem." % (semaines + 1)
			teinte = Pieces.ORANGE if semaines <= 0 else Charte.IVOIRE
	var horloge := C.icon("clock", 20, teinte)
	ligne.add_child(horloge)
	D.place(horloge, Rect2(1736, 37, 20, 20))
	T.texte(ligne, 1768, 56, texte, teinte, 20, 200, HORIZONTAL_ALIGNMENT_LEFT, 600)
	# État.
	var statut := str(a.get("statut", ""))
	T.pastille(ligne, 1966, 29, str(T.MOT_STATUT.get(statut, "—")), COULEUR_STATUT.get(statut, Charte.IVOIRE_2), str(FORME_STATUT.get(statut, "")), "Transfert_affaires_etat_%s" % id.validate_node_name())
	var chevron := T.texte(ligne, 2170, 60, "›", Charte.IVOIRE_3, 32, 30, HORIZONTAL_ALIGNMENT_CENTER, 700)
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE

## Étape en pastilles : un rond par étape (cochée, en cours pleine, suivante grise), puis « ÉTAPE 2 · RÉPONSE ».
static func _etapes(ligne: Control, x: float, a: Dictionary) -> void:
	var noms: Array = T.ETAPES_VENTE if T.vente(a) else T.etapes_de(a)
	var nombre := noms.size()
	var etape := clampi(T.rang_frise(a, int(a.get("etape", 1))) if not T.vente(a) else int(a.get("etape", 1)), 1, nombre)
	# Vente refusée : la page de l'offre est à l'étape 2 (« Offre refusée »).
	if T.vente(a) and str(a.get("statut", "")) == "refuse": etape = maxi(etape, 2)
	var conclu := str(a.get("statut", "")) == "conclu"
	for i in nombre:
		var rang := i + 1
		var fait := rang < etape or (conclu and rang <= etape)
		var courant := rang == etape and not conclu
		var rond := D.rect(ligne, Rect2(x + i * 36, 18, 24, 24), Charte.IVOIRE if courant else Color.TRANSPARENT, Charte.RAYON_PILULE, Color.TRANSPARENT if courant else (Charte.IVOIRE_2 if fait else Charte.IVOIRE_3))
		rond.name = "Transfert_affaires_etape_%d" % rang
		rond.set_meta("etat", "courante" if courant else "fait" if fait else "suivante")
		if fait:
			var coche := C.icon("check", 14, Charte.IVOIRE_2)
			rond.add_child(coche)
			D.place(coche, Rect2(5, 5, 14, 14))
		elif courant:
			var numero := D.text(rond, 12, 18, str(rang), 17, Charte.ENCRE, 800, 24, HORIZONTAL_ALIGNMENT_CENTER)
			numero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var libelle := "Étape %d · %s" % [etape, str(noms[etape - 1]).to_upper()]
	T.texte(ligne, x, 74, libelle, Charte.IVOIRE_3, 17, 320, HORIZONTAL_ALIGNMENT_LEFT, 600)
