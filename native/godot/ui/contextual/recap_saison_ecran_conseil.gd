extends "res://ui/contextual/recap_saison_ecran.gd"
## Récap de saison, écran 7 : le club (confiance du conseil, objectifs, supporters et vestiaire, contrats).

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
	if b.has("trustEnd"):
		var a := Outils.ent(b.get("trustStart", b.trustEnd))
		var f := int(b.trustEnd)
		var z := o.zone(p, 56, 690, 1240, 500, func() -> void: Fenetres.chiffres(v, "Confiance", "CONFIANCE DU CONSEIL",
			[[str(a), "Début", Charte.CONFIANCE.darkened(0.2)], [str(f), "Fin", Charte.CONFIANCE], [Outils.signe(f - a), "Écart", Charte.GAIN if f >= a else Charte.PERTE]]), "RecapConfiance")
		o.ombre_texte(o.texte(z, "CONFIANCE DU CONSEIL", Outils.BARLOW, 28, Charte.CREME, 20, 14, 0, HORIZONTAL_ALIGNMENT_LEFT, 1))
		var x := 14.0
		o.ombre_texte(o.texte(z, str(a), Outils.ANTON, 150, Color(Charte.CONFIANCE.darkened(0.25), 1.0), x, 170))
		x += o.largeur(str(a), Outils.ANTON, 150) + 40.0
		o.icone(z, "droite", x, 248, 64, Charte.CREME, 2.2)
		x += 100.0
		o.ombre_texte(o.texte(z, str(f), Outils.ANTON, 330, Charte.CONFIANCE, x, -12))
		x += o.largeur(str(f), Outils.ANTON, 330) + 36.0
		var dl := f - a
		o.pilule(z, x, 280, Outils.signe(dl), Color(Charte.GAIN if dl >= 0 else Charte.PERTE, 0.22), Charte.GAIN if dl >= 0 else Charte.PERTE, 34, "", 64, false, Outils.BARLOW)
		o.barre(z, 10, 424, 1180, 24, f / 100.0, Charte.CONFIANCE, Charte.PANNEAU_3)
		o.aplat(z, 10 + 1180 * clampf(a / 100.0, 0.0, 1.0) - 1, 414, 3, 44, Charte.CREME)
		o.texte(z, "0", Outils.BARLOW, 22, Charte.CREME, 6, 460)
		o.texte(z, "100", Outils.BARLOW, 22, Charte.CREME, 1130, 460, 64, HORIZONTAL_ALIGNMENT_RIGHT)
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
		var hl := clampf(330.0 / objectifs.size(), 62.0, 80.0)
		y += 56.0
		for ob: Variant in objectifs:
			if ob is Dictionary: _ligne_objectif(v, d, ob, y, hl, n)
			y += hl
		y += 16.0
	y = _supporters(v, d, y)
	_contrats(v, d, y)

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

static func _supporters(v: Control, d: Control, y: float) -> float:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var fans := _d(r, "fans")
	if fans.is_empty(): return y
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
	y += 66.0
	var lignes: Array = []
	if fans.has("mood"): lignes.append(["gens", "Supporters", -1, int(fans.mood), Charte.REPOS])
	if fans.has("moraleEnd"): lignes.append(["bouclier", "Vestiaire", Outils.ent(fans.get("moraleStart", fans.moraleEnd)), int(fans.moraleEnd), Charte.MORAL])
	for l: Array in lignes:
		var vals: Array = l
		var z := o.zone(d, 44, y, 1064, 64, func() -> void: Fenetres.chiffres(v, "Groupe", str(vals[1]).to_upper(),
			([[str(vals[2]), "Début", Charte.GRIS_VERT]] if int(vals[2]) >= 0 else []) + [[str(vals[3]), "Fin", vals[4]]]), "RecapGroupe_" + str(vals[1]), 6)
		o.rond(z, 25, 32, 48, Color(vals[4], 0.16))
		o.icone(z, str(vals[0]), 13, 20, 24, vals[4])
		o.texte(z, str(vals[1]), Outils.BARLOW, 25, Charte.CREME, 68, 32 - o.hauteur(Outils.BARLOW, 25) * 0.5, 170)
		if int(vals[2]) >= 0: o.barre(z, 232, 16, 380, 9, vals[2] / 100.0, Color(Charte.GRIS_VERT, 0.5), Charte.PANNEAU_3)
		o.barre(z, 232, 32, 380, 15, vals[3] / 100.0, vals[4], Charte.PANNEAU_3 if int(vals[2]) < 0 else Color.TRANSPARENT)
		var x := 650.0
		if int(vals[2]) >= 0:
			o.texte(z, str(vals[2]), Outils.BARLOW, 28, Charte.GRIS_VERT, x, 32 - o.hauteur(Outils.BARLOW, 28) * 0.5)
			o.icone(z, "droite", x + 46, 20, 24, Charte.CREME)
			x += 86.0
		o.texte(z, str(vals[3]), Outils.ANTON, 44, vals[4], x, 32 - o.hauteur(Outils.ANTON, 44) * 0.5)
		if int(vals[2]) >= 0:
			var dl := int(vals[3]) - int(vals[2])
			var tc := Charte.GAIN if dl >= 0 else Charte.PERTE
			o.pilule(z, 1064, 14, Outils.signe(dl), Color(tc, 0.2), tc, 22, "", 36, true, Outils.BARLOW)
		y += 64.0
	return y + 14.0

