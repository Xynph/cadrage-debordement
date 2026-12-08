extends RefCounted
## Où arrive « Continuer » quand l'avance ordinaire se termine (décisions de Léo via le directeur, 30/11/2026) : comme dans Football
## Manager, selon l'actualité : Bureau (écran d'accueil, environ la moitié des arrivées) ou, quand quelque chose de NOUVEAU est
## VISIBLE ailleurs, l'écran concerné (Réception, Effectif, Recrutement, Finances, Compétitions et ses onglets, Calendrier,
## Centre de formation, Club), sur l'élément concerné.
##
## Ne passent JAMAIS par ici (`choisir` rend {} et la mécanique d'avant de main_moteur.gd / main_navigation.gd s'applique telle
## quelle) : les arrêts obligatoires (match, jour de match, rendez-vous, décision, entretien, calendrier modifié, avance
## refusée, match en cours ou à valider, courrier de match de sélection, fin de saison, conférence de presse) ET les arrêts
## imposés du moteur : courrier PRIORITAIRE (Réception) et arrêt d'information qui désigne un écran hors Réception
## (Composition à la veille d'un match, infirmerie, fiche…). Une offre reçue mène toujours à la page des offres du Recrutement.
##
## Tirage DÉTERMINISTE : la graine est faite de la sauvegarde (club, premier joueur) et de la date du calendrier ; même sauvegarde,
## même jour, même mémoire => même destination. Une fois sur `P_OCCASIONNEL` environ, et seulement s'il existe un écran occasionnel
## avec du neuf visible, on y va (choix pondéré) ; sinon le Bureau. Mémoire : le dernier écran où Continuer a mené et le nombre
## d'arrivées de suite au Bureau ; jamais deux fois de suite le même écran occasionnel, jamais trois Bureau d'affilée s'il existe un
## écran occasionnel.

const RevueDonnees = preload("res://ui/immersive08/revue_de_presse_donnees.gd")

## TABLE DES DESTINATIONS OCCASIONNELLES : l'unique endroit à modifier pour ajouter, retirer ou repondérer une destination ; le
## Bureau n'y figure pas (destination par défaut, `P_OCCASIONNEL` règle la part des autres écrans).
##  - route : écran de la coque (clé de `shell.gd`).
##  - cle : détecteur de nouveauté (`_neuf`) : ce que l'écran AFFICHE de neuf, jamais un changement invisible ; le nombre
##    de choses neuves (plafonné à 3) multiplie le poids.
##  - poids : poids de base du tirage ; plafond (facultatif) : plafond du multiplicateur de nouveautés (Réception : 1, pour ne pas écraser les autres).
##  - onglet : onglet à ouvrir dans Compétitions.
const DESTINATIONS := [
	{"route": "Réception", "cle": "courrier", "poids": 1, "plafond": 1},
	{"route": "Classements", "cle": "presse", "poids": 2, "onglet": "revue"},
	{"route": "Effectif", "cle": "effectif", "poids": 2},
	{"route": "Recrutement", "cle": "recrutement", "poids": 2},
	{"route": "Finances", "cle": "finances", "poids": 2},
	{"route": "Classements", "cle": "classements", "poids": 2, "onglet": "league"},
	{"route": "Classements", "cle": "monde", "poids": 2, "onglet": "monde"},
	{"route": "Calendrier", "cle": "calendrier", "poids": 2},
	{"route": "Centre", "cle": "formation", "poids": 2},
	{"route": "Club", "cle": "club", "poids": 1},
]

