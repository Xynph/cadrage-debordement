extends "res://ui/contextual/recap_saison_ecran.gd"
## Récap de saison, écran 3 : NOTRE XV de la saison (affiche « maillots sur le terrain », planche C choisie le 08/12/2026).
## À gauche les chiffres de ce XV ; poste sans joueur éligible : maillot vide. Le XV du championnat part par courrier.

const Tenue = preload("res://ui/tenue_club.gd")
const EquipeType = preload("res://ui/equipe_type_view.gd")

## Places du XV sur le terrain (numéro → coin haut gauche du maillot), maquette 2560 × 1440.
const PLACES := {1: [1085, 128], 2: [1465, 128], 3: [1845, 128], 4: [1275, 325], 5: [1655, 325], 6: [1085, 522],
	8: [1465, 522], 7: [1845, 522], 9: [1275, 719], 10: [1655, 719], 11: [830, 916], 12: [1253, 916], 13: [1677, 916],
	14: [2100, 916], 15: [1465, 1113]}
const CASE_W := 350.0
const CASE_H := 192.0

static func xv(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var joueurs: Array = v.club_xv_joueurs()
	var club := _d(r, "club")
	var bilan := _d(_d(r, "clubXv"), "bilan")
	var trait_club := Charte.club_trait(Color(str(club.get("color", "#71322f"))))
	o.photo(p, 0, 100, 2560, 1236, "res://art/immersive08/champ-ground.png", "mi", 0.85, 0.75)
	o.ombre_texte(o.texte(p, "XV DE LA", Outils.ANTON, 140, Charte.CREME, 72, 110))
	o.ombre_texte(o.texte(p, "SAISON", Outils.ANTON, 140, Charte.CREME, 72, 242))
	o.aplat(p, 70, 440, 640, 860, Outils.VERRE, 18, true)
	var zc := o.zone(p, 90, 456, 600, 112, func() -> void: Fenetres.club(v, club), "RecapXvCompte")
	o.ecusson(zc, 14, 16, 76, club)
	o.texte(zc, str(club.get("name", "")), Outils.BARLOW_GRAS, 34, Charte.CREME, 108, 14, 480)
	o.texte(zc, "%d / 15" % joueurs.size(), Outils.ANTON, 36, trait_club, 108, 56)
	var y := 586.0
	if not bilan.is_empty():
		var moyenne := Outils.nb(bilan.get("moyenne", 0))
		o.texte(p, "MOYENNE DU XV", Outils.BARLOW_GRAS, 26, Charte.GRIS_VERT, 104, y + 34)
		o.texte(p, Outils.virgule(moyenne), Outils.ANTON, 104, Charte.couleur_note(moyenne), 430, y - 16, 250, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 128.0
		var lignes := [["Âge moyen", Outils.virgule(Outils.nb(bilan.get("age", 0))), Charte.CREME],
			["Essais", str(Outils.ent(bilan.get("essais", 0))), Charte.REPOS],
			["Points", str(Outils.ent(bilan.get("points", 0))), Charte.ATTRIBUT_55],
			["Hommes du match", str(Outils.ent(bilan.get("hommeDuMatch", 0))), Charte.CONFIANCE],
			["23 ans et moins", str(Outils.ent(bilan.get("jeunes", 0))), Charte.CREME],
			["Au XV du championnat", str(Outils.ent(bilan.get("championnat", 0))), Charte.CONFIANCE]]
		for l: Array in lignes:
			o.filet(p, 104, y, 576)
			o.texte(p, str(l[0]), Outils.BARLOW, 28, Charte.CREME, 104, y + 18, 440)
			o.texte(p, str(l[1]), Outils.ANTON, 36, l[2], 540, y + 10, 140, HORIZONTAL_ALIGNMENT_RIGHT)
			y += 74.0
	# XV du championnat sans courrier (carrière déjà au-delà de la finale) : la vue existante reste accessible d'ici.
	if not bool(r.get("bilanCourrier", false)) and not v.xv_joueurs().is_empty() and EquipeType.disponible(v.app.model):
		var ligue := str(_d(r, "league").get("id", ""))
		var zl := o.zone(p, 104, 1208, 576, 68, func() -> void: EquipeType.ouvrir(v.app, ligue, "saison"), "RecapXvChampionnat", 999)
		o.aplat(zl, 0, 0, 576, 68, Color(Charte.CONFIANCE, 0.18), 12, false, Charte.CONFIANCE, 2)
		o.texte(zl, "XV du championnat", Outils.BARLOW_GRAS, 28, Charte.CREME, 0, 34 - o.hauteur(Outils.BARLOW_GRAS, 28) * 0.5, 576, HORIZONTAL_ALIGNMENT_CENTER)
	# Terrain.
	o.aplat(p, 810, 120, 1660, 1195, Color(0.02, 0.05, 0.05, 0.25), 18, false, Color(0.949, 0.925, 0.863, 0.18), 2)
	var trace := Trace.new()
	trace.size = p.size
	p.add_child(trace)
	for ly: float in [517.0, 714.0, 1108.0]:
		trace.tirets.append([Vector2(o.pf(812), o.pf(ly)), Vector2(o.pf(2468), o.pf(ly)), Color(0.949, 0.925, 0.863, 0.2), maxf(1.0, o.pf(2)), o.pf(14)])
	var par_numero := {}
	for j: Variant in joueurs:
		if j is Dictionary: par_numero[Outils.ent(j.get("numero", 0))] = j
	# Une seule taille de nom pour les quinze maillots.
	var noms: Array = par_numero.values().map(func(j: Dictionary) -> String: return Outils.nom_famille(str(j.get("name", ""))))
	var taille := o.taille_commune(noms, Outils.BARLOW_GRAS, 32, CASE_W - 24.0)
	for numero: int in PLACES:
		_case_xv(v, p, numero, par_numero.get(numero, {}), club, trait_club, taille)

static func _case_xv(v: Control, p: Control, numero: int, j: Dictionary, club: Dictionary, trait_club: Color, taille: float) -> void:
	var o: Outils = v.o
	var x := float(PLACES[numero][0])
	var y := float(PLACES[numero][1])
	var z: Control
	if j.is_empty():
		z = Control.new()
		z.name = "RecapXvVide_%d" % numero
		z.mouse_filter = Control.MOUSE_FILTER_IGNORE
		z.position = Vector2(o.pf(x), o.pf(y))
		z.size = Vector2(o.pf(CASE_W), o.pf(CASE_H))
		p.add_child(z)
		o.aplat(z, 118, 8, 114, 104, Color(0.02, 0.05, 0.05, 0.45), 18, false, Color(0.949, 0.925, 0.863, 0.35), 2)
	else:
		z = o.zone(p, x, y, CASE_W, CASE_H, func() -> void: Fenetres.joueur(v, j), "RecapXv_%d" % numero)
		var kit := Tenue.maillot(club, Vector2(o.pf(124), o.pf(124)))
		if kit != null:
			kit.position = Vector2(o.pf(113), 0)
			kit.size = Vector2(o.pf(124), o.pf(124))
			z.add_child(kit)
		else: o.aplat(z, 118, 8, 114, 104, trait_club, 18)
	o.rond(z, 175, 62, 46, Charte.CREME)
	o.texte(z, str(numero), Outils.ANTON, 26, Charte.ENCRE, 152, 62 - o.hauteur(Outils.ANTON, 26) * 0.5, 46, HORIZONTAL_ALIGNMENT_CENTER)
	if j.is_empty(): return
	var zn := o.zone(z, 8, 116, CASE_W - 16, 40, func() -> void: v.nom_joueur(j), "RecapXvNom_%d" % numero, 6)
	o.aplat(zn, 0, 0, CASE_W - 16, 40, Color(0.031, 0.059, 0.063, 0.82), 8)
	o.texte(zn, Outils.nom_famille(str(j.get("name", ""))), Outils.BARLOW_GRAS, taille, Charte.CREME, 4, 20 - o.hauteur(Outils.BARLOW_GRAS, taille) * 0.5, CASE_W - 24, HORIZONTAL_ALIGNMENT_CENTER)
	var matchs := Outils.matchs(j.get("matchs", 0), "tout", true)
	# Mesure à la taille réellement dessinée (plancher de 13 px à 1280) : la note ne recouvre pas le texte.
	var tm := maxf(22.0, float(Outils.PLANCHER_PX) / o.k)
	var largeur := o.largeur(matchs, Outils.DM, tm)
	var debut := (CASE_W - largeur - 12.0 - 58.0) * 0.5
	o.ombre_texte(o.texte(z, matchs, Outils.DM, tm, Charte.CREME, debut, 160))
	o.note_match(z, debut + largeur + 12.0, 159, j.get("noteMatch"), 58, 32, 22)
