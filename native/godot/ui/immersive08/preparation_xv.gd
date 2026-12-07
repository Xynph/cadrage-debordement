extends "res://ui/immersive08/preparation_dossier.gd"
## Préparation, bas du dossier et sous-pages : leur XV probable (terrain et tableau), joueurs à surveiller et absents, petite fenêtre
## des repères, sous-pages conseils, planning et reprise. Hérite de preparation_dossier.gd ; l'écran se lit par preparation_canvas.gd.

const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const BarreTemps = preload("res://ui/barre_temps.gd")
## Terrain horizontal du XV adverse (maquette) : centre du visage de chaque maillot, en % de la pelouse.
const PLACES_XV := {1: Vector2(9, 20), 2: Vector2(9, 49), 3: Vector2(9, 78), 4: Vector2(19, 35), 5: Vector2(19, 64),
	6: Vector2(30, 11), 8: Vector2(31, 49), 7: Vector2(30, 80), 9: Vector2(43, 36), 10: Vector2(54, 20), 12: Vector2(63, 46),
	13: Vector2(72, 66), 11: Vector2(69, 11), 14: Vector2(82, 80), 15: Vector2(91, 43)}
const ROLES := {"Référence au poste": ["Référence", "rating"], "Buteur pressenti": ["Buteur", "ball"], "Vitesse à surveiller": ["Vitesse", "arrow"]}

## Leur XV et leur effectif d'après la fiche du club (lecture seule) ; {} tant qu'elle n'est pas arrivée.
func _xv_adverse(club_id: int) -> Dictionary:
	var donnees: Dictionary = ClubSheet.cached(app, club_id) if club_id >= 0 else {}
	if donnees.is_empty():
		if club_id >= 0: ClubSheet.request(app, club_id)
		return {}
	var effectif := {}
	for joueur: Dictionary in donnees.get("squad", []): effectif[str(joueur.get("id", ""))] = joueur
	var habituels := {}
	for emplacement: Dictionary in donnees.get("xv", {}).get("slots", []):
		habituels[int(emplacement.get("jersey", 0))] = effectif.get(str(emplacement.get("id", "")), {})
	var probable: Array = donnees.get("rapport", {}).get("probable", [])
	# XV affiché : la composition probable du moteur (la même que « Probable » au rapport adverse) ; au maillot d'un
	# titulaire habituel absent, c'est lui qui reste, en rouge, et le joueur probable devient son remplaçant.
	var titulaires := {}
	var manquants := {}
	var pris := {}
	for numero in range(1, 16):
		var habituel: Dictionary = habituels.get(numero, {})
		if habituel.is_empty() or str(_absence(habituel)[0]).is_empty(): continue
		titulaires[numero] = habituel
		manquants[numero] = habituel
		pris[str(habituel.get("id", ""))] = true
	for numero in range(1, 16):
		if manquants.has(numero): continue
		var choix: Dictionary = {}
		if numero - 1 < probable.size() and probable[numero - 1] != null: choix = effectif.get(str(probable[numero - 1]), {})
		if choix.is_empty() or pris.has(str(choix.get("id", ""))): choix = habituels.get(numero, {})
		if choix.is_empty() or pris.has(str(choix.get("id", ""))): continue
		titulaires[numero] = choix
		pris[str(choix.get("id", ""))] = true
	var absents: Array = []
	for numero: int in manquants.keys():
		var suivant: Dictionary = {}
		if numero - 1 < probable.size() and probable[numero - 1] != null:
			var candidat: Dictionary = effectif.get(str(probable[numero - 1]), {})
			if not candidat.is_empty() and str(_absence(candidat)[0]).is_empty() and not pris.has(str(candidat.get("id", ""))):
				suivant = candidat
				pris[str(candidat.get("id", ""))] = true
		absents.append({"numero": numero, "joueur": manquants[numero], "remplacant": suivant})
	# « Dans le XV » = titulaire probable, remplaçants d'absents compris : une seule définition (en-tête, cartes,
	# rapport « Probable », tableau des remarques).
	var onze_probable := {}
	for numero: int in titulaires.keys():
		if not manquants.has(numero): onze_probable[numero] = titulaires[numero]
	for absent: Dictionary in absents:
		if not (absent.remplacant as Dictionary).is_empty(): onze_probable[absent.numero] = absent.remplacant
	return {"donnees": donnees, "effectif": effectif, "titulaires": titulaires, "absents": absents, "probable": onze_probable}

## Numéro de chaque joueur du XV probable, par identifiant.
func _numeros_probables(xv: Dictionary) -> Dictionary:
	var numeros := {}
	for numero: int in (xv.get("probable", {}) as Dictionary).keys(): numeros[str(xv.probable[numero].get("id", ""))] = numero
	return numeros

func _menaces_par_id() -> Dictionary:
	var menaces := {}
	# Les trois des cartes, partout : mêmes losanges, mêmes nombres.
	var liste: Array = reports.get("threats", [])
	for menace: Dictionary in liste.slice(0, 3): menaces[str(menace.get("id", ""))] = str(menace.get("role", ""))
	return menaces

## Homme du match déjà élu : étoile sur son jeton.
func _etoile(joueur: Dictionary) -> String:
	var fois := int(joueur.get("playerOfMatch", 0))
	return "Homme du match × %d" % fois if fois > 0 else ""

