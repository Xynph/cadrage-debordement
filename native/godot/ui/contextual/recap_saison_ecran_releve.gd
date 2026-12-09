extends "res://ui/contextual/recap_saison_ecran.gd"
## Récap de saison, écran 5 : la relève et la santé. À gauche une courbe début → fin par jeune (épaisseur = matchs) sur
## l'échelle des lettres du staff ; à droite niveau général, infirmerie et joueurs disponibles semaine par semaine (choix de
## Léo du 08/12/2026). Saison sans relevé hebdomadaire (ancienne carrière) : la courbe est absente, les listes la remplacent.

## Progressions visibles à l'écran ; le reste s'ouvre en petite fenêtre (« +N »).
const MAX_PROG := 6
## Courbes de la moitié gauche (les autres restent dans la liste de la pastille).
const MAX_COURBES := 8
const TEINTES := [Charte.GAIN, Charte.REPOS, Charte.CONFIANCE, Charte.MORAL, Charte.ATTRIBUT_55, Charte.INTENSIF, Charte.PERTE, Charte.CREME]
const MOIS := ["JANV.", "FÉVR.", "MARS", "AVR.", "MAI", "JUIN", "JUIL.", "AOÛT", "SEPT.", "OCT.", "NOV.", "DÉC."]
## Bas utile du volet de droite (marge sous la dernière carte), maquette 2560 × 1440 moins le bandeau du haut.
const BAS_UTILE := 1196.0

