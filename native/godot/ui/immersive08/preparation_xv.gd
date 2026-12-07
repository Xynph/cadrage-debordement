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
	# XV affiché (terrain, rapport « Probable », tableau) : la composition probable du moteur, joueurs disponibles seulement
	# (choix de Léo du 07/12/2026). Un maillot sans joueur disponible reste vide ; les absents ne sont qu'à droite.
	var onze := {}
	var pris := {}
	for numero in range(1, 16):
		if numero - 1 >= probable.size() or probable[numero - 1] == null: continue
		var choix: Dictionary = effectif.get(str(probable[numero - 1]), {})
		if choix.is_empty() or pris.has(str(choix.get("id", ""))) or not str(_absence(choix)[0]).is_empty(): continue
		onze[numero] = choix
		pris[str(choix.get("id", ""))] = true
	# Absents : titulaires habituels indisponibles, avec le joueur probable à leur maillot.
	var absents: Array = []
	for numero in range(1, 16):
		var habituel: Dictionary = habituels.get(numero, {})
		if habituel.is_empty() or str(_absence(habituel)[0]).is_empty(): continue
		absents.append({"numero": numero, "joueur": habituel, "remplacant": onze.get(numero, {})})
	return {"donnees": donnees, "effectif": effectif, "absents": absents, "probable": onze}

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

## Leur XV probable sur le terrain : visages, noms (fiche), lettres, joueurs à surveiller en losange ; aucun absent.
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
	for numero: int in PLACES_XV.keys():
		var joueur: Dictionary = xv.probable.get(numero, {})
		var centre: Vector2 = zone_terrain.position + zone_terrain.size * (PLACES_XV[numero] as Vector2) / 100.0
		_jeton(panneau, centre, joueur, numero, {"surveiller": menaces.has(str(joueur.get("id", ""))), "etoile": _etoile(joueur)}, club_id, "PreparationTheirXICell%d" % numero, "PreparationTheirXIName_%d" % numero, 56 if C.dense() else 68, 206)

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

