extends RefCounted
## Préparation › sous-page « Rapport adverse » (maquette « preparation-adversaire C » du 07/12/2026, « attaque contre
## défense ») : à gauche leur attaque (essais marqués par zone de départ, origine, leurs armes, meilleur marqueur, essais
## par tranche de 10 min), à droite leur défense en miroir, au centre leur entraîneur et leur XV sur le terrain
## (habituel / dernier match / probable). Données réelles de la fiche du club (club-sheet.cjs `rapport` et `forces`),
## lecture seule. Les petites fenêtres (essais, titulaires d'un maillot, point, style) sont celles de
## preparation_adversaire.gd et adversaire_forces.gd.
## `page` : le canevas de la Préparation (preparation_canvas.gd), dont on réutilise les aides.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Link = preload("res://ui/entity_link.gd")
const Notation = preload("res://ui/notation_staff.gd")
const ClubSheet = preload("res://ui/immersive08/club_sheet_canvas.gd")
const Rapport = preload("res://ui/immersive08/preparation_adversaire.gd")
const Forces = preload("res://ui/immersive08/adversaire_forces.gd")

const VERT := Color("3fd184")
const ROUGE := Color("ff6a6a")
## Terrain vertical (ils attaquent vers le haut) : centre du visage de chaque maillot, en % de la pelouse.
const PLACES := {1: Vector2(24, 7), 2: Vector2(50, 7), 3: Vector2(76, 7), 4: Vector2(37, 19), 5: Vector2(63, 19),
	6: Vector2(15, 30), 8: Vector2(50, 31), 7: Vector2(85, 30), 9: Vector2(40, 44), 10: Vector2(23, 56), 12: Vector2(48, 65),
	13: Vector2(67, 75), 11: Vector2(14, 76), 14: Vector2(86, 62), 15: Vector2(44, 89)}
## Origines des essais : [code, mot, icône, couleur].
const ORIGINES := [["j", "Courant", "arrow", "4aa8ff"], ["b", "Porté", "people", "ff9a4d"], ["m", "Mêlée", "lock", "b090e8"]]
const MODES := [["habituel", "Habituel"], ["dernier", "Dernier"], ["probable", "Probable"]]

## Construit la sous-page et rend sa hauteur (unités du gabarit).
static func construire(page, section: Control) -> float:
	var adversaire: Dictionary = page._opponent()
	if adversaire.is_empty(): return 70.0
	var club_id := int(adversaire.get("id", -1))
	var donnees: Dictionary = ClubSheet.cached(page.app, club_id) if club_id >= 0 else {}
	if donnees.is_empty():
		var attente: Panel = page._carte(section, Rect2(0, 0, 2248, 160), "PreparationRapportAdverse")
		page._intitule(attente, 32, 60, "Rapport adverse")
		page._texte(attente, 32, 120, "…", 26, Charte.IVOIRE_2, 300)
		if club_id >= 0: ClubSheet.request(page.app, club_id)
		return 160.0
	var etat := Rapport._etat(page, page, club_id, donnees)
	etat.habituel = donnees.get("xv", {}).get("slots", [])
	# « Probable » : le même XV que le dossier et le tableau (remplaçants d'absents compris).
	var vu: Dictionary = page._xv_adverse(club_id)
	if not vu.is_empty():
		etat.rapport = (etat.rapport as Dictionary).duplicate()
		etat.rapport["probable"] = range(1, 16).map(func(n: int): return str(vu.probable[n].get("id", "")) if vu.probable.has(n) else null)
	if Rapport.mode_xv == "dernier" and not _a_dernier(etat): Rapport.mode_xv = "habituel"
	var points := Forces.points(donnees)
	_colonne(page, section, etat, donnees, points, true)
	_colonne(page, section, etat, donnees, points, false)
	_centre(page, section, etat, donnees)
	_hommes_cles(page, section, etat, donnees)
	return 1006.0 + page.supplement

## ---- Les deux colonnes --------------------------------------------------------------------------------

