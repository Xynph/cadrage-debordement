extends RefCounted
## Composition › Rotation première ligne : qui tient les trois postes aujourd'hui et aux trois prochains matchs. Une carte par
## poste et par date (visages du titulaire et du banc, lien vers la fiche), la condition du jour seulement (celle d'un match à venir
## n'est pas connue), ce qui change par rapport à aujourd'hui en doré ; dessous, le conseil, les sélections, les retours, la fatigue.
## Lecture seule de `selection.frontRowRotation` (native/engine/rotation-premiere-ligne.cjs).
const C = preload("res://ui/immersive08/components.gd")
const Esp = preload("res://ui/espacements.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const B = preload("res://ui/immersive08/recrutement_briques.gd")
const Vides = preload("res://ui/immersive08/recrutement_etats_vides.gd")
const Visages = preload("res://ui/immersive08/tactics_visages.gd")
const Visuel = preload("res://ui/immersive08/centre_visuel.gd")
const Prochain = preload("res://ui/immersive08/prochain_match.gd")
const TrainingVisuels = preload("res://ui/contextual/training_visuels.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const PersonName = preload("res://ui/person_name.gd")
const POSTES := ["Pilier gauche", "Talonneur", "Pilier droit"]
const DEBUT := 236.0
const LARGEUR := 485.0
const PAS_X := 501.0
const HAUT := 120.0
const LIGNE := 222.0
const BAS := HAUT + 3 * (LIGNE + Esp.CARTE) + 4.0
const PERSONNE := 72.0
const TUILE := 541.0

static func _personnes(donnees: Dictionary) -> int:
	return maxi(maxi(donnees.get("releases", []).size(), donnees.get("medical", []).size()), donnees.get("fatigue", []).size())

static func _haut_tuiles(donnees: Dictionary) -> float:
	return maxf(208.0, 76.0 + PERSONNE * _personnes(donnees))

static func hauteur(donnees: Dictionary) -> float:
	return BAS + _haut_tuiles(donnees) + Esp.BORD

static func build(app: Control, bloc: Control, donnees: Dictionary, revoir: Callable) -> void:
	var joueurs := {}
	for joueur: Dictionary in app.model.get("squad", []): joueurs[joueur.id] = joueur
	var calendrier := {}
	for match_: Dictionary in app.model.get("calendar", []): calendrier[match_.id] = match_
	for i in POSTES.size():
		var y := HAUT + i * (LIGNE + Esp.CARTE)
		Visages.maillot(app.model, bloc, Rect2(50, y + 14, 136, 136), i + 1)
		B.texte(bloc, 118, y + 190, POSTES[i], 27, Charte.IVOIRE, 700, 212, HORIZONTAL_ALIGNMENT_CENTER)
	var aujourd_hui := str(donnees.get("today", ""))
	var matchs: Array = donnees.get("games", [])
	var actuel: Array = donnees.get("current", [])
	_colonne(app, bloc, 0, "Aujourd’hui", _date(aujourd_hui), app.model.get("club", {}), actuel, actuel, joueurs)
	for i in 3:
		if i >= matchs.size():
			_colonne(app, bloc, i + 1, "Match %d" % (i + 1), "Affiche encore inconnue", {}, [], actuel, joueurs)
			continue
		var prochain: Dictionary = matchs[i]
		var affiche: Dictionary = calendrier.get(prochain.id, {})
		var adversaire: Dictionary = affiche.get("home", {})
		if adversaire.get("id") != prochain.opponentId: adversaire = affiche.get("away", {})
		var details := "%s · %s" % [_date(str(prochain.date)), str(affiche.get("label", "")).get_slice(" · ", 0)]
		if affiche.get("dateSource") == "published-provisional": details += " (provisoire)"
		_colonne(app, bloc, i + 1, G.club_name(adversaire), details, adversaire, prochain.positions, actuel, joueurs)
	_conseil(app, bloc, donnees, joueurs, revoir)
	_statuts(app, bloc, donnees, joueurs, aujourd_hui)

static func _colonne(app: Control, bloc: Control, index: int, titre: String, date: String, club: Dictionary, lignes: Array, actuel: Array, joueurs: Dictionary) -> void:
	var x := DEBUT + index * PAS_X
	if not club.is_empty(): Prochain._crest(bloc, club, Rect2(x, 26, 68, 68))
	var xt := x + 84.0 if not club.is_empty() else x
	Visages.serrer(B.texte(bloc, xt, 58, titre, 32, Charte.IVOIRE, 800, x + LARGEUR - xt)).name = "TacticsRotationHeading%d" % index
	Visages.serrer(B.texte(bloc, xt, 90, date, 24, Charte.IVOIRE_2, 600, x + LARGEUR - xt)).name = "TacticsRotationDate%d" % index
	for i in lignes.size():
		var ligne: Dictionary = lignes[i]
		var carte := D.rect(bloc, Rect2(x, HAUT + i * (LIGNE + Esp.CARTE), LARGEUR, LIGNE), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		carte.name = "TacticsRotation_%d_%d" % [index, int(ligne.position)]
		carte.mouse_filter = Control.MOUSE_FILTER_PASS
		var jour: Dictionary = actuel[i] if i < actuel.size() else {}
		D.line(carte, Vector2(120, 130), Vector2(LARGEUR - 16, 130), Charte.FILET, 2)
		_joueur(app, carte, Rect2(0, 0, LARGEUR, 130), ligne.starter, "Titulaire", "starter", index, ligne, jour, joueurs)
		_joueur(app, carte, Rect2(0, 130, LARGEUR, LIGNE - 130), ligne.reserve, "Remplacant", "reserve", index, ligne, jour, joueurs)

## Titulaire (grand) ou remplaçant d'une carte : visage, nom, condition du jour ou changement par rapport à aujourd'hui.
static func _joueur(app: Control, carte: Control, zone: Rect2, id: Variant, noeud: String, cle: String, index: int, ligne: Dictionary, jour: Dictionary, joueurs: Dictionary) -> void:
	var titulaire := cle == "starter"
	var cote := 92.0 if titulaire else 64.0
	var centre := zone.position.y + zone.size.y / 2.0
	var rond := Rect2(60.0 - cote / 2.0, centre - cote / 2.0, cote, cote)
	var p: Dictionary = joueurs.get(id, {})
	var change: bool = index > 0 and jour.get(cle) != id
	var encre := Charte.INTENSIF if p.is_empty() else Charte.DORE if change else Charte.IVOIRE
	if p.is_empty():
		D.rect(carte, rond, Charte.PANNEAU_3, 999, Charte.INTENSIF)
		B.texte(carte, 60, centre + 14, "?", 38, Charte.INTENSIF, 900, cote, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		Visuel.portrait(carte, rond, p, Charte.DORE if change else Charte.VERT_CLAIR if titulaire else Charte.IVOIRE_3, true)
	var place := LARGEUR - 120.0 - (110.0 if index == 0 and not p.is_empty() else 16.0)
	var nom := _nom(joueurs, id)
	Visages.serrer(B.texte(carte, 120, centre - 4, nom, 32 if titulaire else 27, encre, 800 if titulaire else 700, place)).name = noeud
	var role := "Titulaire" if titulaire else "Banc"
	var sous := role
	if change and not p.is_empty() and jour.get(cle) != null: sous = role + " · remplace " + _nom(joueurs, jour[cle])
	elif index == 0:
		var feuille: Variant = ligne.get("selectedStarter" if titulaire else "selectedReserve")
		if feuille != id: sous = role + (" · ta feuille : " + _nom(joueurs, feuille) if feuille != null else " · absent de ta feuille")
	Visages.serrer(B.texte(carte, 120, centre + 28, sous, 24, Charte.IVOIRE_2, 600, place))
	if p.is_empty(): return
	if index == 0 and (p.get("condition") is int or p.get("condition") is float):
		var valeur := float(p.condition)
		var teinte: Color = TrainingVisuels.couleur_condition(valeur)
		B.texte(carte, LARGEUR - 20, centre + 2, "%d %%" % roundi(valeur), 29 if titulaire else 25, teinte, 800, 90, HORIZONTAL_ALIGNMENT_RIGHT)
		D.bar(carte, Rect2(LARGEUR - 96, centre + 16, 76, 7), valeur, teinte)
	B.zone_ligne(carte, zone, "TacticsRotationFiche_%d_%d_%s" % [index, int(ligne.position), cle], nom + " · fiche joueur", func(): app.navigation_controller.open_entity({"kind": "player", "id": str(id)}), Color.TRANSPARENT, Charte.RAYON_PETIT)

# --- Dessous : conseil, sélections, retours, fatigue ------------------------------------------------------------------

static func _tuile(bloc: Control, rang: int, titre: String, haut: float) -> Panel:
	var tuile := D.rect(bloc, Rect2(Esp.BORD + rang * (TUILE + Esp.CARTE), BAS, TUILE, haut), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	tuile.mouse_filter = Control.MOUSE_FILTER_PASS
	B.texte(tuile, 20, 46, titre, 29, Charte.IVOIRE, 800, TUILE - 40)
	return tuile

static func _conseil(_app: Control, bloc: Control, donnees: Dictionary, joueurs: Dictionary, revoir: Callable) -> void:
	var conseil: Variant = donnees.get("advice")
	var poste := 1
	var titre := "Les trois postes sont couverts" if not donnees.get("games", []).is_empty() else "Tes premières lignes"
	var texte := "Compare les candidats, poste par poste"
	if conseil is Dictionary:
		poste = int(conseil.position)
		if conseil.kind == "rest":
			titre = "Faire souffler %s ?" % _nom(joueurs, conseil.id)
			texte = "Son remplaçant est plus frais"
		else:
			titre = "%s : couverture courte" % POSTES[poste - 1]
			texte = "Il manque un joueur à un prochain match"
	var tuile := _tuile(bloc, 0, "", _haut_tuiles(donnees))
	tuile.name = "TacticsRotationConseil"
	var x := 20.0
	if conseil is Dictionary and conseil.kind == "rest" and joueurs.has(conseil.id):
		Visuel.portrait(tuile, Rect2(20, 20, 84, 84), joueurs[conseil.id], Charte.DORE, true)
		x = 122.0
	Visages.serrer(B.texte(tuile, x, 52, titre, 31, Charte.DORE if conseil is Dictionary else Charte.IVOIRE, 800, TUILE - x - 16))
	Visages.serrer(B.texte(tuile, x, 88, texte, 25, Charte.IVOIRE_2, 600, TUILE - x - 16))
	var bouton := Vides.bouton(tuile, Rect2(20, 124, TUILE - 40, 64), "Comparer les candidats", "TacticsRotationCandidates", true, func(): revoir.call(poste))
	bouton.accessibility_name = "Comparer les candidats au poste de " + POSTES[poste - 1].to_lower()

static func _statuts(app: Control, bloc: Control, donnees: Dictionary, joueurs: Dictionary, aujourd_hui: String) -> void:
	var absences: Array = []
	for sortie: Dictionary in donnees.get("releases", []):
		var jours: Array[String] = []
		for date: String in sortie.dates: jours.append("ce jour" if date == aujourd_hui else _date(date))
		absences.append([sortie.id, "%s · %s" % [", ".join(jours), "retour à voir" if sortie.returnDate == null else "retour le " + _date(str(sortie.returnDate))]])
	var incertains: Array = []
	for indisponible: Dictionary in donnees.get("medical", []):
		incertains.append([indisponible.id, "%s · retour à confirmer" % ("Blessé" if indisponible.kind == "injury" else "Suspendu")])
	var charges: Array = []
	for id: Variant in donnees.get("fatigue", []):
		var condition: Variant = (joueurs.get(id, {}) as Dictionary).get("condition")
		charges.append([id, "Condition %d %%" % roundi(float(condition)) if condition != null else "À ménager"])
	var haut := _haut_tuiles(donnees)
	_statut(app, _tuile(bloc, 1, "En sélection", haut), absences, "Personne aux dates affichées", joueurs, haut)
	_statut(app, _tuile(bloc, 2, "Blessés et suspendus", haut), incertains, "Personne à l’arrêt", joueurs, haut)
	_statut(app, _tuile(bloc, 3, "Fatigue", haut), charges, "Tout le monde est frais", joueurs, haut)

static func _statut(app: Control, tuile: Control, lignes: Array, vide: String, joueurs: Dictionary, haut: float) -> void:
	if lignes.is_empty():
		var milieu := 60.0 + (haut - 60.0) / 2.0
		var icone := C.icon("check", 40, Charte.VERT_CLAIR)
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tuile.add_child(icone)
		D.place(icone, Rect2(24, milieu - 28, 40, 40))
		B.texte(tuile, 82, milieu + 2, vide, 27, Charte.IVOIRE_2, 700, TUILE - 100)
		return
	B.texte(tuile, TUILE - 20, 46, str(lignes.size()), 29, Charte.DORE, 800, 80, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in lignes.size():
		var y := 64.0 + i * PERSONNE
		var id: Variant = lignes[i][0]
		var p: Dictionary = joueurs.get(id, {})
		if not p.is_empty(): Visuel.portrait(tuile, Rect2(20, y + 4, 60, 60), p, Charte.DORE, true)
		Visages.serrer(B.texte(tuile, 96, y + 30, _nom(joueurs, id), 27, Charte.IVOIRE, 700, TUILE - 112))
		Visages.serrer(B.texte(tuile, 96, y + 58, str(lignes[i][1]), 24, Charte.IVOIRE_2, 600, TUILE - 112))
		if not p.is_empty(): B.zone_ligne(tuile, Rect2(12, y, TUILE - 24, 68), "TacticsRotationStatut_" + str(id).validate_node_name(), _nom(joueurs, id) + " · fiche joueur", func(): app.navigation_controller.open_entity({"kind": "player", "id": str(id)}), Color.TRANSPARENT, Charte.RAYON_PETIT)

static func _nom(joueurs: Dictionary, id: Variant) -> String:
	var nom := str((joueurs.get(id, {}) as Dictionary).get("name", ""))
	return "Place non couverte" if nom.is_empty() else Kit.casse(PersonName.initial_and_surname(nom))

static func _date(valeur: String) -> String:
	return valeur.substr(8, 2) + "/" + valeur.substr(5, 2) if valeur.length() == 10 else "Date inconnue"