## Colonne de droite : les joueurs à surveiller puis TOUS les absents. La mise en page se resserre avec leur nombre
## (`_plan_colonne`) : jamais de liste coupée ni de défilement.
func _surveiller(section: Control, rectangle: Rect2) -> void:
	var panneau := _carte(section, rectangle, "PreparationThreats")
	var large := rectangle.size.x
	var menaces: Array = reports.get("threats", [])
	var adversaire := _opponent()
	var club_id := int(adversaire.get("id", -1))
	var vu := _xv_adverse(club_id)
	var nombre := mini(3, menaces.size())
	var plan := _plan_colonne(nombre, vu.get("absents", []).size(), rectangle.size.y)
	var mode: String = plan.mode
	var grande := mode == "grande"
	_marque(panneau, 24, 35 if grande else 23, 20, "losange", AVOIR)
	_intitule(panneau, 54, 46 if grande else 33, "À surveiller", 28)
	var y := 60.0 if grande else 44.0 if mode == "ligne" else 40.0
	if nombre == 0: _pill(panneau, 24, y + (36 if grande else 24), "Non publié" if reports.is_empty() else "Aucun joueur désigné", R.BLEU, "", "PreparationThreatsEmpty", 18)
	var numeros := _numeros_probables(vu)
	var pas := 90.0 if nombre <= 2 else 80.0
	if mode == "ligne": pas = _pas_ligne()
	var tuile := (large - 20.0) / maxf(1.0, nombre)
	for i in nombre:
		var menace: Dictionary = menaces[i]
		var carte := Panel.new()
		carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.name = "PreparationThreat%d" % i
		carte.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		panneau.add_child(carte)
		var l := tuile if mode == "tuiles" else large - 20.0
		var h := 104.0 if mode == "tuiles" else pas - (4.0 if grande else 0.0)
		D.place(carte, Rect2(10.0 + (tuile * i if mode == "tuiles" else 0.0), y + (0.0 if mode == "tuiles" else pas * i), l, h))
		D.line(carte, Vector2(10, 0), Vector2(l - 10, 0), Color(Charte.FILET, .9))
		if _joueur_ouvrable(menace, club_id): _survol_ligne(_zone_joueur(carte, Rect2(0, 1, l, h - 2), menace, club_id, "PreparationThreatCard%d" % i))
		var pid := str(menace.get("id", ""))
		var hors := not vu.is_empty() and not numeros.has(pid)
		# Remplaçant d'un absent : la carte dit le numéro qu'il portera.
		var remplace: bool = vu.get("absents", []).any(func(a: Dictionary): return str(a.remplacant.get("id", "")) == pid)
		var mention := "hors XV" if hors else "n° %d" % int(numeros.get(pid, 0)) if remplace else ""
		var age := " · %d ans" % int(menace.get("age", 0)) if _nombre(menace.get("age")) else ""
		var poste := str(menace.get("pos", ""))
		var seule := mention.left(1).to_upper() + mention.substr(1)
		var essais: Array = [poste + age] if mention.is_empty() else [poste + age + " · " + mention, poste + " · " + mention, seule + age, seule]
		var role: Array = ROLES.get(str(menace.get("role", "")), [str(menace.get("role", "")), "info"])
		var large_role := _largeur_pill(str(role[0]).to_upper(), role[1], 17)
		# Danger du joueur : la même lettre que sur le terrain ; mot toujours écrit dessous (ou en infobulle).
		var vue := _lettre_menace(menace)
		var lettre: Dictionary = vue[0]
		var legende: String = vue[1]
		var corps := 46 if grande else 36
		var large_note := Notation.largeur_note(lettre, corps)
		var place_note := Vector2(l - 50.0 - large_note / 2.0, h / 2.0 - 9.0)
		if mode == "ligne": place_note = Vector2(l - 12.0 - large_note, h / 2.0)
		elif mode == "tuiles": place_note = Vector2(l - 10.0 - large_note, 86.0)
		# Une seule ligne ou une tuile : visage plus petit, le poste cède avant la mention « hors XV » ou le numéro.
		var nom_complet := str(menace.get("name", ""))
		if grande:
			_visage(carte, Rect2(10, (h - 70) / 2.0, 70, 70), menace, AVOIR, false, false)
			_nom_colonne(carte, Rect2(92, h / 2.0 - 36, 330, 38), menace, 25, "PreparationThreatName%d" % i, club_id, nom_complet)
			# « Hors XV » n'est jamais coupé : l'âge puis le poste cèdent la place quand la ligne est courte (720p).
			var libre := minf(330.0, l - 108.0 - large_role - 108.0) if C.dense() else 330.0
			_texte(carte, 96, h / 2.0 + 28, _premier_qui_tient(essais, libre - 6.0), 18, Charte.IVOIRE_2, libre)
			_pill(carte, l - 108.0 - large_role, h / 2.0 + (18.0 if C.dense() else 0.0), str(role[0]).to_upper(), AVOIR, role[1], "PreparationThreatRole%d" % i, 17)
		elif mode == "ligne":
			var d := h - 6.0
			_visage(carte, Rect2(10, 3, d, d), menace, AVOIR, false, false)
			var x_role := l - 72.0 - large_role
			var ajuste := _nom_ajuste(nom_complet, 22, 190.0)
			var large_nom := _large_bouton(ajuste[0], ajuste[1]) + _large_info()
			var x_nom := 18.0 + d
			_nom_colonne(carte, Rect2(x_nom, h / 2.0 - 19, large_nom, 38), menace, ajuste[1], "PreparationThreatName%d" % i, club_id, ajuste[0])
			var x_poste := x_nom + large_nom + 8.0
			var libre := x_role - x_poste - 8.0
			var ligne := _premier_qui_tient(essais + ([poste] if mention.is_empty() else []), libre - 6.0)
			if _largeur(ligne, 17) <= libre - 6.0: _texte(carte, x_poste, h / 2.0 + 7, ligne, 17, Charte.IVOIRE_2, libre)
			_pill(carte, x_role, h / 2.0, str(role[0]).to_upper(), AVOIR, role[1], "PreparationThreatRole%d" % i, 17)
		else:
			var ajuste := _nom_ajuste(nom_complet, 21, _place_texte(l - 4.0))
			_nom_colonne(carte, Rect2(2, 4, l - 4.0, 40), menace, ajuste[1], "PreparationThreatName%d" % i, club_id, ajuste[0])
			_visage(carte, Rect2(6, 56, 44, 44), menace, AVOIR, false, false)
			_pill(carte, 56, 66, str(role[0]).to_upper(), AVOIR, "", "PreparationThreatRole%d" % i, 16)
			var libre := place_note.x - 58.0 - 4.0
			_texte(carte, 56, 96, seule if not mention.is_empty() else _premier_qui_tient([poste], libre - 6.0), 16, Charte.IVOIRE_2, libre)
		var pastille := Notation.pastille_note(carte, place_note.x, place_note.y, lettre, corps, "PreparationThreatLevel%d" % i)
		pastille.set_meta("valeur", Notation.texte_note(lettre))
		var etiquette := _etiquette(carte, l - 50.0, h / 2.0 + 31.0, legende, 100, HORIZONTAL_ALIGNMENT_CENTER)
		etiquette.name = "PreparationThreatLevelLabel%d" % i
		if C.dense() or not grande:
			etiquette.visible = false
			pastille.tooltip_text = legende
	_absents(panneau, plan, rectangle.size, vu, club_id)