static func _colonne(page, section: Control, etat: Dictionary, donnees: Dictionary, points: Array, pour: bool) -> void:
	var couleur := VERT if pour else ROUGE
	var x := 0.0 if pour else 1536.0
	var large := 712.0
	var plus: float = page.supplement
	var colonne: Panel = page._carte(section, Rect2(x, 0, large, 1006 + plus), "RapportAdverseAttaque" if pour else "RapportAdverseDefense")
	page._degrade(colonne, Rect2(0, 0, large, 1006 + plus), [[0.0, Charte.PANNEAU.lerp(couleur, .12)], [.45, Charte.PANNEAU], [1.0, Charte.PANNEAU]]).vertical = true
	var essais: Array = Rapport._filtre(etat.essais, pour)
	var titre := "LEUR ATTAQUE" if pour else "LEUR DÉFENSE"
	var large_titre := R.largeur(titre, 34, 800) + 10.0
	var x_titre := 70.0 if pour else large - 70.0 - large_titre
	var intitule := D.text(colonne, x_titre, 82, titre, 34, Charte.IVOIRE, 800, large_titre)
	intitule.add_theme_font_override("font", Charte.TITRE_EXTRA)
	page._icone(colonne, 32 if pour else large - 60, 70, 28, "ball" if pour else "shield", Charte.DORE)
	# Le grand chiffre : essais marqués (ou encaissés) ; clic = la liste.
	var total := Control.new()
	total.name = "RapportAdversePour" if pour else "RapportAdverseContre"
	total.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(total)
	var mot := ("ESSAI" if essais.size() < 2 else "ESSAIS") if pour else ("ENCAISSÉ" if essais.size() < 2 else "ENCAISSÉS")
	var chiffre := "%d" % essais.size()
	# Mesuré dans la police qui le dessine (Anton) : un total à deux ou trois chiffres reste entier.
	var large_chiffre: float = page._large_police(chiffre, Charte.TITRE_FICHE, 116) + 6.0
	var large_mot := R.largeur(mot, 32, 800) + 8.0
	var large_total := maxf(300.0, large_chiffre + large_mot + 18.0)
	D.place(total, Rect2(large - 20.0 - large_total if pour else 24.0, 14, large_total, 112))
	var debut := large_total - large_chiffre - large_mot - 10.0 if pour else 8.0
	page._zone(total, Rect2(debut - 8, 4, large_chiffre + large_mot + 26, 106), Rapport._fenetre_essais.bind(etat, essais, "Essais marqués" if pour else "Essais encaissés"), "RapportAdverseTotal" + ("Pour" if pour else "Contre"), "Liste des essais")
	var grand := D.text(total, debut, 100, chiffre, 116, couleur, 800, large_chiffre)
	grand.add_theme_font_override("font", Charte.TITRE_FICHE)
	# Anton monte plus haut que la police qui a servi à placer la case : même ligne de base que le mot.
	grand.position.y = C.px(98) - Charte.TITRE_FICHE.get_ascent(C.font_px(116))
	grand.size.y = Charte.TITRE_FICHE.get_height(C.font_px(116))
	var legende := D.text(total, debut + large_chiffre + 10.0, 98, mot, 32, Charte.IVOIRE, 800, large_mot)
	legende.add_theme_font_override("font", Charte.TITRE_EXTRA)
	# Sans point saillant relevé, les barres prennent la place : pas de grand vide.
	var aere := not points.any(func(p: Dictionary): return bool(p.fort) == pour)
	_zones(page, colonne, etat, essais, pour, large, (98.0 if aere else 74.0) + plus / 8.0)
	_origines(page, colonne, etat, essais, pour, large, (560.0 if aere else 444.0) + plus / 2.0)
	_points(page, colonne, donnees, points, pour, large)
	_temps(page, colonne, etat, essais, pour, large)
	# Début de saison : aucun match encore vu, dit à la place du meilleur marqueur ou plaqueur.
	if int(etat.matchs) == 0 and essais.is_empty():
		var mot_vide := "AUCUN MATCH VU"
		page._pill(colonne, large / 2.0 - page._largeur_pill(mot_vide, "search", 22) / 2.0, 712 + plus, mot_vide, R.BLEU, "search", "RapportAdverseAucun" + ("Pour" if pour else "Contre"), 22)

