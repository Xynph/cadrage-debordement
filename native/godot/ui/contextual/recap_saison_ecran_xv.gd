extends "res://ui/contextual/recap_saison_ecran.gd"
## Récap de saison, écran 3 : le XV de la saison (répartition par club, quinze cartes placées sur le terrain).

## Places du XV sur le terrain (numéro → coin haut gauche de la carte), maquette 2560 × 1440.
const PLACES := {1: [1085, 125], 2: [1465, 125], 3: [1845, 125], 4: [1275, 288], 5: [1655, 288], 6: [1085, 450],
	8: [1465, 450], 7: [1845, 450], 9: [1275, 612], 10: [1655, 774], 11: [893, 945], 12: [1273, 945], 13: [1655, 945],
	14: [2035, 945], 15: [1465, 1135]}

static func xv(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var joueurs: Array = v.xv_joueurs()
	var club := _d(r, "club")
	o.photo(p, 0, 100, 2560, 1236, "res://art/immersive08/champ-ground.png", "mi", 0.85, 0.75)
	o.ombre_texte(o.texte(p, "XV DE LA", Outils.ANTON, 140, Charte.CREME, 72, 110))
	o.ombre_texte(o.texte(p, "SAISON", Outils.ANTON, 140, Charte.CREME, 72, 242))
	var ligue := _d(r, "league")
	if not ligue.is_empty(): o.etiquette(p, 56, 426, str(ligue.get("name", "")), Charte.CONFIANCE, 23, "trophee", 44, false, Outils.BARLOW_GRAS)
	# Répartition par club.
	var par_club := {}
	var clubs := {}
	for j: Variant in joueurs:
		if not j is Dictionary: continue
		var c := _d(j, "club")
		var id := str(c.get("id", ""))
		par_club[id] = Outils.ent(par_club.get(id, 0)) + 1
		clubs[id] = c
	var ids: Array = par_club.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return par_club[a] > par_club[b] or (par_club[a] == par_club[b] and a == str(club.get("id", ""))))
	o.aplat(p, 70, 485, 640, 580, Outils.VERRE, 18, true)
	var mien := int(_d(r, "xv").get("mine", par_club.get(str(club.get("id", "")), 0)))
	var zc := o.zone(p, 90, 505, 600, 120, func() -> void: Fenetres.club(v, club), "RecapXvCompte")
	o.ecusson(zc, 14, 20, 76, club)
	var wm := o.largeur(str(mien), Outils.ANTON, 110)
	o.texte(zc, str(mien), Outils.ANTON, 110, Charte.CREME, 112, -20)
	o.texte(zc, "/ %d" % joueurs.size(), Outils.ANTON, 56, Charte.GRIS_VERT, 124 + wm, 40)
	var hl := minf(66.0, 400.0 / maxf(1.0, ids.size()))
	var y := 640.0
	var trait_club := Charte.club_trait(Color(str(club.get("color", "#71322f"))))
	for id: String in ids:
		var c: Dictionary = clubs[id]
		var mine := id == str(club.get("id", ""))
		var z := o.zone(p, 90, y, 600, hl, func() -> void: Fenetres.club(v, c), "RecapXvClub_" + id, 6)
		o.ecusson(z, 14, hl * 0.5 - 16, 32, c)
		o.texte(z, str(c.get("name", "")), Outils.BARLOW, minf(26.0, hl * 0.45), Charte.CREME, 60, hl * 0.5 - o.hauteur(Outils.BARLOW, minf(26.0, hl * 0.45)) * 0.5, 360)
		var nb := int(par_club[id])
		for i in nb: o.rond(z, 540 - i * 22, hl * 0.5, 15, trait_club if mine else Charte.GRIS_VERT)
		o.texte(z, str(nb), Outils.ANTON, minf(40.0, hl * 0.62), trait_club if mine else Charte.CREME, 556, hl * 0.5 - o.hauteur(Outils.ANTON, minf(40.0, hl * 0.62)) * 0.5, 40, HORIZONTAL_ALIGNMENT_RIGHT)
		o.filet(z, 0, hl - 1, 600)
		y += hl
	# Terrain.
	o.aplat(p, 810, 120, 1660, 1195, Color(0.02, 0.05, 0.05, 0.25), 18, false, Color(0.949, 0.925, 0.863, 0.18), 2)
	var trace := Trace.new()
	trace.size = p.size
	p.add_child(trace)
	for ly: float in [605.0, 765.0, 1115.0]:
		trace.tirets.append([Vector2(o.pf(812), o.pf(ly)), Vector2(o.pf(2468), o.pf(ly)), Color(0.949, 0.925, 0.863, 0.2), maxf(1.0, o.pf(2)), o.pf(14)])
	# Une seule taille par texte pour les quinze cartes (jamais une carte en police réduite), sous-titres abrégés pour tenir.
	var cartes: Array = []
	for j: Variant in joueurs:
		if j is Dictionary and PLACES.has(Outils.ent(j.get("numero", 0))): cartes.append(j)
	var noms: Array = cartes.map(func(j: Dictionary) -> String: return Outils.nom_famille(str(j.get("name", ""))))
	var tailles := {"nom":o.taille_commune(noms, Outils.BARLOW, 28, NOM_W), "detail":TAILLE_DETAIL,
		"postes":o.postes_communs(cartes.map(func(j: Dictionary) -> Dictionary: return {"nom":Outils.prenom(str(j.get("name", ""))), "poste":str(j.get("poste", j.get("pos", "")))}), Outils.DM, TAILLE_DETAIL, DETAIL_W)}
	for j: Dictionary in cartes: _carte_xv(v, p, j, PLACES[int(j.numero)], trait_club, tailles)