func _premier_qui_tient(essais: Array, largeur: float) -> String:
	for essai: String in essais:
		if _largeur(essai, 18) <= largeur: return essai
	return str(essais.back())

func _pas_ligne() -> float:
	return 50.0 if C.dense() else 56.0

## La disposition la plus aérée qui liste tous les absents : grandes cartes puis une colonne avec remplaçants, cartes sur une
## ligne, deux colonnes, enfin les trois à surveiller côte à côte. Rend {mode, colonnes, haut (liste des absents), pas}.
func _plan_colonne(menaces: int, absents: int, hauteur: float) -> Dictionary:
	var mini_rang := C.reach(36.0)
	var plan := {}
	for essai: Array in [["grande", 1, 58.0], ["ligne", 1, mini_rang], ["grande", 2, mini_rang], ["ligne", 2, mini_rang], ["tuiles", 2, mini_rang]]:
		var haut: float = 60.0 + (menaces * (90.0 if menaces <= 2 else 80.0) if menaces > 0 else 80.0) + 62.0
		if essai[0] == "ligne": haut = 44.0 + maxi(1, menaces) * _pas_ligne() + 36.0
		elif essai[0] == "tuiles": haut = 40.0 + (104.0 if menaces > 0 else 50.0) + 34.0
		var rangs := maxi(1, ceili(absents / float(essai[1])))
		var libre := hauteur - haut - 2.0
		plan = {"mode": essai[0], "colonnes": essai[1], "haut": haut, "pas": minf(64.0, libre / rangs)}
		if rangs * float(essai[2]) <= libre: break
	return plan

## Tous les titulaires habituels indisponibles, par numéro. Une colonne : avec le joueur probable à leur maillot ; deux
## colonnes (beaucoup d'absents) : le numéro suffit, le remplaçant est à ce maillot sur le terrain.
func _absents(panneau: Control, plan: Dictionary, taille: Vector2, xv: Dictionary, club_id: int) -> void:
	if xv.is_empty(): return
	var absents: Array = xv.absents
	var colonnes: int = plan.colonnes
	var y: float = plan.haut
	var grande: bool = plan.mode == "grande"
	var seulement_blesses: bool = absents.all(func(a: Dictionary): return int(a.joueur.get("injury", 0)) > 0)
	var croix := D.rect(panneau, Rect2(24, y - (42 if grande else 32), 28, 28), ALERTE, 999)
	_croix(croix, 28)
	var titre := "Blessés" if seulement_blesses and not absents.is_empty() else "Absents"
	_intitule(panneau, 62, y - (17 if grande else 7), titre + (" · remplaçants" if colonnes == 1 else ""), 28)
	if absents.is_empty():
		_pill(panneau, 24, y + 34, "AUCUN ABSENT DANS LEUR XV", PRET, "check", "PreparationAbsentsNone", 18)
		return
	var menaces := _menaces_par_id()
	var pas: float = plan.pas
	var rangs := ceili(absents.size() / float(colonnes))
	var largeur := (taille.x - 16.0) / colonnes
	var mise := _mise_remplacants(absents, taille.x, colonnes == 1 and pas >= 58.0)
	for i in absents.size():
		var zone := Rect2(8.0 + largeur * (i / rangs), y + pas * (i % rangs), largeur, pas)
		_ligne_absent(panneau, zone, i, absents[i], club_id, menaces, colonnes, mise)