## Barres par zone de départ de l'action, de la plus proche (0-5 m) à la plus lointaine (+50 m), en miroir.
static func _zones(page, colonne: Panel, etat: Dictionary, essais: Array, pour: bool, large: float, pas: float) -> void:
	var boite := Control.new()
	boite.name = "RapportAdverseZones" if pour else "RapportAdverseZonesContre"
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(boite)
	D.place(boite, Rect2(0, 138, large, pas * 4.0))
	var comptes: Array = Rapport._par_zone(essais)
	var plus := maxi(1, comptes.max())
	var couleur := VERT if pour else ROUGE
	var course := 452.0
	for rang in 4:
		var i := 3 - rang
		var n: int = comptes[i]
		var y := rang * pas
		var h := pas - 10.0
		var libelle := str(Rapport.ZONES[i][0]).to_upper()
		var large_nombre: float = maxf(80.0, page._large_police(str(n), Charte.TITRE_FICHE, 40) + 4.0)
		var l := maxf(maxf(h, page._large_police(str(n), Charte.TITRE_FICHE, 40) + 36.0), course * float(n) / float(plus)) if n > 0 else h
		var x_barre := large - 172.0 - l if pour else 172.0
		var fond := D.rect(boite, Rect2(x_barre, y, l, h), couleur if n > 0 else Charte.PANNEAU_3, 14)
		fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nombre := D.text(boite, x_barre + 20 if pour else x_barre + l - 20, y + h / 2.0 + 15, str(n), 40, Charte.ENCRE if n > 0 else Charte.IVOIRE_3, 800, large_nombre, HORIZONTAL_ALIGNMENT_LEFT if pour else HORIZONTAL_ALIGNMENT_RIGHT)
		nombre.add_theme_font_override("font", Charte.TITRE_FICHE)
		D.text(boite, large - 152 if pour else 152, y + h / 2.0 + 8, libelle, 21, Charte.IVOIRE_2, 800, 130, HORIZONTAL_ALIGNMENT_LEFT if pour else HORIZONTAL_ALIGNMENT_RIGHT)
		var zone: Button = page._zone(boite, Rect2(24, y, large - 48, h), Rapport._fenetre_essais.bind(etat, Rapport._filtre_zone(essais, i), "%s · %s" % ["Marqués" if pour else "Encaissés", Rapport.ZONES[i][0]]), "RapportAdverseZone%s%d" % ["Pour" if pour else "Contre", i], "%d essai%s · %s" % [n, "s" if n > 1 else "", Rapport.ZONES[i][0]])
		Rapport._survol_clair(page, zone)

static func _origines(page, colonne: Panel, etat: Dictionary, essais: Array, pour: bool, large: float, haut: float) -> void:
	var x := 32.0
	if not pour:
		var total := 0.0
		for origine: Array in ORIGINES:
			total += 52.0 + _large_origine(page, essais, str(origine[0])) + R.largeur(str(origine[1]).to_upper(), 18, 800) + 12.0
		x = large - 24.0 - total
	for origine: Array in ORIGINES:
		var code := str(origine[0])
		var liste := essais.filter(func(e: Dictionary): return str(e.get("origin", "")) == code)
		var couleur := Color(str(origine[3]))
		var mot := str(origine[1]).to_upper()
		var large_nombre := _large_origine(page, essais, code)
		var l := 40.0 + large_nombre + R.largeur(mot, 18, 800)
		var boite := Control.new()
		boite.name = "RapportAdverseOrigine%s%s" % ["Pour" if pour else "Contre", code]
		boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		colonne.add_child(boite)
		D.place(boite, Rect2(x, haut, l, 52))
		page._survol_ligne(page._zone(boite, Rect2(0, 0, l, 52), Rapport._fenetre_essais.bind(etat, liste, "%s · %s" % ["Marqués" if pour else "Encaissés", Rapport.ORIGINES[code][0]]), "RapportAdverseOrigineLien%s%s" % ["Pour" if pour else "Contre", code], "%s : %d" % [Rapport.ORIGINES[code][0], liste.size()]))
		if liste.is_empty(): couleur = couleur.darkened(.45)
		page._icone(boite, 4, 26, 24, str(origine[2]), couleur)
		var nombre := D.text(boite, 36, 40, "%d" % liste.size(), 38, couleur, 800, large_nombre)
		nombre.add_theme_font_override("font", Charte.TITRE_FICHE)
		D.text(boite, 36 + large_nombre, 34, mot, 18, Charte.IVOIRE_2 if not liste.is_empty() else Charte.IVOIRE_3, 800, R.largeur(mot, 18, 800) + 4)
		x += l + 12.0