## Arrêts du moteur qui ne se détournent jamais (native/engine/continuer.cjs, STOPS[...].mandatory).
## « conference » et « invitation » : la conférence de presse rétablie (arrêt non sautable) ; le moteur ne les émet pas encore.
const OBLIGATOIRES := ["match", "rendez_vous", "decision", "conversation", "calendrier", "blocage", "limite", "arret", "conference", "invitation", "doublon"]
## Part des arrivées ordinaires (avec du neuf visible ailleurs) qui vont dans un écran occasionnel ; le reste, le Bureau.
const P_OCCASIONNEL := 0.65
const BUREAU := "Bureau"
const PLAFOND_NEUF := 3
const SUJET_POIDS := 3
## Écrans de courrier qu'on peut ouvrir sur L'ÉLÉMENT du courrier (champ `ecran` du courrier du club, club-mail.cjs) : une liste
## filtrée ou une fiche, jamais un écran général dont le contenu neuf n'est pas garanti (Presse, Club, Classements, Finances…).
const ECRANS_SUJET := ["infirmerie", "contrats", "fiche", "ventes"]
const META_DERNIER := "continuer_dernier_ecran"
const META_DERNIER_ONGLET := "continuer_dernier_onglet"
## Pourquoi Continuer est arrivé là au dernier clic : "obligatoire", "imposee" (écran du moteur) ou "libre" (Bureau ou tirage).
const META_RAISON := "continuer_raison"
## Nombre d'arrivées de suite au Bureau (mémoire anti-série).
const META_SERIE_BUREAU := "continuer_serie_bureau"
## Arrivées occasionnelles de la session (total et dont Réception) : la Réception ne dépasse pas `PART_RECEPTION_MAX` d'entre elles.
const META_OCC_TOTAL := "continuer_occasionnelles"
const META_OCC_RECEPTION := "continuer_occasionnelles_reception"
const PART_RECEPTION_MAX := 0.35
## Candidats du dernier tirage (routes) : lecture des tests et du diagnostic.
const META_CANDIDATS := "continuer_candidats"
## « Neuf depuis la dernière visite » : pour chaque détecteur, ce que l'écran montrait la dernière fois qu'on y est allé (clé -> extrait du
## modèle). Tant que l'écran n'est pas visité, ce qui a changé depuis reste du neuf ; une visite (Continuer ou le menu) le remet à zéro.
const META_VUS := "continuer_vus"

## Écran d'arrivée choisi, ou {} (mécanique d'avant : rester où l'on est, ou l'écran propre à l'arrêt).
## avant / apres : modèles avant et après l'avance ; dernier : route et éventuel onglet de l'arrivée précédente.
## Rend {"route": String, "cle": String, "onglet": String, "candidats": Array}.
static func choisir(avant: Dictionary, apres: Dictionary, reception_id: String, dernier: String, serie_bureau: int = 0, occasionnelles: int = 0, dont_reception: int = 0, vus: Dictionary = {}) -> Dictionary:
	if obligatoire(apres) or imposee(apres, reception_id): return {}
	var arret: Dictionary = _arret(apres)
	# Offre reçue pour un joueur : toujours le Recrutement, sur la page des offres (l'élément concerné), sans tirage.
	if str(arret.get("kind", "")) == "offre": return {"route": "Recrutement", "cle": "recrutement", "candidats": [{"route": "Recrutement", "cle": "recrutement", "poids": 1}]}
	var candidats: Array = []
	var articles_presse: Array = []
	for ligne: Dictionary in DESTINATIONS:
		# Neuf depuis la dernière visite de l'écran (à défaut, depuis l'avance précédente).
		var vue: Variant = vus.get(str(ligne.cle))
		var reference: Dictionary = vue if vue is Dictionary else avant
		var plafond := int(ligne.get("plafond", PLAFOND_NEUF))
		var neuf: int
		if ligne.cle == "presse":
			var lus := _articles_lus(vue, apres, avant)
			articles_presse = RevueDonnees.cles_du_journal(apres).filter(func(cle: String): return cle not in lus).slice(0, plafond)
			neuf = articles_presse.size()
		else:
			neuf = mini(_neuf(str(ligne.cle), reference, apres, arret, reception_id), plafond)
		if neuf <= 0: continue
		candidats.append({"route": str(ligne.route), "cle": str(ligne.cle), "poids": int(ligne.poids) * neuf, "onglet": str(ligne.get("onglet", ""))})
	# Sujet du courrier qui vient d'arriver : l'écran que ce courrier concerne (infirmerie, finances, presse…), par son propre champ
	# « ecran » ; jamais un écran de décision (négociation, prolongation, composition, préparation, vestiaire, tests).
	var sujet := _sujet(apres, arret)
	if not sujet.is_empty(): candidats.append({"route": str(sujet.route), "cle": "sujet", "poids": SUJET_POIDS, "ecran": str(sujet.ecran), "joueur": str(sujet.joueur)})
	# Mémoire : pas deux fois de suite le même écran occasionnel si un autre existe.
	dernier = destination(dernier)
	var occasionnels: Array = candidats
	if occasionnels.size() > 1:
		occasionnels = occasionnels.filter(func(c: Dictionary): return destination(str(c.route), str(c.get("onglet", ""))) != dernier)
	var base := graine(apres)
	# Jamais trois arrivées de suite au Bureau s'il existe un écran occasionnel : cette règle passe AVANT le plafond de la Réception.
	var force := serie_bureau >= 2 and not occasionnels.is_empty()
	# Réception : jamais tirée quand un autre écran a du neuf ; plafonnée à `PART_RECEPTION_MAX` des arrivées occasionnelles de la
	# session (sauf pour casser une série de Bureau).
	var autres: Array = occasionnels.filter(func(c: Dictionary): return str(c.route) != "Réception")
	if not autres.is_empty(): occasionnels = autres
	elif not force and float(dont_reception + 1) / float(occasionnelles + 1) > PART_RECEPTION_MAX: occasionnels = []
	# Par défaut le Bureau ; un écran occasionnel seulement avec du neuf visible, une fois sur `P_OCCASIONNEL` environ.
	if occasionnels.is_empty() or (not force and tirage_graine(base) >= P_OCCASIONNEL):
		return {"route": BUREAU, "cle": "bureau", "candidats": candidats}
	var premier: Dictionary = occasionnels[0]
	if occasionnels.size() == 1 and not force and destination(str(premier.route), str(premier.get("onglet", ""))) == dernier:
		return {"route": BUREAU, "cle": "bureau", "candidats": candidats}
	var total := 0
	for c: Dictionary in occasionnels: total += int(c.poids)
	var tirage := tirage_graine(base * 40503 + 977) * float(total)
	var cumul := 0.0
	var choix: Dictionary = occasionnels[occasionnels.size() - 1]
	for c: Dictionary in occasionnels:
		cumul += float(c.poids)
		if tirage < cumul:
			choix = c
			break
	var resultat := {"route": str(choix.route), "cle": str(choix.cle), "onglet": str(choix.get("onglet", "")), "candidats": candidats}
	if choix.cle == "presse": resultat["articles"] = articles_presse
	return resultat

