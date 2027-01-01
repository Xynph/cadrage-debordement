extends RefCounted
## A4 · « Accord » : l'enjeu se lit AVANT le clic (indemnité, salaire, saisons, arrivée, budget après, masse salariale après,
## effectif après, clubs écartés : ce sont les chiffres de NOTRE engagement, donc exacts). Un seul clic « Signer » engage
## (aucune fenêtre, aucun Confirmer). Après la signature (statut conclu) l'écran devient « Accord conclu » : bandeau vert,
## ▲/▼ réels du budget, de la masse salariale et de l'effectif ; sorties « Voir la fiche » et « Retour au recrutement ».
## 01/01/2027 : le grand moment se voit : carte aux couleurs du club (notre maillot, grand visage, écusson), puis l'enjeu en
## deux rangées de cartes (l'engagement, ce qu'il change au club) ; « Signer » en doré.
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
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Notation = preload("res://ui/notation_staff.gd")

## Carte du joueur en haut du corps, puis le récapitulatif.
const H_JOUEUR := 290.0
const ECART := 16.0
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
	var etape := 5 if conclu else 4
	var plus := T.poser_cadre(app, cadre)
	titre.text = libelle.to_upper()
	T.frise(cadre.get_parent() as Control, T.etapes_de(a), T.rang_frise(a, etape) if libre else etape)
	T.bandeau_budget(app, cadre, Rect2(24, 18, T.LARGEUR - 48, 62))
	_colonne_gauche(app, cadre, a, joueur, "" if libre else nom_club, T.FIL.size.y + plus)
	_bandeau(app, cadre, Rect2(T.CORPS_X, 96, T.CORPS_L, H_JOUEUR), a, joueur, conclu, libre, club.get("id", seller_id), nom_club)
	var haut := 96.0 + H_JOUEUR + ECART
	var zone := Rect2(T.CORPS_X, haut, T.CORPS_L, T.pied_y() - ECART - haut)
	# Récapitulatif : support des cartes, à la place exacte du bilan de la recrue.
	var fond := Control.new()
	fond.name = "Transfert_accord_recap"
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(fond)
	D.place(fond, zone)
	fond.set_meta("libre", libre)
	var engage := conclu or statut == "a_traiter"
	# Joker médical : un salaire jusqu'à une date, rien d'autre à payer.
	if a.get("joker") is Dictionary:
		_joker(app, cadre, fond, a, accord, conclu, engage)
		return
	# Joueur libre : rôle promis et clause convenus (affaire.contrat du moteur, lecture seule), sous le contrat.
	var contrat: Dictionary = a.get("contrat", {}) if a.get("contrat") is Dictionary else {}
	var haute: Array = [["mail", "Contrat", 1.5], ["money", LF.libelle("prime_signature") if libre else LF.libelle("indemnite"), 1.0]]
	if libre: haute.append_array([["flag", "Rôle promis", 1.0], ["lock", libelle_clause(app, player_id), 1.0]])
	else: haute.append(["arrow", "Arrivée", 1.0])
	var basse: Array = [["shield", LF.libelle("budget_transferts"), 1.0], ["rating", _titre_salaires(accord), 1.0], ["people", "Effectif", 1.0]]
	if libre: basse.push_front(["arrow", "Arrivée", 1.0])
	# Club écarté : seul le rival battu à la surenchère l'est vraiment (les clubs « en embuscade » du devis n'ont rien tenté).
	var ecarte := not libre and str(T.rival_de(a).get("statut", "")) == "ecarte"
	if ecarte: basse.append(["flag", "Club écarté", 1.0])
	var h := _rangees(fond)
	var cases := _cases(fond, haute, 0.0, h)
	_contrat(cases[0], accord, conclu)
	_indemnite(app, cases[1], accord, engage)
	if libre: _role_clause(cases[2], cases[3], contrat)
	var suite := _cases(fond, basse, h + ECART, h)
	var arrivee: Control = suite.pop_front() if libre else cases[2]
	if engage:
		_arrivee(app, arrivee, accord, conclu, bilan)
		_budget(app, suite[0], accord)
		_masse(app, suite[1], 0.0, accord)
		_effectif(app, suite[2], accord, joueur, player_id)
	else:
		for vide: Control in [arrivee, suite[0], suite[1], suite[2]]: _valeur(vide, "—", Charte.IVOIRE_3)
	if ecarte: _ecarte(app, suite[3], a)
	if conclu and not bilan.is_empty(): Bilan.ajouter(cadre, fond, zone, bilan, libre)
	_pied(app, cadre, a, accord, conclu, id, player_id)
	# Accord à signer : la barre montre « avant › après » (masse et joueurs formés).
	if statut == "a_traiter" and accord.get("salaire") != null and accord.get("saisons") != null:
		Jauges.apres_signature(app, float(accord.salaire), int(accord.saisons), Jauges.local_de(app, player_id), str(accord.get("arrivee", "immediate")) != "immediate")
	cadre.set_meta("page", {"etape": "accord", "joueur": player_id, "conclu": conclu})