## Place du nombre d'une origine : 44 unités, davantage dès qu'il a plusieurs chiffres.
static func _large_origine(page, essais: Array, code: String) -> float:
	var n := essais.filter(func(e: Dictionary): return str(e.get("origin", "")) == code).size()
	return maxf(44.0, page._large_police(str(n), Charte.TITRE_FICHE, 38) + 6.0)

## Leurs armes (ou leurs failles) : les points relevés contre la moyenne du championnat ; un absent clé ouvre sa fiche.
static func _points(page, colonne: Panel, donnees: Dictionary, points: Array, pour: bool, large: float) -> void:
	var boite := Control.new()
	boite.name = "AdversaireForces" + ("Forts" if pour else "Faibles")
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(boite)
	D.place(boite, Rect2(0, 508 + page.supplement / 2.0, large, 140))
	var liste := points.filter(func(p: Dictionary): return bool(p.fort) == pour)
	var forces: Dictionary = donnees.get("forces") if donnees.get("forces") is Dictionary else {}
	var ligue := str(forces.get("ligue")) if forces.get("ligue") is String else ""
	var titre := ("LEURS ARMES" if pour else "LEURS FAILLES") + (" · SAISON PASSÉE" if str(forces.get("saison", "")) == "passée" else "")
	if liste.is_empty(): return
	D.text(boite, 32 if pour else large - 32, 20, titre, 18, Charte.IVOIRE_2, 800, 520, HORIZONTAL_ALIGNMENT_LEFT if pour else HORIZONTAL_ALIGNMENT_RIGHT)
	var couleur := VERT if pour else ROUGE
	var club_id := int(donnees.get("id", -1))
	var x := 0.0
	var y := 36.0
	for i in liste.size():
		var p: Dictionary = liste[i]
		var mot := str(p.libelle).to_upper()
		var l: float = page._largeur_pill(mot, str(p.icone), 19) + 26.0
		if x + l > large - 56.0 and x > 0.0:
			x = 0.0
			y += 52.0
		if y > 90.0: break
		var gauche := 32.0 + x if pour else large - 32.0 - x - l
		var fond := D.rect(boite, Rect2(gauche, y, l, 42), Color(couleur, .15), 999)
		fond.name = "AdversairePoint%s%d" % ["Fort" if pour else "Faible", i]
		fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var infobulle := "%s%s" % [str(p.chiffre), " · " + str(p.moyenne) if not str(p.moyenne).is_empty() else ""]
		var porte: Button
		if not str(p.joueur).is_empty():
			porte = page._zone_joueur(boite, Rect2(gauche, y, l, 42), {"id": p.joueur, "name": p.get("nom", "")}, club_id, fond.name + "Lien")
		else:
			var point := p
			porte = page._zone(boite, Rect2(gauche, y, l, 42), func(): Forces._fenetre_point(page, point, ligue), fond.name + "Lien", infobulle)
		porte.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .1), couleur, 999, 0))
		porte.add_theme_stylebox_override("pressed", C.box(Color(Charte.IVOIRE, .16), couleur, 999, 0))
		porte.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, 999, 0))
		page._icone(boite, gauche + 14, y + 21, 19, str(p.icone), couleur)
		D.text(boite, gauche + 42, y + 28, mot, 19, couleur, 800, R.largeur(mot, 19, 800) + 6)
		page._marque(boite, gauche + l - 28, y + 21, 14, "haut" if pour else "bas", couleur)
		x += l + 10.0