const NOM_W := 164.0
const DETAIL_W := 216.0
const TAILLE_DETAIL := 20.0

## Sous-titre « prénom · poste » entier : poste abrégé (table des postes), puis prénom en initiales, puis poste seul.
static func sous_titre(o: Outils, j: Dictionary, postes: Dictionary = {}) -> String:
	var poste := str(j.get("poste", j.get("pos", "")))
	var formes := Outils.formes_prenom_poste(Outils.prenom(str(j.get("name", ""))), poste, "", int(postes.get(poste, -1)))
	return o.premier_qui_tient(formes, Outils.DM, TAILLE_DETAIL, DETAIL_W)

static func _carte_xv(v: Control, p: Control, j: Dictionary, place: Array, trait_club: Color, tailles: Dictionary = {}) -> void:
	var o: Outils = v.o
	var x := float(place[0])
	var y := float(place[1])
	var mine := bool(j.get("mine", false))
	var z := o.zone(p, x, y, 352, 150, func() -> void: Fenetres.joueur(v, j), "RecapXv_%d" % Outils.ent(j.get("numero", 0)))
	if mine:
		o.aplat(z, -6, -6, 364, 162, Color(trait_club, 0.22), 16)
		o.aplat(z, 0, 0, 352, 150, Color(trait_club.darkened(0.55), 0.92), 12, true, trait_club, 3)
	else: o.aplat(z, 0, 0, 352, 150, Color(0.031, 0.059, 0.063, 0.86), 12, true)
	o.portrait(z, 12, 25, 100, j, trait_club if mine else Color.TRANSPARENT, 3)
	o.rond(z, 147, 31, 38, Charte.CREME)
	o.texte(z, str(j.get("numero", "")), Outils.ANTON, 22, Charte.ENCRE, 128, 31 - o.hauteur(Outils.ANTON, 22) * 0.5, 38, HORIZONTAL_ALIGNMENT_CENTER)
	var zn := o.zone(z, 172, 10, 172, 42, func() -> void: v.nom_joueur(j), "RecapXvNom_%d" % Outils.ent(j.get("numero", 0)), 6)
	var tn: float = tailles.get("nom", 28.0)
	o.texte(zn, Outils.nom_famille(str(j.get("name", ""))), Outils.BARLOW, tn, Charte.CREME, 4, 4 + (28.0 - tn) * 0.5, NOM_W)
	o.texte(z, sous_titre(o, j, tailles.get("postes", {})), Outils.DM, TAILLE_DETAIL, Charte.GRIS_VERT, 128, 54, DETAIL_W)
	var c := _d(j, "club")
	o.ecusson(z, 128, 84, 24, c)
	o.texte(z, _etiquette_club(c), Outils.BARLOW, 22, Charte.CREME, 160, 82, 184)
	o.texte(z, _matchs_champ(j), Outils.BARLOW, 22, Charte.CREME, 128, 114, 150)
	o.note_match(z, 128 + o.largeur(_matchs_champ(j), Outils.BARLOW, 22) + 10, 112, j.get("noteMatch"), 54, 32, 21)

## Matchs du XV de la saison : ceux du championnat seulement (la liste des joueurs compte toutes les compétitions).
static func _matchs_champ(j: Dictionary) -> String:
	return Outils.matchs(j.get("matchsChamp", j.get("matchs", 0)), "champ", true)

## Étiquette d'un club sur une carte : son abréviation (jamais un premier mot, « Le », « La »), sinon le nom entier.
static func _etiquette_club(c: Dictionary) -> String:
	var abbr := str(c.get("abbr", "")).strip_edges()
	return abbr if not abbr.is_empty() else str(c.get("name", ""))