## Vrai quand un arrêt obligatoire est en jeu : on garde alors la mécanique d'avant, sans détour.
static func obligatoire(apres: Dictionary) -> bool:
	var meta: Dictionary = apres.get("meta", {}) if apres.get("meta") is Dictionary else {}
	if meta.get("advanceUntilEvent") == null: return true
	var arret := _arret(apres)
	if arret.is_empty() or str(arret.get("kind", "")) in OBLIGATOIRES: return true
	if bool(meta.get("canAdvanceSeason", false)): return true
	var due: Variant = meta.get("decisionsDue")
	if due is Array and not due.is_empty(): return true
	var cadence: Variant = meta.get("calendarCadence")
	if cadence is Dictionary and not cadence.is_empty():
		if bool(cadence.get("matchReady", false)) or not bool(cadence.get("canAdvance", false)): return true
	var live: Variant = apres.get("live")
	if live is Dictionary and not live.is_empty(): return true
	return false

static func _arret(modele: Dictionary) -> Dictionary:
	var avance: Variant = modele.get("meta", {}).get("advanceUntilEvent")
	return avance.get("stop", {}) if avance is Dictionary and avance.get("stop") is Dictionary else {}

## Vrai quand le moteur impose l'écran d'arrivée : courrier PRIORITAIRE neuf (Réception) ou arrêt d'information qui désigne un
## écran hors Réception (Composition à la veille d'un match, infirmerie, fiche…). La mécanique d'avant s'applique alors, sans
## tirage ni mémoire anti-répétition. Les arrêts « À noter » et « Courrier » ordinaires ne sont PAS imposés.
static func imposee(apres: Dictionary, reception_id: String) -> bool:
	if not reception_id.is_empty(): return true
	var arret := _arret(apres)
	if str(arret.get("kind", "")) != "info": return false
	var ecran := str(arret.get("ecran", ""))
	return not ecran.is_empty() and ecran != "Réception"