## Essais par tranche de 10 minutes : une colonne cliquable par tranche (liste des essais).
static func _temps(page, colonne: Panel, etat: Dictionary, essais: Array, pour: bool, large: float) -> void:
	var boite := Control.new()
	boite.name = "RapportAdverseTemps" if pour else "RapportAdverseTempsContre"
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(boite)
	D.place(boite, Rect2(24, 804 + page.supplement, large - 48, 186))
	var tranches: Array = Rapport._par_tranche(essais)
	var plus := maxi(1, tranches.max())
	var pas := (large - 48.0) / Rapport.TRANCHES
	var couleur := VERT if pour else ROUGE
	for t in Rapport.TRANCHES:
		var x := t * pas
		var n: int = tranches[t]
		var liste: Array = essais.filter(func(e: Dictionary): return Rapport._tranche(e) == t)
		page._survol_ligne(page._zone(boite, Rect2(x + 2, 0, pas - 4, 186), Rapport._fenetre_essais.bind(etat, liste, "%s · %s" % ["Marqués" if pour else "Encaissés", Rapport._libelle_tranche(t)]), "RapportAdverse%s%d" % ["Tranche" if pour else "Encaisse", t], "%s · %d essai%s %s" % [Rapport._libelle_tranche(t), n, "s" if n > 1 else "", "marqué%s" % ("s" if n > 1 else "") if pour else "encaissé%s" % ("s" if n > 1 else "")]))
		var h := maxf(40.0, 130.0 * float(n) / float(plus)) if n > 0 else 6.0
		var barre := D.rect(boite, Rect2(x + 5, 148 - h, pas - 10, h), couleur if n > 0 else Charte.PANNEAU_3, 8 if n > 0 else 3)
		barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if n > 0:
			var nombre := D.text(boite, x + pas / 2.0, 148 - h + 31, str(n), 28, Charte.ENCRE, 800, pas, HORIZONTAL_ALIGNMENT_CENTER)
			nombre.add_theme_font_override("font", Charte.TITRE_FICHE)
		D.text(boite, x + pas / 2.0, 178, "%d′" % (t * 10), 17, Charte.IVOIRE_2, 800, pas, HORIZONTAL_ALIGNMENT_CENTER)

## ---- Hommes clés --------------------------------------------------------------------------------------

## Meilleur marqueur sous leur attaque, meilleur plaqueur sous leur défense, meilleure note sous le terrain.
static func _hommes_cles(page, section: Control, etat: Dictionary, donnees: Dictionary) -> void:
	var boite := Control.new()
	boite.name = "AdversaireCles"
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	section.add_child(boite)
	D.place(boite, Rect2(0, 0, 2248, 1006 + page.supplement))
	var index := 0
	for homme: Array in Forces.cles(donnees):
		var categorie := str(homme[0])
		var joueur: Dictionary = homme[3]
		if categorie == "Meilleure note": _meilleure_note(page, boite, etat, joueur, str(homme[4]), index)
		else: _carte_cle(page, boite, etat, categorie, str(homme[1]), joueur, str(homme[4]), categorie == "Meilleur marqueur", index)
		index += 1

static func _ligne_cle(boite: Control, zone: Rect2, index: int, fond: Color) -> Panel:
	var ligne := D.rect(boite, zone, fond, 14)
	ligne.name = "AdversaireCle%d" % index
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	return ligne