## Leur XV probable sur le terrain : visages, noms (fiche), lettres, absents en rouge, joueurs à surveiller en losange.
func _xv_bande(section: Control, rectangle: Rect2, adversaire: Dictionary) -> void:
	var club_id := int(adversaire.get("id", -1))
	var panneau := _carte(section, rectangle, "PreparationTheirXI")
	var large := rectangle.size.x
	_intitule(panneau, 24, 46, "Leur XV probable")
	var xv := _xv_adverse(club_id)
	var zone_terrain := Rect2(16, 66, large - 32, rectangle.size.y - 82)
	if xv.is_empty():
		_pelouse(panneau, zone_terrain, true)
		_pill(panneau, large / 2.0 - 150, zone_terrain.get_center().y, "Le XV de %s se prépare…" % G.club_abbr(adversaire), Charte.IVOIRE, "clock", "PreparationTheirXIWait", 20)
		return
	var menaces := _menaces_par_id()
	var surveilles := _numeros_probables(xv).keys().filter(func(id: String): return menaces.has(id)).size()
	# Les cartes « À surveiller » peuvent compter un joueur hors du XV probable : l'en-tête le dit, les nombres concordent.
	var hors_xv := mini(3, reports.get("threats", []).size()) - surveilles
	var x := 24.0 + R.largeur("LEUR XV PROBABLE", 30, 800) + 26.0
	var blesses: int = xv.absents.filter(func(a: Dictionary): return int(a.joueur.get("injury", 0)) > 0).size()
	var compteurs: Array = []
	if not xv.absents.is_empty():
		var mot := "BLESSÉ" if blesses == xv.absents.size() else "ABSENT"
		compteurs.append(["%d %s%s" % [xv.absents.size(), mot, "S" if xv.absents.size() > 1 else ""], ALERTE, "PreparationTheirXIAbsents"])
	if surveilles > 0 or hors_xv > 0: compteurs.append(["%d À SURVEILLER%s" % [surveilles, " · %d HORS XV" % hors_xv if hors_xv > 0 else ""], AVOIR, "PreparationTheirXIWatch"])
	for compteur: Array in compteurs:
		var pastille := R.pastille(panneau, x, 41, compteur[0], compteur[1], "", str(compteur[2]) + "Texte", 19)
		_cliquable(pastille, func(): _ouvrir_sous("xv"), compteur[2], "Tableau détaillé de leur XV")
		x += pastille.size.x / C.density + 12.0
	var adjoint := _adjoint()
	var prise := _lien_entete(panneau, large - 14, 33, "Rapport adverse", "", func(): _ouvrir_sous("adversaire"), "PreparationRapportAdverseLien", 21, true)
	var remarques := "Remarques de %s" % str(adjoint.get("name", "")) if not adjoint.is_empty() else "Remarques du staff"
	_lien_entete(panneau, large - 22 - prise, 33, remarques, "folder", func(): _ouvrir_sous("xv"), "PreparationTheirXIAll")
	_pelouse(panneau, zone_terrain, true)
	var absences := {}
	for absent: Dictionary in xv.absents: absences[absent.numero] = _absence(absent.joueur)
	for numero: int in PLACES_XV.keys():
		var joueur: Dictionary = xv.titulaires.get(numero, {})
		var centre: Vector2 = zone_terrain.position + zone_terrain.size * (PLACES_XV[numero] as Vector2) / 100.0
		var absence: Array = absences.get(numero, ["", ""])
		_jeton(panneau, centre, joueur, numero, {"absent": absence[0], "absent_court": absence[1], "surveiller": menaces.has(str(joueur.get("id", ""))), "etoile": _etoile(joueur)}, club_id, "PreparationTheirXICell%d" % numero, "PreparationTheirXIName_%d" % numero, 56 if C.dense() else 68, 206)
	_ranger_absences(panneau, zone_terrain)

## Lettre d'un joueur à surveiller : celle du terrain (fiche de son club) ; à défaut la note au poste publiée par le
## dossier, puis le Niveau observé ; « ? » seulement quand le jeu n'a aucune note. Rend [lettre, mot dessous].
func _lettre_menace(menace: Dictionary) -> Array:
	var club_id := int(_opponent().get("id", -1))
	var donnees: Dictionary = ClubSheet.cached(app, club_id) if club_id >= 0 else {}
	for joueur: Dictionary in donnees.get("squad", []):
		if str(joueur.get("id", "")) != str(menace.get("id", "")): continue
		var du_terrain := Notation.lettre_champ(joueur, "rating", false, app.model)
		if int(du_terrain.get("bas", -1)) >= 0: return [du_terrain, "Niveau"]
	var note: Variant = menace.get("note")
	var fourchette := Savoir.bounds(menace, "rating")
	var lettre := Notation.lettre_note(app.model, menace, float(note) if _nombre(note) else -1.0, false, "poste" if _nombre(note) else "niveau")
	return [lettre, "Au poste" if _nombre(note) else "Niveau" if not fourchette.is_empty() and int(lettre.bas) >= 0 else "Non observé"]

