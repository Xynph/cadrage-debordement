extends "res://ui/contextual/recap_saison_ecran.gd"
## Récap de saison, écran 6 : les comptes (trésorerie, budget, tribunes).

static func finances(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var f := _d(r, "finances")
	var affluence := _d(f, "attendance")
	var niveau := Outils.Banque.niveau_stade(affluence.get("capacity", 0)) if not affluence.is_empty() else 3
	o.photo(p, 0, 100, 1408, 1236, "club-stade-niveau-%d" % clampi(niveau, 1, 4), "normal", 0.85, 0.55)
	o.ombre_texte(o.texte(p, "LES COMPTES", Outils.ANTON, 150, Charte.CREME, 72, 112))
	if f.has("cashEnd"):
		var fin := float(f.cashEnd)
		var z := o.zone(p, 60, 650, 1300, 500, func() -> void: Fenetres.chiffres(v, "Tresorerie", "TRÉSORERIE",
			[[Outils.euros(f.get("cashStart", 0)), "Début", Charte.GRIS_VERT], [Outils.euros(fin), "Fin", Charte.GAIN if fin >= 0 else Charte.PERTE],
			[Outils.euros(f.get("result", 0), true), "Variation", Charte.GAIN if Outils.nb(f.get("result", 0)) >= 0 else Charte.PERTE]]), "RecapTresorerie")
		o.ombre_texte(o.texte(z, "TRÉSORERIE", Outils.BARLOW, 28, Charte.CREME, 16, 16, 0, HORIZONTAL_ALIGNMENT_LEFT, 1))
		var montant := Outils.euros(fin)
		var unite := montant.substr(montant.rfind(" ") + 1)
		var chiffre := montant.substr(0, montant.rfind(" "))
		var wc := minf(o.largeur(chiffre, Outils.ANTON, 330), 1000.0)
		o.ombre_texte(o.texte(z, chiffre, Outils.ANTON, 330, Charte.GAIN if fin >= 0 else Charte.PERTE, 10, -40, wc))
		o.ombre_texte(o.texte(z, unite, Outils.ANTON, 110, Charte.CREME, 30 + wc, 156))
		if f.has("cashStart"):
			var a := Outils.euros(f.cashStart)
			var b := Outils.euros(fin)
			var x := 16.0
			o.ombre_texte(o.texte(z, a.substr(0, a.rfind(" ")), Outils.ANTON, 64, Charte.GRIS_VERT, x, 392))
			x += o.largeur(a.substr(0, a.rfind(" ")), Outils.ANTON, 64) + 18.0
			o.icone(z, "droite", x, 418, 40, Charte.CREME, 2.4)
			x += 58.0
			o.ombre_texte(o.texte(z, b.substr(0, b.rfind(" ")), Outils.ANTON, 64, Charte.GAIN if fin >= 0 else Charte.PERTE, x, 392))
			x += o.largeur(b.substr(0, b.rfind(" ")), Outils.ANTON, 64) + 18.0
			var res := float(f.get("result", fin - float(f.cashStart)))
			o.pilule(z, x, 418, ("▲ " if res >= 0 else "▼ ") + Outils.euros(res, true), Color(Charte.GAIN if res >= 0 else Charte.PERTE, 0.2), Charte.GAIN if res >= 0 else Charte.PERTE, 22, "", 44)
	var d := _droite(v, p, "fin", "FINANCES")
	_courbe_tresorerie(v, d, f)
	_budget(v, d, f)
	_tribunes(v, d, affluence)

static func _courbe_tresorerie(v: Control, d: Control, f: Dictionary) -> void:
	var o: Outils = v.o
	var hist := _a(f, "cashHistory")
	_titre_section(o, d, 262, "TRÉSORERIE")
	if hist.size() < 2:
		# Pas de relevés : le début et la fin de saison en tuiles (jamais une zone vide).
		var ouvrir := func() -> void: _fenetre_tresorerie(v, f)
		var z := o.zone(d, 44, 330, 1064, 300, ouvrir, "RecapTresorerieTuiles")
		Fenetres.tuiles(o, z, 40, 1064, [[Outils.euros(f.get("cashStart", 0)), "Début", Charte.GRIS_VERT], [Outils.euros(f.get("cashEnd", 0)), "Fin", Charte.GAIN if Outils.nb(f.get("cashEnd", 0)) >= 0 else Charte.PERTE],
			[Outils.euros(f.get("result", 0), true), "Variation", Charte.GAIN if Outils.nb(f.get("result", 0)) >= 0 else Charte.PERTE]], 220)
		return
	var valeurs: Array = []
	for h: Variant in hist: valeurs.append(Outils.nb(h.get("cash", 0)) if h is Dictionary else 0.0)
	var mini_v: float = valeurs.min()
	var maxi_v: float = valeurs.max()
	var cible := Outils.nb(f.get("cashTarget", 0))
	var x := 1108.0
	var debut := float(valeurs[0])
	var teinte := Charte.GAIN if float(valeurs[-1]) >= debut else Charte.PERTE
	# Pastilles cliquables : la trésorerie de la saison en chiffres.
	var ouvrir_t := func() -> void: _fenetre_tresorerie(v, f)
	if mini_v < debut and mini_v < float(valeurs[-1]):
		var mot_c := "Creux " + Outils.euros(mini_v)
		var wc := o.largeur(mot_c, Outils.DM, 22) + 35.2
		var zc := o.zone(d, x - wc, 266, wc, 44, ouvrir_t, "RecapTresorerieCreux", 999)
		o.pilule(zc, wc, 0, mot_c, Color(Charte.PERTE, 0.18), Charte.PERTE, 22, "", 44, true)
		x -= wc + 12.0
	# Mêmes bornes que le grand chiffre de gauche (trésorerie de départ → de fin), pour ne jamais lire deux débuts différents.
	var depart_saison := Outils.nb(f.get("cashStart", debut))
	var fin_saison := Outils.nb(f.get("cashEnd", valeurs[-1]))
	var teinte_pilule := Charte.GAIN if fin_saison >= depart_saison else Charte.PERTE
	var mot_t := Outils.euros(depart_saison).replace(" k€", "") + " → " + Outils.euros(fin_saison)
	var wt := o.largeur(mot_t, Outils.DM, 22) + 35.2 + 22.0 * 1.35
	var zt := o.zone(d, x - wt, 266, wt, 44, ouvrir_t, "RecapTresorerieBilan", 999)
	o.pilule(zt, wt, 0, mot_t, Color(teinte_pilule, 0.16), teinte_pilule, 22, "piece", 44, true)
	var haut := maxf(maxi_v, cible) if cible > 0 else maxi_v
	var bas := minf(mini_v, 0.0) if mini_v < 0 else mini_v * 0.7
	if haut - bas < 1.0: haut = bas + 1.0
	var gx := 110.0
	var gw := 850.0  # le tracé s'arrête avant la marge droite, où se lit le solde de fin
	var gy := 350.0
	var gh := 270.0
	var y_de := func(val: float) -> float: return gy + gh - (val - bas) / (haut - bas) * gh
	var x_de := func(i: int) -> float: return gx + float(i) / float(valeurs.size() - 1) * gw
	var trace := Trace.new()
	trace.size = d.size
	d.add_child(trace)
	var pas := _pas_graduations(bas, haut)
	var grand := _en_millions(bas, haut)
	var val := ceilf(bas / pas) * pas
	while val <= haut + 1.0:
		var yy: float = y_de.call(val)
		trace.grille.append([Vector2(o.pf(gx), o.pf(yy)), Vector2(o.pf(gx + gw), o.pf(yy)), Color(1, 1, 1, 0.06), maxf(1.0, o.pf(1))])
		o.texte(d, _graduation(val, grand, pas), Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, 30, yy - 14, 70, HORIZONTAL_ALIGNMENT_RIGHT)
		val += pas
	o.texte(d, _unite_axe(grand), Outils.BARLOW_GRAS, 20, Charte.CREME, 30, gy - 40, 70, HORIZONTAL_ALIGNMENT_RIGHT)
	if cible > 0:
		var yc: float = y_de.call(cible)
		var tc := Charte.GAIN if bool(f.get("targetMet", false)) else Charte.PERTE
		trace.tirets.append([Vector2(o.pf(gx), o.pf(yc)), Vector2(o.pf(gx + gw), o.pf(yc)), tc, maxf(1.0, o.pf(3)), o.pf(16)])
		o.texte(d, "OBJECTIF " + Outils.euros(cible), Outils.BARLOW, 20, tc, gx + 10, yc - 34, 0, HORIZONTAL_ALIGNMENT_LEFT, 1)
	var ligne := PackedVector2Array()
	var aire := PackedVector2Array()
	aire.append(Vector2(o.pf(gx), o.pf(gy + gh)))
	var i_min := valeurs.find(mini_v)
	for i in valeurs.size():
		var pt := Vector2(o.pf(x_de.call(i)), o.pf(y_de.call(valeurs[i])))
		ligne.append(pt)
		aire.append(pt)
		var rouge: bool = i == i_min and i > 0 and i < valeurs.size() - 1
		trace.points.append([pt, o.pf(7 if i in [0, valeurs.size() - 1] or rouge else 5), Charte.PERTE if rouge else teinte, Charte.PANNEAU, o.pf(2)])
	aire.append(Vector2(o.pf(gx + gw), o.pf(gy + gh)))
	trace.aires.append([aire, Color(teinte, 0.14)])
	trace.traits.append([ligne, teinte, maxf(2.0, o.pf(4))])
	o.texte(d, Outils.euros(valeurs[-1]).replace(" k€", ""), Outils.BARLOW, 24, teinte, gx + gw + 22, y_de.call(valeurs[-1]) - o.hauteur(Outils.BARLOW, 24) * 0.5, 1100.0 - (gx + gw + 22))
	if i_min > 0 and i_min < valeurs.size() - 1:
		o.texte(d, Outils.euros(mini_v).replace(" k€", ""), Outils.BARLOW, 24, Charte.PERTE, x_de.call(i_min) - 50, y_de.call(mini_v) + 14, 100, HORIZONTAL_ALIGNMENT_CENTER)
	o.texte(d, "DÉBUT", Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, gx, gy + gh + 14, 0, HORIZONTAL_ALIGNMENT_LEFT, 1)
	o.texte(d, "FIN", Outils.BARLOW_GRAS, 20, Charte.GRIS_VERT, gx + gw - 60, gy + gh + 14, 60, HORIZONTAL_ALIGNMENT_RIGHT, 1)

static func _fenetre_tresorerie(v: Control, f: Dictionary) -> void:
	Fenetres.chiffres(v, "Tresorerie", "TRÉSORERIE", [[Outils.euros(f.get("cashStart", 0)), "Début", Charte.GRIS_VERT],
		[Outils.euros(f.get("cashEnd", 0)), "Fin", Charte.GAIN if Outils.nb(f.get("cashEnd", 0)) >= 0 else Charte.PERTE],
		[Outils.euros(f.get("result", 0), true), "Variation", Charte.GAIN if Outils.nb(f.get("result", 0)) >= 0 else Charte.PERTE]])

## Graduation de l'axe de trésorerie, en k€ (ou M€ pour une grande échelle), sans unité.
static func _graduation(val: float, millions: bool, pas: float) -> String:
	if millions:
		var dec := 0 if is_zero_approx(fmod(pas, 1000000.0)) else (1 if is_zero_approx(fmod(pas, 100000.0)) else 2)
		return ("−" if val < -1.0 else "") + Outils.virgule(absf(val) / 1000000.0, dec)
	return ("−" if val < 0 else "") + Outils.milliers(int(round(absf(val) / 1000.0)))

## Une seule unité pour toutes les graduations : M€ dès que l'axe atteint le million, k€ sinon.
static func _en_millions(bas: float, haut: float) -> bool:
	return maxf(absf(bas), absf(haut)) >= 1000000.0

## Pas rond donnant au moins trois graduations sur l'axe (le pas est réduit tant qu'il en faut davantage).
static func _pas_graduations(bas: float, haut: float) -> float:
	var pas := _pas_rond((haut - bas) / 3.0)
	for _i in 6:
		if floorf(haut / pas) - ceilf(bas / pas) >= 2.0: break
		pas = _pas_rond(pas * 0.45)
	return pas

## Unité de l'axe, écrite une fois en tête de l'échelle (les graduations n'en portent pas).
static func _unite_axe(millions: bool) -> String:
	return "M€" if millions else "k€"

## Pas « rond » d'une échelle (1, 2, 2,5, 5 × 10^n) proche de `brut`.
static func _pas_rond(brut: float) -> float:
	if brut <= 0.0: return 1.0
	var p := pow(10.0, floorf(log(brut) / log(10.0)))
	for m: float in [1.0, 2.0, 2.5, 5.0, 10.0]:
		if brut <= m * p: return m * p
	return 10.0 * p

static func _budget(v: Control, d: Control, f: Dictionary) -> void:
	var o: Outils = v.o
	var lignes: Array = []
	if f.has("revenue"): lignes.append(["Recettes", float(f.revenue), Charte.GAIN, false])
	if f.has("charges"): lignes.append(["Charges", float(f.charges), Charte.PERTE, false])
	if f.has("wages"): lignes.append(["dont salaires", float(f.wages), Charte.CONFIANCE, true])
	if f.has("result"): lignes.append(["Variation", float(f.result), Charte.GAIN if float(f.result) >= 0 else Charte.PERTE, false])
	var maxi_v := 1.0
	for l: Array in lignes: maxi_v = maxf(maxi_v, absf(float(l[1])))
	var y := 680.0
	for l: Array in lignes:
		var vals: Array = l
		var z := o.zone(d, 44, y, 1064, 62, func() -> void: Fenetres.chiffres(v, "Budget", "BUDGET DE LA SAISON",
			[[Outils.euros(f.get("revenue", 0)), "Recettes", Charte.GAIN], [Outils.euros(f.get("charges", 0)), "Charges", Charte.PERTE],
			[Outils.euros(f.get("wages", 0)), "Salaires", Charte.CONFIANCE]]), "RecapBudget_" + str(vals[0]))
		o.texte(z, str(vals[0]), Outils.BARLOW, 26 if not vals[3] else 24, Charte.CREME if not vals[3] else Charte.GRIS_VERT, 20 if vals[3] else 0, 31 - o.hauteur(Outils.BARLOW, 26) * 0.5, 200)
		o.barre(z, 212, 22, 560, 18, absf(float(vals[1])) / maxi_v, vals[2], Charte.PANNEAU_3)
		o.texte(z, Outils.euros(vals[1], str(vals[0]) == "Variation"), Outils.ANTON, 40, vals[2], 800, 31 - o.hauteur(Outils.ANTON, 40) * 0.5, 264, HORIZONTAL_ALIGNMENT_RIGHT)
		o.filet(z, 0, 61, 1064)
		y += 62.0

static func _tribunes(v: Control, d: Control, a: Dictionary) -> void:
	var o: Outils = v.o
	if a.is_empty(): return
	var y := 945.0
	_titre_section(o, d, y, "TRIBUNES")
	if a.has("capacity"):
		var t := "%s places" % Outils.milliers(a.capacity)
		var w := o.largeur(t, Outils.BARLOW_GRAS, 22)
		o.texte(d, t, Outils.BARLOW_GRAS, 22, Charte.CREME, 1108 - w, y + 12)
		o.icone(d, "maison", 1108 - w - 34, y + 12, 26, Charte.CREME)
	var remplissage := clampf(Outils.nb(a.get("fill", 0.0)), 0.0, 1.0)
	var z := o.zone(d, 44, y + 56, 1064, 210, func() -> void: Fenetres.chiffres(v, "Tribunes", "TRIBUNES",
		[[Outils.milliers(a.get("average", 0)), "Moyenne", Charte.REPOS], ["%d %%" % int(round(remplissage * 100.0)), "Remplissage", Charte.REPOS],
		[str(a.get("homeMatches", 0)), "Matchs", Charte.CREME]]), "RecapTribunes")
	var trace := Trace.new()
	trace.size = z.size
	z.add_child(trace)
	var c := Vector2(o.pf(90), o.pf(100))
	trace.arcs.append([c, o.pf(72), 0.0, TAU, Charte.PANNEAU_3, o.pf(16)])
	if remplissage > 0.0: trace.arcs.append([c, o.pf(72), -PI * 0.5, -PI * 0.5 + TAU * remplissage, Charte.REPOS, o.pf(16)])
	o.texte(z, "%d %%" % int(round(remplissage * 100.0)), Outils.ANTON, 40, Charte.CREME, 30, 100 - o.hauteur(Outils.ANTON, 40) * 0.5, 120, HORIZONTAL_ALIGNMENT_CENTER)
	var x := 220.0
	for t: Array in [[Outils.milliers(a.get("average", 0)), "MOYENNE", Charte.REPOS], [str(a.get("homeMatches", 0)), "MATCHS À DOMICILE", Charte.CREME]]:
		o.texte(z, str(t[0]), Outils.ANTON, 64, t[2], x, 30)
		o.texte(z, str(t[1]), Outils.BARLOW, 22, Charte.GRIS_VERT, x, 126, 0, HORIZONTAL_ALIGNMENT_LEFT, 1)
		o.texte(z, Outils.PERIMETRES.tout, Outils.BARLOW, 20, Charte.GRIS_VERT, x, 156)
		x += maxf(o.largeur(str(t[0]), Outils.ANTON, 64), o.largeur(str(t[1]), Outils.BARLOW, 22, 1)) + 70.0