## Nombre de choses neuves pour un détecteur, entre l'avance qui finit (avant -> apres).
static func _neuf(cle: String, avant: Dictionary, apres: Dictionary, arret: Dictionary, reception_id: String) -> int:
	var genre := str(arret.get("kind", ""))
	var type := str(arret.get("type", ""))
	var detail := str(arret.get("detail", "")).to_lower()
	match cle:
		# Réception : courrier affiché neuf (textes de la liste, avis de calendrier) ou arrêt « message » / « international ».
		"courrier":
			var n := _nouveaux_textes(avant.get("messages"), apres.get("messages"))
			n += _nouveaux_courriers(avant, apres)
			n += maxi(0, _taille(apres.get("calendarMail")) - _taille(avant.get("calendarMail")))
			if genre in ["message", "international", "a_noter"]: n += 1
			if genre == "info" and (str(arret.get("ecran", "")) == "Réception" or not str(arret.get("mail", "")).is_empty()): n += 1
			return n
		# Effectif : un joueur blessé ou revenu ; l'arrivée est la vue « infirmerie » (liste filtrée sur les blessés), où ces joueurs ressortent.
		"effectif":
			# Joueurs NOUVELLEMENT blessés et encore blessés : la vue infirmerie (liste filtrée sur les blessés) les montre ; un retour de
			# blessure ne laisserait qu'une liste vide.
			var n := _nouveaux_blesses(avant, apres)
			if genre == "blessure" and n == 0 and not _blesses(apres).is_empty(): n += 1
			return n
		# Recrutement : offre reçue, ou fenêtre des transferts ouverte ou fermée.
		"recrutement":
			var n := _offres_nouvelles(avant, apres)
			if _fenetre(avant) != _fenetre(apres): n += 1
			if genre == "offre" and n == 0: n += 1
			if genre == "a_noter" and "recrutement" in detail: n += 1
			return n
		# Finances : écritures neuves au journal du club.
		"finances":
			return maxi(0, _taille(apres.get("finance", {}).get("ledger")) - _taille(avant.get("finance", {}).get("ledger")))
		# Classements : seulement si un classement est ouvert (au moins un match joué) et que le tableau affiché a changé.
		"classements":
			var club: Variant = apres.get("club")
			if not club is Dictionary or not _classement_ouvert(club): return 0
			return 1 if _empreinte(_classement(avant)) != _empreinte(_classement(apres)) else 0
		# Centre de formation : résultats des matchs des jeunes (affichés par le Centre) changés.
		"formation":
			return 1 if _empreinte(avant.get("clubLife", {}).get("youthMatches", {}).get("results")) != _empreinte(apres.get("clubLife", {}).get("youthMatches", {}).get("results")) else 0
		# Compétitions › Dans le monde : transferts entre clubs adverses ou résultats des autres ligues neufs (le journal du monde).
		"monde":
			var n := 0
			if _empreinte(avant.get("monde", {}).get("transferts")) != _empreinte(apres.get("monde", {}).get("transferts")): n += 1
			if _empreinte(_resultats_ligues(avant)) != _empreinte(_resultats_ligues(apres)): n += 1
			return n
		# Calendrier : le prochain adversaire (l'affiche) vient de changer.
		"calendrier":
			var suivant_avant: Variant = avant.get("next")
			var suivant_apres: Variant = apres.get("next")
			if not suivant_apres is Dictionary or suivant_apres.is_empty(): return 0
			return 1 if _empreinte([suivant_avant.get("id"), suivant_avant.get("date")] if suivant_avant is Dictionary else null) != _empreinte([suivant_apres.get("id"), suivant_apres.get("date")]) else 0
		# Club : un suivi médical NEUF (la ligne « Cellule médicale » affiche le nombre de suivis) ; jamais « 0 suivi ».
		"club":
			return 1 if _taille(_suivis_medicaux(apres)) > _taille(_suivis_medicaux(avant)) else 0
	return 0

static func _suivis_medicaux(modele: Dictionary) -> Variant:
	return modele.get("clubLife", {}).get("clubSupport", {}).get("medical", {}).get("players")

## Classement visible : un tour de jeu au moins joué par le club (même règle que l'écran : « Pas encore de classement »).
static func _classement_ouvert(club: Dictionary) -> bool:
	if club.has("standingsOpen"): return bool(club.get("standingsOpen"))
	if club.has("played"): return int(club.get("played", 0)) > 0
	return true