## Colonne de droite : les joueurs à surveiller (portrait, nom, rôle, lettre du staff) puis les absents et leurs remplaçants.
func _surveiller(section: Control, rectangle: Rect2) -> void:
	var panneau := _carte(section, rectangle, "PreparationThreats")
	var large := rectangle.size.x
	var menaces: Array = reports.get("threats", [])
	var adversaire := _opponent()
	var club_id := int(adversaire.get("id", -1))
	_marque(panneau, 24, 35, 20, "losange", AVOIR)
	_intitule(panneau, 54, 46, "À surveiller", 28)
	var nombre := mini(3, menaces.size())
	var pas := 90.0 if nombre <= 2 else 80.0
	var y := 60.0
	if nombre == 0:
		_pill(panneau, 24, y + 36, "Non publié" if reports.is_empty() else "Aucun joueur désigné", R.BLEU, "", "PreparationThreatsEmpty", 18)
		y += 80.0
	for i in nombre:
		var menace: Dictionary = menaces[i]
		var carte := Panel.new()
		carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.name = "PreparationThreat%d" % i
		carte.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		panneau.add_child(carte)
		var l := large - 20.0
		var h := pas - 4.0
		D.place(carte, Rect2(10, y, l, h))
		D.line(carte, Vector2(10, 0), Vector2(l - 10, 0), Color(Charte.FILET, .9))
		if _joueur_ouvrable(menace, club_id): _survol_ligne(_zone_joueur(carte, Rect2(0, 1, l, h - 2), menace, club_id, "PreparationThreatCard%d" % i))
		_visage(carte, Rect2(10, (h - 70) / 2.0, 70, 70), menace, AVOIR, false, false)
		_lien_joueur(carte, Rect2(92, h / 2.0 - 36, minf(330.0, _largeur_nom(str(menace.get("name", "")), 25)), 38), menace, 25, "PreparationThreatName%d" % i, club_id)
		var age := " · %d ans" % int(menace.get("age", 0)) if _nombre(menace.get("age")) else ""
		var vu := _xv_adverse(club_id)
		var numeros := _numeros_probables(vu)
		var pid := str(menace.get("id", ""))
		var hors := not vu.is_empty() and not numeros.has(pid)
		# Remplaçant d'un absent : il n'est pas à son maillot sur le terrain, la carte dit son numéro.
		var remplace: bool = vu.get("absents", []).any(func(a: Dictionary): return str(a.remplacant.get("id", "")) == pid)
		var mention := "hors XV" if hors else "n° %d" % int(numeros.get(pid, 0)) if remplace else ""
		var role: Array = ROLES.get(str(menace.get("role", "")), [str(menace.get("role", "")), "info"])
		var large_role := _largeur_pill(str(role[0]).to_upper(), role[1], 17)
		# « Hors XV » n'est jamais coupé : l'âge puis le poste cèdent la place quand la ligne est courte (720p).
		var libre := minf(330.0, l - 108.0 - large_role - 108.0) if C.dense() else 330.0
		var poste := str(menace.get("pos", ""))
		var ligne_poste := poste + age
		if not mention.is_empty():
			var seule := mention.left(1).to_upper() + mention.substr(1)
			for essai: String in [poste + age + " · " + mention, poste + " · " + mention, seule + age, seule]:
				ligne_poste = essai
				if _largeur(essai, 18) <= libre - 6.0: break
		_texte(carte, 96, h / 2.0 + 28, ligne_poste, 18, Charte.IVOIRE_2, libre)
		# Danger du joueur : la même lettre que sur le terrain ; mot toujours écrit dessous (ou en infobulle).
		var vue := _lettre_menace(menace)
		var lettre: Dictionary = vue[0]
		var legende: String = vue[1]
		var large_note := Notation.largeur_note(lettre, 46)
		var x_note := l - 50.0 - large_note / 2.0
		var pastille := Notation.pastille_note(carte, x_note, h / 2.0 - 9.0, lettre, 46, "PreparationThreatLevel%d" % i)
		pastille.set_meta("valeur", Notation.texte_note(lettre))
		var etiquette := _etiquette(carte, l - 50.0, h / 2.0 + 31.0, legende, 100, HORIZONTAL_ALIGNMENT_CENTER)
		etiquette.name = "PreparationThreatLevelLabel%d" % i
		if C.dense():
			etiquette.visible = false
			pastille.tooltip_text = legende
		_pill(carte, l - 108.0 - large_role, h / 2.0 + (18.0 if C.dense() else 0.0), str(role[0]).to_upper(), AVOIR, role[1], "PreparationThreatRole%d" % i, 17)
		y += pas
	_absents(panneau, y + 14.0, rectangle.size, adversaire)

