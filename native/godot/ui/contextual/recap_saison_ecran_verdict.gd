extends "res://ui/contextual/recap_saison_ecran.gd"
## Récap de saison, écran 1 : le générique (verdict, matières en crédits, mention générale, bas de saison).

static func verdict(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var club := _d(r, "club")
	var notes := _d(r, "grades")
	var mentions := _d(r, "mentions")
	o.photo(p, 0, 100, 2560, 1236, "stade-grand-interieur-plein-soir", "leger", 0.5, 0.4)
	# Générique : les six matières en « crédits ».
	o.aplat(p, 0, 100, 2560, 125, Color(Outils.NUIT_PHOTO, 0.86))
	var items: Array = []
	for cle: String in ["res", "jou", "rel", "fin", "sup", "con"]:
		if not notes.has(cle): continue
		var s: Dictionary = v.signature(cle)
		var w := maxf(o.largeur(str(Fenetres.LIBELLES[cle]).to_upper(), Outils.BARLOW_GRAS, 22, 1), o.largeur(str(s.nom), Outils.BARLOW_GRAS, 22))
		items.append([cle, s, w])
	var total_w := 0.0
	for it: Array in items: total_w += 58.0 + 14.0 + float(it[2])
	total_w += maxf(0, items.size() - 1) * 68.0
	var x := 1280.0 - total_w * 0.5
	for i in items.size():
		var it: Array = items[i]
		var cle: String = it[0]
		var w := 72.0 + float(it[2])
		var z := o.zone(p, x - 8, 124, w + 16, 78, func() -> void: Fenetres.note(v, cle), "RecapCredit_" + cle)
		o.lettre(z, 37, 39, 58, str(notes[cle]))
		o.texte(z, str(Fenetres.LIBELLES[cle]).to_upper(), Outils.BARLOW_GRAS, 22, Charte.CREME, 80, 12, 0, HORIZONTAL_ALIGNMENT_LEFT, 1)
		o.texte(z, str((it[1] as Dictionary).nom), Outils.BARLOW_GRAS, 22, Charte.GRIS_VERT, 80, 40)
		x += w
		if i < items.size() - 1:
			o.aplat(p, x + 33, 141, 2, 44, Charte.FILET)
			x += 68.0
	# Titre : ligue, verdict, club.
	var ligue := _d(r, "league")
	var surtitre := (str(ligue.get("name", "")) + " · " + str(r.get("label", ""))).to_upper() if not ligue.is_empty() else str(r.get("label", ""))
	o.ombre_texte(o.texte(p, surtitre, Outils.BARLOW, 34, Charte.CREME, 430, 262, 1700, HORIZONTAL_ALIGNMENT_CENTER, 14))
	var mot := str(_d(r, "verdict").get("word", ""))
	var titre := o.texte(p, mot, Outils.ANTON, 330, Charte.CREME, 430, 290, 1700, HORIZONTAL_ALIGNMENT_CENTER, 26)
	titre.name = "RecapVerdict"
	o.ombre_texte(titre)
	# Nom du club sous le verdict, assez bas pour que ses accents (« ÉMILIE ») ne touchent jamais le pied des lettres du verdict.
	var nom := str(club.get("name", "")).to_upper()
	var wn := minf(o.largeur(nom, Outils.ANTON, 92, 16), 1300.0)
	var y_nom := NOM_Y
	var nom_l := o.texte(p, nom, Outils.ANTON, 92, Charte.CREME, 1280 - wn * 0.5, y_nom, wn, HORIZONTAL_ALIGNMENT_CENTER, 16)
	nom_l.name = "RecapNomClub"
	o.ombre_texte(nom_l)
	for cote: int in [-1, 1]:
		var cx := 1280.0 + cote * (wn * 0.5 + 76.0)
		var z := o.zone(p, cx - 40, y_nom + 10, 80, 92, func() -> void: Fenetres.club(v, club), "RecapEcussonVerdict%d" % cote)
		o.ecusson(z, 4, 6, 72, club)
	# Trophée (seulement si la saison en a gagné un).
	var trophees := _a(r, "trophies")
	if str(_d(r, "verdict").get("code", "")) == "champion" or not trophees.is_empty():
		var tex := Outils.image("trophee-coupe-anses")
		if tex != null:
			var lignes := trophees.map(func(competition: Variant) -> Array: return ["CHAMPION", str(competition), Charte.CREME])
			if lignes.is_empty(): lignes = [[mot, str(ligue.get("name", "")), Charte.CREME]]
			var ouvrir := func() -> void:
				Fenetres.chiffres(v, "Trophees", "PALMARÈS DE LA SAISON", lignes)
			var zt := o.zone(p, 170, 260, 220, 310, ouvrir, "RecapTrophee")
			var img := TextureRect.new()
			img.texture = tex
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			img.size = zt.size
			zt.add_child(img)
	# Mention générale.
	if notes.has("gen"):
		var g := str(notes.gen)
		var zg := o.zone(p, 2150, 260, 340, 360, func() -> void: Fenetres.note(v, "gen"), "RecapMentionGenerale")
		o.lettre(zg, 168, 125, 190, g, true)
		o.ombre_texte(o.texte(zg, "MENTION GÉNÉRALE", Outils.BARLOW, 24, Charte.CREME, 0, 245, 340, HORIZONTAL_ALIGNMENT_CENTER, 3))
		o.ombre_texte(o.texte(zg, str(mentions.get("gen", "")).to_upper(), Outils.ANTON, 58, Outils.couleur_lettre(g), 0, 275, 340, HORIZONTAL_ALIGNMENT_CENTER))
	_bas_verdict(v, p)

## Haut du nom du club (sous le verdict) et des sous-libellés des colonnes du bas (espace sous les grands chiffres, maquette).
const NOM_Y := 704.0
const SOUS_Y := 136.0

static func _colonne(o: Outils, p: Control, cx: float, titre: String, valeur: String, couleur: Color, sous: String, sous_couleur: Color, action: Callable, nom: String) -> void:
	var z := o.zone(p, cx - 130, 1130, 260, 186, action, nom)
	o.texte(z, titre, Outils.BARLOW_GRAS, 22, Charte.CREME, 0, 18, 260, HORIZONTAL_ALIGNMENT_CENTER, 1)
	o.texte(z, valeur, Outils.ANTON, 70, couleur, 0, 38, 260, HORIZONTAL_ALIGNMENT_CENTER)
	if not sous.is_empty(): o.texte(z, sous, Outils.BARLOW_GRAS, 22, sous_couleur, 0, SOUS_Y, 260, HORIZONTAL_ALIGNMENT_CENTER)

static func _bas_verdict(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var rec := _d(r, "record")
	var t := total(r)
	o.aplat(p, 0, 1095, 2560, 241, Color(Outils.NUIT_PHOTO, 0.9))
	var ve := _d(r, "verdict")
	var rang_txt := Outils.rang(ve.get("regularRank", 0)) if ve.has("regularRank") else "—"
	_colonne(o, p, 513, "SAISON RÉGULIÈRE", rang_txt, Charte.CREME, "%d pts" % Outils.ent(rec.get("points", 0)), Charte.GRIS_VERT,
		func() -> void: Fenetres.chiffres(v, "SaisonReguliere", "SAISON RÉGULIÈRE", [[rang_txt, "Rang", Charte.CREME],
			["%d-%d-%d" % [Outils.ent(rec.get("won", 0)), Outils.ent(rec.get("drawn", 0)), Outils.ent(rec.get("lost", 0))], "V-N-D", Charte.CREME],
			[str(rec.get("points", 0)), "Points", Charte.CREME], [str(rec.get("bonus", 0)), "Bonus", Charte.CONFIANCE]]), "RecapSaisonReguliere")
	var zb := o.zone(p, 611, 1130, 260, 186, func() -> void: Fenetres.chiffres(v, "Toutes", "TOUTES COMPÉTITIONS", [[str(t.won), "Victoires", Charte.GAIN],
		[str(t.drawn), "Nuls", Charte.GRIS_VERT], [str(t.lost), "Défaites", Charte.PERTE], [str(t.played), "Matchs", Charte.CREME]]), "RecapToutesCompetitions")
	o.texte(zb, "TOUTES COMPÉT.", Outils.BARLOW_GRAS, 22, Charte.CREME, 0, 18, 260, HORIZONTAL_ALIGNMENT_CENTER, 1)
	var wb := o.largeur("%d-%d-%d" % [t.won, t.drawn, t.lost], Outils.ANTON, 70) + 8.0
	bilan(o, zb, 130 - wb * 0.5, 38, t.won, t.drawn, t.lost, Outils.ANTON, 70)
	o.texte(zb, Outils.accord(t.played, "match"), Outils.BARLOW_GRAS, 22, Charte.GRIS_VERT, 0, SOUS_Y, 260, HORIZONTAL_ALIGNMENT_CENTER)
	o.aplat(p, 888, 1140, 2, 150, Charte.FILET)
	o.aplat(p, 1676, 1140, 2, 150, Charte.FILET)
	var h := _d(r, "highlight")
	if not h.is_empty():
		var score: Array = h.get("score", [0, 0])
		var eux := _d(h, "opponent")
		var club := _d(r, "club")
		var lieu := str(h.get("label", "")).to_upper()
		var motif := str(h.get("reason", "")).to_upper()
		if not motif.is_empty() and motif != lieu: lieu += " · " + motif
		elif not str(h.get("venue", "")).is_empty(): lieu += " · " + str(h.venue).to_upper()
		var z := o.zone(p, 940, 1112, 680, 215, func() -> void: Fenetres.match(v, h), "RecapMatchMarquant")
		o.texte(z, lieu, Outils.BARLOW, 26, Charte.CREME, 20, 20, 640, HORIZONTAL_ALIGNMENT_CENTER, 6)
		var gagne := bool(h.get("won", false))
		var nul := int(score[0]) == int(score[1])
		var teinte := Charte.CREME if nul else (Outils.LETTRE_A if gagne else Charte.PERTE)
		o.ecusson(z, 30, 80, 84, club)
		o.ecusson(z, 566, 80, 84, eux)
		# Adversaire en clair sous les deux écussons (deux écussons proches ne se distinguent pas).
		var sigle_nous := str(club.get("abbr", club.get("name", "")))
		var sigle_eux := str(eux.get("abbr", eux.get("name", "")))
		o.texte(z, sigle_nous, Outils.BARLOW_GRAS, 24, Charte.CREME, 2, 170, 140, HORIZONTAL_ALIGNMENT_CENTER)
		o.texte(z, sigle_eux, Outils.BARLOW_GRAS, 24, Charte.CREME, 538, 170, 140, HORIZONTAL_ALIGNMENT_CENTER)
		o.texte(z, str(score[0]), Outils.ANTON, 150, teinte, 130, 28, 170, HORIZONTAL_ALIGNMENT_RIGHT)
		o.texte(z, "-", Outils.ANTON, 70, Charte.GRIS_VERT, 300, 82, 80, HORIZONTAL_ALIGNMENT_CENTER)
		o.texte(z, str(score[1]), Outils.ANTON, 150, Charte.CREME, 380, 28, 170, HORIZONTAL_ALIGNMENT_LEFT)
	_colonne(o, p, 1822, "POINTS MARQUÉS", str(t.pf), Outils.LETTRE_A, "toutes compét.", Charte.GRIS_VERT,
		func() -> void: Fenetres.chiffres(v, "Points", "POINTS", [[str(t.pf), "Marqués", Charte.GAIN], [str(t.pa), "Encaissés", Charte.PERTE],
			[Outils.signe(t.pf - t.pa), "Différence", Charte.GAIN if t.pf >= t.pa else Charte.PERTE]]), "RecapPointsMarques")
	if rec.has("tries") or t.has("tries"):
		var essais_tout: bool = _d(rec, "overall").has("tries")
		var ne: int = int(t.tries) if essais_tout else Outils.ent(rec.get("tries", 0))
		_colonne(o, p, 2047, "ESSAIS", str(ne), Charte.REPOS, "toutes compét." if essais_tout else "championnat", Charte.GRIS_VERT,
			func() -> void: Fenetres.chiffres(v, "Essais", "ESSAIS", [[str(ne), "Toutes compét." if essais_tout else "Championnat", Charte.REPOS], [str(t.played), "Matchs", Charte.CREME]]), "RecapEssais")