## Tableau affiché : rang, points et matchs joués de chaque club de la division.
static func _classement(modele: Dictionary) -> Array:
	var out: Array = []
	var ligues: Variant = _lignes_classement(modele)
	if ligues is Array:
		for club: Variant in ligues:
			if club is Dictionary: out.append([club.get("id"), club.get("rank"), club.get("points"), club.get("played")])
	return out

static func _lignes_classement(modele: Dictionary) -> Variant:
	var ligues: Variant = modele.get("leagues")
	var division_club := str(modele.get("meta", {}).get("leagueId", ""))
	if ligues is Array:
		for division: Variant in ligues:
			if division is Dictionary and str(division.get("id", "")) == division_club: return division.get("rows", [])
	return modele.get("league")

## Écran concerné par le courrier de l'arrêt (champ `ecran` du courrier), ou {} : pas de courrier, écran absent ou de décision, affaire
## de transfert en cours (négociation).
static func _sujet(apres: Dictionary, arret: Dictionary) -> Dictionary:
	var id := str(arret.get("mail", ""))
	if id.is_empty(): return {}
	var courriers: Variant = apres.get("clubLife", {}).get("clubMail", {}).get("mails")
	if not courriers is Array: return {}
	for courrier: Variant in courriers:
		if not courrier is Dictionary or str(courrier.get("id", "")) != id: continue
		var ecran := str(courrier.get("ecran", ""))
		if ecran not in ECRANS_SUJET or courrier.get("affaireId") is String and not str(courrier.affaireId).is_empty(): return {}
		# L'infirmerie filtrée n'est montrée que si quelqu'un est blessé ; « ventes » que s'il y a des offres ou des mises en vente.
		if ecran == "infirmerie" and _blesses(apres).is_empty(): return {}
		return {"route": load("res://ui/club_mail.gd").route_of(ecran), "ecran": ecran, "joueur": str(courrier.get("joueur", "")) if courrier.get("joueur") is String else ""}
	return {}

## Courriers du club neufs (non lus) : identifiants absents du modèle d'avant.
static func _nouveaux_courriers(avant: Dictionary, apres: Dictionary) -> int:
	var courriers: Variant = apres.get("clubLife", {}).get("clubMail", {}).get("mails")
	if not courriers is Array: return 0
	var connus := {}
	var anciens: Variant = avant.get("clubLife", {}).get("clubMail", {}).get("mails")
	if anciens is Array:
		for courrier: Variant in anciens:
			if courrier is Dictionary: connus[str(courrier.get("id", ""))] = true
	var n := 0
	for courrier: Variant in courriers:
		if courrier is Dictionary and not connus.has(str(courrier.get("id", ""))) and str(courrier.get("status", "")) != "lu": n += 1
	return n

## Résultats des autres ligues (classements de `leagues`) : le journal du monde les affiche.
static func _resultats_ligues(modele: Dictionary) -> Array:
	var out: Array = []
	var ligues: Variant = modele.get("leagues")
	if ligues is Array:
		for ligue: Variant in ligues:
			if not ligue is Dictionary or not ligue.get("rows") is Array: continue
			var lignes: Array = []
			for club: Variant in ligue.rows:
				if club is Dictionary: lignes.append([club.get("id"), club.get("rank"), club.get("points")])
			out.append([ligue.get("id"), lignes])
	return out

static func _taille(valeur: Variant) -> int:
	return valeur.size() if valeur is Array or valeur is Dictionary else 0

static func _empreinte(valeur: Variant) -> String:
	return JSON.stringify(valeur).sha256_text() if valeur != null else ""

## Textes de `apres` absents de `avant` (le courrier du club arrive en fin de liste ; deux textes identiques comptent une fois).
static func _nouveaux_textes(avant: Variant, apres: Variant) -> int:
	if not apres is Array: return 0
	var connus := {}
	if avant is Array:
		for texte: Variant in avant: connus[str(texte)] = true
	var n := 0
	for texte: Variant in apres:
		if not connus.has(str(texte)): n += 1
	return n