## Blessés et suspendus de leur XV, avec le remplaçant que le moteur mettrait à ce maillot.
func _absents(panneau: Control, haut: float, taille: Vector2, adversaire: Dictionary) -> void:
	var club_id := int(adversaire.get("id", -1))
	var xv := _xv_adverse(club_id)
	if xv.is_empty(): return
	# Un remplaçant à surveiller passe en tête : son losange reste visible quand la liste déborde.
	var menaces := _menaces_par_id()
	var suivi := func(a: Dictionary): return menaces.has(str(a.remplacant.get("id", "")))
	var absents: Array = xv.absents.filter(suivi) + xv.absents.filter(func(a: Dictionary): return not suivi.call(a))
	var seulement_blesses: bool = absents.all(func(a: Dictionary): return int(a.joueur.get("injury", 0)) > 0)
	var croix := D.rect(panneau, Rect2(24, haut + 6, 28, 28), ALERTE, 999)
	_croix(croix, 28)
	var titre := ("Blessés" if seulement_blesses else "Absents") + " · remplaçants"
	_intitule(panneau, 62, haut + 31, titre, 28)
	var y := haut + 48.0
	if absents.is_empty():
		_pill(panneau, 24, y + 34, "AUCUN ABSENT DANS LEUR XV", PRET, "check", "PreparationAbsentsNone", 18)
		return
	# Lignes resserrées (64 → 58) tant que cela évite de renvoyer un absent au tableau.
	var libre := taille.y - y - 2.0
	var places := mini(absents.size(), int(libre / 58.0))
	var pas := minf(64.0, libre / maxf(1.0, float(places)))
	for i in places:
		var absent: Dictionary = absents[i]
		var joueur: Dictionary = absent.joueur
		var centre := y + pas * i + pas / 2.0
		D.line(panneau, Vector2(20, y + pas * i), Vector2(taille.x - 20, y + pas * i), Color(Charte.FILET, .9))
		_visage(panneau, Rect2(20, centre - 27, 54, 54), joueur, Color(Charte.IVOIRE, .2), true)
		var court_nom := _nom_jeton(str(joueur.get("name", "")), 21, 184)
		var nom := _lien_joueur(panneau, Rect2(82, centre - 30, minf(232.0, _largeur_nom(court_nom, 21)), 34), joueur, 21, "PreparationAbsent%d" % i, club_id, court_nom)
		if nom is Button:
			for etat in ["font_color", "font_focus_color"]: (nom as Button).add_theme_color_override(etat, ALERTE.lightened(.3))
		_texte(panneau, 86, centre + 22, str(joueur.get("pos", "")), 16, Charte.IVOIRE_2, 220)
		var court := str(_absence(joueur)[1]).to_upper()
		_pill(panneau, 322, centre, court, ALERTE, "", "PreparationAbsentDuree%d" % i, 16)
		var suivant: Dictionary = absent.remplacant
		if suivant.is_empty(): continue
		_icone(panneau, 440, centre, 22, "arrow", Charte.IVOIRE_2)
		var a_suivre := menaces.has(str(suivant.get("id", "")))
		_visage(panneau, Rect2(476, centre - 27, 54, 54), suivant, AVOIR if a_suivre else PRET.darkened(.25))
		if a_suivre: _marque(panneau, 516, centre - 22, 18, "losange", AVOIR).name = "PreparationRemplacantLosange%d" % i
		# Nom long : il prend toute la fin de ligne et le niveau passe dessous, pour ne pas le couper.
		var famille := PersonName.surname(str(suivant.get("name", "")))
		var dessous := R.largeur(famille, 20) > 84.0
		var place_nom := taille.x - 546.0 if dessous else 122.0
		var court_suivant := RapportAdverse._couper(famille, 20, place_nom - _largeur_nom("", 20) if dessous else 84.0)
		_lien_joueur(panneau, Rect2(534, centre - (29 if dessous else 20), minf(place_nom, _largeur_nom(court_suivant, 20)), 29 if dessous else 40), suivant, 20, "PreparationRemplacant%d" % i, club_id, court_suivant)
		var lettre := Notation.lettre_champ(suivant, "rating", false, app.model)
		if int(lettre.get("bas", -1)) >= 0: Notation.pastille_note(panneau, 554.0 if dessous else taille.x - 54, centre + (14 if dessous else 0), lettre, 28 if dessous else 36, "PreparationRemplacantNiveau%d" % i)
	if absents.size() > places:
		var reste := R.pastille(panneau, taille.x - 100, haut + 28, "+%d" % (absents.size() - places), ALERTE, "", "PreparationAbsentsPlusTexte", 18)
		_cliquable(reste, func(): _ouvrir_sous("xv"), "PreparationAbsentsPlus", "Tableau détaillé de leur XV")

## « Préparer la suite » et « La reprise » : écrans pleins (aucune fenêtre), contenus des vrais ateliers du jeu.
func _sous_externe(section: Control, sous_page: String) -> float:
	_retour(section)
	var titre := "Préparer la suite du club" if sous_page == "planning" else "La reprise"
	var panneau := _panneau(section, Rect2(0, 66, 2248, 880), titre, "PreparationSub_" + sous_page)
	var hote := Control.new()
	hote.name = "PreparationSubHost"
	hote.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(hote)
	D.place(hote, Rect2(20, 66, 2208, 796))
	if sous_page == "planning": load("res://ui/manager_planning.gd").embed(app, hote)
	else: load("res://ui/reprise_dialog.gd").embed(app, hote)
	return 66.0 + 880.0

func _sous_xv(section: Control) -> float:
	_retour(section)
	var adversaire := _opponent()
	if adversaire.is_empty(): return 70.0
	return 66.0 + _xv_tableau(section, Rect2(0, 66, 2248, 0), adversaire)