## Colonne de gauche : le fil des échanges à sa taille, puis ceux qui jouent déjà à son poste chez nous.
static func _colonne_gauche(app: Control, cadre: Control, a: Dictionary, joueur: Dictionary, nom_club: String, hauteur: float) -> void:
	var echanges: Array = a.get("echanges", []) if a.get("echanges") is Array else []
	var h_fil := 100.0 + clampi(echanges.size(), 1, 4) * 92.0
	var poste := str(joueur.get("poste", ""))
	var siens := famille(poste)
	var id := str(a.get("playerId", ""))
	var rivaux: Array = (app.model.get("squad", []) as Array).filter(func(p: Variant) -> bool: return p is Dictionary and str(p.get("id", "")) != id and famille(str(p.get("pos", ""))) == siens)
	rivaux.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return Notation.avant_lettre(Notation.rang_lettre(Notation.lettre_niveau(app.model, x, true)), Notation.rang_lettre(Notation.lettre_niveau(app.model, y, true)), x, y))
	var reste := hauteur - h_fil - ECART
	var places := int((reste - 82.0) / 88.0)
	if poste.is_empty() or places < 1:
		T.fil(app, cadre, Rect2(T.FIL.position, Vector2(T.FIL.size.x, hauteur)), a, nom_club)
		return
	T.fil(app, cadre, Rect2(T.FIL.position, Vector2(T.FIL.size.x, h_fil)), a, nom_club)
	var fond := D.rect(cadre, Rect2(T.FIL.position.x, T.FIL.position.y + h_fil + ECART, T.FIL.size.x, reste), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	fond.name = "Transfert_accord_a_son_poste"
	Kit.titre(fond, 24, 46, "Chez nous à son poste", 22, 400)
	D.line(fond, Vector2(16, 66), Vector2(T.FIL.size.x - 16, 66), Charte.FILET)
	if rivaux.is_empty():
		T.pastille(fond, 24, 90, "Personne", Pieces.ORANGE, "warning", "Transfert_accord_poste_vide")
		return
	for i in mini(places, rivaux.size()):
		var p: Dictionary = rivaux[i]
		var y := 78.0 + i * 88.0
		T.visage(app, fond, Rect2(20, y + 6, 70, 70), str(p.id), p)
		T.nom(app, fond, Rect2(106, y + 4, 300, 42), nom_casse(str(p.get("name", ""))), str(p.id), "Transfert_accord_rival_%d" % i, 23)
		T.texte(fond, 106, y + 68, "%s · %d ans" % [str(p.get("pos", "")), int(p.get("age", 0))], Charte.IVOIRE_2, 18, 310)
		Notation.pastille_note(fond, T.FIL.size.x - 76, y + 41, Notation.lettre_niveau(app.model, p, true), 46, "Transfert_accord_rival_note_%d" % i)

static func _titre_salaires(accord: Dictionary) -> String:
	return LF.libelle("salaires_apres") if not accord.has("masseSaison") else "Salaires " + str(accord.masseSaison)

## Hauteur d'une des deux rangées de cartes.
static func _rangees(fond: Control) -> float:
	return floorf((fond.size.y / C.density - ECART) / 2.0)

## Rangée de cartes [icône, légende, part de la largeur]. Chaque carte rend son support de contenu, centré dans sa hauteur
## (gabarit de 236 unités : valeur sur la ligne 130, détail sur la ligne 196).
static func _cases(fond: Control, liste: Array, y: float, h: float) -> Array:
	var parts := 0.0
	for c: Array in liste: parts += float(c[2])
	var utile := T.CORPS_L - ECART * (liste.size() - 1)
	var x := 0.0
	var sortie: Array = []
	for c: Array in liste:
		var l := floorf(utile * float(c[2]) / parts)
		var carte := D.rect(fond, Rect2(x, y, l, h), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		var support := Control.new()
		support.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(support)
		D.place(support, Rect2(0, maxf(0.0, (h - 236.0) / 2.0), l, 236))
		support.set_meta("largeur", l)
		support.set_meta("corps", clampf(50.0 * h / 236.0, 50.0, 62.0))
		var icone := C.icon(str(c[0]), 26, Charte.IVOIRE_2)
		support.add_child(icone)
		D.place(icone, Rect2(26, 28, 26, 26))
		D.text(support, 64, 49, str(c[1]).to_upper(), 20, Charte.IVOIRE_2, 700, l - 80)
		sortie.append(support)
		x += l + ECART
	return sortie

static func _large(support: Control) -> float:
	return float(support.get_meta("largeur", 400.0))

## Valeur principale d'une carte ; elle rétrécit pour rester entière.
static func _valeur(support: Control, mot: String, couleur: Color = Charte.IVOIRE, place: float = 0.0, x: float = 26.0) -> Label:
	var limite := place if place > 0.0 else _large(support) - x - 18.0
	var taille := int(support.get_meta("corps", 50.0))
	while taille > 26 and _mesure(mot, taille) > limite: taille -= 2
	return T.chiffre(support, x, 130, mot, couleur, taille, limite)

static func _mesure(mot: String, taille: int) -> float:
	return Charte.TITRE_EXTRA_ITALIQUE.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density + 6.0

static func _bandeau(app: Control, cadre: Control, zone: Rect2, a: Dictionary, joueur: Dictionary, conclu: bool, libre: bool, club_id: Variant, nom_club: String) -> void:
	var nous: Dictionary = app.model.get("club", {}) if app.model.get("club") is Dictionary else {}
	var teinte: Color = Pieces.VERT if conclu else Charte.DORE
	var fond := T.bandeau_club(cadre, zone, nous)
	fond.name = "Transfert_accord_bandeau"
	fond.set_meta("conclu", conclu)
	var id := str(a.get("playerId", ""))
	var statut := str(a.get("statut", ""))
	var cote := zone.size.y - 40.0
	var x := 24.0 + T.maillot_et_visage(app, fond, Vector2(24, 20), cote, nous, id, joueur, teinte) + 44.0
	var bloc := Control.new()
	bloc.name = "Transfert_commun_joueur"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(bloc)
	var droite := zone.size.x - 250.0
	D.place(bloc, Rect2(x, 0, droite - x, zone.size.y))
	var place := droite - x
	# Notre écusson, à droite.
	if not nous.is_empty(): T.ecusson(app, fond, Rect2(zone.size.x - 236.0, (zone.size.y - 200.0) / 2.0, 200, 200), nous.get("id"), club_nom(app))
	var mot := "Accord conclu" if conclu else "À signer" if statut == "a_traiter" else str(T.MOT_STATUT.get(statut, "Accord"))
	T.pastille(bloc, 0, 26, mot, teinte, "check" if conclu else "clock", "Transfert_accord_etat")
	var nom := nom_casse(str(joueur.get("nom", a.get("nom", ""))))
	var taille := 58
	while taille > 34 and _mesure_nom(nom, taille) > place: taille -= 2
	T.nom(app, bloc, Rect2(0, 66, minf(place, _mesure_nom(nom, taille)), 88), nom, id, "Transfert_commun_nom", taille, Charte.IVOIRE, Charte.TITRE_FICHE)
	var phrase := "Signe à %s" % club_nom(app) if conclu else "Prêt à rejoindre %s" % club_nom(app) if statut == "a_traiter" else ""
	T.chiffre(bloc, 2, 190, phrase, teinte, 34, place).name = "Transfert_accord_phrase"
	# Identité : poste, âge, niveau et potentiel (lettres du staff, « ? » tant qu'il n'a pas été observé), club d'où il vient.
	var p := T.personne(app, id)
	var notre := T.notre_joueur(app, id)
	if not p.is_empty() and not notre and p.get("clubId") != null: load("res://ui/prospect_profile.gd").demander_qualites(app, p)
	var ligne := 240.0
	var xi := 2.0
	var identite := "%s · %s ans" % [str(joueur.get("poste", "—")), G.n(joueur.get("age", "—"))]
	T.texte(bloc, xi, ligne, identite, Charte.IVOIRE, 22, 0, HORIZONTAL_ALIGNMENT_LEFT, 600)
	xi += Kit.largeur(identite, 22) + 28.0
	for i in 2:
		var legende: String = ["Niv.", "Pot."][i]
		T.texte(bloc, xi, ligne, legende, Charte.IVOIRE_2, 20, 0, HORIZONTAL_ALIGNMENT_LEFT, 600)
		xi += Kit.largeur(legende, 20) + 10.0
		if p.is_empty(): T.texte(bloc, xi, ligne, "?", Charte.IVOIRE_3, 24, 40, HORIZONTAL_ALIGNMENT_LEFT, 700)
		elif i == 0: Notation.pastille_note(bloc, xi, ligne - 8, Notation.lettre_niveau(app.model, p, notre), 40, "Transfert_commun_niveau")
		else: Notation.pastille(bloc, xi, ligne - 8, int(Notation.resume(app.model, p, notre).potentiel), 40, "Transfert_commun_potentiel")
		xi += 64.0
	if libre: T.pastille(bloc, xi, ligne - 25, "Libre", Pieces.TURQUOISE, "people", "Transfert_commun_libre")
	elif xi + 44.0 + Kit.largeur(nom_club, 20) <= place: T.club(app, bloc, xi, ligne - 29, club_id, nom_club if not nom_club.is_empty() else "—", 42, 20, "Transfert_accord_vendeur")
	else: T.ecusson_lien(app, bloc, Rect2(xi, ligne - 32, 48, 48), club_id, nom_club, "Transfert_accord_vendeur", false)

static func _mesure_nom(nom: String, taille: int) -> float:
	return Charte.TITRE_FICHE.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density + 12.0

static func nom_casse(nom: String) -> String:
	return load("res://ui/immersive08/tactics_kit.gd").casse(nom)

static func _indemnite(app: Control, support: Control, accord: Dictionary, engage: bool) -> void:
	_valeur(support, T.argent(accord.get("indemnite", 0))).name = "Transfert_accord_indemnite"
	if engage: T.pastille(support, 24, 170, "Payée à la signature", Pieces.VERT, "check", "Transfert_accord_paiement")

## Nom de la clause : « Clause de départ » pour un club en France (moteur : clauseDepart de l'offre ou clause signée).
static func libelle_clause(app: Control, player_id: String) -> String:
	var p := T.personne(app, player_id)
	var signee: Variant = p.get("clauseContrat")
	var offre: Variant = p.get("offre")
	if not offre is Dictionary and p.get("renewal") is Dictionary: offre = p.renewal.get("offre")
	var depart := (signee is Dictionary and bool(signee.get("depart", false))) or (offre is Dictionary and bool(offre.get("clauseDepart", false)))
	return "Clause de départ" if depart else "Clause libératoire"

## Rôle promis et clause du contrat convenu (lecture seule) : Transfert_accord_role, Transfert_accord_clause.
static func _role_clause(role_: Control, clause: Control, contrat: Dictionary) -> void:
	var Role: Script = load("res://ui/role_contrat.gd")
	var role := str(contrat.get("role", ""))
	_valeur(role_, str(Role.libelle(role)) if not role.is_empty() else "—", Role.couleur(role) if not role.is_empty() else Charte.IVOIRE_3).name = "Transfert_accord_role"
	var montant := int(contrat.get("clauseMontant", 0)) if contrat.get("clauseMontant") is int or contrat.get("clauseMontant") is float else 0
	_valeur(clause, T.argent(montant) if montant > 0 else "Sans", Pieces.ORANGE if montant > 0 else Charte.IVOIRE_3).name = "Transfert_accord_clause"

static func _joker(app: Control, cadre: Control, fond: Control, a: Dictionary, accord: Dictionary, conclu: bool, engage: bool) -> void:
	var joker: Dictionary = a.joker
	var player_id := str(a.get("playerId", ""))
	var statut := str(a.get("statut", ""))
	fond.set_meta("joker", true)
	var h := _rangees(fond)
	var cases := _cases(fond, [["mail", "Contrat", 1.0], ["lock", "Fin de contrat", 1.0], ["arrow", "Arrivée", 1.0]], 0.0, h)
	var suite := _cases(fond, [["rating", LF.libelle("salaires_apres"), 1.0], ["people", "Effectif", 1.0]], h + ECART, h)
	_valeur(cases[0], Salary.exact(accord.get("salaire", 0))).name = "Transfert_accord_salaire"
	var fin := str(joker.get("fin", ""))
	_valeur(cases[1], fin.substr(8, 2) + "/" + fin.substr(5, 2) + "/" + fin.left(4)).name = "Transfert_accord_fin"
	if statut == "refuse":
		T.pastille(cases[2], 24, 100, "Refus de son club", Pieces.ROUGE, "glyphe:×", "Transfert_accord_refus_club")
	elif engage:
		_valeur(cases[2], "Immédiate", Pieces.TURQUOISE).name = "Transfert_accord_arrivee"
		_valeur(suite[0], LF.somme(float(accord.get("masseApres", 0)))).name = "Transfert_accord_masse_apres"
		if bool(joker.get("horsPlafond", false)): T.pastille(suite[0], 24, 170, "Hors plafond", Pieces.VERT, "shield", "Transfert_accord_hors_plafond")
		else: T.chiffre(suite[0], 26, 196, "▲ " + Salary.exact(float(accord.get("salaire", 0))), Pieces.ORANGE, 28, 300).name = "Transfert_accord_masse_delta"
		_effectif(app, suite[1], accord, a.get("joueur", {}), player_id)
	if statut == "refuse" or not engage:
		for vide: Control in ([suite[0], suite[1]] if statut == "refuse" else [cases[2], suite[0], suite[1]]): _valeur(vide, "—", Charte.IVOIRE_3)
	var id := str(a.get("id", ""))
	if conclu: _sorties(app, cadre, player_id)
	elif statut != "a_traiter": T.pied(app, cadre, "accord", func(): Pages.retour(app))
	else: _signer(app, cadre, id, "✓ Signer le joker")

static func _contrat(support: Control, accord: Dictionary, conclu: bool) -> void:
	_valeur(support, Salary.exact(accord.get("salaire", 0))).name = "Transfert_accord_salaire"
	var saisons := int(accord.get("saisons", 0))
	T.chiffre(support, 26, 196, str(saisons), Pieces.BLEU, 34, 30).name = "Transfert_accord_saisons"
	var mot := "saison%s" % ("s" if saisons > 1 else "")
	var fin: Variant = accord.get("fin")
	var duree := T.texte(support, 56, 194, mot, Charte.IVOIRE, 24, 0, HORIZONTAL_ALIGNMENT_LEFT, 600)
	var x_fin := 56.0 + duree.get_theme_font("font").get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, duree.get_theme_font_size("font_size")).x / C.density + 18.0
	if conclu and fin != null: T.texte(support, x_fin, 194, "jusqu’en " + G.contract_year(fin), Charte.IVOIRE, 24, _large(support) - x_fin - 18.0, HORIZONTAL_ALIGNMENT_LEFT, 600)

static func _arrivee(app: Control, support: Control, accord: Dictionary, conclu: bool, bilan: Dictionary) -> void:
	if conclu and not bilan.is_empty():
		_arrivee_apres_signature(support, bilan)
		return
	var arrivee := str(accord.get("arrivee", "immediate"))
	var immediate := arrivee == "immediate"
	_valeur(support, "Immédiate" if immediate else arrivee, Pieces.TURQUOISE if immediate else Pieces.ORANGE).name = "Transfert_accord_arrivee"
	if immediate: T.texte(support, 26, 194, T.date_courte(str(app.model.get("meta", {}).get("calendarToday", ""))), Charte.IVOIRE, 24, 200, HORIZONTAL_ALIGNMENT_LEFT, 600)

static func _arrivee_apres_signature(support: Control, bilan: Dictionary) -> void:
	var etat := str(bilan.get("etat", "historique"))
	var date: Variant = bilan.get("arrivee")
	var valeur := "Inconnue"
	var couleur: Color = Charte.IVOIRE_2
	if etat == "attente":
		var prevue: Variant = bilan.get("prevue")
		valeur = "Attendue" if prevue == null else Bilan.date_avec_annee(str(prevue))
		couleur = Pieces.ORANGE
		if prevue != null: T.pastille(support, 24, 170, "Attendu", Pieces.ORANGE, "clock", "Transfert_accord_attendu")
	elif etat == "annule":
		valeur = "Annulée"
		couleur = Pieces.ROUGE
	elif date != null:
		valeur = Bilan.date_avec_annee(str(date))
		couleur = Charte.IVOIRE
		if etat != "parti": T.pastille(support, 24, 170, "Dans l’effectif", Pieces.VERT, "check", "Transfert_accord_dans_effectif")
	_valeur(support, valeur, couleur).name = "Transfert_accord_arrivee"

static func _budget(_app: Control, support: Control, accord: Dictionary) -> void:
	var apres := int(accord.get("budgetApres", 0))
	var indemnite := int(accord.get("indemnite", 0))
	_valeur(support, T.argent(apres), Pieces.VERT if apres > 0 else Pieces.ROUGE).name = "Transfert_accord_budget_apres"
	var avant := T.chiffre_barre(support, 26, 194, T.argent(apres + indemnite), 24)
	avant.name = "Transfert_accord_budget_avant"
	var x := 26.0 + float(avant.get_meta("largeur", 120.0)) + 16.0
	T.chiffre(support, x, 194, "▼ " + T.argent(indemnite), Charte.PERTE, 26, _large(support) - x - 12.0).name = "Transfert_accord_budget_delta"

## `y` : décalage vertical du contenu (0 dans sa carte).
static func _masse(app: Control, support: Control, y: float, accord: Dictionary) -> void:
	var apres := float(accord.get("masseApres", 0))
	var ajout := float(accord.get("salaire", 0))
	var large := _large(support)
	var total_ := _valeur(support, LF.somme(apres))
	total_.name = "Transfert_accord_masse_apres"
	total_.position.y += C.px(y - 10.0)
	T.chiffre(support, 26, y + 162, "▲ " + Salary.exact(ajout), Pieces.ORANGE, 26, large - 44).name = "Transfert_accord_masse_delta"
	var finance: Dictionary = app.model.get("finance", {}) if app.model.get("finance") is Dictionary else {}
	var budget: Variant = finance.get("budget")
	var plafond_annuel: Variant = (budget as Dictionary).get("plafondSalarial") if budget is Dictionary else null
	if plafond_annuel is int or plafond_annuel is float:
		var plafond := float(plafond_annuel) / 52.0
		var total := maxf(plafond, apres) * 1.06
		var longueur := large - 52.0
		var barre := D.rect(support, Rect2(26, y + 180, longueur, 12), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		barre.name = "Transfert_accord_masse_barre"
		D.rect(barre, Rect2(0, 0, maxf(12.0, longueur * clampf(apres / total, 0.0, 1.0)), 12), Pieces.VERT if plafond >= apres else Pieces.ROUGE, Charte.RAYON_PILULE)
		T.texte(support, 26, y + 220, LF.libelle("plafond") + " " + LF.montant_ligue(plafond_annuel), Charte.IVOIRE_2, 19, longueur)

static func _ecarte(app: Control, support: Control, a: Dictionary) -> void:
	var r := T.rival_de(a)
	var nom := str(r.get("nom", ""))
	T.ecusson_lien(app, support, Rect2(26, 74, 78, 78), r.get("clubId"), nom, "Transfert_accord_ecarte_ecusson_%s" % str(r.get("clubId", "")))
	T.pastille(support, 24, 170, nom, Pieces.ROUGE, "glyphe:×", "Transfert_accord_ecarte_%s" % str(r.get("clubId", "")))

static func _effectif(app: Control, support: Control, _accord: Dictionary, joueur: Dictionary, player_id: String) -> void:
	var taille: int = (app.model.get("squad", []) as Array).size()
	var inclus := T.notre_joueur(app, player_id)
	var mot := str(taille + (0 if inclus else 1))
	_valeur(support, mot, Charte.IVOIRE, 120).name = "Transfert_accord_effectif_apres"
	T.chiffre(support, 26 + _mesure(mot, int(support.get_meta("corps", 50.0))) + 14, 128, "▲ 1", Pieces.VERT, 30, 100).name = "Transfert_accord_effectif_delta"
	var famille_joueur := famille(str(joueur.get("poste", "")))
	if famille_joueur.is_empty(): return
	var nombre := int(effectif_par_poste(app).get(famille_joueur, 0)) + (0 if inclus else 1)
	T.pastille(support, 24, 170, "%s %d" % [famille_joueur, nombre], Pieces.VERT, "", "Transfert_accord_poste_%s" % famille_joueur.validate_node_name())

static func _pied(app: Control, cadre: Control, a: Dictionary, accord: Dictionary, conclu: bool, id: String, player_id: String) -> void:
	if conclu: _sorties(app, cadre, player_id)
	elif str(a.get("statut", "")) != "a_traiter": T.pied(app, cadre, "accord", func(): Pages.retour(app))
	else: _signer(app, cadre, id, "✓ Signer · " + T.argent(accord.get("indemnite", 0)))

## Après la signature : la fiche de la recrue, puis le recrutement (bouton principal).
static func _sorties(app: Control, cadre: Control, player_id: String) -> void:
	T.pied(app, cadre, "accord", func(): Pages.retour(app))
	var droite := T.LARGEUR - 24.0 - 400.0
	T.doree(T.action(cadre, Rect2(droite, T.pied_y(), 400, 52), "Retour au recrutement →", "Transfert_accord_recrutement", func(): Pages.fermer(app)), 22)
	T.action(cadre, Rect2(droite - 320, T.pied_y(), 300, 52), "Voir la fiche", "Transfert_accord_fiche", func(): T.ouvrir_fiche(app, player_id))

static func _signer(app: Control, cadre: Control, id: String, libelle: String) -> void:
	var gauche := T.pied(app, cadre, "accord", func(): Pages.retour(app), func(): T.envoyer(app, "affaire_abandonner", {"id": id}))
	T.doree(T.action(cadre, Rect2(gauche - 500, T.pied_y(), 480, 52), libelle, "Transfert_accord_signer", func(): T.envoyer(app, "affaire_signer", {"id": id})))