static func _blesses(modele: Dictionary) -> Dictionary:
	var ids := {}
	var effectif: Variant = modele.get("squad")
	if effectif is Array:
		for joueur: Variant in effectif:
			if joueur is Dictionary and float(joueur.get("injury", 0)) > 0: ids[str(joueur.get("id", ""))] = true
	return ids

## Joueurs blessés dans `apres` et pas dans `avant`.
static func _nouveaux_blesses(avant: Dictionary, apres: Dictionary) -> int:
	var a := _blesses(avant)
	var n := 0
	for id: String in _blesses(apres):
		if not a.has(id): n += 1
	return n

static func _identifiants_offres(modele: Dictionary) -> Dictionary:
	var ids := {}
	var offres: Variant = modele.get("sales", {}).get("offers")
	if offres is Array:
		for offre: Variant in offres: ids[str(offre.get("id", offre)) if offre is Dictionary else str(offre)] = true
	return ids

static func _offres_nouvelles(avant: Dictionary, apres: Dictionary) -> int:
	var connues := _identifiants_offres(avant)
	var n := 0
	for id: String in _identifiants_offres(apres):
		if not connues.has(id): n += 1
	return n

static func _fenetre(modele: Dictionary) -> String:
	var fenetre: Variant = modele.get("sales", {}).get("window")
	return str(fenetre.get("open", "")) if fenetre is Dictionary else ""

## Graine : sauvegarde (club et premier joueur de l'effectif) + date du calendrier.
static func graine(modele: Dictionary) -> int:
	var effectif: Variant = modele.get("squad")
	var premier := str(effectif[0].get("id", "")) if effectif is Array and not effectif.is_empty() and effectif[0] is Dictionary else ""
	var texte := "%s|%s|%s" % [str(modele.get("club", {}).get("id", "")), premier, str(modele.get("meta", {}).get("calendarToday", ""))]
	return ("0x" + texte.sha256_text().substr(0, 8)).hex_to_int()

## Nombre dans [0, 1) tiré de la graine seule (même graine, même nombre).
static func tirage_graine(valeur: int) -> float:
	return float(posmod(valeur, 4294967296)) / 4294967296.0

# ---------------------------------------------------------------------------------------------------------------------
# Côté coque (main_moteur.gd) : applique le choix à l'application.

static func reinitialiser(app: Control) -> void:
	for cle: String in [META_DERNIER, META_DERNIER_ONGLET, META_RAISON, META_SERIE_BUREAU, META_OCC_TOTAL, META_OCC_RECEPTION, META_CANDIDATS, META_VUS]:
		if app.has_meta(cle): app.remove_meta(cle)
	var revue: Variant = app.management_ui.get("revue")
	if revue is Dictionary:
		revue.erase("articles_arrivee")
		revue.erase("date_arrivee")

## Extrait du modèle que lit le détecteur `cle` (ce que son écran montre) : référence « vue » à garder.
static func projection(cle: String, modele: Dictionary) -> Dictionary:
	var vie: Dictionary = modele.get("clubLife", {}) if modele.get("clubLife") is Dictionary else {}
	match cle:
		"courrier": return {"messages": modele.get("messages"), "calendarMail": modele.get("calendarMail"), "clubLife": {"clubMail": vie.get("clubMail")}}
		"presse": return {"articles": RevueDonnees.cles_du_journal(modele)}
		"effectif": return {"squad": modele.get("squad")}
		"recrutement": return {"sales": modele.get("sales")}
		"finances": return {"finance": {"ledger": modele.get("finance", {}).get("ledger")}}
		"classements": return {"league": _lignes_classement(modele), "club": modele.get("club")}
		"monde": return {"monde": {"transferts": modele.get("monde", {}).get("transferts")}, "leagues": modele.get("leagues")}
		"calendrier": return {"next": modele.get("next")}
		"formation": return {"clubLife": {"youthMatches": vie.get("youthMatches")}}
		"club": return {"clubLife": {"clubSupport": vie.get("clubSupport")}}
	return {}

static func _vus(app: Control) -> Dictionary:
	var memoire: Variant = app.get_meta(META_VUS, {})
	return memoire if memoire is Dictionary else {}