## Leur XV probable : tableau des 15 titulaires, note, matchs, essais, et remarque de l'adjoint dérivée des vraies statistiques.
func _xv_tableau(section: Control, rectangle: Rect2, adversaire: Dictionary) -> float:
	var club_id := int(adversaire.get("id", -1))
	var donnees: Dictionary = ClubSheet.cached(app, club_id) if club_id >= 0 else {}
	var pas := C.reach(34.0)
	var adjoint := _adjoint()
	if donnees.is_empty():
		var attente := _panneau(section, Rect2(rectangle.position, Vector2(rectangle.size.x, 150)), "Leur XV probable", "PreparationTheirXITable")
		_texte(attente, 24, 100, "Le XV probable de %s se prépare…" % G.club_name(adversaire), 22, Charte.IVOIRE_2, 1500)
		if club_id >= 0: ClubSheet.request(app, club_id)
		return 150.0
	var xv: Dictionary = donnees.get("xv", {})
	var effectif := {}
	for joueur: Dictionary in donnees.get("squad", []): effectif[str(joueur.get("id", ""))] = joueur
	var menaces := _menaces_par_id()
	var vu := _xv_adverse(club_id)
	var affiche: Dictionary = vu.get("probable", {})
	var dans_le_xv := _numeros_probables(vu)
	# Banc et absents rangés à la suite, sur autant de lignes qu'il faut : [joueur, texte, x, ligne, largeur].
	var banc: Array = xv.get("bench", [])
	var ids: Array = banc.map(func(e: Dictionary): return str(e.get("id", ""))) if not banc.is_empty() else xv.get("probableBench", [])
	var remplacants: Array = []
	for pid: Variant in ids:
		var candidat: Dictionary = effectif.get(str(pid), {})
		if candidat.is_empty() or remplacants.size() >= 8 or dans_le_xv.has(str(pid)) or not str(_absence(candidat)[0]).is_empty(): continue
		remplacants.append([candidat, str(candidat.get("name", "")), ""])
	var absents: Array = []
	for absent: Dictionary in vu.get("absents", []):
		var absent_joueur: Dictionary = absent.joueur
		absents.append([absent_joueur, str(absent_joueur.get("name", "")), str(_absence(absent_joueur)[1]).to_upper()])
	var rangees: Array = []
	var lignes := 0
	for groupe: Array in [["Banc probable", remplacants], ["Absents", absents]]:
		if (groupe[1] as Array).is_empty() and groupe[0] == "Absents": continue
		rangees.append([groupe[0], null, 24.0, lignes, 0.0])
		var x := 200.0
		for element: Array in groupe[1]:
			var large_nom := _largeur_nom(element[1], 18)
			var large := large_nom + (_largeur_pill(element[2], "", 15) + 6.0 if not str(element[2]).is_empty() else 0.0)
			if x + large > rectangle.size.x - 24.0 and x > 200.0:
				x = 200.0
				lignes += 1
			rangees.append([groupe[0], element, x, lignes, large_nom])
			x += large + 14.0
		lignes += 1
	var hauteur := 100.0 + 15.0 * pas + 92.0 + 40.0 * maxi(0, lignes - 1)
	var panneau := _panneau(section, Rect2(rectangle.position, Vector2(rectangle.size.x, hauteur)), "Leur XV probable", "PreparationTheirXITable", "Entrée sur un joueur : sa fiche · losange : à surveiller")
	var colonnes := [["N°", 24.0, 60.0, HORIZONTAL_ALIGNMENT_RIGHT], ["Joueur", 108.0, 420.0, HORIZONTAL_ALIGNMENT_LEFT], ["Poste", 548.0, 300.0, HORIZONTAL_ALIGNMENT_LEFT], ["Âge", 850.0, 70.0, HORIZONTAL_ALIGNMENT_RIGHT], ["Matchs", 1030.0, 90.0, HORIZONTAL_ALIGNMENT_RIGHT], ["Titul.", 1130.0, 90.0, HORIZONTAL_ALIGNMENT_RIGHT], ["Essais", 1230.0, 90.0, HORIZONTAL_ALIGNMENT_RIGHT], ["Note moy.", 1330.0, 110.0, HORIZONTAL_ALIGNMENT_RIGHT]]
	# Le niveau n'est affiché que si le staff le connaît (données de la fiche du club) : jamais une colonne de tirets.
	var niveau_connu: bool = effectif.values().any(func(p: Dictionary): return _nombre(p.get("rating")))
	if niveau_connu: colonnes.insert(4, ["Niveau", 930.0, 90.0, HORIZONTAL_ALIGNMENT_RIGHT])
	for colonne: Array in colonnes:
		var gauche: float = colonne[1] + (colonne[2] if colonne[3] == HORIZONTAL_ALIGNMENT_RIGHT else 0.0)
		_etiquette(panneau, gauche, 86, str(colonne[0]), colonne[2], colonne[3])
	_etiquette(panneau, 1480, 86, "Remarque de ton adjoint" if not adjoint.is_empty() else "Remarque du staff", 740)
	for index in 15:
		var emplacement: Dictionary = {}
		for candidat: Dictionary in xv.get("slots", []):
			if int(candidat.get("jersey", 0)) == index + 1: emplacement = candidat
		# Le XV probable, remplaçants d'absents compris ; les titularisations ne valent que si le maillot est le sien.
		var joueur: Dictionary = affiche.get(index + 1, {})
		if str(emplacement.get("id", "")) != str(joueur.get("id", "")): emplacement = {}
		var y := 100.0 + pas * index
		var centre := y + pas / 2.0
		_rayer(panneau, Rect2(0, y, rectangle.size.x, pas - 2), index)
		_titre(panneau, 84, centre + 9, str(index + 1), 24, Charte.IVOIRE_2, 60, HORIZONTAL_ALIGNMENT_RIGHT)
		if joueur.is_empty():
			_texte(panneau, 108, centre + 7, "Poste non pourvu", 18, Charte.IVOIRE_2, 420)
			continue
		var menace := str(menaces.get(str(joueur.get("id", "")), ""))
		if not menace.is_empty(): _marque(panneau, 6, centre, 12, "losange", Charte.IVOIRE).name = "PreparationTheirXILosange_%d" % (index + 1)
		var nom := _lien_joueur(panneau, Rect2(108, y, 420, pas), joueur, 19, "PreparationTheirXIName_%d" % (index + 1), club_id)
		nom.set_meta("jersey", index + 1)
		_texte(panneau, 548, centre + 7, str(joueur.get("pos", "")), 17, Charte.IVOIRE_2, 300)
		_texte(panneau, 920, centre + 7, G.n(joueur.get("age")) if _nombre(joueur.get("age")) else "—", 18, Charte.IVOIRE_2, 70, HORIZONTAL_ALIGNMENT_RIGHT)
		var niveau: Variant = joueur.get("rating")
		# Niveau adverse : lettre du staff (échelle de notre effectif), jamais le chiffre du moteur.
		if niveau_connu:
			var l_adv := Notation.lettre_champ(joueur, "rating", false, app.model) if _nombre(niveau) else {"bas": -1, "haut": -1}
			if int(l_adv.bas) >= 0: Notation.pastille_note(panneau, 1020 - Notation.largeur_note(l_adv, 30), centre, l_adv, 30, "PreparationTheirXILevel_%d" % (index + 1))
			else: _texte(panneau, 1020, centre + 7, "—", 19, Charte.IVOIRE_3, 90, HORIZONTAL_ALIGNMENT_RIGHT)
		_texte(panneau, 1120, centre + 7, str(int(joueur.get("matches", 0))), 18, Charte.IVOIRE, 90, HORIZONTAL_ALIGNMENT_RIGHT)
		_texte(panneau, 1220, centre + 7, str(int(emplacement.get("starts", joueur.get("starts", 0)))), 18, Charte.IVOIRE, 90, HORIZONTAL_ALIGNMENT_RIGHT)
		_texte(panneau, 1320, centre + 7, str(int(joueur.get("tries", 0))), 18, Charte.IVOIRE, 90, HORIZONTAL_ALIGNMENT_RIGHT)
		var moyenne: Variant = joueur.get("average")
		_texte(panneau, 1440, centre + 7, ("%.1f" % float(moyenne)).replace(".", ",") if _nombre(moyenne) else "—", 18, Charte.IVOIRE, 110, HORIZONTAL_ALIGNMENT_RIGHT)
		var remarque := _remarque(joueur, menace)
		if not str(remarque[0]).is_empty():
			var ligne := _texte(panneau, 1480, centre + 7, str(remarque[0]), 17, Charte.D if remarque[1] else Charte.IVOIRE, 740)
			ligne.name = "PreparationTheirXIRemark_%d" % (index + 1)
	var bas := 100.0 + 15.0 * pas + 38.0
	var places := {"Banc probable": 0, "Absents": 0}
	for rangee: Array in rangees:
		var ligne_y: float = bas + 40.0 * int(rangee[3])
		if rangee[1] == null:
			_etiquette(panneau, rangee[2], ligne_y, str(rangee[0]))
			continue
		var element: Array = rangee[1]
		var absent: bool = rangee[0] == "Absents"
		var rang: int = places[rangee[0]]
		var lien := _lien_joueur(panneau, Rect2(rangee[2], ligne_y - 26, rangee[4], 34), element[0], 18, ("PreparationTheirAbsent%d" if absent else "PreparationTheirBench%d") % rang, club_id)
		if absent:
			if lien is Button:
				for etat in ["font_color", "font_focus_color"]: (lien as Button).add_theme_color_override(etat, ALERTE.lightened(.3))
			_pill(panneau, float(rangee[2]) + float(rangee[4]) + 4.0, ligne_y - 9.0, element[2], ALERTE, "", "PreparationTheirAbsentMotif%d" % rang, 15)
		places[rangee[0]] = rang + 1
	# L'auteur des remarques : son nom (fiche), sans phrase.
	if not adjoint.is_empty():
		var signature := "%s, %s" % [str(adjoint.get("name", "")), str(adjoint.get("roleLabel", "adjoint")).to_lower()]
		var auteur := Link.name_link(app, panneau, C.reach_rect(Rect2(24, hauteur - 40, 620, 34)), "staff", str(adjoint.get("id", "")), signature, 17, Charte.IVOIRE, "PreparationAdjointLink")
		auteur.tooltip_text = "Auteur des remarques"
	return hauteur

