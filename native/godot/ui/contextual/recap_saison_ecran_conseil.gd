extends "res://ui/contextual/recap_saison_ecran.gd"
## Récap de saison, écran 7 : le club (choix de Léo du 08/12/2026). À gauche le cadran de confiance du conseil ; à droite
## objectifs, supporters, vestiaire et, pour chaque contrat qui expire, Prolonger / Laisser partir / Plus tard en un clic
## (intention transmise au moteur, résultat incertain, appliquée au passage de saison).

const ConseilLettre = preload("res://ui/immersive08/conseil_lettre.gd")
const ICONES_OBJECTIF := {"rank":"trophee", "wins":"check", "points":"etoile", "cash":"piece"}

static func _valeur_objectif(type: String, valeur: Variant) -> String:
	if valeur == null: return "—"
	if type == "rank": return Outils.rang(valeur)
	if type == "cash": return Outils.euros(valeur)
	return str(int(valeur)) if (valeur is float or valeur is int) else str(valeur)

static func conseil(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var b := _d(r, "board")
	o.photo(p, 0, 100, 1408, 1236, "mail-supporters", "normal", 0.25, 0.4)
	o.ombre_texte(o.texte(p, "LE CLUB", Outils.ANTON, 150, Charte.CREME, 72, 112))
	if b.has("trustEnd"): _cadran(v, p, b)
	if not b.has("trustEnd"): _gauche_sans_confiance(v, p, b)
	var d := _droite(v, p, "con", "LE CONSEIL")
	var y := 262.0
	var objectifs := _a(b, "objectives")
	if not objectifs.is_empty():
		_titre_section(o, d, y, "OBJECTIFS")
		if b.has("total"):
			var tenus := Outils.ent(b.get("met", 0))
			var total_ob := Outils.ent(b.get("total", 0))
			var ton := Charte.GAIN if tenus >= total_ob else (Charte.PERTE if tenus == 0 else Charte.ATTRIBUT_55)
			var icone_ob := "check" if tenus >= total_ob else ("fermer" if tenus == 0 else "alerte")
			o.etiquette(d, 1108, y + 4, "%d / %d atteint%s" % [tenus, total_ob, "s" if tenus > 1 else ""], ton, 22, icone_ob, 44, true)
		var n := maxi(2, _a(r, "standings").size())
		y += 52.0
		if objectifs.size() <= 2:
			for ob: Variant in objectifs:
				if ob is Dictionary: _ligne_objectif(v, d, ob, y, 66.0, n)
				y += 66.0
		else:
			for i in objectifs.size():
				if objectifs[i] is Dictionary: _case_objectif(v, d, objectifs[i], 44.0 + (i % 2) * 540.0, y + floori(i / 2.0) * 66.0)
			y += 66.0 * ceili(objectifs.size() / 2.0)
		y += 10.0
	# Un bloc qui échoue ne ramène jamais la suite au-dessus de lui : la liste des contrats reste sous les blocs déjà posés.
	y = maxf(y, _supporters(v, d, y))
	_contrats(v, d, y)

## Cadran rouge → vert (mêmes bornes que la note du conseil) : aiguille sur la confiance, départ en pointillés.
static func _cadran(v: Control, p: Control, b: Dictionary) -> void:
	var o: Outils = v.o
	var a := Outils.ent(b.get("trustStart", b.trustEnd))
	var f := Outils.ent(b.trustEnd)
	var centre := Vector2(704, 850)
	var r := 420.0
	var angle := func(val: float) -> float: return PI + PI * clampf(val, 0.0, 100.0) / 100.0
	var point := func(val: float, rayon: float) -> Vector2: return centre + Vector2.from_angle(float(angle.call(val))) * rayon
	var trace := Trace.new()
	trace.name = "RecapCadran"
	trace.size = p.size
	p.add_child(trace)
	for s: Array in [[0, 40, Charte.PERTE], [40, 60, Charte.INTENSIF], [60, 70, Charte.ATTRIBUT_55], [70, 100, Charte.GAIN]]:
		trace.arcs.append([centre * o.k, o.pf(r), angle.call(float(s[0])), angle.call(float(s[1])), s[2], o.pf(60)])
	trace.tirets.append([(point.call(float(a), r - 46.0) as Vector2) * o.k, (point.call(float(a), r + 46.0) as Vector2) * o.k, Charte.CREME, maxf(2.0, o.pf(7)), o.pf(12)])
	trace.traits.append([PackedVector2Array([centre * o.k, (point.call(float(f), r - 80.0) as Vector2) * o.k]), Charte.CREME, o.pf(12)])
	trace.points.append([centre * o.k, o.pf(24), Charte.CREME, Color.TRANSPARENT, 0.0])
	trace.queue_redraw()
	var pf: Vector2 = point.call(float(f), r + 84.0)
	o.ombre_texte(o.texte(p, str(f), Outils.ANTON, 80, Charte.CONFIANCE, pf.x - 80, pf.y - o.hauteur(Outils.ANTON, 80) * 0.5, 160, HORIZONTAL_ALIGNMENT_CENTER))
	# Départ écrit sur le cadran ; trop près de l'aiguille, il passe à l'intérieur.
	if a != f:
		var pa: Vector2 = point.call(float(a), r + 76.0 if absi(a - f) >= 12 else r - 112.0)
		o.ombre_texte(o.texte(p, str(a), Outils.ANTON, 46, Charte.GRIS_VERT, pa.x - 60, pa.y - o.hauteur(Outils.ANTON, 46) * 0.5, 120, HORIZONTAL_ALIGNMENT_CENTER))
	o.ombre_texte(o.texte(p, "CONFIANCE DU CONSEIL", Outils.ANTON, 46, Charte.CREME, 304, 900, 800, HORIZONTAL_ALIGNMENT_CENTER))
	var dl := f - a
	var ouvrir := func() -> void: Fenetres.chiffres(v, "Confiance", "CONFIANCE DU CONSEIL",
		[[str(a), "Début", Charte.GRIS_VERT], [str(f), "Fin", Charte.CONFIANCE], [Outils.signe(dl), "Écart", Charte.GAIN if dl >= 0 else Charte.PERTE]])
	o.zone(p, 224, 340, 960, 640, ouvrir, "RecapConfiance", 24)
	# Deux pavés : la variation de la saison et le palier du conseil (le moteur ne renvoie jamais le manager : aucun seuil
	# de licenciement n'est montré).
	var teinte := ConseilLettre.couleur(f)
	for pave: Array in [[56.0, Outils.signe(dl), "SUR LA SAISON", Charte.GAIN if dl >= 0 else Charte.PERTE, "RecapConfianceEcart"],
			[712.0, ConseilLettre.palier_saison(f, Outils.ent(b.get("met", 0)), Outils.ent(b.get("total", 0))).to_upper(), "LE CONSEIL", teinte, "RecapConfiancePalier"]]:
		var z := o.zone(p, pave[0], 1140, 640, 160, ouvrir, str(pave[4]), 18)
		o.aplat(z, 0, 0, 640, 160, Outils.VERRE, 18, true)
		o.texte(z, str(pave[1]), Outils.ANTON, 96, pave[3], 32, 80 - o.hauteur(Outils.ANTON, 96) * 0.5, 340)
		var wv := minf(o.largeur(str(pave[1]), Outils.ANTON, 96), 340.0)
		o.texte(z, str(pave[2]), Outils.BARLOW, 24, Charte.GRIS_VERT, 56 + wv, 80 - o.hauteur(Outils.BARLOW, 24) * 0.5, 640 - 76 - wv, HORIZONTAL_ALIGNMENT_LEFT, 1)

## Sans confiance chiffrée : les objectifs tenus en grand sur la photo (jamais une moitié vide).
static func _gauche_sans_confiance(v: Control, p: Control, b: Dictionary) -> void:
	var o: Outils = v.o
	var tenus := Outils.ent(b.get("met", 0))
	var total_ob := Outils.ent(b.get("total", 0))
	var z := o.zone(p, 56, 690, 1240, 500, func() -> void: Fenetres.note(v, "con"), "RecapConfiance")
	o.ombre_texte(o.texte(z, "OBJECTIFS DU CONSEIL", Outils.BARLOW, 28, Charte.CREME, 20, 14, 0, HORIZONTAL_ALIGNMENT_LEFT, 1))
	var txt := "%d / %d" % [tenus, total_ob] if total_ob > 0 else "—"
	o.ombre_texte(o.texte(z, txt, Outils.ANTON, 330, Charte.GAIN if total_ob > 0 and tenus >= total_ob else (Charte.PERTE if tenus == 0 else Charte.ATTRIBUT_55), 14, -12))

static func _ligne_objectif(v: Control, d: Control, ob: Dictionary, y: float, hl: float, n: int) -> void:
	var o: Outils = v.o
	var type := str(ob.get("type", ""))
	var statut := str(ob.get("status", ""))
	var teinte := Charte.GAIN if statut == "met" else (Charte.PERTE if statut == "missed" else Charte.GRIS_VERT)
	var z := o.zone(d, 44, y, 1064, hl, func() -> void: Fenetres.chiffres(v, "Objectif", str(ob.get("label", "")).to_upper(),
		[[_valeur_objectif(type, ob.get("target")), "Cible", Charte.CREME], [_valeur_objectif(type, ob.get("achieved")), "Atteint", teinte]]), "RecapObjectif_" + type, 6)
	o.filet(z, 0, hl - 1, 1064)
	o.rond(z, 25, hl * 0.5, 50, Color(teinte, 0.16))
	o.icone(z, ICONES_OBJECTIF.get(type, "etoile"), 12, hl * 0.5 - 13, 26, teinte)
	o.texte(z, str(ob.get("label", "")), Outils.BARLOW, 25, Charte.CREME, 68, hl * 0.5 - 32, 180)
	o.texte(z, "Cible " + _valeur_objectif(type, ob.get("target")), Outils.DM, 20, Charte.GRIS_VERT, 68, hl * 0.5 + 2, 200)
	var t := Outils.nb(ob.get("target", 0)) if (ob.get("target") is float or ob.get("target") is int) else 0.0
	var a := Outils.nb(ob.get("achieved", 0)) if (ob.get("achieved") is float or ob.get("achieved") is int) else 0.0
	var frac := 0.0
	var repere := 0.0
	if type == "rank":
		frac = (n + 1 - a) / float(n) if a > 0 else 0.0
		repere = (n + 1 - t) / float(n)
	elif t > 0:
		frac = a / (t * 1.3)
		repere = 1.0 / 1.3
	o.barre(z, 262, hl * 0.5 - 9, 330, 18, frac, teinte, Charte.PANNEAU_3)
	if repere > 0.0: o.aplat(z, 262 + 330 * clampf(repere, 0, 1) - 1, hl * 0.5 - 16, 3, 32, Charte.CREME)
	o.texte(z, _valeur_objectif(type, ob.get("achieved")), Outils.ANTON, 44, teinte, 600, hl * 0.5 - o.hauteur(Outils.ANTON, 44) * 0.5, 210, HORIZONTAL_ALIGNMENT_RIGHT)
	var mot: String = {"met":"Atteint", "missed":"Manqué", "pending":"En cours", "unverified":"Non vérifié"}.get(statut, statut)
	o.pilule(z, 1064, hl * 0.5 - 18, mot, Color(teinte, 0.16), teinte, 21, "check" if statut == "met" else ("alerte" if statut == "missed" else ""), 36, true)

static func _case_objectif(v: Control, d: Control, ob: Dictionary, x: float, y: float) -> void:
	var o: Outils = v.o
	var type := str(ob.get("type", ""))
	var statut := str(ob.get("status", ""))
	var teinte := Charte.GAIN if statut == "met" else (Charte.PERTE if statut == "missed" else Charte.GRIS_VERT)
	var z := o.zone(d, x, y, 524, 62, func() -> void: Fenetres.chiffres(v, "Objectif", str(ob.get("label", "")).to_upper(),
		[[_valeur_objectif(type, ob.get("target")), "Cible", Charte.CREME], [_valeur_objectif(type, ob.get("achieved")), "Atteint", teinte]]), "RecapObjectif_" + type, 8)
	o.aplat(z, 0, 2, 524, 58, Charte.PANNEAU_2, 8)
	o.icone(z, "check" if statut == "met" else ("fermer" if statut == "missed" else ICONES_OBJECTIF.get(type, "etoile")), 14, 18, 26, teinte, 2.6)
	o.texte(z, str(ob.get("label", "")), Outils.BARLOW, 24, Charte.CREME, 54, 4, 220)
	o.texte(z, "Cible " + _valeur_objectif(type, ob.get("target")), Outils.DM, 20, Charte.GRIS_VERT, 54, 32, 220)
	o.texte(z, _valeur_objectif(type, ob.get("achieved")), Outils.ANTON, 40, teinte, 280, 31 - o.hauteur(Outils.ANTON, 40) * 0.5, 228, HORIZONTAL_ALIGNMENT_RIGHT)

static func _supporters(v: Control, d: Control, y: float) -> float:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var fans := _d(r, "fans")
	if fans.is_empty(): return y
	# Les champs existent mais valent null quand le moteur n'a pas la donnée : une barre n'est dessinée qu'avec un chiffre.
	var lignes: Array = []
	if Outils.est_nombre(fans.get("mood")): lignes.append(["gens", "Supporters", -1, Outils.ent(fans.mood), Charte.REPOS])
	if Outils.est_nombre(fans.get("moraleEnd")):
		var depart := Outils.ent(fans.get("moraleStart", fans.moraleEnd), -1)
		lignes.append(["bouclier", "Vestiaire", depart, Outils.ent(fans.moraleEnd), Charte.MORAL])
	if lignes.is_empty(): return y
	var notes := _d(r, "grades")
	var mentions := _d(r, "mentions")
	if notes.has("sup"):
		var zl := o.zone(d, 40, y, 56, 56, func() -> void: Fenetres.note(v, "sup"), "RecapNote_sup", 999)
		o.lettre(zl, 28, 28, 50, str(notes.sup))
	o.texte(d, "SUPPORTERS ET VESTIAIRE", Outils.ANTON, 36, Charte.CREME, 106, y + 2, 500)
	var wt := minf(o.largeur("SUPPORTERS ET VESTIAIRE", Outils.ANTON, 36), 500.0)
	if mentions.has("sup"): o.texte(d, str(mentions.sup).to_upper(), Outils.ANTON, 32, Outils.couleur_lettre(str(notes.get("sup", ""))), 120 + wt, y + 6, 1108 - 330 - 120 - wt)
	var s: Dictionary = v.signature("sup")
	var zs := o.zone(d, 830, y, 278, 56, func() -> void: Fenetres.note(v, "sup"), "RecapSignature_sup", 999)
	o.photo_ronde(zs, 0, 4, 48, str(s.photo), Outils.couleur_lettre(str(notes.get("sup", ""))), 2)
	o.texte(zs, str(s.nom), Outils.BARLOW_GRAS, 22, Charte.CREME, 58, 14, 218)
	y += 58.0
	for l: Array in lignes:
		var vals: Array = l
		var z := o.zone(d, 44, y, 1064, 56, func() -> void: Fenetres.chiffres(v, "Groupe", str(vals[1]).to_upper(),
			([[str(vals[2]), "Début", Charte.GRIS_VERT]] if int(vals[2]) >= 0 else []) + [[str(vals[3]), "Fin", vals[4]]]), "RecapGroupe_" + str(vals[1]), 6)
		o.rond(z, 25, 28, 44, Color(vals[4], 0.16))
		o.icone(z, str(vals[0]), 13, 16, 24, vals[4])
		o.texte(z, str(vals[1]), Outils.BARLOW, 25, Charte.CREME, 68, 28 - o.hauteur(Outils.BARLOW, 25) * 0.5, 170)
		if int(vals[2]) >= 0: o.barre(z, 232, 13, 380, 9, vals[2] / 100.0, Color(Charte.GRIS_VERT, 0.5), Charte.PANNEAU_3)
		o.barre(z, 232, 28, 380, 15, vals[3] / 100.0, vals[4], Charte.PANNEAU_3 if int(vals[2]) < 0 else Color.TRANSPARENT)
		var x := 650.0
		if int(vals[2]) >= 0:
			o.texte(z, str(vals[2]), Outils.BARLOW, 28, Charte.GRIS_VERT, x, 28 - o.hauteur(Outils.BARLOW, 28) * 0.5)
			o.icone(z, "droite", x + 46, 16, 24, Charte.CREME)
			x += 86.0
		o.texte(z, str(vals[3]), Outils.ANTON, 44, vals[4], x, 28 - o.hauteur(Outils.ANTON, 44) * 0.5)
		if int(vals[2]) >= 0:
			var dl := int(vals[3]) - int(vals[2])
			var tc := Charte.GAIN if dl >= 0 else Charte.PERTE
			o.pilule(z, 1064, 10, Outils.signe(dl), Color(tc, 0.2), tc, 22, "", 36, true, Outils.BARLOW)
		y += 56.0
	return y + 8.0

## Retraites de fin de saison (sous contrat ou non) : annoncées à droite du titre, la liste en un clic.
static func _retraites(v: Control, d: Control, y: float) -> void:
	var o: Outils = v.o
	var liste := _a(v.recap, "retraites").filter(func(j: Variant) -> bool: return j is Dictionary)
	if liste.is_empty(): return
	var mot := "%d retraite%s" % [liste.size(), "s" if liste.size() > 1 else ""]
	var tp := maxf(22.0, float(Outils.PLANCHER_PX) / o.k)
	var w := o.largeur(mot, Outils.DM, tp) + 44.0 * 0.8 + tp * 1.35
	var z := o.zone(d, 1108.0 - w, y + 4, w, 44, func() -> void: Fenetres.liste_joueurs(v, "Retraites", "RETRAITES", liste, Charte.MORAL), "RecapRetraitesListe", 999)
	o.pilule(z, 0, 0, mot, Charte.PANNEAU_3, Charte.CREME, tp, "gens", 44)

static func _contrats(v: Control, d: Control, y: float) -> void:
	var o: Outils = v.o
	var contrats := _a(v.recap, "contracts").filter(func(j: Variant) -> bool: return j is Dictionary)
	if y + 120.0 > 1220.0: return
	_titre_section(o, d, y, "CONTRATS QUI EXPIRENT")
	_retraites(v, d, y)
	if contrats.is_empty():
		Fenetres.tuile(o, d, 44, y + 56, 1064, minf(150.0, 1220.0 - y - 56.0), "0", "Contrat à renouveler", Charte.GAIN, 70.0)
		return
	var wt := o.largeur("CONTRATS QUI EXPIRENT", Outils.ANTON, 38)
	var mot_nb := "%d joueur%s" % [contrats.size(), "s" if contrats.size() > 1 else ""]
	var tp := maxf(22.0, float(Outils.PLANCHER_PX) / o.k)
	var wn := o.largeur(mot_nb, Outils.DM, tp) + 44.0 * 0.8 + tp * 1.35
	var zt := o.zone(d, 60 + wt, y + 4, wn, 44, func() -> void: Fenetres.liste_joueurs(v, "Contrats", "CONTRATS QUI EXPIRENT", contrats, Charte.MORAL), "RecapContratsListe", 999)
	o.pilule(zt, 0, 0, mot_nb, Charte.PANNEAU_3, Charte.CREME, tp, "gens", 44)
	y += 52.0
	o.texte(d, Outils.legende_matchs("tout").to_upper(), Outils.BARLOW_GRAS, 19, Charte.GRIS_VERT, 406, y, 240, HORIZONTAL_ALIGNMENT_CENTER, 1)
	y += 26.0
	# Une page de contrats ; la dernière ligne « +N autres » passe aux suivants (tous se décident ici).
	var place := maxi(2, int((1224.0 - y) / 70.0))
	var par_page := contrats.size() if contrats.size() <= place else place - 1
	var pages := ceili(float(contrats.size()) / par_page)
	var page: int = posmod(v.page_contrats, pages)
	var vus: Array = contrats.slice(page * par_page, (page + 1) * par_page)
	var hl := clampf((1224.0 - y) / (vus.size() + (1 if pages > 1 else 0)), 70.0, 84.0)
	for jj: Dictionary in vus:
		_ligne_contrat(v, d, jj, y, hl)
		y += hl
	if pages > 1:
		var zp := o.zone(d, 44, y, 1064, hl, func() -> void: v.tourner_contrats((page + 1) % pages), "RecapContratsPlus", 6)
		o.aplat(zp, 0, 4, 1064, hl - 8, Charte.PANNEAU_2, 10, true)
		var mot_plus := Outils.plus_autres(contrats.size() - vus.size())
		var wp2 := o.largeur(mot_plus, Outils.BARLOW, 24) + 32.0 + 24.0 * 1.35
		o.pilule(zp, 532 - wp2 * 0.5, hl * 0.5 - 20, mot_plus, Color(Charte.MORAL, 0.18), Charte.MORAL, 24, "gens", 40, false, Outils.BARLOW)
		o.texte(zp, "%d / %d" % [page + 1, pages], Outils.BARLOW, 26, Charte.GRIS_VERT, 880, hl * 0.5 - o.hauteur(Outils.BARLOW, 26) * 0.5, 160, HORIZONTAL_ALIGNMENT_RIGHT)

static func _ligne_contrat(v: Control, d: Control, jj: Dictionary, y: float, hl: float) -> void:
	var o: Outils = v.o
	var id := str(jj.get("id", ""))
	var z := o.zone(d, 44, y, 1064, hl, func() -> void: Fenetres.joueur(v, jj), "RecapContrat_" + id, 6)
	o.filet(z, 0, hl - 1, 1064)
	var pt := minf(56.0, hl - 12.0)
	o.portrait(z, 0, (hl - pt) * 0.5, pt, jj)
	var zn := o.zone(z, 66, 2, 330, hl * 0.5, func() -> void: v.nom_joueur(jj), "RecapContratNom_" + id, 6)
	var t := minf(25.0, hl * 0.34)
	o.texte(zn, str(jj.get("name", "")), Outils.BARLOW, t, Charte.CREME, 4, hl * 0.5 - o.hauteur(Outils.BARLOW, t) - 2, 320)
	# Sous le nom : ce qui se passera, en deux mots ; sinon poste et âge.
	var etat := _etat_contrat(jj)
	var sous := _poste_age(jj) if str(etat[0]).is_empty() else str(etat[0])
	o.texte(z, sous, Outils.DM, minf(20.0, hl * 0.27), Charte.GRIS_VERT if str(etat[0]).is_empty() else etat[1], 70, hl * 0.5 + 2, 326)
	o.note_match(z, 404, hl * 0.5 - 17, jj.get("moyenne"), 56, 34, 22)
	o.texte(z, str(Outils.ent(jj.get("matchs", 0))), Outils.BARLOW, 26, Charte.CREME, 486, hl * 0.5 - o.hauteur(Outils.BARLOW, 26) * 0.5, 80, HORIZONTAL_ALIGNMENT_CENTER)
	if not jj.has("choix"):
		o.texte(z, "Fin de contrat", Outils.BARLOW, 24, Charte.MORAL, 764, hl * 0.5 - o.hauteur(Outils.BARLOW, 24) * 0.5, 296, HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var choix := str(jj.get("choix", ""))
	var bloque := not str(jj.get("blocage", "")).is_empty()
	var yb := hl * 0.5 - 24.0
	o.aplat(z, 590, yb, 474, 48, Color.TRANSPARENT, 999, false, Outils.CONTOUR, 2)
	var x := 590.0
	for c: Array in [["prolonger", "PROLONGER", 144.0, Charte.GAIN], ["partir", "LAISSER PARTIR", 196.0, Charte.PERTE], ["plus_tard", "PLUS TARD", 134.0, Charte.CREME]]:
		var cle: String = c[0]
		var actif := choix == cle
		var zc := o.zone(z, x, yb, c[2], 48, func() -> void: v.choisir_contrat(id, cle), "RecapChoix_%s_%s" % [id, cle], 999)
		if cle == "prolonger" and bloque:
			zc.disabled = true
			zc.set_meta("contextual_enabled", false)
		else: zc.set_meta("contextual_enabled", true)
		if actif: o.aplat(zc, 0, 0, c[2], 48, c[3], 999)
		var encre := Charte.ENCRE if actif else (Color(Charte.GRIS_VERT, 0.4) if cle == "prolonger" and bloque else Charte.CREME)
		o.texte(zc, c[1], Outils.BARLOW, 23, encre, 8, 24 - o.hauteur(Outils.BARLOW, 23) * 0.5, float(c[2]) - 16.0, HORIZONTAL_ALIGNMENT_CENTER)
		x += float(c[2])

## [mots, couleur] de ce qui attend un contrat : jamais un résultat promis.
static func _etat_contrat(j: Dictionary) -> Array:
	var choix := str(j.get("choix", ""))
	if str(j.get("blocage", "")) == "retraite": return ["Fin de carrière", Charte.PERTE]
	if str(j.get("blocage", "")) == "veut_partir": return ["Veut partir", Charte.PERTE]
	if str(j.get("blocage", "")) == "ailleurs": return ["Signé ailleurs", Charte.PERTE]
	if choix == "prolonger": return ["Réponse cet été", Charte.ATTRIBUT_55]
	if choix == "partir": return ["", Charte.GRIS_VERT]
	if bool(j.get("staffDepart", false)): return ["Staff : départ", Charte.PERTE]
	if choix == "plus_tard": return ["Staff décidera", Charte.MORAL] if bool(j.get("delegue", false)) else ["Libre cet été", Charte.PERTE]
	return ["", Charte.GRIS_VERT]
