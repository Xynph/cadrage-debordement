extends "res://ui/contextual/recap_saison_ecran.gd"
## Récap de saison, écran 4 : les joueurs. À gauche le joueur « sur la scène » (le joueur de la saison, ou la ligne du mur
## cliquée : choix de Léo du 08/12/2026, sans fenêtre), à droite le mur des joueurs façon Effectif.

static func joueurs(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var bloc := _d(r, "players")
	var liste := _a(bloc, "list")
	var sp := _d(bloc, "seasonPlayer")
	var distingue := not sp.is_empty()
	var xv := _ids_xv(v)
	if sp.is_empty():
		# Sans joueur de la saison : le meilleur de la liste, sans distinction.
		for j: Variant in liste:
			if j is Dictionary and (sp.is_empty() or Outils.nb(j.get("moyenne", 0)) > Outils.nb(sp.get("moyenne", 0))): sp = j
	for j: Variant in liste:
		if j is Dictionary and str(j.get("id", "")) == str(sp.get("id", "")): sp = sp.merged(j)
	var vu := sp
	for j: Variant in liste:
		if j is Dictionary and not v.joueur_vu.is_empty() and str(j.get("id", "")) == v.joueur_vu and v.joueur_vu != str(sp.get("id", "")): vu = j
	o.photo(p, 0, 100, 1408, 1236, "res://art/immersive08/match-tunnel.png", "normal", 0.85, 0.4)
	if not vu.is_empty():
		var est_saison := str(vu.get("id", "")) == str(sp.get("id", ""))
		_commandes(v, p, vu, liste, distingue, est_saison)
		_scene(v, p, vu, distingue and est_saison, xv.has(str(vu.get("id", ""))))
	var d := _droite(v, p, "jou", "JOUEURS")
	_titre_section(o, d, 262, "MUR DES JOUEURS")
	# Pastilles cliquables : jeunes lancés (portraits), nos joueurs du XV de la saison.
	var px := 1108.0
	# Pastilles mesurées à la taille réellement dessinée (plancher de 13 px à 1280), sinon le texte déborde du fond.
	var tp := maxf(22.0, float(Outils.PLANCHER_PX) / o.k)
	var jeunes := _a(_d(r, "youth"), "launched")
	var lances := jeunes.size()
	if lances > 0:
		var mot := "%d jeune%s" % [lances, "s" if lances > 1 else ""]
		var wj := o.largeur(mot, Outils.DM, tp) + 44.0 * 0.8 + tp * 1.35
		var zj := o.zone(d, px - wj, 266, wj, 44, func() -> void: Fenetres.liste_joueurs(v, "Jeunes", "JEUNES LANCÉS", jeunes, Charte.REPOS), "RecapJeunesLances", 999)
		o.pilule(zj, wj, 0, mot, Color(Charte.REPOS, 0.18), Charte.REPOS, tp, "toque", 44, true)
		px -= wj + 12.0
	var dans_xv := int(_d(r, "xv").get("mine", 0)) if r.get("xv") is Dictionary else 0
	if dans_xv > 0:
		var mot_xv := "%d au XV du champ." % dans_xv
		var wx := o.largeur(mot_xv, Outils.DM, tp) + 44.0 * 0.8 + tp * 1.35
		var zx2 := o.zone(d, px - wx, 266, wx, 44, func() -> void: Fenetres.liste_joueurs(v, "XvClub", "AU XV DU CHAMPIONNAT", _nos_xv(v), Charte.CONFIANCE), "RecapDansLeXv", 999)
		o.pilule(zx2, wx, 0, mot_xv, Color(Charte.CONFIANCE, 0.2), Charte.CONFIANCE, tp, "trophee", 44, true)
	# Les chiffres du mur comptent toutes les compétitions : périmètre écrit au-dessus des colonnes.
	var perimetre := o.texte(d, Outils.PERIMETRES.tout.to_upper(), Outils.BARLOW_GRAS, 19, Charte.CREME, 606, 318, 414, HORIZONTAL_ALIGNMENT_CENTER, 1)
	perimetre.name = "RecapMurPerimetre"
	o.aplat(d, 610, 345, 406, 2, Charte.FILET)
	var cols := [["M", 636], ["MOY.", 706], ["ESS.", 782], ["PTS", 852], ["HDM", 920], ["PROG.", 990]]
	# 68 de large : à 1280 le texte plancher (13 px) ne tient plus dans 60.
	for c: Array in cols: o.texte(d, str(c[0]), Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, float(c[1]) - 34, 350, 68, HORIZONTAL_ALIGNMENT_CENTER, 1)
	o.texte(d, "JOUEUR", Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, 130, 350, 0, HORIZONTAL_ALIGNMENT_LEFT, 1)
	var hl := clampf(840.0 / maxf(1.0, liste.size()), 56.0, 84.0)
	var y := 382.0
	for j: Variant in liste:
		if not j is Dictionary or y + hl > 1226.0: continue
		_ligne_joueur(v, d, j, y, hl, str(j.get("id", "")) == str(vu.get("id", "")), xv.has(str(j.get("id", ""))))
		y += hl

## En haut à gauche : retour au joueur de la saison, joueur précédent et suivant du mur.
static func _commandes(v: Control, p: Control, vu: Dictionary, liste: Array, distingue: bool, est_saison: bool) -> void:
	var o: Outils = v.o
	var x := 60.0
	if distingue:
		var mot := "Joueur de la saison"
		var w := o.largeur(mot, Outils.DM, 24) + 56.0 * 0.8 + 24.0 * 1.35
		var z := o.zone(p, x, 138, w, 56, func() -> void: v.voir_joueur(""), "RecapRetourSaison", 999)
		o.pilule(z, 0, 0, mot, Charte.CONFIANCE if est_saison else Outils.sur_photo(Charte.CONFIANCE), Charte.ENCRE if est_saison else Charte.CONFIANCE, 24, "etoile", 56)
		x += w + 14.0
	var ids: Array = liste.filter(func(j: Variant) -> bool: return j is Dictionary).map(func(j: Dictionary) -> String: return str(j.get("id", "")))
	var i := ids.find(str(vu.get("id", "")))
	if ids.size() < 2: return
	for sens: Array in [["gauche", -1, "RecapJoueurPrec"], ["droite", 1, "RecapJoueurSuiv"]]:
		var cible: String = ids[posmod((maxi(i, 0)) + int(sens[1]), ids.size())]
		var z2 := o.zone(p, x, 138, 56, 56, func() -> void: v.voir_joueur(cible), str(sens[2]), 999)
		o.aplat(z2, 0, 0, 56, 56, Outils.VERRE, 999)
		o.icone(z2, str(sens[0]), 14, 14, 28, Charte.CREME, 2.4)
		x += 66.0

## La mise en scène d'un joueur : visage, nom, note du staff début → fin, contrat, moyenne, match par match, chiffres.
static func _scene(v: Control, p: Control, j: Dictionary, distingue: bool, dans_xv: bool) -> void:
	var o: Outils = v.o
	# 1280 : visage de 220 px et quatre chiffres.
	var compact := o.k < 0.6
	var cote := 440.0 if compact else 400.0
	var moy := Outils.nb(j.get("moyenne", 0.0))
	var anneau := Charte.CONFIANCE if distingue else Charte.couleur_note(moy)
	var zp := o.zone(p, 62, 224, cote + 16.0, cote + 16.0, func() -> void: Fenetres.joueur(v, j), "RecapJoueurSaisonPortrait", 999)
	o.portrait(zp, 8, 8, cote, j, anneau, 6)
	var x := 62.0 + cote + 56.0
	var w := 1390.0 - x
	var zn := o.zone(p, x - 6, 250, w, 256, func() -> void: v.nom_joueur(j), "RecapJoueurSaisonNom")
	var prenom := Outils.prenom(str(j.get("name", ""))).to_upper()
	if not prenom.is_empty(): o.ombre_texte(o.texte(zn, prenom, Outils.ANTON, 80, Charte.CREME, 6, 0, w - 12))
	o.ombre_texte(o.texte(zn, Outils.nom_famille(str(j.get("name", ""))), Outils.ANTON, 140, Charte.CREME, 6, 76, w - 12))
	o.ombre_texte(o.texte(p, _poste_age(j), Outils.BARLOW_GRAS, 32, Charte.CREME, x, 514, w))
	var zf := o.zone(p, x - 6, 566, w, 70, func() -> void: Fenetres.joueur(v, j), "RecapJoueurSaisonFiche")
	var fx := 6.0
	var ls := Outils.lettres_saison(j)
	if int(ls.debut) >= 0 and int(ls.fin) >= 0:
		o.lettre_cent(zf, fx, 7, int(ls.debut), 66, 56, 36)
		o.icone(zf, "droite", fx + 74, 21, 28, Charte.CREME)
		o.lettre_cent(zf, fx + 110, 7, int(ls.fin), 66, 56, 36)
		var sens := Outils.fleche_crans(j)
		var tc := Charte.PERTE if sens == "▼" else (Charte.GAIN if sens == "▲" else Charte.CREME)
		fx += 190.0
		fx += o.pilule(zf, fx, 14, "= Stable" if sens == "=" else sens, Outils.sur_photo(tc), tc, 24, "", 42) + 12.0
	if Outils.a(j, "contractEnd"):
		o.pilule(zf, fx, 14, "Contrat · fin " + Outils.G.contract_year(j.contractEnd), Outils.sur_photo(Charte.ATTRIBUT_55), Charte.ATTRIBUT_55, 24, "contrat", 42)
	if dans_xv:
		var zx := o.zone(p, x, 646, o.largeur("XV du championnat", Outils.DM, maxf(22.0, float(Outils.PLANCHER_PX) / o.k)) + maxf(22.0, float(Outils.PLANCHER_PX) / o.k) * 1.35 + 34.0, 42, func() -> void: Fenetres.liste_joueurs(v, "XvClub", "AU XV DU CHAMPIONNAT", _nos_xv(v), Charte.CONFIANCE), "RecapJoueurSaisonXv", 999)
		o.pilule(zx, 0, 0, "XV du championnat", Outils.sur_photo(Charte.CONFIANCE), Charte.CONFIANCE, maxf(22.0, float(Outils.PLANCHER_PX) / o.k), "trophee", 42)
	var txt := Outils.virgule(moy) if Outils.a(j, "moyenne") else "—"
	var mt := Outils.matchs(j.get("matchs", 0), "tout")
	var wm := maxf(o.largeur(txt, Outils.ANTON, 260), o.largeur(mt, Outils.BARLOW_GRAS, 28))
	var zm := o.zone(p, 62, 712, wm + 20.0, 360, func() -> void: Fenetres.joueur(v, j), "RecapJoueurSaisonMoyenne")
	o.ombre_texte(o.texte(zm, txt, Outils.ANTON, 260, Charte.couleur_note(moy) if Outils.a(j, "moyenne") else Charte.GRIS_VERT, 8, -24))
	o.ombre_texte(o.texte(zm, "MOYENNE", Outils.BARLOW, 28, Charte.CREME, 12, 306, 0, HORIZONTAL_ALIGNMENT_LEFT, 1))
	o.ombre_texte(o.texte(zm, mt, Outils.BARLOW_GRAS, 28, Charte.CREME, 12, 340, wm))
	var notes := _a(j, "notes")
	if not notes.is_empty(): _barres(v, p, j, notes, 62.0 + wm + 56.0)
	var tuiles: Array = []
	if j.has("points"): tuiles.append([str(j.points), "POINTS", Charte.ATTRIBUT_55])
	if j.has("essais"): tuiles.append([str(j.essais), "ESSAIS", Charte.REPOS])
	if j.has("hommeDuMatch"): tuiles.append([str(j.hommeDuMatch), "HOMMES DU MATCH", Charte.MORAL])
	if j.has("matchs") and not compact: tuiles.append([str(j.matchs), Outils.legende_matchs("tout").to_upper(), Charte.CREME])
	if j.has("minutes"): tuiles.append([Outils.milliers(j.minutes), "MINUTES", Charte.CREME])
	if tuiles.is_empty(): return
	o.aplat(p, 62, 1130, 1284, 170, Outils.VERRE, 18, true)
	var tw := 1284.0 / tuiles.size()
	for i in tuiles.size():
		var t: Array = tuiles[i]
		o.texte(p, str(t[0]), Outils.ANTON, 76, t[2], 62 + i * tw, 1144, tw, HORIZONTAL_ALIGNMENT_CENTER)
		o.texte(p, Outils.legende(t[0], str(t[1])), Outils.BARLOW, 22, Charte.GRIS_VERT, 62 + i * tw + 6, 1246, tw - 12, HORIZONTAL_ALIGNMENT_CENTER, 1)
		if i > 0: o.aplat(p, 62 + i * tw, 1165, 2, 100, Charte.FILET)

## Notes match par match, en barres aux couleurs du barème des notes.
static func _barres(v: Control, p: Control, j: Dictionary, notes: Array, x: float) -> void:
	var o: Outils = v.o
	var w := 1346.0 - x
	var n := notes.size()
	var z := o.zone(p, x, 740, w, 320, func() -> void: Fenetres.joueur(v, j), "RecapJoueurSaisonBarres")
	o.ombre_texte(o.texte(z, "MATCH PAR MATCH", Outils.BARLOW_GRAS, 22, Charte.CREME, 0, 4, w, HORIZONTAL_ALIGNMENT_LEFT, 1))
	var ecart := 3.0 if n > 36 else 6.0
	var bw := minf(44.0, (w - ecart * (n - 1)) / n)
	for i in n:
		var note := float(notes[i])
		var h := 260.0 * clampf((note - 3.5) / 5.5, 0.07, 1.0)
		var barre := o.aplat(z, i * (bw + ecart), 316.0 - h, bw, h, Charte.couleur_note(note), 6)
		barre.name = "RecapBarre_%d" % i

## Nos joueurs du XV du championnat (matchs du championnat et, connus, de toutes les compétitions).
static func _nos_xv(v: Control) -> Array:
	return v.xv_joueurs().filter(func(j: Variant) -> bool: return j is Dictionary and bool(j.get("mine", false)))

static func _ligne_joueur(v: Control, d: Control, j: Dictionary, y: float, hl: float, choisi: bool, dans_xv: bool) -> void:
	var o: Outils = v.o
	var z := o.zone(d, 44, y, 1064, hl, func() -> void: v.voir_joueur(str(j.get("id", ""))), "RecapJoueur_" + str(j.get("id", "")), 6)
	if choisi:
		o.aplat(z, 0, 2, 1064, hl - 4, Charte.SELECTION, 6)
		o.aplat(z, 0, 2, 5, hl - 4, Charte.VERT_CLAIR, 3)
	o.filet(z, 0, hl - 1, 1064)
	var jeune := Outils.ent(j.get("age", 99)) <= 21
	var pt := hl - 18.0
	o.portrait(z, 14, 9, pt, j, Charte.REPOS if jeune else Color.TRANSPARENT, 3)
	o.texte(z, str(j.get("name", "")), Outils.BARLOW, minf(26.0, hl * 0.34), Charte.CREME, 36 + pt, hl * 0.5 - o.hauteur(Outils.BARLOW, minf(26.0, hl * 0.34)) + 2, 470)
	o.texte(z, _poste_age(j), Outils.DM, minf(20.0, hl * 0.27), Charte.GRIS_VERT, 36 + pt, hl * 0.5 + 2, 470)
	var cy := hl * 0.5
	var t := minf(26.0, hl * 0.36)
	o.texte(z, str(j.get("matchs", 0)), Outils.BARLOW, t, Charte.CREME, 562, cy - o.hauteur(Outils.BARLOW, t) * 0.5, 60, HORIZONTAL_ALIGNMENT_CENTER)
	o.note_match(z, 634, cy - 17, j.get("moyenne"), 56, 34, 22)
	o.texte(z, str(j.get("essais", 0)), Outils.BARLOW, t, Charte.REPOS, 708, cy - o.hauteur(Outils.BARLOW, t) * 0.5, 60, HORIZONTAL_ALIGNMENT_CENTER)
	o.texte(z, str(j.get("points", 0)), Outils.BARLOW, t, Charte.CREME, 778, cy - o.hauteur(Outils.BARLOW, t) * 0.5, 60, HORIZONTAL_ALIGNMENT_CENTER)
	o.texte(z, str(j.get("hommeDuMatch", 0)), Outils.BARLOW, t, Charte.ATTRIBUT_55, 846, cy - o.hauteur(Outils.BARLOW, t) * 0.5, 60, HORIZONTAL_ALIGNMENT_CENTER)
	if j.has("ratingStart") and j.has("rating"):
		var sens := Outils.fleche_crans(j)
		o.texte(z, sens, Outils.BARLOW, t, Charte.GAIN if sens == "▲" else (Charte.PERTE if sens == "▼" else Charte.GRIS_VERT), 916, cy - o.hauteur(Outils.BARLOW, t) * 0.5, 60, HORIZONTAL_ALIGNMENT_CENTER)
	if dans_xv: o.pilule(z, 1060, cy - 18, "XV", Color(Charte.CONFIANCE, 0.2), Charte.CONFIANCE, 20, "trophee", 36, true)
	elif jeune: o.pilule(z, 1060, cy - 18, "Jeune", Color(Charte.REPOS, 0.18), Charte.REPOS, 20, "", 36, true)