## Remarque de l'adjoint pour un joueur adverse : disponibilité, rôle signalé par le dossier, puis statistiques ; omise sans donnée.
func _remarque(joueur: Dictionary, menace: String) -> Array:
	var morceaux := PackedStringArray()
	var grave := false
	if int(joueur.get("injury", 0)) > 0:
		morceaux.append("Blessé (%d sem.)" % int(joueur.get("injury", 0)))
		grave = true
	elif int(joueur.get("suspension", 0)) > 0:
		morceaux.append("Suspendu")
		grave = true
	elif joueur.get("onInternationalDuty", false): morceaux.append("En sélection nationale")
	if not menace.is_empty(): morceaux.append(menace)
	var essais := int(joueur.get("tries", 0))
	if essais >= 2: morceaux.append("%d essais cette saison" % essais)
	if int(joueur.get("playerOfMatch", 0)) > 0: morceaux.append("Homme du match × %d" % int(joueur.get("playerOfMatch", 0)))
	var retenus := PackedStringArray()
	for i in mini(2, morceaux.size()): retenus.append(morceaux[i])
	return ["  ·  ".join(retenus), grave]

## ---- Sous-pages du dossier ---------------------------------------------------------------------------

func _retour(section: Control) -> void:
	var retour := _bouton(section, Rect2(0, 0, 560, 50), "←  Retour au dossier adverse", func(): _ouvrir_sous(""), "lien", "", "PreparationSubBack")
	retour.alignment = HORIZONTAL_ALIGNMENT_LEFT

## ---- « Tous » les repères : petite fenêtre sur la Préparation voilée ----------------------------------

const DESTINATIONS_REPERE := {"selection":"Composition", "squad":"Effectif", "match":"Jour de match", "calendar":"Calendrier", "consignes":"Consignes", "international":"Sélections"}

## « J – 6 h » le jour du match (heure de la barre de temps), « J – 3 » avant ; vide sans date.
func _compte_a_rebours() -> String:
	var aujourd_hui := str(app.model.get("meta", {}).get("calendarToday", "")).left(10)
	var date := str(fixture.get("date", "")).left(10)
	if aujourd_hui.length() != 10 or date.length() != 10: return ""
	var jours := int(round((Time.get_unix_time_from_datetime_string(date + "T12:00:00") - Time.get_unix_time_from_datetime_string(aujourd_hui + "T12:00:00")) / 86400.0))
	if jours > 0: return "J – %d" % jours
	if jours < 0: return ""
	var coup := str(fixture.get("kickoffLocal", ""))
	var heure: String = BarreTemps.heure_du_modele(app.model)
	if coup.length() == 5 and heure.length() == 5:
		var minutes: int = BarreTemps._minutes(coup) - BarreTemps._minutes(heure)
		if minutes >= 60: return "J – %d h" % (minutes / 60)
		if minutes > 0: return "J – %d min" % minutes
	return "JOUR J"