static func _contrats(v: Control, d: Control, y: float) -> void:
	var o: Outils = v.o
	var contrats := _a(v.recap, "contracts")
	if y + 120.0 > 1220.0: return
	if contrats.is_empty():
		_titre_section(o, d, y, "CONTRATS QUI EXPIRENT")
		Fenetres.tuile(o, d, 44, y + 56, 1064, minf(150.0, 1220.0 - y - 56.0), "0", "Contrat à renouveler", Charte.GAIN, 70.0)
		return
	_titre_section(o, d, y, "CONTRATS QUI EXPIRENT")
	var zt := o.zone(d, 700, y, 408, 52, func() -> void: Fenetres.liste_joueurs(v, "Contrats", "CONTRATS QUI EXPIRENT", contrats, Charte.MORAL), "RecapContratsListe", 999)
	var mot_nb := "%d joueur%s" % [contrats.size(), "s" if contrats.size() > 1 else ""]
	o.pilule(zt, 408, 4, mot_nb, Charte.PANNEAU_3, Charte.CREME, 22, "gens", 44, true)
	y += 56.0
	var visibles := int((1220.0 - y) / 66.0)
	var cache := maxi(0, contrats.size() - visibles)
	if cache > 0: visibles -= 1
	var hl := clampf((1220.0 - y) / (visibles + (1 if cache > 0 else 0)), 66.0, 80.0)
	var n_ligne := 0
	for j: Variant in contrats:
		if not j is Dictionary: continue
		n_ligne += 1
		if n_ligne > visibles:
			if n_ligne == visibles + 1 and cache > 0:
				var zp := o.zone(d, 44, y, 1064, hl, func() -> void: Fenetres.liste_joueurs(v, "Contrats", "CONTRATS QUI EXPIRENT", contrats, Charte.MORAL), "RecapContratsPlus", 6)
				o.aplat(zp, 0, 4, 1064, hl - 8, Charte.PANNEAU_2, 10, true)
				var mot_plus := Outils.plus_autres(contrats.size() - visibles)
				var wp2 := o.largeur(mot_plus, Outils.BARLOW, 24) + 32.0 + 24.0 * 1.35
				o.pilule(zp, 532 - wp2 * 0.5, hl * 0.5 - 20, mot_plus, Color(Charte.MORAL, 0.18), Charte.MORAL, 24, "gens", 40, false, Outils.BARLOW)
			continue
		var jj: Dictionary = j
		var z := o.zone(d, 44, y, 1064, hl, func() -> void: Fenetres.joueur(v, jj), "RecapContrat_" + str(jj.get("id", "")), 6)
		o.filet(z, 0, hl - 1, 1064)
		o.portrait(z, 0, (hl - minf(62.0, hl - 10)) * 0.5, minf(62.0, hl - 10), jj)
		var zn := o.zone(z, 70, 2, 430, hl * 0.5, func() -> void: v.nom_joueur(jj), "RecapContratNom_" + str(jj.get("id", "")), 6)
		o.texte(zn, str(jj.get("name", "")), Outils.BARLOW, minf(25.0, hl * 0.34), Charte.CREME, 4, hl * 0.5 - o.hauteur(Outils.BARLOW, minf(25.0, hl * 0.34)) - 2, 420)
		o.texte(z, _poste_age(jj), Outils.DM, minf(20.0, hl * 0.27), Charte.GRIS_VERT, 74, hl * 0.5 + 2, 420)
		var wp := o.largeur("Fin de contrat", Outils.DM, 21) + 32.0 + 21.0 * 1.35
		o.pilule(z, 1064, hl * 0.5 - 18, "Fin de contrat", Color(Charte.MORAL, 0.18), Charte.MORAL, 21, "contrat", 36, true)
		o.texte(z, Outils.matchs(jj.get("matchs", 0), "tout", true), Outils.BARLOW, 24, Charte.CREME, 1064 - wp - 262, hl * 0.5 - o.hauteur(Outils.BARLOW, 24) * 0.5, 246, HORIZONTAL_ALIGNMENT_RIGHT)
		o.note_match(z, 1064 - wp - 334, hl * 0.5 - 17, jj.get("moyenne"), 56, 34, 22)
		y += hl
