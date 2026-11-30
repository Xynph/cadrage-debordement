extends "res://ui/contextual/recap_saison_ecran.gd"
## Récap de saison, écran 2 : la saison (bilan, courbe de place, frise des journées, phases finales, classement).

## Fin du tracé de la courbe de place (x de la maquette) : au-delà, la marge droite porte les étiquettes de zone.
const X_FIN := 1180.0

static func resultats(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var rec := _d(r, "record")
	o.photo(p, 0, 100, 1408, 1236, "res://art/immersive08/champ-ground.png", "normal", 0.85, 0.6)
	var t := o.ombre_texte(o.texte(p, "LA SAISON", Outils.ANTON, 150, Charte.CREME, 72, 112))
	var x := 72.0 + t.size.x / o.k + 30.0
	x += bilan(o, p, x, 196, Outils.ent(rec.get("won", 0)), Outils.ent(rec.get("drawn", 0)), Outils.ent(rec.get("lost", 0)), Outils.BARLOW, 54) + 16.0
	o.pilule(p, x, 202, "%d pts" % Outils.ent(rec.get("points", 0)), Charte.PANNEAU_3, Charte.CREME, 24, "", 50, false, Outils.BARLOW)
	x = 76.0
	x += o.pilule(p, x, 302, "CHAMPIONNAT", Charte.PANNEAU_3, Charte.CREME, 22, "", 44, false, Outils.BARLOW_GRAS) + 24.0
	for cote: Array in [["maison", "DOMICILE", _d(rec, "home")], ["bus", "EXTÉRIEUR", _d(rec, "away")]]:
		var bl: Dictionary = cote[2]
		if bl.is_empty(): continue
		o.icone(p, str(cote[0]), x, 312, 30, Charte.CREME)
		o.texte(p, str(cote[1]), Outils.BARLOW_GRAS, 24, Charte.GRIS_VERT, x + 40, 312, 0, HORIZONTAL_ALIGNMENT_LEFT, 1)
		x += 40.0 + o.largeur(str(cote[1]), Outils.BARLOW_GRAS, 24, 1) + 12.0
		x += bilan(o, p, x, 306, Outils.ent(bl.get("won", 0)), Outils.ent(bl.get("drawn", 0)), Outils.ent(bl.get("lost", 0)), Outils.BARLOW, 34) + 30.0
	if rec.has("diff"):
		var dif := int(rec.diff)
		o.pilule(p, x, 306, Outils.signe(dif) + " diff.", Outils.voile(Charte.GAIN if dif >= 0 else Charte.PERTE, 0.18), Charte.GAIN if dif >= 0 else Charte.PERTE, 22)
	_courbe(v, p)
	_droite_resultats(v, p)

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
		o.aplat(p, cadre_x.call(cx, w), y0, w, 46, Color("1d3a2b"), 999)
		o.texte(p, txt, Outils.BARLOW, 24, Charte.GAIN, cadre_x.call(cx, w), y0 + 23 - o.hauteur(Outils.BARLOW, 24) * 0.5, w, HORIZONTAL_ALIGNMENT_CENTER)
		trace.grille.append([Vector2(o.pf(cx), o.pf(y0 + 46)), Vector2(o.pf(cx), o.pf(yb - 14)), Charte.GAIN, maxf(1.0, o.pf(2))])
	var pire_cadre := Rect2()
	var pire := _d(r, "rankWorst")
	if not pire.is_empty():
		var i := Outils.ent(pire.get("round", 1)) - 1
		var yp: float = y_de.call(Outils.nb(pire.get("rank", n)))
		var txt := "PIRE PLACE · %s · J%d" % [Outils.rang(pire.get("rank", n)), i + 1]
		var w := o.largeur(txt, Outils.BARLOW, 24) + 52.0
		var y0 := yp + 28.0 if yp + 28.0 + 46.0 < 1072.0 else yp - 76.0
		var px_essai: float = clampf(x_de.call(i) + 30.0, 130.0, X_FIN + 20.0 - w)
		if not _libre(Rect2(px_essai, y0, w, 46), trace_dessin) and _libre(Rect2(px_essai, yp - 76.0, w, 46), trace_dessin): y0 = yp - 76.0
		var px0: float = clampf(x_de.call(i) + 30.0, 130.0, X_FIN + 20.0 - w)
		pire_cadre = Rect2(px0, y0, w, 46)
		o.aplat(p, px0, y0, w, 46, Color("3d201c"), 999)
		o.texte(p, txt, Outils.BARLOW, 24, Charte.PERTE, px0, y0 + 23 - o.hauteur(Outils.BARLOW, 24) * 0.5, w, HORIZONTAL_ALIGNMENT_CENTER)
	var serie := _d(r, "winStreak")
	if not serie.is_empty() and Outils.ent(serie.get("n", 0)) >= 2:
		var de := Outils.ent(serie.get("from", 1)) - 1
		var a := Outils.ent(serie.get("to", de + 1)) - 1
		var y_bas := 0.0
		for i in range(de, a + 1):
			if i < tours.size() and tours[i] is Dictionary: y_bas = maxf(y_bas, y_de.call(Outils.nb(tours[i].get("rank", n))))
		y_bas = minf(y_bas + 60.0, 1010.0)
		var x1: float = x_de.call(de)
		var x2: float = x_de.call(a)
		# L'accolade de la série passe sous l'étiquette « pire place » quand elles se rencontrent, jamais dessous.
		if pire_cadre.size.x > 0.0 and pire_cadre.position.x < maxf(x1, x2) + 8.0 and pire_cadre.end.x > minf(x1, x2) - 8.0 and y_bas > pire_cadre.position.y - 14.0 and y_bas - 12.0 < pire_cadre.end.y + 8.0:
			y_bas = pire_cadre.end.y + 24.0
		trace.traits.append([PackedVector2Array([Vector2(o.pf(x1), o.pf(y_bas - 12)), Vector2(o.pf(x1), o.pf(y_bas)), Vector2(o.pf(x2), o.pf(y_bas)), Vector2(o.pf(x2), o.pf(y_bas - 12))]), Charte.GAIN, maxf(1.0, o.pf(3))])
		var txt := "SÉRIE · " + Outils.accord(serie.n, "VICTOIRE")
		var w := o.largeur(txt, Outils.BARLOW, 24) + 52.0
		var sx: float = cadre_x.call((x1 + x2) * 0.5, w)
		# Étiquette au plus près de l'accolade, décalée d'abord de côté puis vers le bas tant qu'elle toucherait la courbe.
		var y_pilule := y_bas + 10.0
		var trouve := false
		while not trouve and y_pilule < 1020.0:
			for dx: float in [0.0, 20.0, -20.0, 40.0, -40.0, 60.0, -60.0, 90.0, -90.0, 120.0, -120.0, 160.0, -160.0, 200.0, -200.0, 260.0, -260.0, 320.0, -320.0]:
				var sx_essai: float = clampf(sx + dx, 130.0, X_FIN + 20.0 - w)
				if _libre(Rect2(sx_essai, y_pilule, w, 46), trace_dessin) and (pire_cadre.size.x == 0.0 or not pire_cadre.grow(8.0).intersects(Rect2(sx_essai, y_pilule, w, 46))):
					sx = sx_essai
					trouve = true
					break
			if not trouve: y_pilule += 24.0
		if not trouve: y_pilule = y_bas + 10.0
		o.aplat(p, sx, y_pilule, w, 46, Color("1d3a2b"), 999)
		o.texte(p, txt, Outils.BARLOW, 24, Charte.GAIN, sx, y_pilule + 23 - o.hauteur(Outils.BARLOW, 24) * 0.5, w, HORIZONTAL_ALIGNMENT_CENTER)
	# Frise de toutes les journées.
	var cw: float = minf(47.0, (X_FIN - 150.0) / float(maxi(1, tours.size() - 1)))
	for i in tours.size():
		var t: Dictionary = tours[i] if tours[i] is Dictionary else {}
		var cx: float = x_de.call(i)
		var z := o.zone(p, cx - cw * 0.5, 1075, cw, 150, func() -> void: Fenetres.match(v, t), "RecapJournee_%d" % (i + 1), 6)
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
		var wsc := o.pilule(d, 1108, y + 4, "%d-%d" % [pour, contre], Charte.PANNEAU_3, Charte.CREME, 22, "", 44, true)
		o.pilule(d, 1108 - wsc - 12, y + 4, "%d victoire%s" % [gagnes, "s" if gagnes > 1 else ""], Outils.voile(Charte.GAIN, 0.16), Charte.GAIN, 22, "check", 44, true)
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
	if not ligue.is_empty(): o.pilule(d, 1108, y + 6, str(ligue.get("name", "")), Outils.voile(Charte.CONFIANCE, 0.2), Charte.CONFIANCE, 21, "trophee", 40, true, Outils.BARLOW_GRAS)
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