func _etat_repere(check: Dictionary) -> String:
	if check.level == "info": return str({"sheet":"Prête", "tactics":"Prêtes", "calendar":"Fixé"}.get(str(check.id), _repere_court(check)))
	return str({"day":"À voir", "selection":"Incomplète"}.get(str(check.id), _repere_court(check)))

## Contenu parlant d'une colonne : visages, heure, consignes ; uniquement ce que la carrière sait.
func _contenu_repere(parent: Control, check: Dictionary, centre: float, y: float, largeur: float) -> void:
	match str(check.id):
		"day":
			var dehors := _position_courte() == "Extérieur"
			var texte := _position_courte()
			var l := R.largeur(texte, 26) + 40.0
			_icone(parent, centre - l / 2.0, y, 28, "bus" if dehors else "home", Charte.IVOIRE_2)
			D.text(parent, centre - l / 2.0 + 40.0, y + 9, texte, 26, Charte.IVOIRE, 800, R.largeur(texte, 26) + 4.0)
		"injuries": _visages_repere(parent, app.model.get("squad", []).filter(func(p: Dictionary): return float(p.get("injury", 0)) > 0), centre, y, largeur, true)
		"sheet", "selection":
			var choisis: Array = []
			for emplacement: Variant in app.model.get("selection", {}).get("slots", []):
				if not emplacement is Dictionary: continue
				var joueur := P.player(app.model, str(emplacement.get("playerId", "")))
				if not joueur.is_empty(): choisis.append(joueur)
			_visages_repere(parent, choisis, centre, y, largeur, false)
		"calendar":
			var heure := str(fixture.get("kickoffLocal", ""))
			var texte := heure.replace(":", " h ") if heure.length() == 5 else P.fixture_date({"date":fixture.get("date")})
			var chiffre := D.text(parent, centre, y + 18, texte, 50, Charte.DORE, 800, largeur, HORIZONTAL_ALIGNMENT_CENTER)
			chiffre.add_theme_font_override("font", Charte.TITRE_EXTRA)
		"tactics":
			var tactiques: Dictionary = app.model.get("tactics", {})
			var i := 0
			for cote: Array in [["attacks", "attack", ATTAQUE, "ball"], ["defenses", "defense", DEFENSE, "shield"]]:
				var rond := D.rect(parent, Rect2(centre - 70 + i * 76, y - 32, 64, 64), Color(cote[2], .18), 999)
				rond.tooltip_text = _tactic_label(tactiques.get(cote[0], []), tactiques.get(cote[1]))
				_icone(rond, 17, 32, 30, cote[3], cote[2])
				i += 1

func _visages_repere(parent: Control, joueurs: Array, centre: float, y: float, largeur: float, blesses: bool) -> void:
	if joueurs.is_empty(): return
	var places := mini(joueurs.size(), 4 if largeur >= 270.0 else 3)
	var reste := joueurs.size() - places
	var d := 62.0
	var pas := 46.0 if not blesses else 68.0
	var total := d + (places - 1) * pas + (56.0 if reste > 0 else 0.0)
	var x := centre - total / 2.0
	for i in places:
		var joueur: Dictionary = joueurs[i]
		_visage(parent, Rect2(x + i * pas, y - d / 2.0, d, d), joueur, ALERTE if blesses else Color(Charte.ENCRE, .9)).tooltip_text = str(joueur.get("name", ""))
	if reste > 0:
		var plus := D.rect(parent, Rect2(x + d + (places - 1) * pas + 6, y - 20, 50, 40), Color(PRET if not blesses else ALERTE, .18), 999)
		D.text(plus, 25, 28, "+%d" % reste, 20, PRET if not blesses else ALERTE, 800, 50, HORIZONTAL_ALIGNMENT_CENTER)