static func _carte_cle(page, boite: Control, etat: Dictionary, categorie: String, icone: String, joueur: Dictionary, valeur: String, gauche: bool, index: int) -> void:
	var l := 664.0
	var ligne := _ligne_cle(boite, Rect2(24 if gauche else 1560, 662 + page.supplement, l, 128), index, Charte.PANNEAU_2)
	var club_id: int = etat.club_id
	page._survol_ligne(page._zone_joueur(ligne, Rect2(0, 0, l, 128), joueur, club_id, "AdversaireCleLien%d" % index))
	var absence: Array = page._absence(joueur)
	var absent := not str(absence[0]).is_empty()
	page._visage(ligne, Rect2(16 if gauche else l - 108, 18, 92, 92), joueur, page.ALERTE if absent else Color(Charte.IVOIRE, .16), absent)
	var x := 124.0 if gauche else l - 124.0
	var aligne := HORIZONTAL_ALIGNMENT_LEFT if gauche else HORIZONTAL_ALIGNMENT_RIGHT
	var mot := categorie.to_upper()
	page._icone(ligne, x if gauche else x - R.largeur(mot, 18, 800) - 32.0, 28, 22, icone, Charte.DORE)
	D.text(ligne, x + 30 if gauche else x, 35, mot, 18, Charte.DORE, 800, R.largeur(mot, 18, 800) + 8, aligne)
	var nom := str(joueur.get("name", ""))
	var court: String = page._nom_jeton(nom, 27, 300)
	var large_nom := R.largeur(court, 27) + 40.0
	var lien: Control = page._lien_joueur(ligne, Rect2(x - 4 if gauche else x - large_nom + 4, 44, large_nom, 36), joueur, 27, "AdversaireCleNom%d" % index, club_id, court)
	lien.tooltip_text = nom if court != nom else lien.tooltip_text
	var lettre := Notation.lettre_champ(joueur, "rating", false, page.app.model)
	var a_lettre := int(lettre.get("bas", -1)) >= 0
	var pas_x := x
	if a_lettre:
		Notation.pastille_note(ligne, x if gauche else x - 32.0, 100, lettre, 32)
		pas_x = x + 44.0 if gauche else x - 44.0
	if absent:
		var texte := "ABSENT · " + str(absence[1]).to_upper()
		page._pill(ligne, pas_x if gauche else pas_x - page._largeur_pill(texte, "", 17), 100, texte, page.ALERTE, "", "AdversaireCleAbsent%d" % index, 17)
	var grand := D.text(ligne, l - 22 if gauche else 22, 82, valeur, 38, Charte.DORE, 800, 200, HORIZONTAL_ALIGNMENT_RIGHT if gauche else HORIZONTAL_ALIGNMENT_LEFT)
	grand.add_theme_font_override("font", Charte.TITRE_EXTRA)

static func _meilleure_note(page, boite: Control, etat: Dictionary, joueur: Dictionary, valeur: String, index: int) -> void:
	var place := _place_note(page, _note_sur_le_terrain(page, etat))
	var l := place.size.x
	var ligne := _ligne_cle(boite, Rect2(place.position + Vector2(731, 0), place.size), index, Charte.PANNEAU_2)
	var club_id: int = etat.club_id
	page._survol_ligne(page._zone_joueur(ligne, Rect2(0, 0, l, 52), joueur, club_id, "AdversaireCleLien%d" % index))
	page._visage(ligne, Rect2(6, 5, 42, 42), joueur, Charte.DORE)
	var court: String = page._nom_jeton(str(joueur.get("name", "")), 19, 130)
	var lien: Control = page._lien_joueur(ligne, Rect2(54, 10, 180, 32), joueur, 19, "AdversaireCleNom%d" % index, club_id, court)
	lien.tooltip_text = "Meilleure note · " + str(joueur.get("name", ""))
	var note := D.text(ligne, l - 14, 36, valeur, 26, Charte.DORE, 800, 64, HORIZONTAL_ALIGNMENT_RIGHT)
	note.add_theme_font_override("font", Charte.TITRE_EXTRA)

## ---- Centre : entraîneur et leur XV sur le terrain -------------------------------------------------------

static func _centre(page, section: Control, etat: Dictionary, donnees: Dictionary) -> void:
	var panneau: Panel = page._carte(section, Rect2(731, 0, 786, 1006 + page.supplement), "RapportAdverseXV")
	var coach := str(donnees.get("coach")) if donnees.get("coach") is String else ""
	var style := str(donnees.get("coachStyle", "")) if donnees.get("coachStyle") is String else ""
	var entraineur := Control.new()
	entraineur.name = "AdversaireCoach"
	entraineur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(entraineur)
	D.place(entraineur, Rect2(16, 10, 380, 84))
	if not coach.is_empty():
		var coach_id := str(donnees.get("coachId", "")) if donnees.get("coachId") != null else ""
		page._visage(entraineur, Rect2(8, 8, 66, 66), {"id": coach_id, "name": coach}, Color(Charte.IVOIRE, .18))
		var lien := Link.name_link(page.app, entraineur, C.reach_rect(Rect2(84, 6, 290, 36)), "staff", coach_id, coach, 24, Charte.IVOIRE, "AdversaireCoachNom")
		lien.add_theme_font_override("font", Charte.TITRE_EXTRA)
		if Forces.STYLES.has(style):
			var definition: Array = Forces.STYLES[style]
			var mot := str(definition[0]).to_upper()
			var pastille := R.pastille(entraineur, 88, 66, mot, definition[1], str(definition[2]), "AdversaireCoachStyle", 18)
			page._cliquable(pastille, func(): Forces._fenetre_style(page, coach, style), "AdversaireCoachStyleLien", str(definition[0]))
		else:
			D.text(entraineur, 88, 66, "Entraîneur", 17, Charte.IVOIRE_2, 500, 200, HORIZONTAL_ALIGNMENT_LEFT, true)
	var pelouse: Panel = page._pelouse(panneau, Rect2(18, 100, 750, 828 + page.supplement), false)
	var terrain := Control.new()
	terrain.name = "RapportAdverseXVPelouse"
	terrain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(terrain)
	D.place(terrain, Rect2(0, 0, 786, 1006 + page.supplement))
	pelouse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var modes := Control.new()
	modes.name = "RapportAdverseXVModes"
	modes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(modes)
	D.place(modes, Rect2(0, 0, 786, 94))
	var pied := Control.new()
	pied.name = "RapportAdverseXVPied"
	pied.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(pied)
	D.place(pied, Rect2(0, 0, 786, 1006 + page.supplement))
	_modes(page, modes, terrain, pied, etat)
	_joueurs(page, terrain, etat)
	_pied(page, pied, etat)

