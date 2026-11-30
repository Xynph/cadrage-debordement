extends "res://ui/contextual/recap_saison_ecran.gd"
## Récap de saison, écran 2 : la saison (bilan, courbe de place, frise des journées, phases finales, classement).

## Fin du tracé de la courbe de place (x de la maquette) : au-delà, la marge droite porte les étiquettes de zone.
const X_FIN := 1180.0
## Haut de la frise des journées (numéros) ; série affichée à partir de 3 victoires de suite.
const FRISE_Y := 1075.0
const SERIE_MIN := 3

static func resultats(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var rec := _d(r, "record")
	o.photo(p, 0, 100, 1408, 1236, "res://art/immersive08/champ-ground.png", "normal", 0.85, 0.6)
	var t := o.ombre_texte(o.texte(p, "LA SAISON", Outils.ANTON, 150, Charte.CREME, 72, 112))
	var x := 72.0 + t.size.x / o.k + 30.0
	x += bilan(o, p, x, 196, Outils.ent(rec.get("won", 0)), Outils.ent(rec.get("drawn", 0)), Outils.ent(rec.get("lost", 0)), Outils.BARLOW, 54) + 16.0
	var mot_pts := "%d pts" % Outils.ent(rec.get("points", 0))
	var zpts := o.zone(p, x, 202, o.largeur(mot_pts, Outils.BARLOW, 24) + 40.0, 50, func() -> void: _chiffres_saison(v), "RecapPointsSaison", 999)
	o.pilule(zpts, 0, 0, mot_pts, Charte.PANNEAU_3, Charte.CREME, 24, "", 50, false, Outils.BARLOW)
	x = 62.0
	x += o.etiquette(p, x, 302, "CHAMPIONNAT", Charte.CREME, 22, "", 44, false, Outils.BARLOW_GRAS) + 10.0
	for cote: Array in [["maison", "DOMICILE", _d(rec, "home")], ["bus", "EXTÉRIEUR", _d(rec, "away")]]:
		var bl: Dictionary = cote[2]
		if bl.is_empty(): continue
		o.icone(p, str(cote[0]), x, 312, 30, Charte.CREME)
		o.texte(p, str(cote[1]), Outils.BARLOW_GRAS, 24, Charte.GRIS_VERT, x + 40, 312, 0, HORIZONTAL_ALIGNMENT_LEFT, 1)
		x += 40.0 + o.largeur(str(cote[1]), Outils.BARLOW_GRAS, 24, 1) + 12.0
		x += bilan(o, p, x, 306, Outils.ent(bl.get("won", 0)), Outils.ent(bl.get("drawn", 0)), Outils.ent(bl.get("lost", 0)), Outils.BARLOW, 34) + 30.0
	if rec.has("diff"):
		var dif := int(rec.diff)
		var mot_dif := Outils.signe(dif) + " diff."
		var zd := o.zone(p, x, 306, o.largeur(mot_dif, Outils.DM, 22) + 32.0, 40, func() -> void: Fenetres.chiffres(v, "PointsChampionnat", "CHAMPIONNAT",
			[[str(rec.get("pf", 0)), "Marqués", Charte.GAIN], [str(rec.get("pa", 0)), "Encaissés", Charte.PERTE], [Outils.signe(dif), "Différence", Charte.GAIN if dif >= 0 else Charte.PERTE]]), "RecapDiff", 999)
		o.pilule(zd, 0, 0, mot_dif, Outils.voile(Charte.GAIN if dif >= 0 else Charte.PERTE, 0.18), Charte.GAIN if dif >= 0 else Charte.PERTE, 22)
	_courbe(v, p)
	_droite_resultats(v, p)

## Saison régulière en chiffres (même fenêtre que l'écran 1).
static func _chiffres_saison(v: Control) -> void:
	var rec := _d(v.recap, "record")
	var ve := _d(v.recap, "verdict")
	var rang_txt := Outils.rang(ve.get("regularRank", 0)) if ve.has("regularRank") else "—"
	Fenetres.chiffres(v, "SaisonReguliere", "SAISON RÉGULIÈRE", [[rang_txt, "Rang", Charte.CREME],
		["%d-%d-%d" % [Outils.ent(rec.get("won", 0)), Outils.ent(rec.get("drawn", 0)), Outils.ent(rec.get("lost", 0))], "V-N-D", Charte.CREME],
		[str(rec.get("points", 0)), "Points", Charte.CREME], [str(rec.get("bonus", 0)), "Bonus", Charte.CONFIANCE]])

## Couleur d'une zone du classement (qualification, barrage, relégation), toujours doublée de son libellé.
static func couleur_zone(zone: Dictionary, rang_zone: int) -> Color:
	var kind := (str(zone.get("kind", "")) + str(zone.get("label", ""))).to_lower()
	if "releg" in kind or "relég" in kind or "descente" in kind: return Charte.PERTE
	if "barr" in kind: return Charte.INTENSIF
	return [Charte.MORAL, Charte.CONDITION, Charte.REPOS, Charte.CONFIANCE][rang_zone % 4]

## Zones du classement, de haut en bas : [premier rang, dernier rang, couleur, libellé].
static func zones(r: Dictionary) -> Array:
	var sortie: Array = []
	var courante := ""
	for ligne: Variant in _a(r, "standings"):
		if not ligne is Dictionary: continue
		var z: Variant = ligne.get("zone")
		var cle := (str(z.get("kind", "")) + "|" + str(z.get("label", ""))) if z is Dictionary else ""
		if cle.is_empty():
			courante = ""
			continue
		if cle == courante: sortie[-1][1] = Outils.ent(ligne.get("rank", 0))
		else:
			sortie.append([Outils.ent(ligne.get("rank", 0)), Outils.ent(ligne.get("rank", 0)), couleur_zone(z, sortie.size()), str(z.get("label", ""))])
			courante = cle
	return sortie

static func _courbe(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var tours := _a(r, "rounds")
	var n := maxi(2, _a(r, "standings").size())
	if tours.is_empty(): return
	var y_de := func(rg: float) -> float: return 430.0 + (rg - 1.0) * (990.0 - 430.0) / float(n - 1)
	var x_de := func(i: int) -> float: return 150.0 + float(i) * (X_FIN - 150.0) / float(maxi(1, tours.size() - 1))
	var trace := Trace.new()
	trace.position = Vector2.ZERO
	trace.size = p.size
	p.add_child(trace)
	var pas: float = (990.0 - 430.0) / float(n - 1)
	for z: Array in zones(r):
		var haut: float = y_de.call(float(z[0])) - pas * 0.5
		var bas: float = y_de.call(float(z[1])) + pas * 0.5
		trace.bandes.append([Rect2(o.pf(124), o.pf(haut), o.pf(1232), o.pf(bas - haut)), Color(z[2], 0.17)])
		_etiquette_zone(o, p, str(z[3]).to_upper(), z[2], haut, bas)
	var reperes: Array = []
	for rg: int in [1, 3, 6, 9, 12, n]:
		if rg <= n and not reperes.has(rg): reperes.append(rg)
	for rg: int in reperes:
		var y: float = y_de.call(float(rg))
		trace.grille.append([Vector2(o.pf(124), o.pf(y)), Vector2(o.pf(1356), o.pf(y)), Color(1, 1, 1, 0.07), maxf(1.0, o.pf(1))])
		o.texte(p, Outils.rang(rg), Outils.BARLOW, 22, Charte.GRIS_VERT, 60, y - 15, 54, HORIZONTAL_ALIGNMENT_RIGHT)
	var ligne := PackedVector2Array()
	var trace_dessin: Array = []  # le tracé en unités de la maquette, pour garder les étiquettes hors de la courbe
	for i in tours.size():
		var t: Dictionary = tours[i] if tours[i] is Dictionary else {}
		var pt := Vector2(o.pf(x_de.call(i)), o.pf(y_de.call(Outils.nb(t.get("rank", n)))))
		ligne.append(pt)
		trace_dessin.append(Vector2(x_de.call(i), y_de.call(Outils.nb(t.get("rank", n)))))
		trace.points.append([pt, o.pf(12), couleur_resultat(str(t.get("result", ""))), Color(0.02, 0.04, 0.045), o.pf(3)])
	trace.traits.append([ligne, Charte.CREME, maxf(2.0, o.pf(4))])
	var cadre_x := func(cx: float, w: float) -> float: return clampf(cx - w * 0.5, 130.0, X_FIN + 20.0 - w)
	var meilleure := _d(r, "rankBest")
	if not meilleure.is_empty():
		var de := Outils.ent(meilleure.get("from", 1)) - 1
		var a := Outils.ent(meilleure.get("to", de + 1)) - 1
		var cx: float = (x_de.call(de) + x_de.call(a)) * 0.5
		var yb: float = y_de.call(Outils.nb(meilleure.get("rank", 1)))
		var txt := "MEILLEURE · %s · J%d" % [Outils.rang(meilleure.get("rank", 1)), de + 1] + ("-J%d" % (a + 1) if a > de else "")
		var w := o.largeur(txt, Outils.BARLOW, 24) + 52.0
		var y0 := maxf(370.0, yb - 92.0)
		var zm := o.zone(p, cadre_x.call(cx, w), y0, w, 46, func() -> void: Fenetres.journees(v, "MEILLEURE PLACE", tours.slice(de, a + 1)), "RecapMeilleure", 999)
		o.aplat(zm, 0, 0, w, 46, Color("1d3a2b"), 999)
		o.texte(zm, txt, Outils.BARLOW, 24, Charte.GAIN, 0, 23 - o.hauteur(Outils.BARLOW, 24) * 0.5, w, HORIZONTAL_ALIGNMENT_CENTER)
		trace.grille.append([Vector2(o.pf(cx), o.pf(y0 + 46)), Vector2(o.pf(cx), o.pf(yb - 14)), Charte.GAIN, maxf(1.0, o.pf(2))])
	# Série de victoires (3 au moins) : accolade sur les journées de la série et étiquette juste au-dessus de la frise
	# (jamais sur les écussons ni sur les numéros des journées).
	var serie_cadre := Rect2()
	var serie := _d(r, "winStreak")
	if not serie.is_empty() and Outils.ent(serie.get("n", 0)) >= SERIE_MIN:
		var de := Outils.ent(serie.get("from", 1)) - 1
		var a := Outils.ent(serie.get("to", de + 1)) - 1
		var x1: float = x_de.call(de)
		var x2: float = x_de.call(a)
		var y_acc := FRISE_Y - 12.0
		trace.traits.append([PackedVector2Array([Vector2(o.pf(x1 - 14), o.pf(y_acc + 8)), Vector2(o.pf(x1 - 14), o.pf(y_acc)), Vector2(o.pf(x2 + 14), o.pf(y_acc)), Vector2(o.pf(x2 + 14), o.pf(y_acc + 8))]), Charte.GAIN, maxf(1.0, o.pf(3))])
		var txt := "SÉRIE · " + Outils.accord(serie.n, "victoire").to_upper()
		var w := o.largeur(txt, Outils.BARLOW, 22) + 44.0
		var sx: float = cadre_x.call((x1 + x2) * 0.5, w)
		var sy := y_acc - 6.0 - 40.0
		serie_cadre = Rect2(sx, sy, w, 40)
		var zs := o.zone(p, sx, sy, w, 40, func() -> void: Fenetres.journees(v, "SÉRIE DE VICTOIRES", tours.slice(de, a + 1)), "RecapSerie", 999)
		o.aplat(zs, 0, 0, w, 40, Color("1d3a2b"), 999)
		o.texte(zs, txt, Outils.BARLOW, 22, Charte.GAIN, 0, 20 - o.hauteur(Outils.BARLOW, 22) * 0.5, w, HORIZONTAL_ALIGNMENT_CENTER)
	var pire_cadre := Rect2()
	var pire := _d(r, "rankWorst")
	if not pire.is_empty():
		var i := Outils.ent(pire.get("round", 1)) - 1
		var yp: float = y_de.call(Outils.nb(pire.get("rank", n)))
		var txt := "PIRE PLACE · %s · J%d" % [Outils.rang(pire.get("rank", n)), i + 1]
		var w := o.largeur(txt, Outils.BARLOW, 24) + 52.0
		var y0 := yp + 28.0 if yp + 28.0 + 46.0 < 1072.0 else yp - 76.0
		var px_essai: float = clampf(x_de.call(i) + 30.0, 130.0, X_FIN + 20.0 - w)
		if (not _libre(Rect2(px_essai, y0, w, 46), trace_dessin) and _libre(Rect2(px_essai, yp - 76.0, w, 46), trace_dessin)) or serie_cadre.grow(10.0).intersects(Rect2(px_essai, y0, w, 46)): y0 = yp - 76.0
		var px0: float = clampf(x_de.call(i) + 30.0, 130.0, X_FIN + 20.0 - w)
		pire_cadre = Rect2(px0, y0, w, 46)
		var tour_pire: Dictionary = tours[i] if i >= 0 and i < tours.size() and tours[i] is Dictionary else {}
		var zp := o.zone(p, px0, y0, w, 46, func() -> void: Fenetres.match(v, tour_pire), "RecapPire", 999)
		o.aplat(zp, 0, 0, w, 46, Color("3d201c"), 999)
		o.texte(zp, txt, Outils.BARLOW, 24, Charte.PERTE, 0, 23 - o.hauteur(Outils.BARLOW, 24) * 0.5, w, HORIZONTAL_ALIGNMENT_CENTER)
	# Frise de toutes les journées.
	var cw: float = minf(47.0, (X_FIN - 150.0) / float(maxi(1, tours.size() - 1)))
	for i in tours.size():
		var t: Dictionary = tours[i] if tours[i] is Dictionary else {}
		var cx: float = x_de.call(i)
		var z := o.zone(p, cx - cw * 0.5, FRISE_Y, cw, 150, func() -> void: Fenetres.match(v, t), "RecapJournee_%d" % (i + 1), 6)
		o.texte(z, str(t.get("round", i + 1)), Outils.BARLOW, 21, Charte.GRIS_VERT, 0, 4, cw, HORIZONTAL_ALIGNMENT_CENTER)
		var ec := minf(34.0, cw - 6.0)
		o.ecusson(z, (cw - ec) * 0.5, 36, ec, _d(t, "opponent"))
		o.icone(z, "maison" if bool(t.get("home", false)) else "bus", (cw - 22.0) * 0.5, 78, 22, Charte.CREME)
		var res := str(t.get("result", ""))
		o.rond(z, cw * 0.5, 124, ec, couleur_resultat(res))
		o.texte(z, res, Outils.BARLOW, 20, Charte.ENCRE, 0, 124 - o.hauteur(Outils.BARLOW, 20) * 0.5, cw, HORIZONTAL_ALIGNMENT_CENTER)

## Vrai si le rectangle ne touche ni les points ni les segments de la courbe (marge de 10).
static func _libre(rect: Rect2, trace_dessin: Array) -> bool:
	var zone := rect.grow(10.0)
	for k in trace_dessin.size():
		var a: Vector2 = trace_dessin[k]
		if zone.has_point(a): return false
		if k + 1 < trace_dessin.size():
			var b: Vector2 = trace_dessin[k + 1]
			for s in range(1, 20):
				if zone.has_point(a.lerp(b, s / 20.0)): return false
	return true

## Étiquette de zone dans la marge droite du tracé (jamais sur la courbe) : deux lignes quand le libellé est long.
static func _etiquette_zone(o: Outils, p: Control, texte: String, couleur: Color, haut: float, bas: float) -> void:
	var x := X_FIN + 22.0
	var largeur := 1350.0 - x
	var milieu := (haut + bas) * 0.5
	var mots := texte.split(" ", false)
	if texte.length() > 11 and mots.size() > 1 and bas - haut >= 52.0:
		var meilleur := 1
		var ecart := 999
		for k in range(1, mots.size()):
			var gauche := " ".join(Array(mots).slice(0, k)).length()
			var droite := " ".join(Array(mots).slice(k)).length()
			if absi(gauche - droite) < ecart:
				ecart = absi(gauche - droite)
				meilleur = k
		var h := o.hauteur(Outils.BARLOW, 21)
		o.texte(p, " ".join(Array(mots).slice(0, meilleur)), Outils.BARLOW, 21, couleur, x, milieu - h, largeur)
		o.texte(p, " ".join(Array(mots).slice(meilleur)), Outils.BARLOW, 21, couleur, x, milieu, largeur)
	else:
		o.texte(p, texte, Outils.BARLOW, 21, couleur, x, milieu - o.hauteur(Outils.BARLOW, 21) * 0.5, largeur)

static func _droite_resultats(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var d := o.aplat(p, 1408, 100, 1152, 1236, Charte.PANNEAU, 0, true)
	d.name = "RecapBulletin"
	v.bulletin(d, "res", "RÉSULTATS")
	var y := 262.0
	var ko := _a(r, "knockouts")
	if not ko.is_empty():
		o.texte(d, "PHASES FINALES", Outils.ANTON, 38, Charte.CREME, 44, y)
		var gagnes := 0
		var pour := 0
		var contre := 0
		for k: Variant in ko:
			if k is Dictionary:
				gagnes += 1 if bool(k.get("won", false)) else 0
				pour += int(k.get("score", [0, 0])[0])
				contre += int(k.get("score", [0, 0])[1])
		var mot_sc := "%d-%d" % [pour, contre]
		var mot_v := "%d victoire%s" % [gagnes, "s" if gagnes > 1 else ""]
		var w_sc := o.largeur(mot_sc, Outils.DM, 22) + 35.2
		var w_v := o.largeur(mot_v, Outils.DM, 22) + 35.2 + 22.0 * 1.35
		var zph := o.zone(d, 1108 - w_sc - 12 - w_v, y + 4, w_sc + 12 + w_v, 44, func() -> void: Fenetres.phases(v), "RecapPhasesBilan", 999)
		o.pilule(zph, w_sc + 12 + w_v, 0, mot_sc, Charte.PANNEAU_3, Charte.CREME, 22, "", 44, true)
		o.pilule(zph, w_v, 0, mot_v, Outils.voile(Charte.GAIN, 0.16), Charte.GAIN, 22, "check", 44, true)
		var n := mini(ko.size(), 4)
		var cw := (1064.0 - 16.0 * (n - 1)) / n
		for i in n:
			var k: Dictionary = ko[i] if ko[i] is Dictionary else {}
			var cx := 44.0 + i * (cw + 16.0)
			var fin := i == n - 1 and bool(k.get("won", false))
			var z := o.zone(d, cx, y + 56, cw, 250, func() -> void: Fenetres.match(v, k), "RecapPhase_%d" % (i + 1))
			o.aplat(z, 0, 0, cw, 250, Charte.SELECTION if fin else Charte.PANNEAU_2, 12, true)
			o.texte(z, str(k.get("label", "")).to_upper(), Outils.BARLOW_GRAS, 22, Charte.GRIS_VERT, 10, 18, cw - 20, HORIZONTAL_ALIGNMENT_CENTER, 1)
			o.ecusson(z, cw * 0.5 - 92, 52, 56, _d(r, "club"))
			o.texte(z, "VS", Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, cw * 0.5 - 30, 68, 60, HORIZONTAL_ALIGNMENT_CENTER)
			o.ecusson(z, cw * 0.5 + 36, 52, 56, _d(k, "opponent"))
			var s: Array = k.get("score", [0, 0])
			var teinte := Outils.LETTRE_A if bool(k.get("won", false)) else (Charte.CREME if int(s[0]) == int(s[1]) else Charte.PERTE)
			o.texte(z, str(s[0]), Outils.ANTON, 74, teinte, 0, 112, cw * 0.5 - 18, HORIZONTAL_ALIGNMENT_RIGHT)
			o.texte(z, "-", Outils.ANTON, 40, Charte.GRIS_VERT, cw * 0.5 - 18, 136, 36, HORIZONTAL_ALIGNMENT_CENTER)
			o.texte(z, str(s[1]), Outils.ANTON, 74, Charte.CREME, cw * 0.5 + 18, 112, cw * 0.5 - 18)
			var lieu := "Neutre" if bool(k.get("neutral", false)) else ("Dom." if bool(k.get("home", false)) else "Ext.")
			o.texte(z, str(_d(k, "opponent").get("name", "")) + " · " + lieu, Outils.BARLOW_GRAS, 22, Charte.GRIS_VERT, 10, 204, cw - 20, HORIZONTAL_ALIGNMENT_CENTER)
		y += 330.0
	_classement(v, d, y)

static func _classement(v: Control, d: Control, y: float) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var lignes := _a(r, "standings")
	o.texte(d, "CLASSEMENT FINAL", Outils.ANTON, 38, Charte.CREME, 44, y)
	var ligue := _d(r, "league")
	if not ligue.is_empty(): o.etiquette(d, 1108, y + 6, str(ligue.get("name", "")), Charte.CONFIANCE, 21, "trophee", 40, true, Outils.BARLOW_GRAS)
	if lignes.is_empty(): return
	var zs := zones(r)
	var couleur_rang := func(rg: int) -> Color:
		for z: Array in zs:
			if rg >= int(z[0]) and rg <= int(z[1]): return z[2]
		return Charte.FILET
	var hy := y + 58.0
	for c: Array in [["RG", 44, HORIZONTAL_ALIGNMENT_CENTER, 44], ["CLUB", 160, HORIZONTAL_ALIGNMENT_LEFT, 200], ["V-N-D", 790, HORIZONTAL_ALIGNMENT_RIGHT, 90],
			["DIFF.", 880, HORIZONTAL_ALIGNMENT_RIGHT, 80], ["BON.", 960, HORIZONTAL_ALIGNMENT_RIGHT, 60], ["PTS", 1038, HORIZONTAL_ALIGNMENT_RIGHT, 70]]:
		o.texte(d, str(c[0]), Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, float(c[1]), hy, float(c[3]), c[2], 1)
	var y0 := hy + 34.0
	var hl := clampf((1196.0 - y0) / float(lignes.size()), 28.0, 52.0)
	var taille := clampf(hl * 0.66, 18.0, 26.0)
	for i in lignes.size():
		var l: Dictionary = lignes[i] if lignes[i] is Dictionary else {}
		var ly := y0 + i * hl
		var club := _d(l, "club")
		var z := o.zone(d, 36, ly, 1080, hl, func() -> void: Fenetres.club(v, club), "RecapClassement_%d" % (i + 1), 6)
		if bool(l.get("mine", false)):
			o.aplat(z, 0, 1, 1080, hl - 2, Charte.SELECTION, 6)
			o.aplat(z, 0, 1, 5, hl - 2, Charte.VERT_CLAIR, 3)
		elif i > 0: o.filet(z, 8, 0, 1064)
		var ty := hl * 0.5 - o.hauteur(Outils.BARLOW, taille) * 0.5
		o.texte(z, str(l.get("rank", i + 1)), Outils.BARLOW, taille, Charte.CREME, 8, ty, 44, HORIZONTAL_ALIGNMENT_CENTER)
		o.aplat(z, 68, hl * 0.5 - hl * 0.3, 5, hl * 0.6, couleur_rang.call(Outils.ent(l.get("rank", i + 1))), 3)
		o.ecusson(z, 86, hl * 0.5 - hl * 0.36, hl * 0.72, club)
		var tag := ""
		var tag_c := Charte.GAIN
		if bool(l.get("champion", false)): tag = "Champion"
		elif bool(l.get("finalist", false)):
			tag = "Finaliste"
			tag_c = Charte.CONFIANCE
		var wtag := (o.largeur(tag, Outils.BARLOW_GRAS, taille * 0.85) + 34.0 + (taille if tag == "Champion" else 0.0)) if not tag.is_empty() else 0.0
		var nom := o.texte(z, str(club.get("name", "")), Outils.BARLOW, taille, Charte.CREME, 124, ty, 0)
		var wnom := minf(nom.size.x / o.k, 600.0 - wtag)
		if nom.size.x / o.k > wnom:
			nom.queue_free()
			nom = o.texte(z, str(club.get("name", "")), Outils.BARLOW, taille, Charte.CREME, 124, ty, wnom)
		if not tag.is_empty(): o.pilule(z, 124 + wnom + 12, hl * 0.5 - hl * 0.36, tag, Outils.voile(tag_c, 0.18), tag_c, taille * 0.85, "trophee" if tag == "Champion" else "", hl * 0.72, false, Outils.BARLOW_GRAS)
		o.texte(z, "%d-%d-%d" % [Outils.ent(l.get("won", 0)), Outils.ent(l.get("drawn", 0)), Outils.ent(l.get("lost", 0))], Outils.BARLOW, taille, Charte.CREME, 790 - 36, ty, 90, HORIZONTAL_ALIGNMENT_RIGHT)
		var dif := Outils.ent(l.get("diff", 0))
		o.texte(z, Outils.signe(dif), Outils.BARLOW, taille, Charte.GAIN if dif >= 0 else Charte.PERTE, 844, ty, 80, HORIZONTAL_ALIGNMENT_RIGHT)
		o.texte(z, str(l.get("bonus", 0)), Outils.BARLOW, taille, Charte.CONFIANCE, 924, ty, 60, HORIZONTAL_ALIGNMENT_RIGHT)
		o.texte(z, str(l.get("points", 0)), Outils.BARLOW, taille, Charte.CREME, 1002, ty, 70, HORIZONTAL_ALIGNMENT_RIGHT)