func _fenetre_reperes() -> void:
	var verifs: Array = Briefing.project(app.model).checks
	var nombre := maxi(1, verifs.size())
	var largeur := clampf(nombre * 300.0 + 40.0, 1180.0, 1900.0)
	var apres := func():
		if not is_inside_tree(): return
		state.sub = ""
		if is_instance_valid(app.navigation_controller): app.navigation_controller.observe("Préparation")
		var tous := find_child("PreparationBriefingAll", true, false) as Button
		if tous != null: tous.grab_focus()
	var fond := Fenetre.ouvrir(self, "PreparationRepereFenetre", "", "", largeur, 760, apres)
	fond.name = "PreparationAllChecks"
	var voile := find_child("PreparationRepereFenetreVoile", true, false) as Button
	if voile != null:
		for etat: String in ["normal", "hover", "pressed"]: (voile.get_theme_stylebox(etat) as StyleBoxFlat).bg_color.a = .7
	var eux := _opponent()
	var couleur := _couleur_club(eux, false) if not eux.is_empty() else Color(0, 0, 0, 0)
	var teinte_eux := Charte.club_trait(couleur if couleur.a > 0.0 else Charte.CLUB)
	var teinte_nous := Charte.club_trait(app.accent)
	_degrade(fond, Rect2(0, 0, largeur, 170), [[0.0, Charte.PANNEAU.lerp(teinte_nous, .6)], [.36, Charte.PANNEAU], [.64, Charte.PANNEAU], [1.0, Charte.PANNEAU.lerp(teinte_eux, .6)]])
	var croix := fond.find_child("PreparationRepereFenetreFermer", false, false) as Button
	if croix != null:
		croix.name = "PreparationSubBack"
		croix.move_to_front()
	var place := largeur / 2.0 - 190.0
	for i in 2:
		var club: Dictionary = app.model.club if i == 0 else eux
		if club.is_empty(): continue
		var x_blason := 34.0 if i == 0 else largeur - 190.0
		_crest(fond, club, Rect2(x_blason, 38, 84, 90))
		var nom := G.club_name(club).to_upper()
		var taille := 38
		while taille > 22 and R.largeur(nom, taille, 800) > place - 140.0: taille -= 2
		var rang := _classement_court(club).get_slice(" · ", 0).to_upper()
		if i == 0:
			var texte := D.text(fond, 134, 82, nom, taille, Charte.IVOIRE, 800, place - 140.0)
			texte.add_theme_font_override("font", Charte.TITRE_EXTRA)
			if not rang.is_empty(): _pill(fond, 134, 116, rang, NOUS, "", "PreparationRepereRankUs", 18)
		else:
			var texte := D.text(fond, x_blason - 20, 82, nom, taille, Charte.IVOIRE, 800, place - 140.0, HORIZONTAL_ALIGNMENT_RIGHT)
			texte.add_theme_font_override("font", Charte.TITRE_EXTRA)
			if not rang.is_empty(): _pill(fond, x_blason - 20 - _largeur_pill(rang, "", 18), 116, rang, EUX, "", "PreparationRepereRankThem", 18)
	var rebours := _compte_a_rebours()
	D.text(fond, largeur / 2.0, 56, "AVANT LE COUP D’ENVOI" if not rebours.is_empty() else "AVANT LA SUITE", 20, Charte.IVOIRE_2, 800, 360, HORIZONTAL_ALIGNMENT_CENTER)
	if not rebours.is_empty():
		var grand := D.text(fond, largeur / 2.0, 126, rebours, 70, Charte.IVOIRE, 800, 380, HORIZONTAL_ALIGNMENT_CENTER)
		grand.add_theme_font_override("font", Charte.TITRE_EXTRA)
		grand.name = "PreparationCountdown"
	var colonne := (largeur - 40.0) / nombre
	for index in verifs.size():
		var check: Dictionary = verifs[index]
		var x := 20.0 + colonne * index
		var centre := x + colonne / 2.0
		var teinte := _couleur_repere(check)
		var action: String = check.action
		var zone := _zone(fond, Rect2(x + 4, 184, colonne - 8, 470), func():
			state.sub = ""
			Briefing.open_action(app, action, func(): _choose(1)), "PreparationBriefingAll_" + str(check.id), check.detail)
		zone.add_theme_stylebox_override("hover", C.box(Charte.PANNEAU_2, Color.TRANSPARENT, 18, 0))
		zone.accessibility_name = check.title + " · " + check.detail
		if index > 0: D.line(fond, Vector2(x, 204), Vector2(x, 640), Color(Charte.FILET, .9))
		var rond := D.rect(fond, Rect2(centre - 74, 204, 148, 148), Color(teinte, .13), 999, teinte)
		(rond.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(4)))
		_icone(rond, 42, 74, 64, str(ICONES_REPERE.get(str(check.id), "info")), teinte)
		var etat := D.rect(fond, Rect2(centre + 34, 308, 44, 44), teinte, 999, Charte.PANNEAU)
		_icone(etat, 10, 22, 24, "check" if check.level == "info" else "warning", Charte.ENCRE)
		var nom_repere := str(REPERES.get(str(check.id), "REPÈRE"))
		var taille := 36
		while taille > 22 and R.largeur(nom_repere, taille, 800) > colonne - 24.0: taille -= 2
		var intitule := D.text(fond, centre, 408, nom_repere, taille, Charte.IVOIRE, 800, colonne - 8.0, HORIZONTAL_ALIGNMENT_CENTER)
		intitule.add_theme_font_override("font", Charte.TITRE_EXTRA)
		var mot := _etat_repere(check).to_upper()
		if _largeur_pill(mot, "", 19) > colonne - 16: mot = "OK" if check.level == "info" else "À VOIR"
		_pill(fond, centre - _largeur_pill(mot, "", 19) / 2.0, 450, mot, teinte, "", "PreparationAllChecksTitle_" + str(check.id), 19)
		_contenu_repere(fond, check, centre, 538, colonne - 16.0)
		var destination := str(DESTINATIONS_REPERE.get(action, "Ouvrir"))
		var l := R.largeur(destination, 22) + 32.0
		D.text(fond, centre - l / 2.0, 628, destination, 22, teinte if check.level != "info" else Charte.IVOIRE, 700, R.largeur(destination, 22) + 4.0)
		_icone(fond, centre - l / 2.0 + l - 22.0, 621, 20, "arrow", teinte if check.level != "info" else Charte.IVOIRE_2)
	var en_ordre := verifs.filter(func(check: Dictionary): return check.level == "info").size()
	var rail := (largeur - 40.0 - 130.0) / nombre
	for index in verifs.size():
		D.rect(fond, Rect2(28 + rail * index, 702, rail - 10, 18), _couleur_repere(verifs[index]), 999)
	var total := D.text(fond, largeur - 28, 730, "%d/%d" % [en_ordre, verifs.size()], 52, Charte.IVOIRE, 800, 120, HORIZONTAL_ALIGNMENT_RIGHT)
	total.add_theme_font_override("font", Charte.TITRE_EXTRA)
	total.name = "PreparationAllChecksCount"

## Le plan proposé par le staff : barres du rapport de force, pastilles d'effet (preparation_consignes.gd).
func _sous_conseils(section: Control) -> float:
	return Consignes.conseils(self, section)
