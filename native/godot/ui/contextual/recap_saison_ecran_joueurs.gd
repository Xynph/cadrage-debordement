extends "res://ui/contextual/recap_saison_ecran.gd"
## Récap de saison, écran 4 : les joueurs (joueur de la saison, mur des joueurs façon Effectif).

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
	o.photo(p, 0, 100, 1408, 1236, "res://art/immersive08/match-tunnel.png", "normal", 0.85, 0.4)
	if not sp.is_empty():
		var anneau := Charte.CONFIANCE if distingue else Charte.CREME
		var zp := o.zone(p, 70, 210, 490, 490, func() -> void: Fenetres.joueur(v, sp), "RecapJoueurSaisonPortrait", 999)
		o.portrait(zp, 8, 8, 474, sp, anneau, 6)
		var y := 250.0
		if distingue:
			o.etiquette(p, 586, y, "Joueur de la saison", Charte.CONFIANCE, 22, "etoile", 42)
		var zn := o.zone(p, 594, 300, 790, 260, func() -> void: v.nom_joueur(sp), "RecapJoueurSaisonNom")
		var prenom := Outils.prenom(str(sp.get("name", ""))).to_upper()
		if not prenom.is_empty(): o.ombre_texte(o.texte(zn, prenom, Outils.ANTON, 90, Charte.CREME, 6, 0, 770))
		o.ombre_texte(o.texte(zn, Outils.nom_famille(str(sp.get("name", ""))), Outils.ANTON, 150, Charte.CREME, 6, 82, 770))
		o.ombre_texte(o.texte(p, _poste_age(sp), Outils.BARLOW_GRAS, 30, Charte.CREME, 600, 574, 760))
		var x := 600.0
		if xv.has(str(sp.get("id", ""))):
			var zx := o.zone(p, x, 622, o.largeur("XV de la saison", Outils.DM, 22) + 22.0 * 1.35 + 34.0, 42, func() -> void: Fenetres.liste_joueurs(v, "XvClub", "NOS JOUEURS DU XV", _nos_xv(v), Charte.CONFIANCE), "RecapJoueurSaisonXv", 999)
			x += o.pilule(zx, 0, 0, "XV de la saison", Outils.sur_photo(Charte.CONFIANCE), Charte.CONFIANCE, 22, "trophee", 42) + 14.0
		if sp.has("ratingStart") and sp.has("rating"):
			o.note_cent(p, x, 623, sp.ratingStart, 56, 40, 24)
			o.icone(p, "droite", x + 66, 629, 28, Charte.CREME)
			o.note_cent(p, x + 104, 623, sp.rating, 56, 40, 24)
			var dlt := int(sp.rating) - int(sp.ratingStart)
			o.texte(p, ("▲ " if dlt >= 0 else "▼ ") + Outils.signe(dlt), Outils.BARLOW, 26, Charte.GAIN if dlt >= 0 else Charte.PERTE, x + 172, 626)
		var moy := Outils.nb(sp.get("moyenne", 0.0))
		var zm := o.zone(p, 70, 700, 1300, 340, func() -> void: Fenetres.joueur(v, sp), "RecapJoueurSaisonMoyenne")
		var wm := o.largeur(Outils.virgule(moy), Outils.ANTON, 330)
		o.ombre_texte(o.texte(zm, Outils.virgule(moy), Outils.ANTON, 330, Charte.couleur_note(moy), 10, -40))
		o.ombre_texte(o.texte(zm, "MOYENNE", Outils.BARLOW, 28, Charte.CREME, 30 + wm, 200, 0, HORIZONTAL_ALIGNMENT_LEFT, 1))
		o.ombre_texte(o.texte(zm, Outils.matchs(sp.get("matchs", 0), "tout"), Outils.BARLOW_GRAS, 28, Charte.CREME, 30 + wm, 240, 1300 - 34 - wm))
		var tuiles: Array = []
		if sp.has("points"): tuiles.append([str(sp.points), "POINTS", Charte.ATTRIBUT_55])
		if sp.has("essais"): tuiles.append([str(sp.essais), "ESSAIS", Charte.REPOS])
		if sp.has("hommeDuMatch"): tuiles.append([str(sp.hommeDuMatch), "HOMMES DU MATCH", Charte.MORAL])
		if sp.has("minutes"): tuiles.append([Outils.milliers(sp.minutes), "MINUTES", Charte.CREME])
		if not tuiles.is_empty():
			o.aplat(p, 70, 1110, 1268, 170, Outils.VERRE, 18, true)
			var tw := 1268.0 / tuiles.size()
			for i in tuiles.size():
				var t: Array = tuiles[i]
				o.texte(p, str(t[0]), Outils.ANTON, 76, t[2], 70 + i * tw, 1124, tw, HORIZONTAL_ALIGNMENT_CENTER)
				o.texte(p, Outils.legende(t[0], str(t[1])), Outils.BARLOW, 22, Charte.GRIS_VERT, 70 + i * tw, 1226, tw, HORIZONTAL_ALIGNMENT_CENTER, 1)
				if i > 0: o.aplat(p, 70 + i * tw, 1145, 2, 100, Charte.FILET)
	var d := _droite(v, p, "jou", "JOUEURS")
	_titre_section(o, d, 262, "MUR DES JOUEURS")
	# Pastilles cliquables : jeunes lancés (portraits), nos joueurs du XV de la saison.
	var px := 1108.0
	var jeunes := _a(_d(r, "youth"), "launched")
	var lances := jeunes.size()
	if lances > 0:
		var mot := "%d jeune%s" % [lances, "s" if lances > 1 else ""]
		var wj := o.largeur(mot, Outils.DM, 22) + 44.0 * 0.8 + 22.0 * 1.35
		var zj := o.zone(d, px - wj, 266, wj, 44, func() -> void: Fenetres.liste_joueurs(v, "Jeunes", "JEUNES LANCÉS", jeunes, Charte.REPOS), "RecapJeunesLances", 999)
		o.pilule(zj, wj, 0, mot, Color(Charte.REPOS, 0.18), Charte.REPOS, 22, "toque", 44, true)
		px -= wj + 12.0
	var dans_xv := int(_d(r, "xv").get("mine", 0)) if r.get("xv") is Dictionary else 0
	if dans_xv > 0:
		var mot_xv := "%d dans le XV" % dans_xv
		var wx := o.largeur(mot_xv, Outils.DM, 22) + 44.0 * 0.8 + 22.0 * 1.35
		var zx2 := o.zone(d, px - wx, 266, wx, 44, func() -> void: Fenetres.liste_joueurs(v, "XvClub", "NOS JOUEURS DU XV", _nos_xv(v), Charte.CONFIANCE), "RecapDansLeXv", 999)
		o.pilule(zx2, wx, 0, mot_xv, Color(Charte.CONFIANCE, 0.2), Charte.CONFIANCE, 22, "trophee", 44, true)
	# Les chiffres du mur comptent toutes les compétitions : périmètre écrit au-dessus des colonnes.
	var perimetre := o.texte(d, Outils.PERIMETRES.tout.to_upper(), Outils.BARLOW_GRAS, 19, Charte.CREME, 606, 318, 414, HORIZONTAL_ALIGNMENT_CENTER, 1)
	perimetre.name = "RecapMurPerimetre"
	o.aplat(d, 610, 345, 406, 2, Charte.FILET)
	var cols := [["M", 636], ["MOY.", 706], ["ESS.", 782], ["PTS", 852], ["HDM", 920], ["PROG.", 990]]
	for c: Array in cols: o.texte(d, str(c[0]), Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, float(c[1]) - 30, 350, 60, HORIZONTAL_ALIGNMENT_CENTER, 1)
	o.texte(d, "JOUEUR", Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, 130, 350, 0, HORIZONTAL_ALIGNMENT_LEFT, 1)
	var hl := clampf(840.0 / maxf(1.0, liste.size()), 56.0, 84.0)
	var y := 382.0
	for j: Variant in liste:
		if not j is Dictionary or y + hl > 1226.0: continue
		_ligne_joueur(v, d, j, y, hl, str(j.get("id", "")) == str(sp.get("id", "")), xv.has(str(j.get("id", ""))))
		y += hl