## Les onglets de Compétitions précisent leur identité une fois construits. Le Journal fournit ses articles affichés.
static func marquer_vu(app: Control, route: String, onglet: String = "") -> void:
	var vus := _vus(app)
	for ligne: Dictionary in DESTINATIONS:
		if str(ligne.route) == route and ligne.cle != "presse" and str(ligne.get("onglet", "")) == onglet:
			vus[str(ligne.cle)] = projection(str(ligne.cle), app.model)
			app.set_meta(META_VUS, vus)

static func marquer_classement(app: Control, division: String, lignes: Array) -> void:
	var vus := _vus(app)
	var division_club := str(app.model.get("meta", {}).get("leagueId", "elite"))
	var cle := "classements" if division == division_club else "classements/" + division
	vus[cle] = {"league": lignes, "club": app.model.get("club")}
	app.set_meta(META_VUS, vus)

## Avant la mémoire par article, la lecture gardait les résultats du journal de la division.
static func _anciens_resultats(vue: Variant) -> Variant:
	if not vue is Dictionary: return null
	var vie: Variant = vue.get("clubLife")
	var presse: Variant = vie.get("press") if vie is Dictionary else null
	var journal: Variant = presse.get("journal") if presse is Dictionary else null
	var divisions: Variant = journal.get("divisions") if journal is Dictionary else null
	if not divisions is Array: return null
	var meta: Variant = vue.get("meta")
	var id := str(meta.get("leagueId", "")) if meta is Dictionary else ""
	var division: Dictionary = {}
	for entree: Variant in divisions:
		if not entree is Dictionary: continue
		if division.is_empty(): division = entree
		if str(entree.get("id", "")) == id:
			division = entree
			break
	var resultats: Variant = division.get("results")
	return resultats if resultats is Array else []

static func _articles_lus(vue: Variant, modele: Dictionary, avant: Dictionary = {}) -> Array:
	var articles: Variant = vue.get("articles") if vue is Dictionary else null
	if articles is Array: return articles
	var resultats: Variant = _anciens_resultats(vue)
	# Sans lecture enregistrée : le numéro d'avant, hors compte rendu provisoire jamais affiché.
	if not resultats is Array: return RevueDonnees.cles_du_journal(avant, false, true)
	# Pour les autres titres, le numéro d'avant l'avance reste le repère pendant le choix.
	return RevueDonnees.cles_resultats_lus(modele, resultats) + RevueDonnees.cles_du_journal(avant, true)

static func marquer_journal(app: Control, articles: Array, eligibles: Array) -> void:
	if articles.is_empty(): return
	var vus := _vus(app)
	var precedents := _articles_lus(vus.get("presse"), app.model)
	var lus := RevueDonnees.cles_articles(articles)
	for cle: Variant in precedents:
		if cle in eligibles and cle not in lus: lus.append(cle)
	vus.presse = {"articles": lus}
	app.set_meta(META_VUS, vus)

static func destination(route: String, onglet: String = "") -> String:
	if route == "Presse": return "Classements/revue"
	if route == "Classements": return route + "/" + ("league" if onglet.is_empty() else onglet)
	return route

static func memoriser_destination(app: Control, route: String) -> void:
	if route == "Presse":
		app.set_meta(META_DERNIER, "Classements")
		app.set_meta(META_DERNIER_ONGLET, "revue")
		return
	app.set_meta(META_DERNIER, route)
	var competition: Variant = app.management_ui.get("competition")
	var onglet := str(competition.get("tab", "league")) if route == "Classements" and competition is Dictionary else ""
	app.set_meta(META_DERNIER_ONGLET, onglet)

## Raison de l'arrivée de ce clic, mise à jour à TOUS les arrêts : "obligatoire", "imposee" (écran du moteur) ou "libre" (Bureau ou tirage).
static func raison(apres: Dictionary, reception_id: String) -> String:
	if obligatoire(apres): return "obligatoire"
	return "imposee" if imposee(apres, reception_id) or str(_arret(apres).get("kind", "")) == "offre" else "libre"