static func releve(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var jeunesse := _d(r, "youth")
	var lances := _a(jeunesse, "launched").duplicate()
	# Crans de lettre gagnés (jamais l'écart de la valeur cachée), puis le nom.
	lances.sort_custom(func(a: Variant, b: Variant) -> bool: return Outils.avant_crans(a, b))
	o.photo(p, 0, 100, 1408, 1236, "res://art/immersive08/lockerroom.png", "normal", 0.45, 0.35)
	var t := o.ombre_texte(o.texte(p, "LA RELÈVE", Outils.ANTON, 150, Charte.CREME, 72, 112))
	var tx := 72 + t.size.x / o.k + 30
	if not lances.is_empty():
		var mot := "%d jeune%s lancé%s" % [lances.size(), "s" if lances.size() > 1 else "", "s" if lances.size() > 1 else ""]
		var wj := o.largeur(mot, Outils.DM, 24) + 46.0 * 0.8 + 24.0 * 1.35
		var zj := o.zone(p, tx, 212, wj, 46, func() -> void: Fenetres.liste_joueurs(v, "Jeunes", "JEUNES LANCÉS", lances, Charte.REPOS), "RecapJeunesLances", 999)
		o.pilule(zj, 0, 0, mot, Outils.sur_photo(Charte.REPOS), Charte.REPOS, 24, "toque", 46)
		# Les plus utilisés d'abord (ordre du moteur) : les courbes les plus épaisses.
		_courbes(v, p, _a(jeunesse, "launched").slice(0, MAX_COURBES), "RecapJeune_")
		_droite_releve(v, p)
		return
	# Aucun jeune lancé : la moitié gauche montre les plus fortes progressions de l'effectif, sinon l'infirmerie en grand (jamais vide).
	var hausses: Array = _a(jeunesse, "progressions").filter(func(j: Variant) -> bool: return j is Dictionary and int(Outils.lettres_saison(j).crans) > 0)
	hausses.sort_custom(func(a: Variant, b: Variant) -> bool: return Outils.avant_crans(a, b))
	if not hausses.is_empty():
		o.etiquette(p, tx, 212, "0 jeune lancé", Charte.REPOS, 24, "toque", 46)
		var n2 := mini(MAX_COURBES, hausses.size())
		# Matchs (toutes compétitions) sur toutes les courbes ou sur aucune.
		var cartes: Array = []
		for i in n2: cartes.append(_avec_matchs(v, hausses[i]))
		if not cartes.all(func(c: Dictionary) -> bool: return Outils.a(c, "matchs")):
			for c: Dictionary in cartes: c.erase("matchs")
		_courbes(v, p, cartes, "RecapProgresseur_")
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

## Une courbe par joueur, de sa lettre de début à sa lettre de fin ; épaisseur = matchs ; nom cliquable au bout.
static func _courbes(v: Control, p: Control, joueurs: Array, prefixe: String) -> void:
	var o: Outils = v.o
	var lignes: Array = []
	var bas := 99
	var haut := -1
	for j: Variant in joueurs:
		if not j is Dictionary: continue
		var l := Outils.lettres_saison(j)
		if int(l.debut) < 0 or int(l.fin) < 0: continue
		lignes.append({"j":j, "debut":int(l.debut), "fin":int(l.fin), "teinte":TEINTES[lignes.size() % TEINTES.size()]})
		bas = mini(bas, mini(int(l.debut), int(l.fin)))
		haut = maxi(haut, maxi(int(l.debut), int(l.fin)))
	if lignes.is_empty(): return
	bas = maxi(0, bas - 1)
	haut = mini(Outils.Notation.LETTRES.size() - 1, maxi(haut + 1, bas + 4))
	bas = maxi(0, mini(bas, haut - 4))
	var x0 := 210.0
	var x1 := 860.0
	var y_haut := 380.0
	var y_bas := 1250.0
	var pas := (y_bas - y_haut) / float(haut - bas)
	var y_de := func(indice: int) -> float: return y_bas - (indice - bas) * pas
	var trace := Trace.new()
	trace.name = "RecapCourbes"
	trace.size = p.size
	p.add_child(trace)
	o.texte(p, "DÉBUT", Outils.BARLOW, 24, Charte.GRIS_VERT, x0 - 80, 310, 160, HORIZONTAL_ALIGNMENT_CENTER, 1)
	o.texte(p, "FIN", Outils.BARLOW, 24, Charte.GRIS_VERT, x1 - 80, 310, 160, HORIZONTAL_ALIGNMENT_CENTER, 1)
	# Une lettre sur deux écrite quand l'échelle est longue (jamais des lettres qui se touchent).
	var saut := 1 if pas >= 52.0 else 2
	for i in range(bas, haut + 1):
		var y: float = y_de.call(i)
		trace.grille.append([Vector2(o.pf(160), o.pf(y)), Vector2(o.pf(x1 + 30), o.pf(y)), Color(Charte.CREME, 0.09), maxf(1.0, o.pf(1))])
		if (i - bas) % saut == 0: o.texte(p, Outils.Notation.texte_lettre(i), Outils.BARLOW, 28, Charte.GRIS_VERT, 70, y - o.hauteur(Outils.BARLOW, 28) * 0.5, 66, HORIZONTAL_ALIGNMENT_RIGHT)
	# Courbes identiques : décalées de quelques unités pour rester visibles.
	var vus := {}
	for l: Dictionary in lignes:
		var cle := "%d:%d" % [l.debut, l.fin]
		var rang := int(vus.get(cle, 0))
		vus[cle] = rang + 1
		var dec := rang * 9.0
		var a := Vector2(x0, float(y_de.call(l.debut)) + dec)
		var b := Vector2(x1, float(y_de.call(l.fin)) + dec)
		l["yf"] = b.y
		var matchs := Outils.ent(l.j.get("matchs", 10))
		var epais := clampf(5.0 + matchs * 0.45, 6.0, 18.0)
		var pts := PackedVector2Array()
		for i in 33:
			var t := i / 32.0
			pts.append(a.bezier_interpolate(Vector2(lerpf(x0, x1, 0.45), a.y), Vector2(lerpf(x0, x1, 0.55), b.y), b, t) * o.k)
		trace.traits.append([pts, l.teinte, o.pf(epais)])
		trace.points.append([a * o.k, o.pf(epais * 0.5), l.teinte, Color.TRANSPARENT, 0.0])
		trace.points.append([b * o.k, o.pf(epais * 0.5), l.teinte, Color.TRANSPARENT, 0.0])
	# Noms au bout des courbes, du plus haut au plus bas, sans se chevaucher.
	var ordre := lignes.duplicate()
	ordre.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.yf < b.yf)
	var h := 76.0
	var places: Array = []
	var dessous := 336.0
	for l: Dictionary in ordre:
		var y := maxf(float(l.yf) - h * 0.5, dessous)
		places.append(y)
		dessous = y + h
	var limite := 1318.0
	for i in range(places.size() - 1, -1, -1):
		places[i] = minf(places[i], limite - h)
		limite = places[i]
	for i in ordre.size():
		var l: Dictionary = ordre[i]
		var j: Dictionary = l.j
		var y: float = places[i]
		trace.traits.append([PackedVector2Array([Vector2(x1 + 12, l.yf) * o.k, Vector2(912, y + h * 0.5) * o.k]), Color(l.teinte, 0.45), maxf(1.0, o.pf(2))])
		var z := o.zone(p, 916, y, 476, h, func() -> void: Fenetres.joueur(v, j), prefixe + str(j.get("id", "")), 8)
		var nom := Outils.nom_famille(str(j.get("name", "")))
		var a_matchs := Outils.a(j, "matchs")
		var yn := 2.0 if a_matchs else (h - o.hauteur(Outils.BARLOW, 32)) * 0.5
		var wn := minf(o.largeur(nom, Outils.BARLOW, 32), 290.0)
		o.ombre_texte(o.texte(z, nom, Outils.BARLOW, 32, l.teinte, 6, yn, 290))
		o.ombre_texte(o.texte(z, o.premier_qui_tient(Outils.postes_possibles(str(j.get("pos", ""))), Outils.DM, 22, 470.0 - wn - 16.0), Outils.DM, 22, Charte.GRIS_VERT, 20 + wn, yn + 8, 456.0 - wn))
		if a_matchs: o.ombre_texte(o.texte(z, Outils.matchs(j.matchs, "tout", true), Outils.BARLOW_GRAS, 24, Charte.CREME, 6, 40, 460))
	trace.queue_redraw()

