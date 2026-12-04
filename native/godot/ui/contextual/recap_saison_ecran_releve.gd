extends "res://ui/contextual/recap_saison_ecran.gd"
## Récap de saison, écran 5 : la relève et la santé (jeunes lancés, progressions, blessures de la saison).

## Progressions visibles à l'écran ; le reste s'ouvre en petite fenêtre (« +N »).
const MAX_PROG := 6
## Bas utile du volet de droite (marge sous la dernière carte), maquette 2560 × 1440 moins le bandeau du haut.
const BAS_UTILE := 1196.0

static func releve(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var jeunesse := _d(r, "youth")
	var lances := _a(jeunesse, "launched").duplicate()
	lances.sort_custom(func(a: Variant, b: Variant) -> bool: return (Outils.ent(a.get("rating", 0)) - Outils.ent(a.get("ratingStart", 0))) > (Outils.ent(b.get("rating", 0)) - Outils.ent(b.get("ratingStart", 0))))
	o.photo(p, 0, 100, 1408, 1236, "res://art/immersive08/lockerroom.png", "normal", 0.45, 0.35)
	var t := o.ombre_texte(o.texte(p, "LA RELÈVE", Outils.ANTON, 150, Charte.CREME, 72, 112))
	var tx := 72 + t.size.x / o.k + 30
	if not lances.is_empty():
		var mot := "%d jeune%s lancé%s" % [lances.size(), "s" if lances.size() > 1 else "", "s" if lances.size() > 1 else ""]
		var wj := o.largeur(mot, Outils.DM, 24) + 46.0 * 0.8 + 24.0 * 1.35
		var zj := o.zone(p, tx, 212, wj, 46, func() -> void: Fenetres.liste_joueurs(v, "Jeunes", "JEUNES LANCÉS", lances, Charte.REPOS), "RecapJeunesLances", 999)
		o.pilule(zj, 0, 0, mot, Outils.sur_photo(Charte.REPOS), Charte.REPOS, 24, "toque", 46)
		var n := mini(3, lances.size())
		var postes := _postes_cartes(o, lances.slice(0, n))
		for i in n: _carte_jeune(v, p, lances[i], 704.0 + (i - (n - 1) * 0.5) * 454.0, Charte.REPOS, "RecapJeune_", postes)
		_droite_releve(v, p)
		return
	# Aucun jeune lancé : la moitié gauche montre les plus fortes progressions de l'effectif, sinon l'infirmerie en grand (jamais vide).
	var hausses: Array = _a(jeunesse, "progressions").filter(func(j: Variant) -> bool: return j is Dictionary and Outils.ent(j.get("rating", 0)) > Outils.ent(j.get("ratingStart", 0)))
	if not hausses.is_empty():
		o.etiquette(p, tx, 212, "0 jeune lancé", Charte.REPOS, 24, "toque", 46)
		var n2 := mini(3, hausses.size())
		# Matchs (toutes compétitions) sur toutes les cartes ou sur aucune : jamais une carte qui en montre et sa voisine non.
		var cartes: Array = []
		for i in n2: cartes.append(_avec_matchs(v, hausses[i]))
		if not cartes.all(func(c: Dictionary) -> bool: return Outils.a(c, "matchs")):
			for c: Dictionary in cartes: c.erase("matchs")
		var postes2 := _postes_cartes(o, cartes)
		for i in n2: _carte_jeune(v, p, cartes[i], 704.0 + (i - (n2 - 1) * 0.5) * 454.0, Charte.GAIN, "RecapProgresseur_", postes2)
	else:
		var b := _d(r, "injuries")
		var nb := Outils.ent(b.get("count", 0))
		var sem := Outils.ent(b.get("weeks", 0))
		var z := o.zone(p, 60, 560, 1300, 480, func() -> void: Fenetres.chiffres(v, "Blessures", "INFIRMERIE", [[str(nb), "Blessures", Charte.PERTE], [str(sem), "Semaines", Charte.CREME]]), "RecapReleveVide")
		o.ombre_texte(o.texte(z, "0 JEUNE LANCÉ", Outils.BARLOW, 30, Charte.CREME, 16, 0, 0, HORIZONTAL_ALIGNMENT_LEFT, 2))
		var wn := o.largeur(str(nb), Outils.ANTON, 330)
		o.ombre_texte(o.texte(z, str(nb), Outils.ANTON, 330, Charte.PERTE if nb > 0 else Charte.GAIN, 10, 20))
		o.ombre_texte(o.texte(z, Outils.legende(nb, "BLESSURES"), Outils.BARLOW, 30, Charte.CREME, 40 + wn, 250, 0, HORIZONTAL_ALIGNMENT_LEFT, 1))
		o.ombre_texte(o.texte(z, Outils.accord(sem, "semaine") + " d’absence", Outils.BARLOW_GRAS, 30, Charte.CREME, 40 + wn, 296))
	_droite_releve(v, p)

## Matchs d'un joueur de l'effectif (liste des joueurs, toutes compétitions) ajoutés à une progression qui n'en porte pas.
static func _avec_matchs(v: Control, j: Dictionary) -> Dictionary:
	var c := j.duplicate()
	for x: Variant in _a(_d(v.recap, "players"), "list") + _a(v.recap, "contracts"):
		if x is Dictionary and str(x.get("id", "")) == str(j.get("id", "")) and Outils.a(x, "matchs"): c["matchs"] = x.matchs
	return c

## Un seul libellé par poste sur toutes les cartes d'un écran.
static func _postes_cartes(o: Outils, cartes: Array) -> Dictionary:
	return o.postes_communs(cartes.map(func(j: Dictionary) -> Dictionary: return {"nom":Outils.prenom(str(j.get("name", ""))), "poste":str(j.get("pos", "")),
		"suite":("%d ans" % Outils.ent(j.age)) if Outils.a(j, "age") else ""}), Outils.BARLOW_GRAS, 26, 440.0)

## Carte d'un jeune (ou d'un progresseur) sur la photo : portrait, nom, prénom · poste · âge, matchs, note de début → de fin.
static func _carte_jeune(v: Control, p: Control, j: Dictionary, cx: float, anneau: Color, prefixe: String, postes: Dictionary = {}) -> void:
	var o: Outils = v.o
	var z := o.zone(p, cx - 220, 410, 440, 680, func() -> void: Fenetres.joueur(v, j), prefixe + str(j.get("id", "")))
	o.portrait(z, 90, 16, 260, j, anneau, 5)
	var zn := o.zone(z, 10, 296, 420, 84, func() -> void: v.nom_joueur(j), prefixe + "Nom_" + str(j.get("id", "")))
	o.ombre_texte(o.texte(zn, Outils.nom_famille(str(j.get("name", ""))), Outils.ANTON, 66, Charte.CREME, 0, 0, 420, HORIZONTAL_ALIGNMENT_CENTER))
	var prenom := Outils.prenom(str(j.get("name", "")))
	var formes := Outils.formes_prenom_poste(prenom, str(j.get("pos", "")), ("%d ans" % Outils.ent(j.age)) if Outils.a(j, "age") else "", int(postes.get(str(j.get("pos", "")), -1)))
	o.ombre_texte(o.texte(z, o.premier_qui_tient(formes, Outils.BARLOW_GRAS, 26, 440), Outils.BARLOW_GRAS, 26, Charte.CREME, 0, 384, 440, HORIZONTAL_ALIGNMENT_CENTER))
	if Outils.a(j, "matchs"):
		var mt := Outils.matchs(j.matchs, "tout")
		var wp := o.largeur(mt, Outils.DM, 22) + 44.0 * 0.8 + 22.0 * 1.35
		o.pilule(z, 220 - wp * 0.5, 430, mt, Outils.sur_photo(anneau), anneau, 22, "calendrier", 44)
	if j.has("ratingStart") and j.has("rating"):
		o.note_cent(z, 120, 498, j.ratingStart)
		o.icone(z, "droite", 202, 504, 28, Charte.CREME)
		o.note_cent(z, 254, 498, j.rating)
		var dlt := int(j.rating) - int(j.ratingStart)
		o.ombre_texte(o.texte(z, Outils.signe(dlt), Outils.ANTON, 120, Charte.GAIN if dlt >= 0 else Charte.PERTE, 0, 528, 440, HORIZONTAL_ALIGNMENT_CENTER))

static func _droite_releve(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var jeunesse := _d(r, "youth")
	var d := _droite(v, p, "rel", "RELÈVE ET SANTÉ")
	var prog_tout := _a(jeunesse, "progressions")
	var prog := prog_tout.slice(0, MAX_PROG)
	var y := 262.0
	if not prog.is_empty():
		_titre_section(o, d, y, "NOTE GÉNÉRALE")
		o.aplat(d, 920, y + 18, 30, 10, Charte.GRIS_VERT, 999)
		o.texte(d, "Début", Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, 958, y + 10)
		o.aplat(d, 1028, y + 18, 30, 10, Charte.GAIN, 999)
		o.texte(d, "Reprise", Outils.BARLOW_GRAS, 20, Charte.CREME, 1066, y + 10)
		var bas := 100.0
		var haut := 0.0
		for j: Variant in prog:
			if j is Dictionary:
				bas = minf(bas, minf(Outils.nb(j.get("ratingStart", 50)), Outils.nb(j.get("rating", 50))))
				haut = maxf(haut, maxf(Outils.nb(j.get("ratingStart", 50)), Outils.nb(j.get("rating", 50))))
		var lo := floorf((bas - 5.0) / 10.0) * 10.0
		var hi := maxf(lo + 20.0, ceilf((haut + 5.0) / 10.0) * 10.0)
		var bx := 308.0
		var bw := 470.0
		var v_x := func(val: float) -> float: return bx + (val - lo) / (hi - lo) * bw
		var g := lo
		while g <= hi + 0.1:
			o.texte(d, str(int(g)), Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, v_x.call(g) - 30, y + 54, 60, HORIZONTAL_ALIGNMENT_CENTER)
			g += 10.0
		var plus_n := prog_tout.size() - prog.size()
		var dispo := BAS_UTILE - (y + 88.0) - 24.0 - (_hauteur_infirmerie(r) if r.get("injuries") is Dictionary else 0.0) - (46.0 if plus_n > 0 else 0.0)
		var hl := clampf(dispo / maxf(1.0, prog.size()), 52.0, 130.0)
		var pt := clampf(hl * 0.6, 50.0, 74.0)
		var ly := y + 88.0
		for j: Variant in prog:
			if not j is Dictionary: continue
			var jj: Dictionary = j
			var z := o.zone(d, 44, ly, 1064, hl, func() -> void: Fenetres.joueur(v, jj), "RecapProgression_" + str(jj.get("id", "")), 6)
			o.filet(z, 0, hl - 1, 1064)
			o.portrait(z, 0, (hl - pt) * 0.5, pt, jj, Charte.REPOS if Outils.ent(jj.get("age", 99)) <= 21 else Color.TRANSPARENT, 2)
			o.texte(z, Outils.nom_famille(str(jj.get("name", ""))), Outils.BARLOW, 24, Charte.CREME, pt + 12.0, hl * 0.5 - o.hauteur(Outils.BARLOW, 24) * 0.5, 252.0 - pt - 12.0)
			var a := Outils.nb(jj.get("ratingStart", 0))
			var b := Outils.nb(jj.get("rating", 0))
			o.barre(z, 264, hl * 0.5 - 13, v_x.call(a) - bx, 9, 1.0, Color(Charte.GRIS_VERT, 0.55), Color.TRANSPARENT)
			o.barre(z, 264, hl * 0.5 + 2, v_x.call(b) - bx, 13, 1.0, Charte.couleur_attribut(b), Color.TRANSPARENT)
			o.texte(z, "%d → %d" % [int(a), int(b)], Outils.BARLOW, 24, Charte.CREME, 750, hl * 0.5 - o.hauteur(Outils.BARLOW, 24) * 0.5, 150, HORIZONTAL_ALIGNMENT_RIGHT)
			var dlt := int(b) - int(a)
			var tc := Charte.GAIN if dlt >= 0 else Charte.PERTE
			o.pilule(z, 1064, hl * 0.5 - 18, Outils.signe(dlt), Color(tc, 0.2), tc, 22, "", 36, true, Outils.BARLOW)
			ly += hl
		if plus_n > 0:
			var zp := o.zone(d, 44, ly + 4, 1064, 42, func() -> void: Fenetres.liste_joueurs(v, "Progressions", "PROGRESSIONS DE LA SAISON", prog_tout, Charte.REPOS), "RecapProgressionsPlus", 6)
			var mot_plus := "+%d autres" % plus_n
			var wp := o.largeur(mot_plus, Outils.BARLOW, 22) + 32.0 + 22.0 * 1.35
			o.pilule(zp, 532 - wp * 0.5, 0, mot_plus, Color(Charte.REPOS, 0.18), Charte.REPOS, 22, "gens", 40, false, Outils.BARLOW)
			ly += 46.0
		y = ly + 24.0
	else:
		# Aucune note qui bouge : la section reste, en un chiffre (jamais de trou).
		_titre_section(o, d, y, "NOTE GÉNÉRALE")
		Fenetres.tuile(o, d, 44, y + 56, 1064, 150, "=", "Notes stables", Charte.GRIS_VERT, 76.0)
		y += 230.0
	_infirmerie(v, d, y)

## Blessures de la saison (compteur du moteur, décision de Léo du 30/11) : nombre, semaines, moyenne, la plus longue.
static func _infirmerie(v: Control, d: Control, y: float) -> void:
	var o: Outils = v.o
	var b := _d(v.recap, "injuries")
	if b.is_empty(): return
	var nb := Outils.ent(b.get("count", 0))
	var semaines := Outils.ent(b.get("weeks", 0))
	_titre_section(o, d, y, "INFIRMERIE")
	var pas := minf(28.0, 780.0 / maxf(1.0, nb))
	var cote := minf(24.0, pas - 3.0)
	for i in nb:
		o.icone(d, "croix", 1108 - cote - i * pas, y + 12 + (24.0 - cote) * 0.5, cote, Charte.PERTE, 2.4)
	var plus_touches := _a(b, "mostHit")
	var tuiles: Array = [[str(nb), "BLESSURES", Charte.PERTE], [str(semaines), "SEMAINES", Charte.CREME]]
	if nb > 0: tuiles.append([Outils.virgule(float(semaines) / nb), "SEM. / BLESSURE", Charte.CREME])
	var tw := (1064.0 - 16.0 * (tuiles.size() - 1)) / tuiles.size()
	var ouvrir := func() -> void: Fenetres.chiffres(v, "Blessures", "INFIRMERIE", tuiles)
	for i in tuiles.size():
		var t: Array = tuiles[i]
		var x := 44.0 + i * (tw + 16.0)
		var z := o.zone(d, x, y + 56, tw, 150, ouvrir, "RecapBlessures_%d" % i)
		o.aplat(z, 0, 0, tw, 150, Charte.PANNEAU_2, 12, true)
		o.texte(z, str(t[0]), Outils.ANTON, 76, t[2], 22, 2, tw - 44)
		o.texte(z, Outils.legende(t[0], str(t[1])), Outils.BARLOW, 22, Charte.GRIS_VERT, 22, 112, tw - 44, HORIZONTAL_ALIGNMENT_LEFT, 1)
	var longue := _d(b, "longest")
	var plus := _a(b, "mostHit")
	if not longue.is_empty():
		_longue(v, d, y + 224.0, longue)
	if not plus.is_empty():
		_plus_touches(v, d, y + (344.0 if not longue.is_empty() else 224.0), plus)

## Hauteur occupée par l'infirmerie (titre, tuiles, plus longue, plus touchés), pour réserver la place des progressions.
static func _hauteur_infirmerie(r: Dictionary) -> float:
	var b := _d(r, "injuries")
	if b.is_empty(): return 0.0
	var h := 206.0
	if not _d(b, "longest").is_empty(): h = 328.0
	if not _a(b, "mostHit").is_empty(): h = (344.0 if h > 206.0 else 224.0) + 108.0
	return h

## Les joueurs les plus touchés (≤ 3) : portrait, nom, nombre de blessures et semaines, en cartes côte à côte.
static func _plus_touches(v: Control, d: Control, y: float, liste: Array) -> void:
	var o: Outils = v.o
	var n := mini(3, liste.size())
	var cw := (1064.0 - 16.0 * (n - 1)) / n
	for i in n:
		var j: Variant = liste[i]
		if not j is Dictionary: continue
		var jj: Dictionary = j
		var z := o.zone(d, 44 + i * (cw + 16.0), y, cw, 108, func() -> void: Fenetres.joueur(v, jj), "RecapBlessePlus_" + str(jj.get("id", "")), 6)
		o.aplat(z, 0, 0, cw, 108, Charte.PANNEAU_2, 12, true)
		o.portrait(z, 14, 14, 80, jj, Charte.PERTE, 3)
		o.texte(z, Outils.nom_famille(str(jj.get("name", ""))), Outils.BARLOW, 26, Charte.CREME, 108, 14, cw - 120)
		var ntxt := "%d×" % Outils.ent(jj.get("count", 0))
		o.texte(z, ntxt, Outils.ANTON, 40, Charte.PERTE, 110, 48)
		var wn := o.largeur(ntxt, Outils.ANTON, 40)
		o.texte(z, "· %d sem." % Outils.ent(jj.get("weeks", 0)), Outils.BARLOW_GRAS, 22, Charte.GRIS_VERT, 120 + wn, 60, cw - 130 - wn)

static func _longue(v: Control, d: Control, y: float, longue: Dictionary) -> void:
	var o: Outils = v.o
	var zl := o.zone(d, 44, y, 1064, 104, func() -> void: Fenetres.joueur(v, longue), "RecapBlessureLongue")
	o.aplat(zl, 0, 0, 1064, 104, Charte.PANNEAU_2, 12, true)
	o.portrait(zl, 22, 12, 80, longue, Charte.PERTE, 3)
	o.texte(zl, "LA PLUS LONGUE", Outils.BARLOW_GRAS, 21, Charte.GRIS_VERT, 124, 20, 0, HORIZONTAL_ALIGNMENT_LEFT, 1)
	o.texte(zl, str(longue.get("name", "")), Outils.BARLOW, 28, Charte.CREME, 124, 50, 560)
	var ws := o.largeur(" sem.", Outils.BARLOW_GRAS, 24)
	o.texte(zl, " sem.", Outils.BARLOW_GRAS, 24, Charte.CREME, 1040 - ws, 52)
	o.texte(zl, str(longue.get("weeks", 0)), Outils.ANTON, 74, Charte.PERTE, 700, 2, 340 - ws, HORIZONTAL_ALIGNMENT_RIGHT)
