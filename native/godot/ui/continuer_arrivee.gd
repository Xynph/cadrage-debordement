extends RefCounted
## Où arrive « Continuer » quand l'avance ordinaire se termine (décision de Léo via le directeur, 30/11/2026) :
## un écran choisi parmi ceux où il y a du NOUVEAU depuis l'avance qui vient de finir, jamais un écran sans rien de neuf.
##
## Les arrêts obligatoires (match, jour de match, rendez-vous, décision, entretien, calendrier modifié, avance refusée,
## match en cours ou à valider, courrier de match de sélection, fin de saison) ne passent JAMAIS par ici : `choisir`
## rend {} et la mécanique d'avant (main_moteur.gd, main_navigation.gd) s'applique telle quelle.
##
## Choix pondéré et DÉTERMINISTE : la graine est faite de la sauvegarde (club, premier joueur) et de la date du calendrier ;
## même sauvegarde, même jour, même mémoire => même destination. Mémoire : le dernier écran où Continuer a mené
## (jamais deux fois de suite au même endroit si un autre candidat existe). Rien de neuf => {} (on reste où l'on est).

## TABLE DES DESTINATIONS : l'unique endroit à modifier pour ajouter, retirer ou repondérer une destination.
##  - route : écran de la coque (clé de `shell.gd`) ; "@arret" = l'écran que le moteur désigne pour l'arrêt (ex. Composition à la
##    veille d'un match), seulement s'il existe ; une destination sans route valable est ignorée.
##  - cle : détecteur de nouveauté (`_neuf`) ; le nombre de choses neuves (plafonné à 3) multiplie le poids.
##  - poids : poids de base du tirage.
## Revue de presse : l'onglet « Revue de presse » de Compétitions remplacera l'écran « Presse » ; ce jour-là, changer
## uniquement la route de la ligne « presse » (et l'onglet à ouvrir si besoin).
const DESTINATIONS := [
	{"route": "Réception", "cle": "courrier", "poids": 3},
	{"route": "Presse", "cle": "presse", "poids": 2},
	{"route": "Effectif", "cle": "effectif", "poids": 2},
	{"route": "Recrutement", "cle": "recrutement", "poids": 2},
	{"route": "Finances", "cle": "finances", "poids": 2},
	{"route": "Classements", "cle": "classements", "poids": 2},
	{"route": "Formation", "cle": "formation", "poids": 2},
	{"route": "Club", "cle": "club", "poids": 1},
	{"route": "Bureau", "cle": "bureau", "poids": 1},
	{"route": "@arret", "cle": "arret", "poids": 3},
]

## Arrêts du moteur qui ne se détournent jamais (native/engine/continuer.cjs, STOPS[...].mandatory).
const OBLIGATOIRES := ["match", "rendez_vous", "decision", "conversation", "calendrier", "blocage", "limite", "arret"]
const PLAFOND_NEUF := 3
const META_DERNIER := "continuer_dernier_ecran"

## Écran d'arrivée choisi, ou {} (mécanique d'avant : rester où l'on est, ou l'écran propre à l'arrêt).
## avant / apres : modèles avant et après l'avance ; dernier : écran précédent de Continuer ("" au début).
## Rend {"route": String, "cle": String, "candidats": Array} ; la route peut être "@arret".
static func choisir(avant: Dictionary, apres: Dictionary, reception_id: String, dernier: String) -> Dictionary:
	if obligatoire(apres): return {}
	var arret: Dictionary = _arret(apres)
	var candidats: Array = []
	for ligne: Dictionary in DESTINATIONS:
		var neuf := mini(_neuf(str(ligne.cle), avant, apres, arret, reception_id), PLAFOND_NEUF)
		if neuf <= 0: continue
		if str(ligne.route) == "@arret" and _ecran_arret(arret).is_empty(): continue
		candidats.append({"route": str(ligne.route), "cle": str(ligne.cle), "poids": int(ligne.poids) * neuf})
	# Mémoire : pas deux fois de suite au même endroit si un autre candidat existe.
	if candidats.size() > 1: candidats = candidats.filter(func(c: Dictionary): return str(c.route) != dernier)
	if candidats.is_empty(): return {}
	var total := 0
	for c: Dictionary in candidats: total += int(c.poids)
	var tirage := tirage_graine(graine(apres)) * float(total)
	var cumul := 0.0
	var choix: Dictionary = candidats[candidats.size() - 1]
	for c: Dictionary in candidats:
		cumul += float(c.poids)
		if tirage < cumul:
			choix = c
			break
	return {"route": str(choix.route), "cle": str(choix.cle), "candidats": candidats}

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

## Écran que le moteur désigne pour un arrêt informatif, hors Réception (traitée à part) ; "" sinon.
static func _ecran_arret(arret: Dictionary) -> String:
	if str(arret.get("kind", "")) != "info": return ""
	var ecran := str(arret.get("ecran", ""))
	return "" if ecran == "Réception" else ecran

