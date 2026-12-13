extends RefCounted

const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const PersonName = preload("res://ui/person_name.gd")
const POSTES := ["Pilier gauche", "Talonneur", "Pilier droit"]
const DEBUT := 275.0
const LARGEUR := 467.0
const STATUT_Y := 564.0
const STATUT_LIGNE := 27.0

static func hauteur(donnees: Dictionary) -> float:
	var lignes := maxi(donnees.get("releases", []).size(), donnees.get("medical", []).size())
	lignes = maxi(lignes, donnees.get("fatigue", []).size())
	return STATUT_Y + STATUT_LIGNE * maxi(1, lignes) + 22.0

static func build(app: Control, bloc: Control, donnees: Dictionary, revoir: Callable) -> void:
	var joueurs := {}
	for joueur: Dictionary in app.model.get("squad", []):
		joueurs[joueur.id] = str(joueur.get("name", ""))
	var calendrier := {}
	for match_: Dictionary in app.model.get("calendar", []):
		calendrier[match_.id] = match_
	for i in POSTES.size():
		D.text(bloc, 24, 171 + i * 99.0, POSTES[i], 28, Charte.IVOIRE, 700, 228)
	var aujourd_hui := str(donnees.get("today", ""))
	var matchs: Array = donnees.get("games", [])
	_colonne(bloc, 0, "Aujourd’hui", _date(aujourd_hui), donnees.get("current", []), joueurs)
	for i in 3:
		if i >= matchs.size():
			_colonne(bloc, i + 1, "Match %d" % (i + 1), "Affiche encore inconnue", [], joueurs)
			continue
		var prochain: Dictionary = matchs[i]
		var affiche: Dictionary = calendrier.get(prochain.id, {})
		var adversaire: Dictionary = affiche.get("home", {})
		if adversaire.get("id") != prochain.opponentId:
			adversaire = affiche.get("away", {})
		var competition := str(affiche.get("label", "")).get_slice(" · ", 0)
		var details := "%s · %s" % [_date(str(prochain.date)), competition]
		if affiche.get("dateSource") == "published-provisional":
			details += " (provisoire)"
		_colonne(bloc, i + 1, G.club_name(adversaire), details, prochain.positions, joueurs)
	D.text(bloc, 24, 110, "Couverture possible avec l’effectif actuel · les futures convocations peuvent la modifier.", 23, Charte.IVOIRE_2, 500, 2176)
	var conseil: Variant = donnees.get("advice")
	var poste := 1
	var texte := "Comparer les candidats au poste de pilier gauche"
	if conseil is Dictionary:
		poste = int(conseil.position)
		if conseil.kind == "rest":
			texte = "Faire souffler %s ? Compare les candidats." % _nom(joueurs, conseil.id)
		else:
			texte = "Couverture courte · vérifie les candidats au poste de %s" % POSTES[poste - 1].to_lower()
	Kit.lien(bloc, Rect2(24, 444, 0, 40), texte + " →", func(): revoir.call(poste), "TacticsRotationCandidates", 24)
	_statuts(bloc, donnees, joueurs, aujourd_hui)

static func _colonne(bloc: Control, index: int, titre: String, date: String, lignes: Array, joueurs: Dictionary) -> void:
	var x := DEBUT + index * (LARGEUR + 15.0)
	var titre_label := D.text(bloc, x, 47, titre, 31, Charte.IVOIRE, 700, LARGEUR)
	titre_label.name = "TacticsRotationHeading%d" % index
	D.text(bloc, x, 79, date, 23, Charte.IVOIRE_2, 500, LARGEUR).name = "TacticsRotationDate%d" % index
	for i in lignes.size():
		var ligne: Dictionary = lignes[i]
		var y := 132.0 + i * 99.0
		var carte := D.rect(bloc, Rect2(x, y, LARGEUR, 88), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		carte.name = "TacticsRotation_%d_%d" % [index, int(ligne.position)]
		var titulaire := _nom(joueurs, ligne.starter)
		var remplacant := _nom(joueurs, ligne.reserve)
		D.text(carte, 14, 30, "XV  ·  " + titulaire, 27, Charte.IVOIRE if ligne.starter != null else Charte.INTENSIF, 600, LARGEUR - 28).name = "Titulaire"
		D.text(carte, 14, 55, "Banc  ·  " + remplacant, 25, Charte.IVOIRE if ligne.reserve != null else Charte.INTENSIF, 500, LARGEUR - 28).name = "Remplacant"
		if index == 0 and (ligne.selectedStarter != ligne.starter or ligne.selectedReserve != ligne.reserve):
			var feuille := "Feuille · %s / %s" % [_nom(joueurs, ligne.selectedStarter), _nom(joueurs, ligne.selectedReserve)]
			D.text(carte, 14, 77, feuille, 18, Charte.IVOIRE_2, 500, LARGEUR - 28)

static func _statuts(bloc: Control, donnees: Dictionary, joueurs: Dictionary, aujourd_hui: String) -> void:
	var releases: Array = donnees.get("releases", [])
	var medical: Array = donnees.get("medical", [])
	var fatigue: Array = donnees.get("fatigue", [])
	var absences: Array[String] = []
	for sortie: Dictionary in releases:
		var jours: Array[String] = []
		for date: String in sortie.dates:
			jours.append("ce jour" if date == aujourd_hui else _date(date))
		var retour := "retour selon le parcours" if sortie.returnDate == null else "retour le " + _date(str(sortie.returnDate))
		absences.append("%s · %s · %s" % [_nom(joueurs, sortie.id), ", ".join(jours), retour])
	var incertains: Array[String] = []
	for indisponible: Dictionary in medical:
		var cause := "blessure" if indisponible.kind == "injury" else "suspension"
		incertains.append("%s · %s · retour à confirmer" % [_nom(joueurs, indisponible.id), cause])
	var charges: Array[String] = []
	for id: Variant in fatigue:
		charges.append(_nom(joueurs, id))
	_statut(bloc, 24, "Absences confirmées en sélection", absences, "Aucune aux dates affichées")
	_statut(bloc, 878, "Retours à confirmer", incertains, "Aucun signalé")
	_statut(bloc, 1600, "Fatigue actuelle", charges, "Aucune alerte")

static func _statut(bloc: Control, x: float, titre: String, lignes: Array[String], vide: String) -> void:
	var largeur := 830.0 if x == 24.0 else 620.0
	D.text(bloc, x, 530, titre, 26, Charte.IVOIRE, 700, largeur)
	if lignes.is_empty():
		D.text(bloc, x, STATUT_Y, vide, 22, Charte.IVOIRE_2, 500, largeur)
		return
	for i in lignes.size():
		D.text(bloc, x, STATUT_Y + STATUT_LIGNE * i, lignes[i], 22, Charte.IVOIRE_2, 500, largeur)

static func _nom(joueurs: Dictionary, id: Variant) -> String:
	var nom := str(joueurs.get(id, ""))
	return "Place non couverte" if nom.is_empty() else PersonName.initial_and_surname(nom)

static func _date(valeur: String) -> String:
	return valeur.substr(8, 2) + "/" + valeur.substr(5, 2) if valeur.length() == 10 else "Date inconnue"