## Colonnes communes à toutes les lignes de remplaçants, d'après le nom et la lettre les plus larges : visage et motif en
## toutes lettres tant que le plus long nom tient, sinon motif abrégé, sinon sans visage (il est sur le terrain).
func _mise_remplacants(absents: Array, large: float, riche: bool) -> Dictionary:
	var nom_large := 0.0
	var note := 36.0 if riche else 30.0
	var large_note := 0.0
	var motif_large := 0.0
	var absent_large := 0.0
	for absent: Dictionary in absents:
		motif_large = maxf(motif_large, _largeur_pill(str(_absence(absent.joueur)[1]).to_upper(), "", 16))
		absent_large = maxf(absent_large, R.largeur(PersonName.surname(str(absent.joueur.get("name", ""))), 15))
		var suivant: Dictionary = absent.remplacant
		if suivant.is_empty(): continue
		nom_large = maxf(nom_large, R.largeur(PersonName.surname(str(suivant.get("name", ""))), 20))
		var lettre := Notation.lettre_champ(suivant, "rating", false, app.model)
		if int(lettre.get("bas", -1)) >= 0: large_note = maxf(large_note, Notation.largeur_note(lettre, int(note)))
	var x_note := large - 8.0 - maxf(note, large_note)
	var essais: Array = [{"court": true, "fleche": 386.0, "visage": -1.0, "nom": 424.0}]
	if riche: essais = [{"court": false, "fleche": 436.0, "visage": 464.0, "nom": 516.0}, {"court": true, "fleche": 394.0, "visage": 424.0, "nom": 476.0}, {"court": true, "fleche": 394.0, "visage": -1.0, "nom": 424.0}]
	var mise: Dictionary = essais.back()
	# Motif en toutes lettres : détaché de la flèche, sans couper le nom de l'absent à sa gauche.
	var x_motif := 322.0 if riche else 316.0
	var plein := minf(x_motif, 436.0 - 8.0 - motif_large)
	for essai: Dictionary in essais:
		if not bool(essai.court) and absent_large > _place_texte(plein - 86.0): continue
		if nom_large <= _place_texte(x_note - 4.0 - float(essai.nom)):
			mise = essai
			break
	mise.merge({"x_note": x_note, "note": note, "x_motif": x_motif if bool(mise.court) else plein})
	return mise