## Nombre de choses neuves pour un détecteur, entre l'avance qui finit (avant -> apres).
static func _neuf(cle: String, avant: Dictionary, apres: Dictionary, arret: Dictionary, reception_id: String) -> int:
	var genre := str(arret.get("kind", ""))
	var type := str(arret.get("type", ""))
	match cle:
		"courrier":
			var n := 0
			if not reception_id.is_empty(): n += 1
			n += _nouveaux_textes(avant.get("messages"), apres.get("messages"))
			n += maxi(0, _taille(apres.get("calendarMail")) - _taille(avant.get("calendarMail")))
			if genre in ["message", "a_noter", "international"]: n += 1
			if genre == "info" and (str(arret.get("ecran", "")) == "Réception" or not str(arret.get("mail", "")).is_empty()): n += 1
			return n
		"presse":
			var n := 0
			if _empreinte(_presse(avant, "journal")) != _empreinte(_presse(apres, "journal")): n += 1
			n += maxi(0, _taille(_presse(apres, "history")) - _taille(_presse(avant, "history")))
			if _empreinte(_presse(avant, "lastOutcome")) != _empreinte(_presse(apres, "lastOutcome")): n += 1
			return n
		"effectif":
			var n := _ecart_blesses(avant, apres)
			if genre in ["blessure", "effectif"] or type == "medical": n += 1
			return n
		"recrutement":
			var n := _offres_nouvelles(avant, apres)
			if genre in ["offre", "marche"] or type in ["mercato", "recruteur"]: n += 1
			if _fenetre(avant) != _fenetre(apres): n += 1
			return n
		"finances":
			return maxi(0, _taille(apres.get("finance", {}).get("ledger")) - _taille(avant.get("finance", {}).get("ledger")))
		"classements":
			var n := 0
			if _taille(apres.get("history")) > _taille(avant.get("history")): n += 1
			if type in ["lendemain", "fin_phase", "mi_saison"]: n += 1
			return n
		"formation":
			var n := 0
			for section: String in ["youthMatches", "academyIntake"]:
				if _empreinte(avant.get("clubLife", {}).get(section)) != _empreinte(apres.get("clubLife", {}).get(section)): n += 1
			return n
		"club":
			var n := 0
			if _empreinte(avant.get("clubLife", {}).get("clubSupport")) != _empreinte(apres.get("clubLife", {}).get("clubSupport")): n += 1
			if _empreinte(avant.get("staff")) != _empreinte(apres.get("staff")): n += 1
			return n
		"bureau":
			return 1 if genre in ["reprise", "ouverture", "fatigue"] else 0
		"arret":
			return 1
	return 0

static func _presse(modele: Dictionary, section: String) -> Variant:
	return modele.get("clubLife", {}).get("press", {}).get(section)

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

## Joueurs blessés ou revenus entre les deux modèles.
static func _ecart_blesses(avant: Dictionary, apres: Dictionary) -> int:
	var a := _blesses(avant)
	var b := _blesses(apres)
	var n := 0
	for id: String in b:
		if not a.has(id): n += 1
	for id: String in a:
		if not b.has(id): n += 1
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

## Appelé à la réponse de « Continuer » (avance ordinaire seulement). Rend {"route", "oublier"} (écran où arriver ; `oublier` :
## refermer d'abord les sous-pages mémorisées) ou {} (mécanique d'avant).
## `avant` : modèle d'avant la réponse ; `apres` : modèle reçu ; `reception_id` : courrier prioritaire neuf, s'il y en a un.
static func arrivee(app: Control, avant: Dictionary, apres: Dictionary, reception_id: String) -> Dictionary:
	if not app._has_career(): return {}
	var Immersive = load("res://ui/immersive08/shell.gd")
	if Immersive.Selections.nation_only(apres) or not Immersive.Selections.current_fixture(apres).is_empty(): return {}
	# Jamais d'interruption d'une scène plein écran en cours (réunion, vestiaire, entretien, match).
	var directeur: Variant = app.get("contextual_director")
	if is_instance_valid(directeur) and (directeur.active() or directeur.active_meeting() or directeur.match_immersed()): return {}
	if app.route in ["Match", "Accueil", "Création"]: return {}
	var dernier := str(app.get_meta(META_DERNIER, ""))
	var choix := choisir(avant, apres, reception_id, dernier)
	if choix.is_empty(): return {}
	var route := str(choix.route)
	var oublier := true
	if route == "@arret":
		# L'écran du moteur prépare son propre état (joueur choisi, offre ouverte) : on ne le referme pas.
		route = load("res://ui/club_mail.gd").stop_route(app, _arret(apres))
		if route.is_empty(): return {}
		oublier = false
	elif route == "Réception":
		app._reset_reception(reception_id if not reception_id.is_empty() else str(_arret(apres).get("mail", "")))
	app.set_meta(META_DERNIER, route)
	return {"route": route, "oublier": oublier}