## Un dernier XV a été relevé (début de saison : aucun).
static func _a_dernier(etat: Dictionary) -> bool:
	var liste: Variant = etat.rapport.get("dernier")
	return liste is Array and liste.any(func(id: Variant): return id != null)

## Un clic change le XV montré, sans autre bouton.
static func _modes(page, barre: Control, terrain: Control, pied: Control, etat: Dictionary) -> void:
	for enfant in barre.get_children():
		barre.remove_child(enfant)
		enfant.queue_free()
	var droite := 770.0
	for i in range(MODES.size() - 1, -1, -1):
		var mode: String = MODES[i][0]
		var texte: String = MODES[i][1]
		var l := R.largeur(texte, 19) + 34.0
		droite -= l
		var bouton: Button = page._bouton(barre, Rect2(droite, 26, l, 44), texte, func():
			Rapport.mode_xv = mode
			for conteneur: Control in [terrain, pied]:
				for enfant in conteneur.get_children():
					conteneur.remove_child(enfant)
					enfant.queue_free()
			_modes(page, barre, terrain, pied, etat)
			_joueurs(page, terrain, etat)
			_pied(page, pied, etat)
			var nouveau := barre.find_child("RapportAdverseXVModeLien_" + mode, true, false) as Button
			if nouveau != null: nouveau.grab_focus(), "onglet", "", "RapportAdverseXVModeLien_" + mode, mode == Rapport.mode_xv)
		if mode == "dernier" and not _a_dernier(etat):
			bouton.disabled = true
			bouton.tooltip_text = "Aucun match joué"
		bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
		bouton.add_theme_font_size_override("font_size", C.font_px(19))
		droite -= 6.0

## Les quinze maillots : le visage ouvre les titulaires du maillot, le nom la fiche du joueur.
static func _au_maillot(etat: Dictionary, numero: int) -> Array:
	if Rapport.mode_xv != "habituel": return Rapport._au_maillot(etat, numero - 1, Rapport.mode_xv)
	for emplacement: Dictionary in etat.get("habituel", []):
		if int(emplacement.get("jersey", 0)) == numero and emplacement.get("id") != null: return [str(emplacement.id), int(emplacement.get("starts", 0))]
	return Rapport._au_maillot(etat, numero - 1, "habituel")