func _ligne_absent(panneau: Control, zone: Rect2, i: int, absent: Dictionary, club_id: int, menaces: Dictionary, colonnes: int, mise: Dictionary) -> void:
	var joueur: Dictionary = absent.joueur
	var centre := zone.get_center().y
	var x := zone.position.x
	var riche := colonnes == 1 and zone.size.y >= 58.0
	D.line(panneau, Vector2(x + 12, zone.position.y), Vector2(zone.end.x - 12, zone.position.y), Color(Charte.FILET, .9))
	if _joueur_ouvrable(joueur, club_id): _survol_ligne(_zone_joueur(panneau, Rect2(x + 2, zone.position.y + 1, zone.size.x - 4, zone.size.y - 2), joueur, club_id, "PreparationAbsentCase%d" % i))
	var x_nom := x + 46.0
	if colonnes == 1:
		var d := 54.0 if riche else minf(40.0, zone.size.y - 4.0)
		var x_visage := x + (12.0 if riche else 46.0)
		_visage(panneau, Rect2(x_visage, centre - d / 2.0, d, d), joueur, ALERTE, true)
		_numero_absent(panneau, x + (4.0 if riche else 10.0), centre + (13.0 if riche else 0.0), int(absent.numero), i)
		x_nom = x_visage + d + 8.0
	else: _numero_absent(panneau, x + 10.0, centre, int(absent.numero), i)
	var motif := str(_absence(joueur)[1]).to_upper()
	if colonnes > 1 or bool(mise.court): motif = _motif_court(motif)
	var large_motif := _largeur_pill(motif, "", 16)
	var x_motif: float = zone.end.x - 6.0 - large_motif if colonnes > 1 else float(mise.x_motif)
	var ajuste := _nom_ajuste(str(joueur.get("name", "")), 21, _place_texte(x_motif - x_nom - 4.0))
	var nom := _nom_colonne(panneau, Rect2(x_nom, centre - (30 if riche else 19), x_motif - x_nom - 4.0, 34 if riche else 38), joueur, ajuste[1], "PreparationAbsent%d" % i, club_id, ajuste[0])
	if nom is Button:
		for etat in ["font_color", "font_focus_color"]: (nom as Button).add_theme_color_override(etat, ALERTE.lightened(.3))
	if riche: _texte(panneau, x_nom + 4.0, centre + 22, str(joueur.get("pos", "")), 16, Charte.IVOIRE_2, x_motif - x_nom - 10.0)
	_pill(panneau, x_motif, centre, motif, ALERTE, "", "PreparationAbsentDuree%d" % i, 16)
	var suivant: Dictionary = absent.remplacant
	if colonnes > 1 or suivant.is_empty(): return
	var a_suivre := menaces.has(str(suivant.get("id", "")))
	_icone(panneau, mise.fleche, centre, 20, "arrow", Charte.IVOIRE_2)
	var x_suivant: float = mise.nom
	var x_visage: float = mise.visage
	if x_visage >= 0.0: _visage(panneau, Rect2(x_visage, centre - 24, 48, 48), suivant, AVOIR if a_suivre else PRET.darkened(.25))
	if a_suivre: _marque(panneau, x_visage + 36.0 if x_visage >= 0.0 else x_suivant - 18.0, centre - 20 if x_visage >= 0.0 else centre, 16, "losange", AVOIR).name = "PreparationRemplacantLosange%d" % i
	var libre: float = float(mise.x_note) - 4.0 - x_suivant
	var famille := PersonName.surname(str(suivant.get("name", "")))
	var corps := 20
	while corps > 15 and R.largeur(famille, corps) > _place_texte(libre): corps -= 1
	_nom_colonne(panneau, Rect2(x_suivant, centre - 19, libre, 38), suivant, corps, "PreparationRemplacant%d" % i, club_id, RapportAdverse._couper(famille, corps, _place_texte(libre)))
	var lettre := Notation.lettre_champ(suivant, "rating", false, app.model)
	if int(lettre.get("bas", -1)) >= 0: Notation.pastille_note(panneau, mise.x_note, centre, lettre, int(mise.note), "PreparationRemplacantNiveau%d" % i)

## Colonne de droite : le (i) se pose À CÔTÉ du nom, centré sur sa ligne, jamais en exposant sur les lettres.
func _large_info() -> float:
	return (maxf(14.0, float(C.px(18))) + 3.0) / C.density

func _large_bouton(texte: String, taille: int) -> float:
	return R.largeur(texte, taille) + (2.0 * C.px(4) + 2.0) / C.density

## Largeur de texte disponible quand le nom et son (i) doivent tenir dans `largeur`.
func _place_texte(largeur: float) -> float:
	return largeur - _large_info() - (2.0 * C.px(4) + 2.0) / C.density

func _nom_colonne(parent: Node, rectangle: Rect2, joueur: Dictionary, taille: int, id: String, club_id: int, legende: String) -> Control:
	var large := minf(rectangle.size.x - _large_info(), _large_bouton(legende, taille))
	var lien := _lien_joueur(parent, Rect2(rectangle.position, Vector2(large, rectangle.size.y)), joueur, taille, id, club_id, legende)
	lien.set_meta("info_dehors", 0.0)
	return lien

## Numéro du maillot de l'absent : le même rond que sur le terrain.
func _numero_absent(parent: Control, x: float, centre_y: float, numero: int, i: int) -> void:
	var rond := D.rect(parent, Rect2(x, centre_y - 14, 28, 28), Charte.ENCRE, 999, PRET.darkened(.25))
	rond.name = "PreparationAbsentNumero%d" % i
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.text(rond, 14, 20, str(numero), 17, Charte.IVOIRE, 800, 28, HORIZONTAL_ALIGNMENT_CENTER)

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
		morceaux.append("Blessé (%s)" % preload("res://ui/club_mail.gd").duree_blessure(joueur, "%d sem." % int(joueur.get("injury", 0))))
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
