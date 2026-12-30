extends RefCounted
## A4 · « Accord » : l'enjeu se lit AVANT le clic (indemnité, salaire, saisons, arrivée, budget après, masse salariale après,
## effectif après, clubs écartés : ce sont les chiffres de NOTRE engagement, donc exacts). Un seul clic « Signer » engage
## (aucune fenêtre, aucun Confirmer). Après la signature (statut conclu) l'écran devient « Accord conclu » : bandeau vert,
## ▲/▼ réels du budget, de la masse salariale et de l'effectif ; sorties « Voir la fiche » et « Retour au recrutement ».
## Maquette opt-1 écran 4.
const LF = preload("res://ui/libelles_finance.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const P = preload("res://ui/immersive08/projection.gd")
const G = preload("res://ui/game_skin.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const Bilan = preload("res://ui/immersive08/transfert_bilan.gd")
const Salary = preload("res://ui/salary_display.gd")
const Jauges = preload("res://ui/immersive08/jauges_reglement.gd")

const LIGNE := 70.0
const FAMILLES := {"Pilier gauche": "Piliers", "Pilier droit": "Piliers", "Talonneur": "Talonneurs", "Deuxième ligne": "2e ligne", "Troisième ligne": "3e ligne", "Numéro 8": "3e ligne",
	"Demi de mêlée": "Mêlée", "Demi d’ouverture": "Ouverture", "Ouvreur": "Ouverture", "Centre": "Centres", "Ailier": "Ailiers", "Arrière": "Arrière"}

static func famille(poste: String) -> String:
	return str(FAMILLES.get(poste, poste))

## Effectif par famille de postes : {famille: nombre}, dans l'ordre du rugby.
static func effectif_par_poste(app: Control) -> Dictionary:
	var comptes := {}
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary: comptes[famille(str(p.get("pos", "")))] = int(comptes.get(famille(str(p.get("pos", ""))), 0)) + 1
	return comptes

static func club_nom(app: Control) -> String:
	var club: Variant = app.model.get("club")
	return str(club.get("name", club.get("nom", ""))) if club is Dictionary else ""

## Phrase d'arrivée : « immediate », « 1er mai » ou « 1er juillet » → mot de la pastille et couleur.
static func pastille_arrivee(parent: Control, x: float, y: float, arrivee: String, id: String) -> float:
	var immediate := arrivee == "immediate"
	return T.pastille(parent, x, y, "Arrivée immédiate" if immediate else "Arrivée au " + arrivee, Pieces.TURQUOISE if immediate else Pieces.ORANGE, "arrow", id)

static func construire(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	var a := T.affaire(app, str(courant.get("id", "")))
	if a.is_empty() or not a.get("accord") is Dictionary:
		T.page_vide(app, cadre, titre, courant, "Accord", 4, "accord")
		return
	var accord: Dictionary = a.accord
	var club: Dictionary = a.get("club", {}) if a.get("club") is Dictionary else {}
	var joueur: Dictionary = a.get("joueur", {}) if a.get("joueur") is Dictionary else {}
	var player_id := str(a.get("playerId", ""))
	var statut := str(a.get("statut", ""))
	var conclu := statut == "conclu"
	var bilan: Dictionary = a.get("bilan", {}) if a.get("bilan") is Dictionary else {}
	var id := str(a.get("id", ""))
	var seller_id: int = int(float(str(a.get("clubId", club.get("id", -1)))))
	var nom_club := str(club.get("nom", ""))
	# Club écarté : le rival battu à la surenchère (affaire.rival). Joueur libre : ni club vendeur ni rival ; « Prime ».
	var libre := T.libre(a)
	var libelle := "Accord conclu" if conclu else "Accord de principe"
	if not conclu and statut != "a_traiter": libelle = str(T.MOT_STATUT.get(statut, "Accord"))
	var zones := T.squelette(app, cadre, titre, libelle, 5 if conclu else 4, a, joueur, player_id, -1 if libre else club.get("id", seller_id), "" if libre else nom_club)
	var corps: Rect2 = zones.corps
	_bandeau(app, cadre, Rect2(corps.position.x, corps.position.y, corps.size.x, 84), a, joueur, conclu)
	var rangees := [["money", LF.libelle("prime_signature") if libre else LF.libelle("indemnite")], ["mail", "Contrat"], ["arrow", "Arrivée"], ["shield", LF.libelle("budget_transferts")], ["rating", LF.libelle("salaires_apres") if not accord.has("masseSaison") else "Salaires " + str(accord.masseSaison)], ["flag", "Clubs écartés"], ["people", "Effectif"]]
	if libre: rangees.remove_at(5)
	# Joker médical : un salaire jusqu'à une date, rien d'autre à payer.
	if a.get("joker") is Dictionary:
		_joker(app, cadre, a, accord, Rect2(corps.position.x, corps.position.y + 100, corps.size.x, 5 * LIGNE + 12.0 + T.hauteur - T.HAUTEUR), conclu)
		return
	# Joueur libre : rôle promis et clause convenus (affaire.contrat du moteur, lecture seule), sous le contrat.
	var contrat: Dictionary = a.get("contrat", {}) if a.get("contrat") is Dictionary else {}
	var k := 2 if libre else 0
	if libre:
		rangees.insert(2, ["flag", "Rôle promis"])
		rangees.insert(3, ["lock", libelle_clause(app, player_id)])
	# Rangées écartées sur un grand écran (contenu centré dans chacune).
	var pas := T.pas_rangees(corps.size.y - 100.0, rangees.size(), LIGNE)
	var haut := func(i: int) -> float: return 6.0 + i * pas + (pas - LIGNE) / 2.0
	var zone_recap := Rect2(corps.position.x, corps.position.y + 100, corps.size.x, float(rangees.size()) * pas + 12.0)
	var fond := D.rect(cadre, zone_recap, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	fond.name = "Transfert_accord_recap"
	fond.set_meta("libre", libre)
	for i in rangees.size():
		var y: float = haut.call(i)
		if i > 0: D.line(fond, Vector2(24, 6.0 + i * pas), Vector2(corps.size.x - 24, 6.0 + i * pas), Charte.FILET)
		var icone := C.icon(str(rangees[i][0]), 22, Charte.IVOIRE_3)
		fond.add_child(icone)
		D.place(icone, Rect2(24, y + 24, 22, 22))
		T.legende(fond, 60, y + 43, str(rangees[i][1]), 300)
	_indemnite(app, fond, haut.call(0), accord, club, seller_id, nom_club, libre, conclu or statut == "a_traiter")
	_contrat(fond, haut.call(1), accord, conclu)
	if libre: _role_clause(fond, haut.call(2), contrat, pas)
	if conclu or statut == "a_traiter":
		_arrivee(app, fond, haut.call(2 + k), accord, conclu, bilan)
		_budget(app, fond, haut.call(3 + k), accord)
		_masse(app, fond, haut.call(4 + k), accord)
		_effectif(app, fond, haut.call(rangees.size() - 1), accord, joueur, player_id)
	else:
		for rang: int in [2 + k, 3 + k, 4 + k, rangees.size() - 1]:
			T.chiffre(fond, 380, haut.call(rang) + 52, "—", Charte.IVOIRE_3, 38, 120)
	if not libre: _ecartes(app, fond, haut.call(5), a)
	if conclu and not bilan.is_empty():
		Bilan.ajouter(cadre, fond, Rect2(zone_recap.position, Vector2(zone_recap.size.x, maxf(502.0, zone_recap.size.y))), bilan, libre)
	_pied(app, cadre, a, accord, conclu, id, player_id)
	# Accord à signer : la barre montre « avant › après » (masse et joueurs formés).
	if statut == "a_traiter" and accord.get("salaire") != null and accord.get("saisons") != null:
		Jauges.apres_signature(app, float(accord.salaire), int(accord.saisons), Jauges.local_de(app, player_id), str(accord.get("arrivee", "immediate")) != "immediate")
	cadre.set_meta("page", {"etape": "accord", "joueur": player_id, "conclu": conclu})

static func _bandeau(app: Control, cadre: Control, zone: Rect2, a: Dictionary, joueur: Dictionary, conclu: bool) -> void:
	var teinte: Color = Pieces.VERT if conclu else Pieces.ORANGE
	var fond := D.rect(cadre, zone, Charte.PANNEAU_3.lerp(teinte, .16), Charte.RAYON_CARTE)
	fond.name = "Transfert_accord_bandeau"
	fond.set_meta("conclu", conclu)
	var rond := D.rect(fond, Rect2(24, 20, 44, 44), teinte, Charte.RAYON_PILULE)
	var signe := C.icon("check" if conclu else "hourglass", 24, Charte.ENCRE)
	rond.add_child(signe)
	D.place(signe, Rect2(10, 10, 24, 24))
	var nom := nom_casse(str(joueur.get("nom", a.get("nom", ""))))
	var phrase := ("%s signe à %s" % [nom, club_nom(app)]) if conclu else "%s · accord à signer" % nom
	var mot := "Accord conclu" if conclu else "À signer"
	var statut := str(a.get("statut", ""))
	if not conclu and statut != "a_traiter":
		phrase = nom
		mot = str(T.MOT_STATUT.get(statut, "Accord"))
	T.chiffre(fond, 90, 56, phrase.to_upper(), teinte if conclu else Charte.IVOIRE, 40, zone.size.x - 420).name = "Transfert_accord_phrase"
	var largeur := Pieces.largeur_pastille(mot, "check")
	T.pastille(fond, zone.size.x - largeur - 26, 25, mot, teinte, "check" if conclu else "clock", "Transfert_accord_etat")

static func nom_casse(nom: String) -> String:
	return load("res://ui/immersive08/tactics_kit.gd").casse(nom)

static func _indemnite(app: Control, fond: Control, y: float, accord: Dictionary, club: Dictionary, seller_id: int, nom_club: String, libre: bool, engage: bool) -> void:
	var x := 380.0
	if not libre: x += T.club(app, fond, x, y + 14, club.get("id", seller_id), nom_club if not nom_club.is_empty() else "—", 40, 22, "Transfert_accord_vendeur") + 24
	var montant := T.chiffre(fond, x, y + 52, T.argent(accord.get("indemnite", 0)), Charte.IVOIRE, 38, 300)
	montant.name = "Transfert_accord_indemnite"
	if engage: T.pastille(fond, x + 270, y + 18, "Payée à la signature", Pieces.VERT, "check", "Transfert_accord_paiement")

## Nom de la clause : « Clause de départ » pour un club en France (moteur : clauseDepart de l'offre ou clause signée).
static func libelle_clause(app: Control, player_id: String) -> String:
	var p := T.personne(app, player_id)
	var signee: Variant = p.get("clauseContrat")
	var offre: Variant = p.get("offre")
	if not offre is Dictionary and p.get("renewal") is Dictionary: offre = p.renewal.get("offre")
	var depart := (signee is Dictionary and bool(signee.get("depart", false))) or (offre is Dictionary and bool(offre.get("clauseDepart", false)))
	return "Clause de départ" if depart else "Clause libératoire"

## Rôle promis et clause du contrat convenu (lecture seule) : Transfert_accord_role, Transfert_accord_clause.
static func _role_clause(fond: Control, y: float, contrat: Dictionary, pas: float) -> void:
	var Role: Script = load("res://ui/role_contrat.gd")
	var role := str(contrat.get("role", ""))
	T.chiffre(fond, 380, y + 52, str(Role.libelle(role)) if not role.is_empty() else "—", Role.couleur(role) if not role.is_empty() else Charte.IVOIRE_3, 38, 400).name = "Transfert_accord_role"
	var montant := int(contrat.get("clauseMontant", 0)) if contrat.get("clauseMontant") is int or contrat.get("clauseMontant") is float else 0
	T.chiffre(fond, 380, y + pas + 52, T.argent(montant) if montant > 0 else "Sans", Pieces.ORANGE if montant > 0 else Charte.IVOIRE_3, 38, 400).name = "Transfert_accord_clause"

static func _joker(app: Control, cadre: Control, a: Dictionary, accord: Dictionary, zone: Rect2, conclu: bool) -> void:
	var joker: Dictionary = a.joker
	var player_id := str(a.get("playerId", ""))
	var statut := str(a.get("statut", ""))
	var fond := D.rect(cadre, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	fond.name = "Transfert_accord_recap"
	fond.set_meta("joker", true)
	var rangees := [["mail", "Contrat"], ["lock", "Fin de contrat"], ["arrow", "Arrivée"], ["rating", LF.libelle("salaires_apres")], ["people", "Effectif"]]
	var pas := (zone.size.y - 12.0) / rangees.size()
	var haut := func(i: int) -> float: return 6.0 + i * pas + (pas - LIGNE) / 2.0
	for i in rangees.size():
		var y: float = haut.call(i)
		if i > 0: D.line(fond, Vector2(24, 6.0 + i * pas), Vector2(zone.size.x - 24, 6.0 + i * pas), Charte.FILET)
		var icone := C.icon(str(rangees[i][0]), 22, Charte.IVOIRE_3)
		fond.add_child(icone)
		D.place(icone, Rect2(24, y + 24, 22, 22))
		T.legende(fond, 60, y + 43, str(rangees[i][1]), 300)
	T.chiffre(fond, 380, haut.call(0) + 52, Salary.exact(accord.get("salaire", 0)), Charte.IVOIRE, 38, 280).name = "Transfert_accord_salaire"
	var fin := str(joker.get("fin", ""))
	T.chiffre(fond, 380, haut.call(1) + 52, fin.substr(8, 2) + "/" + fin.substr(5, 2) + "/" + fin.left(4), Charte.IVOIRE, 38, 280).name = "Transfert_accord_fin"
	if statut == "refuse":
		T.pastille(fond, 380, haut.call(2) + 18, "Refus de son club", Pieces.ROUGE, "glyphe:×", "Transfert_accord_refus_club")
	elif conclu or statut == "a_traiter":
		pastille_arrivee(fond, 380, haut.call(2) + 18, "immediate", "Transfert_accord_arrivee")
		if bool(joker.get("horsPlafond", false)): T.pastille(fond, 700, haut.call(3) + 18, "Hors plafond", Pieces.VERT, "shield", "Transfert_accord_hors_plafond")
		T.chiffre(fond, 380, haut.call(3) + 52, LF.somme(float(accord.get("masseApres", 0))), Charte.IVOIRE, 38, 300).name = "Transfert_accord_masse_apres"
		_effectif(app, fond, haut.call(4), accord, a.get("joueur", {}), player_id)
	if conclu:
		T.pied(app, cadre, "accord", func(): Pages.retour(app))
		var droite := T.LARGEUR - 24.0 - 400.0
		T.action(cadre, Rect2(droite, T.pied_y(), 400, 52), "Retour au recrutement →", "Transfert_accord_recrutement", func(): Pages.fermer(app), true)
		T.action(cadre, Rect2(droite - 320, T.pied_y(), 300, 52), "Voir la fiche", "Transfert_accord_fiche", func(): T.ouvrir_fiche(app, player_id))
		return
	var id := str(a.get("id", ""))
	if statut != "a_traiter":
		T.pied(app, cadre, "accord", func(): Pages.retour(app))
		return
	var gauche := T.pied(app, cadre, "accord", func(): Pages.retour(app), func(): T.envoyer(app, "affaire_abandonner", {"id": id}))
	T.action(cadre, Rect2(gauche - 500, T.pied_y(), 480, 52), "✓ Signer le joker", "Transfert_accord_signer", func(): T.envoyer(app, "affaire_signer", {"id": id}), true)

static func _contrat(fond: Control, y: float, accord: Dictionary, conclu: bool) -> void:
	var salaire := T.chiffre(fond, 380, y + 52, Salary.exact(accord.get("salaire", 0)), Charte.IVOIRE, 38, 280)
	salaire.name = "Transfert_accord_salaire"
	var saisons := int(accord.get("saisons", 0))
	T.chiffre(fond, 700, y + 52, str(saisons), Charte.IVOIRE, 38, 50).name = "Transfert_accord_saisons"
	T.texte(fond, 740, y + 49, "saison%s" % ("s" if saisons > 1 else ""), Charte.IVOIRE_2, 20, 140, HORIZONTAL_ALIGNMENT_LEFT, 600)
	var fin: Variant = accord.get("fin")
	if conclu and fin != null: T.texte(fond, 880, y + 49, "jusqu’en " + G.contract_year(fin), Charte.IVOIRE, 20, 240, HORIZONTAL_ALIGNMENT_LEFT, 600)

static func _arrivee(app: Control, fond: Control, y: float, accord: Dictionary, conclu: bool, bilan: Dictionary) -> void:
	if conclu and not bilan.is_empty():
		_arrivee_apres_signature(fond, y, bilan)
		return
	var arrivee := str(accord.get("arrivee", "immediate"))
	var x := 380.0 + pastille_arrivee(fond, 380, y + 18, arrivee, "Transfert_accord_arrivee") + 16.0
	if arrivee == "immediate":
		var aujourdhui := str(app.model.get("meta", {}).get("calendarToday", ""))
		T.texte(fond, x, y + 43, T.date_courte(aujourdhui), Charte.IVOIRE, 20, 160)

static func _arrivee_apres_signature(fond: Control, y: float, bilan: Dictionary) -> void:
	var etat := str(bilan.get("etat", "historique"))
	var date: Variant = bilan.get("arrivee")
	if etat == "attente":
		var prevue: Variant = bilan.get("prevue")
		var libelle := "Arrivée attendue" if prevue == null else "Arrivée attendue le " + Bilan.date_avec_annee(str(prevue))
		T.pastille(fond, 380, y + 18, libelle, Pieces.ORANGE, "clock", "Transfert_accord_arrivee")
	elif etat == "annule":
		T.texte(fond, 380, y + 43, "Arrivée annulée", Pieces.ROUGE, 20, 600).name = "Transfert_accord_arrivee"
	elif date != null:
		T.texte(fond, 380, y + 43, "Arrivé le " + Bilan.date_avec_annee(str(date)), Charte.IVOIRE, 20, 320).name = "Transfert_accord_arrivee"
		if etat != "parti":
			T.pastille(fond, 720, y + 18, "Dans l’effectif", Pieces.VERT, "check", "Transfert_accord_dans_effectif")
	else:
		T.texte(fond, 380, y + 43, "Date d’arrivée inconnue", Charte.IVOIRE_2, 20, 650).name = "Transfert_accord_arrivee"

static func _budget(app: Control, fond: Control, y: float, accord: Dictionary) -> void:
	var apres := int(accord.get("budgetApres", 0))
	var avant := apres + int(accord.get("indemnite", 0))
	T.texte(fond, 380, y + 43, LF.libelle("transferts_restant"), Charte.IVOIRE_2, 19, 120)
	T.chiffre_barre(fond, 560, y + 50, T.argent(avant), 30).name = "Transfert_accord_budget_avant"
	T.chiffre(fond, 800, y + 52, T.argent(apres), Pieces.VERT if apres > 0 else Pieces.ROUGE, 38, 240).name = "Transfert_accord_budget_apres"
	T.chiffre(fond, 1060, y + 50, "▼ " + T.argent(int(accord.get("indemnite", 0))), Charte.PERTE, 30, 280).name = "Transfert_accord_budget_delta"

static func _masse(app: Control, fond: Control, y: float, accord: Dictionary) -> void:
	var apres := float(accord.get("masseApres", 0))
	var ajout := float(accord.get("salaire", 0))
	T.chiffre(fond, 380, y + 52, LF.somme(apres), Charte.IVOIRE, 38, 300).name = "Transfert_accord_masse_apres"
	T.chiffre(fond, 700, y + 50, "▲ " + Salary.exact(ajout), Pieces.ORANGE, 30, 240).name = "Transfert_accord_masse_delta"
	var finance: Dictionary = app.model.get("finance", {}) if app.model.get("finance") is Dictionary else {}
	var budget: Variant = finance.get("budget")
	var plafond_annuel: Variant = (budget as Dictionary).get("plafondSalarial") if budget is Dictionary else null
	if plafond_annuel is int or plafond_annuel is float:
		var plafond := float(plafond_annuel) / 52.0
		var total := maxf(plafond, apres) * 1.06
		var barre := D.rect(fond, Rect2(980, y + 30, 300, 12), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		barre.name = "Transfert_accord_masse_barre"
		D.rect(barre, Rect2(0, 0, maxf(12.0, 300.0 * clampf(apres / total, 0.0, 1.0)), 12), Pieces.VERT if plafond >= apres else Pieces.ROUGE, Charte.RAYON_PILULE)
		T.texte(fond, 1300, y + 43, LF.libelle("plafond") + " " + LF.montant_ligue(plafond_annuel), Charte.IVOIRE_2, 19, 260)

## Club écarté : seul le rival battu à la surenchère l'est vraiment (les clubs « en embuscade » du devis n'ont rien tenté).
static func _ecartes(app: Control, fond: Control, y: float, a: Dictionary) -> void:
	var r := T.rival_de(a)
	if str(r.get("statut", "")) != "ecarte":
		T.pastille(fond, 380, y + 18, "Aucun", Charte.IVOIRE_3, "", "Transfert_accord_ecartes_aucun")
		return
	var nom := str(r.get("nom", ""))
	T.ecusson_lien(app, fond, Rect2(380, y + 10, 50, 50), r.get("clubId"), nom, "Transfert_accord_ecarte_ecusson_%s" % str(r.get("clubId", "")))
	T.pastille(fond, 444, y + 18, nom, Pieces.ROUGE, "glyphe:×", "Transfert_accord_ecarte_%s" % str(r.get("clubId", "")))

static func _effectif(app: Control, fond: Control, y: float, accord: Dictionary, joueur: Dictionary, player_id: String) -> void:
	var taille: int = (app.model.get("squad", []) as Array).size()
	var inclus := T.notre_joueur(app, player_id)
	var apres := taille + (0 if inclus else 1)
	T.chiffre(fond, 380, y + 52, str(apres), Charte.IVOIRE, 38, 90).name = "Transfert_accord_effectif_apres"
	T.chiffre(fond, 470, y + 50, "▲ 1", Pieces.VERT, 30, 100).name = "Transfert_accord_effectif_delta"
	var famille_joueur := famille(str(joueur.get("poste", "")))
	var comptes := effectif_par_poste(app)
	if not inclus and not famille_joueur.is_empty(): comptes[famille_joueur] = int(comptes.get(famille_joueur, 0)) + 1
	var x := 640.0
	for nom: String in comptes:
		if nom != famille_joueur and comptes.size() > 4: continue
		var mot := "%s %d" % [nom, int(comptes[nom])]
		var teinte: Color = Pieces.VERT if nom == famille_joueur else Charte.IVOIRE_2
		x += T.pastille(fond, x, y + 18, mot, teinte, "", "Transfert_accord_poste_%s" % nom.validate_node_name()) + 8.0
		if nom == famille_joueur:
			T.texte(fond, x, y + 42, "▲ 1", Pieces.VERT, 20, 60, HORIZONTAL_ALIGNMENT_LEFT, 700)
			x += 70.0

static func _pied(app: Control, cadre: Control, a: Dictionary, accord: Dictionary, conclu: bool, id: String, player_id: String) -> void:
	if conclu:
		T.pied(app, cadre, "accord", func(): Pages.retour(app))
		var droite := T.LARGEUR - 24.0 - 400.0
		T.action(cadre, Rect2(droite, T.pied_y(), 400, 52), "Retour au recrutement →", "Transfert_accord_recrutement", func(): Pages.fermer(app), true)
		T.action(cadre, Rect2(droite - 320, T.pied_y(), 300, 52), "Voir la fiche", "Transfert_accord_fiche", func(): T.ouvrir_fiche(app, player_id))
		return
	if str(a.get("statut", "")) != "a_traiter":
		T.pied(app, cadre, "accord", func(): Pages.retour(app))
		return
	var gauche := T.pied(app, cadre, "accord", func(): Pages.retour(app), func(): T.envoyer(app, "affaire_abandonner", {"id": id}))
	gauche -= 20.0
	T.action(cadre, Rect2(gauche - 480, T.pied_y(), 480, 52), "✓ Signer · " + T.argent(accord.get("indemnite", 0)), "Transfert_accord_signer", func(): T.envoyer(app, "affaire_signer", {"id": id}), true)