## Nos joueurs du XV de la saison (matchs du championnat et, connus, de toutes les compétitions).
static func _nos_xv(v: Control) -> Array:
	return v.xv_joueurs().filter(func(j: Variant) -> bool: return j is Dictionary and bool(j.get("mine", false)))

static func _ligne_joueur(v: Control, d: Control, j: Dictionary, y: float, hl: float, choisi: bool, dans_xv: bool) -> void:
	var o: Outils = v.o
	var z := o.zone(d, 44, y, 1064, hl, func() -> void: Fenetres.joueur(v, j), "RecapJoueur_" + str(j.get("id", "")), 6)
	if choisi:
		o.aplat(z, 0, 2, 1064, hl - 4, Charte.SELECTION, 6)
		o.aplat(z, 0, 2, 5, hl - 4, Charte.VERT_CLAIR, 3)
	o.filet(z, 0, hl - 1, 1064)
	var jeune := Outils.ent(j.get("age", 99)) <= 21
	var pt := hl - 18.0
	o.portrait(z, 14, 9, pt, j, Charte.REPOS if jeune else Color.TRANSPARENT, 3)
	var zn := o.zone(z, 30 + pt, 4, 480, hl * 0.5, func() -> void: v.nom_joueur(j), "RecapJoueurNom_" + str(j.get("id", "")), 6)
	var nom := str(j.get("name", ""))
	o.texte(zn, nom, Outils.BARLOW, minf(26.0, hl * 0.34), Charte.CREME, 6, hl * 0.5 - o.hauteur(Outils.BARLOW, minf(26.0, hl * 0.34)) - 2, 470)
	o.texte(z, _poste_age(j), Outils.DM, minf(20.0, hl * 0.27), Charte.GRIS_VERT, 36 + pt, hl * 0.5 + 2, 470)
	var cy := hl * 0.5
	var t := minf(26.0, hl * 0.36)
	o.texte(z, str(j.get("matchs", 0)), Outils.BARLOW, t, Charte.CREME, 562, cy - o.hauteur(Outils.BARLOW, t) * 0.5, 60, HORIZONTAL_ALIGNMENT_CENTER)
	o.note_match(z, 634, cy - 17, j.get("moyenne"), 56, 34, 22)
	o.texte(z, str(j.get("essais", 0)), Outils.BARLOW, t, Charte.REPOS, 708, cy - o.hauteur(Outils.BARLOW, t) * 0.5, 60, HORIZONTAL_ALIGNMENT_CENTER)
	o.texte(z, str(j.get("points", 0)), Outils.BARLOW, t, Charte.CREME, 778, cy - o.hauteur(Outils.BARLOW, t) * 0.5, 60, HORIZONTAL_ALIGNMENT_CENTER)
	o.texte(z, str(j.get("hommeDuMatch", 0)), Outils.BARLOW, t, Charte.ATTRIBUT_55, 846, cy - o.hauteur(Outils.BARLOW, t) * 0.5, 60, HORIZONTAL_ALIGNMENT_CENTER)
	if j.has("ratingStart") and j.has("rating"):
		var dlt := int(j.rating) - int(j.ratingStart)
		o.texte(z, Outils.signe(dlt) if dlt != 0 else "=", Outils.BARLOW, t, Charte.GAIN if dlt > 0 else (Charte.PERTE if dlt < 0 else Charte.GRIS_VERT), 916, cy - o.hauteur(Outils.BARLOW, t) * 0.5, 60, HORIZONTAL_ALIGNMENT_CENTER)
	if dans_xv: o.pilule(z, 1060, cy - 18, "XV", Color(Charte.CONFIANCE, 0.2), Charte.CONFIANCE, 20, "trophee", 36, true)
	elif jeune: o.pilule(z, 1060, cy - 18, "Jeune", Color(Charte.REPOS, 0.18), Charte.REPOS, 20, "", 36, true)