## Appelé à la réponse de « Continuer » (avance ordinaire seulement). Rend {"route", "oublier"} (écran où arriver ; `oublier` :
## refermer d'abord les sous-pages mémorisées) ou {} (mécanique d'avant : rester où l'on est, ou l'écran imposé par le moteur).
## `avant` : modèle d'avant la réponse ; `apres` : modèle reçu ; `reception_id` : courrier prioritaire neuf, s'il y en a un.
static func arrivee(app: Control, avant: Dictionary, apres: Dictionary, reception_id: String) -> Dictionary:
	if not app._has_career(): return {}
	var Immersive = load("res://ui/immersive08/shell.gd")
	if Immersive.Selections.nation_only(apres) or not Immersive.Selections.current_fixture(apres).is_empty(): return {}
	# Jamais d'interruption d'une scène plein écran en cours (réunion, vestiaire, entretien, match).
	var directeur: Variant = app.get("contextual_director")
	if is_instance_valid(directeur) and (directeur.active() or directeur.active_meeting() or directeur.match_immersed()): return {}
	if app.route in ["Match", "Accueil", "Création"]: return {}
	var dernier := destination(str(app.get_meta(META_DERNIER, "")), str(app.get_meta(META_DERNIER_ONGLET, "")))
	var choix := choisir(avant, apres, reception_id, dernier, int(app.get_meta(META_SERIE_BUREAU, 0)), int(app.get_meta(META_OCC_TOTAL, 0)), int(app.get_meta(META_OCC_RECEPTION, 0)), _vus(app))
	if choix.is_empty(): return {}
	app.set_meta(META_CANDIDATS, Array(choix.get("candidats", [])).map(func(c: Dictionary): return str(c.route) + ("/" + str(c.cle) if str(c.cle) != str(c.route).to_lower() else "")))
	var route := str(choix.route)
	var oublier := true
	if str(choix.cle) == "bureau":
		pass
	elif route == "Classements":
		var onglet := str(choix.get("onglet", ""))
		if onglet == "revue": load("res://ui/immersive08/revue_de_presse.gd").preparer_arrivee(app, choix.articles)
		else:
			if not app.management_ui.get("competition") is Dictionary: app.management_ui.competition = {}
			app.management_ui.competition.tab = onglet
			if onglet == "league": app.table_division = str(apres.get("meta", {}).get("leagueId", "elite"))
	elif route == "Réception":
		app._reset_reception(str(_arret(apres).get("mail", "")))
	elif str(choix.cle) == "sujet":
		# L'élément concerné par le courrier : infirmerie filtrée, fiche du joueur, page des ventes…
		var cible := {}
		for candidat: Dictionary in choix.candidats:
			if str(candidat.cle) == "sujet": cible = candidat
		route = load("res://ui/club_mail.gd").prepare(app, str(cible.ecran), str(cible.joueur), false)
		if route.is_empty(): route = app.route
		oublier = false
	elif route == "Effectif" and not _blesses(apres).is_empty():
		# L'élément concerné : l'infirmerie (liste filtrée sur les blessés), pas la liste entière.
		route = load("res://ui/club_mail.gd").prepare(app, "infirmerie", "", false)
		oublier = false
	elif route == "Recrutement" and (_offres_nouvelles(avant, apres) > 0 or str(_arret(apres).get("kind", "")) == "offre"):
		# L'offre reçue : la page des ventes du Recrutement, pas sa liste d'accueil.
		route = load("res://ui/club_mail.gd").prepare(app, "ventes", "", false)
		oublier = false
	# Arrivée occasionnelle tirée : comptée pour le plafond de la Réception (la page des offres d'une offre reçue n'est pas un tirage).
	if str(choix.cle) != "bureau" and str(_arret(apres).get("kind", "")) != "offre":
		app.set_meta(META_OCC_TOTAL, int(app.get_meta(META_OCC_TOTAL, 0)) + 1)
		if route == "Réception": app.set_meta(META_OCC_RECEPTION, int(app.get_meta(META_OCC_RECEPTION, 0)) + 1)
	# Les onglets de Compétitions enregistrent leur lecture au rendu.
	if str(choix.cle) != "bureau" and route != "Classements":
		var vus := _vus(app)
		for candidat: Dictionary in choix.candidats:
			if candidat.cle == choix.cle or candidat.route == choix.route:
				vus[str(candidat.cle)] = projection(str(candidat.cle), apres)
		app.set_meta(META_VUS, vus)
	memoriser_destination(app, route)
	app.set_meta(META_SERIE_BUREAU, int(app.get_meta(META_SERIE_BUREAU, 0)) + 1 if route == BUREAU else 0)
	return {"route": route, "oublier": oublier}