static func _droite_releve(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var jeunesse := _d(r, "youth")
	var d := _droite(v, p, "rel", "RELÈVE ET SANTÉ")
	if _a(_d(r, "availability"), "weeks").size() >= 2:
		_droite_dispo(v, d)
		return
	# Les lignes du moteur restent toutes là (hausses puis baisses, flèche ▲ ▼ d'après les lettres) ; seuls les « progresseurs » de la moitié gauche exigent un cran gagné.
	var prog_tout := _a(jeunesse, "progressions").duplicate()
	prog_tout.sort_custom(func(a: Variant, b: Variant) -> bool: return Outils.avant_crans(a, b))
	var prog := prog_tout.slice(0, MAX_PROG)
	var y := 262.0
	if not prog.is_empty():
		_titre_section(o, d, y, "NIVEAU GÉNÉRAL")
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
			# Lettre de début → lettre de fin (jamais un chiffre d'estimation), flèche d'après les crans de lettre.
			var lt := Outils.lettres_saison(jj)
			if int(lt.debut) >= 0 and int(lt.fin) >= 0:
				var lh := minf(46.0, hl * 0.62)
				var ly0 := hl * 0.5 - lh * 0.5
				o.lettre_cent(z, 420, ly0, int(lt.debut), 84, lh, lh * 0.58)
				o.icone(z, "droite", 520, hl * 0.5 - 14.0, 28, Charte.CREME)
				o.lettre_cent(z, 566, ly0, int(lt.fin), 84, lh, lh * 0.58)
				var sens := Outils.fleche_crans(jj)
				var tc := Charte.PERTE if sens == "▼" else (Charte.GAIN if sens == "▲" else Charte.GRIS_VERT)
				o.pilule(z, 1064, hl * 0.5 - 18, sens, Color(tc, 0.2), tc, 22, "", 36, true, Outils.BARLOW)
			ly += hl
		if plus_n > 0:
			var zp := o.zone(d, 44, ly + 4, 1064, 42, func() -> void: Fenetres.liste_joueurs(v, "Progressions", "PROGRESSIONS DE LA SAISON", prog_tout, Charte.REPOS), "RecapProgressionsPlus", 6)
			var mot_plus := Outils.plus_autres(plus_n)
			var wp := o.largeur(mot_plus, Outils.BARLOW, 22) + 32.0 + 22.0 * 1.35
			o.pilule(zp, 532 - wp * 0.5, 0, mot_plus, Color(Charte.REPOS, 0.18), Charte.REPOS, 22, "gens", 40, false, Outils.BARLOW)
			ly += 46.0
		y = ly + 24.0
	else:
		# Aucun niveau qui bouge : la section reste, en un symbole (jamais de trou).
		_titre_section(o, d, y, "NIVEAU GÉNÉRAL")
		Fenetres.tuile(o, d, 44, y + 56, 1064, 150, "=", "Niveaux stables", Charte.GRIS_VERT, 76.0)
		y += 230.0
	_infirmerie(v, d, y)

## Volet de droite avec relevé hebdomadaire : niveau général en pastilles, infirmerie en une ligne, courbe, blessés.
static func _droite_dispo(v: Control, d: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var prog_tout := _a(_d(r, "youth"), "progressions").duplicate()
	prog_tout.sort_custom(func(a: Variant, b: Variant) -> bool: return Outils.avant_crans(a, b))
	var prog := prog_tout.slice(0, MAX_PROG)
	_titre_section(o, d, 262, "NIVEAU GÉNÉRAL")
	var plus_n := prog_tout.size() - prog.size()
	if plus_n > 0:
		var mot := Outils.plus_autres(plus_n)
		var wp := o.largeur(mot, Outils.BARLOW, 22) + 32.0 + 22.0 * 1.35
		var zp := o.zone(d, 1108 - wp, 266, wp, 44, func() -> void: Fenetres.liste_joueurs(v, "Progressions", "PROGRESSIONS DE LA SAISON", prog_tout, Charte.REPOS), "RecapProgressionsPlus", 999)
		o.pilule(zp, 0, 2, mot, Color(Charte.REPOS, 0.18), Charte.REPOS, 22, "gens", 40, false, Outils.BARLOW)
	var y := 320.0
	var cw := (1064.0 - 28.0) / 3.0
	for i in prog.size():
		var jj: Dictionary = prog[i]
		var z := o.zone(d, 44 + (i % 3) * (cw + 14.0), y + floori(i / 3.0) * 74.0, cw, 64, func() -> void: Fenetres.joueur(v, jj), "RecapProgression_" + str(jj.get("id", "")), 999)
		o.aplat(z, 0, 0, cw, 64, Charte.PANNEAU_2, 999)
		# 1280 : la police minimale élargit les noms, le portrait leur laisse la place.
		var compact := o.k < 0.6
		if not compact: o.portrait(z, 10, 10, 44, jj, Color.TRANSPARENT, 0)
		o.texte(z, Outils.nom_famille(str(jj.get("name", ""))), Outils.BARLOW, 24, Charte.CREME, 18 if compact else 62, 32 - o.hauteur(Outils.BARLOW, 24) * 0.5, 156 if compact else 108)
		var lt := Outils.lettres_saison(jj)
		if int(lt.debut) >= 0 and int(lt.fin) >= 0:
			o.lettre_cent(z, 176, 14, int(lt.debut), 60, 36, 24)
			o.icone(z, "droite", 240, 20, 24, Charte.CREME)
			o.lettre_cent(z, 268, 14, int(lt.fin), 60, 36, 24)
	if prog.is_empty():
		Fenetres.tuile(o, d, 44, y, 1064, 138, "=", "Niveaux stables", Charte.GRIS_VERT, 64.0)
	y += 74.0 * maxi(1, ceili(prog.size() / 3.0)) + 8.0
	var b := _d(r, "injuries")
	var nb := Outils.ent(b.get("count", 0))
	var semaines := Outils.ent(b.get("weeks", 0))
	_titre_section(o, d, y, "INFIRMERIE")
	var tuiles: Array = [[str(nb), "BLESSURES", Charte.PERTE], [str(semaines), "SEMAINES", Charte.CREME]]
	if nb > 0: tuiles.append([Outils.virgule(float(semaines) / nb), "SEM. / BLESSURE", Charte.ATTRIBUT_55])
	var x := 280.0
	var ouvrir := func() -> void: Fenetres.chiffres(v, "Blessures", "INFIRMERIE", tuiles)
	for i in tuiles.size():
		var t: Array = tuiles[i]
		var legende := Outils.legende(t[0], str(t[1]))
		var wv := o.largeur(str(t[0]), Outils.ANTON, 46)
		var wl := o.largeur(legende, Outils.BARLOW_GRAS, 21, 1)
		var z := o.zone(d, x, y - 6, wv + wl + 22.0, 62, ouvrir, "RecapBlessures_%d" % i, 6)
		o.texte(z, str(t[0]), Outils.ANTON, 46, t[2], 4, 31 - o.hauteur(Outils.ANTON, 46) * 0.5)
		o.texte(z, legende, Outils.BARLOW_GRAS, 21, Charte.GRIS_VERT, wv + 14, 22, 0, HORIZONTAL_ALIGNMENT_LEFT, 1)
		x += wv + wl + 44.0
	y += 66.0
	o.texte(d, "JOUEURS DISPONIBLES CHAQUE SEMAINE", Outils.BARLOW_GRAS, 21, Charte.GRIS_VERT, 44, y, 1064, HORIZONTAL_ALIGNMENT_LEFT, 1)
	y += 36.0
	# Blessés principaux en bas de page ; la courbe prend la place qui reste.
	var plus := _a(b, "mostHit")
	var longue := _d(b, "longest")
	var bas := BAS_UTILE
	if not plus.is_empty():
		bas -= 108.0
		_plus_touches(v, d, bas, plus)
		bas -= 12.0
	if not longue.is_empty():
		bas -= 104.0
		_longue(v, d, bas, longue)
		bas -= 12.0
	_courbe_dispo(v, d, y, bas - y)

static func _courbe_dispo(v: Control, d: Control, y: float, h: float) -> void:
	var o: Outils = v.o
	var dispo := _d(v.recap, "availability")
	var semaines := _a(dispo, "weeks")
	var seuil := Outils.ent(dispo.get("seuil", 23))
	var valeurs: Array = semaines.map(func(s: Dictionary) -> int: return Outils.ent(s.get("n", 0)))
	var mini_n: int = valeurs.min()
	var maxi_n: int = valeurs.max()
	var sous: int = valeurs.filter(func(n: int) -> bool: return n < seuil).size()
	var z := o.zone(d, 44, y, 1064, h, func() -> void: Fenetres.chiffres(v, "Disponibles", "JOUEURS DISPONIBLES",
		[[str(mini_n), "Au plus bas", Charte.PERTE if mini_n < seuil else Charte.ATTRIBUT_55], [str(maxi_n), "Au plus haut", Charte.GAIN],
		[str(sous), "Semaines sous %d" % seuil, Charte.PERTE if sous > 0 else Charte.GAIN]]), "RecapDisponibles", 8)
	var plancher := mini(mini_n, seuil) - 3
	var plafond := maxi(maxi_n, seuil) + 2
	var x0 := 52.0
	var x1 := 1010.0
	var y0 := 20.0
	var y1 := h - 40.0
	var y_de := func(n: float) -> float: return y1 - (n - plancher) / float(plafond - plancher) * (y1 - y0)
	var trace := Trace.new()
	trace.name = "RecapCourbeDispo"
	trace.size = z.size
	z.add_child(trace)
	var pts := PackedVector2Array()
	for i in valeurs.size():
		pts.append(Vector2(lerpf(x0, x1, i / float(valeurs.size() - 1)), y_de.call(float(valeurs[i]))) * o.k)
	for i in pts.size() - 1:
		trace.aires.append([PackedVector2Array([pts[i], pts[i + 1], Vector2(pts[i + 1].x, o.pf(y1)), Vector2(pts[i].x, o.pf(y1))]), Color(Charte.REPOS, 0.24)])
	trace.traits.append([pts, Charte.REPOS, o.pf(4)])
	var ys: float = y_de.call(float(seuil))
	trace.tirets.append([Vector2(x0, ys) * o.k, Vector2(x1, ys) * o.k, Charte.PERTE, maxf(1.0, o.pf(3)), o.pf(10)])
	trace.grille.append([Vector2(x0, y1) * o.k, Vector2(x1, y1) * o.k, Charte.FILET, maxf(1.0, o.pf(2))])
	trace.queue_redraw()
	o.texte(z, str(seuil), Outils.BARLOW, 24, Charte.PERTE, x1 + 12, ys - o.hauteur(Outils.BARLOW, 24) * 0.5, 44)
	o.texte(z, str(maxi_n), Outils.BARLOW_GRAS, 22, Charte.GRIS_VERT, 0, float(y_de.call(float(maxi_n))) - o.hauteur(Outils.BARLOW_GRAS, 22) * 0.5, 42, HORIZONTAL_ALIGNMENT_RIGHT)
	if absi(mini_n - maxi_n) > 2: o.texte(z, str(mini_n), Outils.BARLOW_GRAS, 22, Charte.GRIS_VERT, 0, float(y_de.call(float(mini_n))) - o.hauteur(Outils.BARLOW_GRAS, 22) * 0.5, 42, HORIZONTAL_ALIGNMENT_RIGHT)
	o.texte(z, _mois(str(semaines[0].get("date", ""))), Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, x0, y1 + 8, 120)
	o.texte(z, _mois(str(semaines[-1].get("date", ""))), Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, x1 - 120, y1 + 8, 120, HORIZONTAL_ALIGNMENT_RIGHT)

static func _mois(date: String) -> String:
	var m := int(date.substr(5, 2))
	return MOIS[m - 1] if m >= 1 and m <= 12 else ""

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