static func _joueurs(page, terrain: Control, etat: Dictionary) -> void:
	var zone := Rect2(18, 100, 750, 828 + page.supplement)
	var menaces: Dictionary = page._menaces_par_id()
	for numero: int in PLACES.keys():
		var choix: Array = _au_maillot(etat, numero)
		var joueur: Dictionary = etat.effectif.get(str(choix[0]), {}) if not choix.is_empty() else {}
		var centre: Vector2 = zone.position + zone.size * (PLACES[numero] as Vector2) / 100.0
		var absence: Array = page._absence(joueur) if not joueur.is_empty() else ["", ""]
		var frequence := "%d/%d titularisations" % [int(choix[1]), int(etat.matchs)] if not choix.is_empty() else ""
		var infobulle := "Maillot %d" % numero
		for morceau: String in [str(joueur.get("name", "")), str(absence[0]), frequence]:
			if not morceau.is_empty(): infobulle += " · " + morceau
		page._jeton(terrain, centre, joueur, numero, {"absent": absence[0], "absent_court": absence[1], "surveiller": menaces.has(str(joueur.get("id", ""))), "etoile": page._etoile(joueur), "face": Rapport._fenetre_maillot.bind(etat, numero - 1), "face_id": "RapportAdverseMaillot%d" % numero, "face_aide": infobulle}, etat.club_id, "RapportAdverseCase%d" % numero, "RapportAdverseNom%d" % numero, 52 if C.dense() else 60, 192)
	var obstacles: Array = []
	if _note_sur_le_terrain(page, etat): obstacles.append(_place_note(page, true))
	page._ranger_absences(terrain, zone, obstacles)

## Compteurs du XV montré (habituel, dernier ou probable), comme les croix et les losanges du terrain.
static func _compteurs(page, etat: Dictionary) -> Array:
	var menaces: Dictionary = page._menaces_par_id()
	var surveilles := 0
	var absents := 0
	for numero in range(1, 16):
		var choix: Array = _au_maillot(etat, numero)
		if choix.is_empty(): continue
		var joueur: Dictionary = etat.effectif.get(str(choix[0]), {})
		if not joueur.is_empty() and not str(page._absence(joueur)[0]).is_empty(): absents += 1
		elif menaces.has(str(choix[0])): surveilles += 1
	var compteurs: Array = []
	if absents > 0: compteurs.append(["%d ABSENT%s" % [absents, "S" if absents > 1 else ""], page.ALERTE, "RapportAdverseAbsents"])
	if surveilles > 0: compteurs.append(["%d À SURVEILLER" % surveilles, page.AVOIR, "RapportAdverseSurveiller"])
	return compteurs

## La carte « meilleure note » tient à droite des compteurs, dans les trois modes ; sinon (720p) elle monte dans le
## coin libre de la pelouse.
static func _note_sur_le_terrain(page, etat: Dictionary) -> bool:
	var choisi := Rapport.mode_xv
	var matchs := int(etat.matchs)
	var fin := 0.0
	for mode: Array in MODES:
		Rapport.mode_xv = mode[0]
		var x: float = 18.0 + page._largeur_pill("%d MATCH%s" % [matchs, "S" if matchs > 1 else ""], "search", 18) + 10.0
		for compteur: Array in _compteurs(page, etat): x += page._largeur_pill(compteur[0], "", 18) + 10.0
		fin = maxf(fin, x)
	Rapport.mode_xv = choisi
	return fin + 6.0 > _place_note(page, false).position.x

## Place de la carte dans le panneau central.
static func _place_note(page, sur_le_terrain: bool) -> Rect2:
	return Rect2(786 - 24 - 306, (868.0 if sur_le_terrain else 944.0) + page.supplement, 306, 52)

static func _pied(page, panneau: Control, etat: Dictionary) -> void:
	var matchs := int(etat.matchs)
	var x := 18.0
	var texte := "%d MATCH%s" % [matchs, "S" if matchs > 1 else ""]
	var pastille := R.pastille(panneau, x, 976 + page.supplement, texte, Charte.IVOIRE, "search", "RapportAdverseMatchs", 18)
	page._cliquable(pastille, Rapport._fenetre_essais.bind(etat, etat.essais, "Tous les essais vus"), "RapportAdverseMatchsLien", "Essais des matchs vus")
	x += pastille.size.x / maxf(.01, C.density) + 10.0
	if page._xv_adverse(etat.club_id).is_empty(): return
	for compteur: Array in _compteurs(page, etat):
		var nouvelle := R.pastille(panneau, x, 976 + page.supplement, compteur[0], compteur[1], "", str(compteur[2]), 18)
		page._cliquable(nouvelle, func(): page._ouvrir_sous("xv"), str(compteur[2]) + "Lien", "Tableau détaillé de leur XV")
		x += nouvelle.size.x / maxf(.01, C.density) + 10.0
