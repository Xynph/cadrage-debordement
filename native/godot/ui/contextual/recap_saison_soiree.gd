extends Control
## Soirée de fin de saison : première page du récap, dans le même cadre que les suivantes (bandeau des étapes, pied, toise
## 2560 × 1440). À gauche, la photo de la soirée (trophée levé, vestiaire ou stade du club selon le verdict), le verdict ou
## le rang en géant, les chiffres de la saison, le meilleur joueur et la révélation, puis les visages du 1er juillet. À
## droite, en retrait : classement final, objectifs du conseil, saison suivante et « Ce qui t'attend ». Une seule note par
## joueur (barème de Charte.couleur_note), aucune bulle. Données : `seasonRecap` (season-recap.cjs, `soiree`) ; un bloc
## sans donnée n'est pas dessiné. Exemple : `var s := Soiree.new(); corps.add_child(s); s.monter(vue, corps)`.

const LF = preload("res://ui/libelles_finance.gd")
const Charte = preload("res://ui/charte.gd")
const Outils = preload("res://ui/contextual/recap_saison_outils.gd")
const Fenetres = preload("res://ui/contextual/recap_saison_fenetres.gd")
const SalaryDisplay = preload("res://ui/salary_display.gd")
const Banque = preload("res://ui/banque_images.gd")

## Verdicts écrits en géant ; les autres (maintenu, non qualifié, qualifié, barragiste…) laissent le géant au rang.
const GEANTS := ["champion", "finalist", "promoted", "relegated"]
const LARGE := 1600.0
const COTE := 960.0
const MARGE := 72.0
const CARTE := 712.0
const ICONES_ATTEND := {"record":"etoile", "succes":"trophee", "jeune":"toque"}
const LIGNES_MAX := 16

var v: Control
var recap: Dictionary = {}
var o := Outils.new(1.0)

func monter(vue: Control, page: Control) -> void:
	v = vue
	o = vue.o
	recap = vue.recap
	position = Vector2.ZERO
	size = page.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo()
	_titre()
	_chiffres()
	_cartes()
	_retrait()

# --- Lecture ---

static func _mot(texte: String) -> String:
	var t := texte.to_lower()
	return t.substr(0, 1).to_upper() + t.substr(1)

func _d(cle: String) -> Dictionary:
	return recap.get(cle, {}) if recap.get(cle) is Dictionary else {}

func _a(d: Dictionary, cle: String) -> Array:
	return d.get(cle, []) if d.get(cle) is Array else []

func _code() -> String:
	return str(_d("verdict").get("code", ""))

func _rang() -> int:
	return Outils.ent(_d("verdict").get("regularRank"))

func _poste_age(j: Dictionary) -> String:
	var morceaux: Array = []
	var prenom := Outils.prenom(str(j.get("name", "")))
	if not prenom.is_empty(): morceaux.append(prenom)
	if not str(j.get("pos", "")).is_empty(): morceaux.append(str((load("res://ui/squad_views_socle.gd") as Script).call("position_label", str(j.get("pos", "")), true)))
	if Outils.est_nombre(j.get("age")): morceaux.append("%d ans" % int(j.age))
	return " · ".join(morceaux)

## Milieu vertical d'un texte : y du haut de ligne pour centrer `taille` sur `cy`.
func _cy(cy: float, base: Font, taille: float) -> float:
	return cy - o.hauteur(base, taille) * 0.5

# --- Photo ---

func _photo() -> void:
	var id := "stade-grand-interieur-plein-soir"
	var x := 0.5
	var y := 0.5
	match _code():
		"champion":
			id = "resultat-titre-trophee-leve"
			x = 0.6
		"promoted":
			id = "vestiaire-victoire"
			x = 0.92
		"relegated":
			id = "vestiaire-defaite"
			x = 0.92
		"finalist", "semi", "quarter": pass
		_:
			var places: Variant = (_d("finances").get("attendance", {}) as Dictionary).get("capacity") if _d("finances").get("attendance") is Dictionary else null
			var niveau := Banque.niveau_stade(places)
			if niveau in [1, 2, 3, 4]:
				id = "club-stade-niveau-%d" % niveau
				x = 0.8
	var teinte := Color.TRANSPARENT
	var brut := str(Outils.G.identity(_d("club")).get("color", ""))
	if Color.html_is_valid(brut): teinte = Color.html(brut).darkened(0.3)
	o.photo(self, 0, 100, LARGE, 1236, id, "normal", 0.9, y, "RecapPhoto", x, teinte)

# --- Titre géant ---

func _titre() -> void:
	var club := _d("club")
	var z := o.zone(self, MARGE - 12, 118, 1180, 116, func() -> void: Fenetres.club(v, club), "RecapSoireeClub")
	o.ecusson(z, 6, 6, 104, club)
	o.ombre_texte(o.texte(z, str(club.get("name", "")), Outils.ANTON, 50, Charte.CREME, 128, -2, 1040))
	var ligue := _d("league")
	var bout: Array = []
	if not str(ligue.get("name", "")).is_empty(): bout.append(str(ligue.get("name")))
	if Outils.ent(ligue.get("rounds")) > 0: bout.append("%d journées" % int(ligue.rounds))
	o.ombre_texte(o.texte(z, " · ".join(bout), Outils.BARLOW, 28, Charte.GRIS_VERT, 128, 70, 1040))
	var mot := _mot(str(_d("verdict").get("word", "")))
	var n := _rang()
	if _code() in GEANTS or n <= 0:
		var couleur: Color = {"champion":Charte.OR, "promoted":Charte.GAIN, "relegated":Charte.PERTE}.get(_code(), Charte.CREME)
		# Le trophée levé reste visible à droite du titre de champion.
		# Capitales accentuées : plus bas et un peu plus petites, l'accent ne touche pas le nom du championnat.
		var accent := "É" in mot.to_upper()
		_verdict(mot, couleur, 280 if accent else 320, MARGE, 306 if accent else 262, 1016.0 if _code() == "champion" else 1440.0)
		return
	var x := MARGE
	var t := o.ombre_texte(o.texte(self, str(n), Outils.ANTON, 340, Charte.CREME, x, 262 - 340 * 0.31))
	x += t.size.x / o.k + 6.0
	var s := o.ombre_texte(o.texte(self, "er" if n == 1 else "e", Outils.ANTON, 130, Charte.CREME, x, 262 - 130 * (0.31 if n == 1 else 0.48)))
	x += s.size.x / o.k + 44.0
	var total := _a(recap, "standings").size()
	if total > 1: o.ombre_texte(o.texte(self, "SUR %d CLUBS" % total, Outils.BARLOW, 44, Charte.GRIS_VERT, x, 392))
	_verdict(mot, Charte.OR, 120, x, 452, LARGE - 60.0 - x)

## Verdict du moteur, en capitales à l'écran ; `haut` : sommet des capitales.
func _verdict(mot: String, couleur: Color, taille: float, x: float, haut: float, w: float) -> void:
	while taille > 60.0 and o.largeur(mot.to_upper(), Outils.ANTON, taille) > w: taille -= 4.0
	var l := o.texte(self, mot.to_upper(), Outils.ANTON, taille, couleur, x, haut - taille * 0.31)
	l.name = "RecapSoireeVerdict"
	l.uppercase = true
	l.text = mot
	# Le bas de casse de cette police est parfois plus large que ses capitales.
	l.size.x = maxf(l.size.x, o.pf(o.largeur(mot, Outils.ANTON, taille)) + 4.0)
	o.ombre_texte(l)

# --- Chiffres de la saison ---

func _chiffres() -> void:
	var rec := _d("record")
	var x := MARGE
	var y := 604.0
	var n := _rang()
	if _code() in GEANTS and n > 0: x += _chiffre(x, y, "SAISON RÉGULIÈRE", Outils.rang(n), Charte.CREME)
	if Outils.est_nombre(rec.get("points")): x += _chiffre(x, y, "POINTS", str(int(rec.points)), Charte.CREME)
	var noms := [["won", "VICTOIRES", Charte.GAIN], ["drawn", "NULS", Charte.GRIS_VERT], ["lost", "DÉFAITES", Charte.PERTE]]
	for b: Array in noms:
		if Outils.est_nombre(rec.get(b[0])): x += _chiffre(x, y, Outils.legende(rec[b[0]], str(b[1])), str(int(rec[b[0]])), b[2])
	_forme(maxf(x + 8.0, MARGE), y)
	_trophees()

func _chiffre(x: float, y: float, legende: String, valeur: String, couleur: Color) -> float:
	var a := o.ombre_texte(o.texte(self, valeur, Outils.ANTON, 72, couleur, x, y - 22))
	var b := o.ombre_texte(o.texte(self, legende, Outils.BARLOW_GRAS, 22, Charte.CREME, x, y + 74))
	return maxf(a.size.x, b.size.x) / o.k + 40.0

## Dix derniers résultats de la saison régulière (V, N, D), le plus récent à droite.
func _forme(x: float, y: float) -> void:
	var tours: Array = _a(recap, "rounds")
	var b := o.boite(self, x, y, LARGE - x, 110, "RecapSoireeForme")
	var cx := 20.0
	for r_v: Variant in tours.slice(maxi(0, tours.size() - 10)):
		var res := str((r_v as Dictionary).get("result", "")) if r_v is Dictionary else ""
		if res.is_empty(): continue
		var fond := Charte.GAIN if res == "V" else (Charte.GRIS_VERT if res == "N" else Charte.PERTE)
		o.rond(b, cx, 42, 38, fond)
		o.texte(b, res, Outils.BARLOW, 24, Charte.ENCRE, cx - 19, _cy(42, Outils.BARLOW, 24), 38, HORIZONTAL_ALIGNMENT_CENTER)
		cx += 44.0
	if cx > 20.0: o.ombre_texte(o.texte(b, "DERNIERS MATCHS", Outils.BARLOW_GRAS, 22, Charte.CREME, 0, 74))

## Trophées gagnés ; le titre écrit en géant n'est pas redit.
func _trophees() -> void:
	var noms: Array = _a(recap, "trophies")
	if noms.is_empty() or (_code() == "champion" and noms.size() == 1): return
	var b := o.boite(self, MARGE, 736, LARGE - MARGE, 44, "RecapSoireeTrophees")
	var x := 0.0
	for n: Variant in noms:
		if x + o.largeur(str(n), Outils.BARLOW, 24) + 80.0 > LARGE - MARGE: break
		x += o.pilule(b, x, 0, str(n), Charte.VOILE_DORE, Charte.OR, 24, "trophee", 44, false, Outils.BARLOW) + 12.0

# --- Cartes : joueurs de la saison, visages du 1er juillet ---

func _cartes() -> void:
	var s := _d("soiree")
	var departs := _a(s, "departs")
	var arrivees := _a(s, "arrivees")
	var bas := not departs.is_empty() or not arrivees.is_empty()
	var y := 800.0 if bas else 1066.0
	var cartes: Array = []
	var meilleur: Variant = _d("players").get("seasonPlayer")
	if meilleur is Dictionary: cartes.append(func(x: float, w: float) -> void: _joueur(x, y, w, "MEILLEUR JOUEUR", meilleur, "RecapSoireeMeilleur"))
	var revelation: Variant = s.get("revelation")
	if revelation is Dictionary: cartes.append(func(x: float, w: float) -> void: _joueur(x, y, w, "RÉVÉLATION", revelation, "RecapSoireeRevelation"))
	# Une place reste : le match marquant de la saison.
	if cartes.size() < 2 and not _d("highlight").is_empty(): cartes.append(func(x: float, w: float) -> void: _match(x, y, w, _d("highlight")))
	var large := CARTE * 2.0 + 32.0
	for i in cartes.size():
		(cartes[i] as Callable).call(MARGE + i * (CARTE + 32.0), CARTE if cartes.size() > 1 else large)
	if not bas: return
	if arrivees.is_empty(): _mouvements(MARGE, large, "DÉPARTS AU 1ER JUILLET", departs, "RecapSoireeDeparts", false)
	elif departs.is_empty(): _mouvements(MARGE, large, "ARRIVÉES AU 1ER JUILLET", arrivees, "RecapSoireeArrivees", true)
	else:
		_mouvements(MARGE, CARTE, "DÉPARTS AU 1ER JUILLET", departs, "RecapSoireeDeparts", false)
		_mouvements(MARGE + CARTE + 32.0, CARTE, "ARRIVÉES AU 1ER JUILLET", arrivees, "RecapSoireeArrivees", true)

func _joueur(x: float, y: float, w: float, titre: String, j: Dictionary, nom: String) -> void:
	var z := o.zone(self, x, y, w, 246, func() -> void: v.nom_joueur(j), nom)
	o.aplat(z, 0, 0, w, 246, Outils.VERRE, 12)
	o.portrait(z, 28, 29, 188, j, Charte.OR_VIF if nom == "RecapSoireeMeilleur" else Charte.REPOS, 4)
	o.texte(z, titre, Outils.BARLOW, 24, Charte.OR, 248, 22)
	o.texte(z, Outils.nom_famille(str(j.get("name", ""))), Outils.ANTON, 54, Charte.CREME, 248, 40, w - 400)
	o.texte(z, _poste_age(j), Outils.DM, 24, Charte.GRIS_VERT, 248, 120, w - 268)
	if Outils.est_nombre(j.get("moyenne")):
		var note := o.boite(z, w - 128, 28, 104, 62, "RecapSoireeNote")
		o.note_match(note, 0, 0, j.moyenne, 104, 62, 44)
	var cx := 248.0
	for c: Array in [[Outils.ent(j.get("matchs")), "MATCHS", Charte.CREME], [Outils.ent(j.get("essais")), "ESSAIS", Charte.REPOS], [Outils.ent(j.get("hommeDuMatch")), "HOMME DU MATCH", Charte.ATTRIBUT_55]]:
		if int(c[0]) <= 0: continue
		var a := o.texte(z, str(c[0]), Outils.BARLOW, 46, c[2], cx, 154)
		var b := o.texte(z, Outils.legende(c[0], str(c[1])), Outils.BARLOW_GRAS, 22, Charte.GRIS_VERT, cx, 204)
		cx += maxf(a.size.x, b.size.x) / o.k + 34.0

func _match(x: float, y: float, w: float, m: Dictionary) -> void:
	var z := o.zone(self, x, y, w, 246, func() -> void: Fenetres.match(v, m), "RecapSoireeMatch")
	o.aplat(z, 0, 0, w, 246, Outils.VERRE, 12)
	var titre := str(m.get("reason", "")) if not str(m.get("reason", "")).is_empty() else str(m.get("label", ""))
	if not str(m.get("label", "")).is_empty() and str(m.get("label")) != titre: titre += " · " + str(m.label)
	o.texte(z, titre.to_upper(), Outils.BARLOW, 24, Charte.OR, 24, 22, w - 48, HORIZONTAL_ALIGNMENT_CENTER)
	var score: Array = m.get("score", [0, 0]) if m.get("score") is Array and (m.score as Array).size() == 2 else [0, 0]
	var eux: Dictionary = m.get("opponent", {}) if m.get("opponent") is Dictionary else {}
	var c := w * 0.5
	o.ecusson(z, c - 290, 70, 110, _d("club"))
	o.ecusson(z, c + 180, 70, 110, eux)
	var gagne := int(score[0]) > int(score[1])
	var nul := int(score[0]) == int(score[1])
	o.texte(z, "%d - %d" % [int(score[0]), int(score[1])], Outils.ANTON, 92, Charte.CREME if nul else (Charte.GAIN if gagne else Charte.PERTE), c - 170, 50, 340, HORIZONTAL_ALIGNMENT_CENTER)
	o.texte(z, str(eux.get("name", "")), Outils.BARLOW, 28, Charte.CREME, 24, 196, w - 48, HORIZONTAL_ALIGNMENT_CENTER)

func _mouvements(x: float, w: float, titre: String, liste: Array, nom: String, arrivee: bool) -> void:
	var c := o.aplat(self, x, 1066, w, 250, Outils.VERRE, 12)
	c.name = nom
	o.texte(c, titre, Outils.BARLOW, 24, Charte.OR, 24, 12)
	var places := int((w - 32.0) / 226.0)
	var montres := liste.slice(0, places)
	if liste.size() > places:
		var plus := o.texte(c, "+%d" % (liste.size() - places), Outils.BARLOW, 26, Charte.CREME, w - 124, 10, 100, HORIZONTAL_ALIGNMENT_RIGHT)
		plus.name = nom + "Plus"
	# Peu de monde : les visages se répartissent sur la carte.
	var pas := (w - 32.0) / float(maxi(1, montres.size()))
	for i in montres.size():
		var j: Dictionary = montres[i]
		var z := o.zone(c, 16 + i * pas, 46, pas, 198, func() -> void: v.nom_joueur(j), nom + "Joueur%d" % i)
		o.portrait(z, pas * 0.5 - 52, 0, 104, j, Charte.FILET, 2)
		if Outils.est_nombre(j.get("moyenne")): o.note_match(z, pas * 0.5 + 28, 72, j.moyenne, 54, 32, 22)
		o.texte(z, Outils.nom_famille(str(j.get("name", ""))), Outils.BARLOW, 28, Charte.CREME, 4, 107, pas - 8, HORIZONTAL_ALIGNMENT_CENTER)
		var r := o.paragraphe(z, _raison(j, arrivee), Outils.BARLOW_GRAS, 23, Charte.GRIS_VERT, 4, 139, pas - 8, 2)
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _raison(j: Dictionary, arrivee: bool) -> String:
	if arrivee: return str(j.get("de", ""))
	match str(j.get("raison", "")):
		"retraite": return "Retraite"
		"contrat": return "Fin de contrat"
		"transfert": return str(j.get("vers", "")) if not str(j.get("vers", "")).is_empty() else "Transfert"
	return ""

# --- Colonne de droite, en retrait ---

func _retrait() -> void:
	var d := o.aplat(self, LARGE, 100, COTE, 1236, Charte.PANNEAU)
	d.name = "RecapSoireeRetrait"
	var y := _classement(d)
	y = _objectifs(d, y)
	var suite: Variant = _d("soiree").get("prochaine")
	if suite is Dictionary:
		o.filet(d, 40, y, COTE - 80)
		var s := _suivante(suite, d)
		s.position = Vector2(o.pf(40), o.pf(y + 16))
		y += 16.0 + s.size.y / o.k
	_attend(d, y)

func _classement(d: Control) -> float:
	var b := o.boite(d, 40, 0, COTE - 80, 700, "RecapSoireeClassement")
	o.texte(b, "CLASSEMENT FINAL", Outils.ANTON, 38, Charte.CREME, 0, 14)
	for c: Array in [["V-N-D", 500, 150], ["DIFF.", 660, 100], ["PTS", 780, 100]]:
		o.texte(b, str(c[0]), Outils.BARLOW_GRAS, 22, Charte.IVOIRE_3, c[1], 40, c[2], HORIZONTAL_ALIGNMENT_RIGHT)
	var lignes := _a(recap, "standings").filter(func(l: Variant) -> bool: return l is Dictionary)
	# Poule plus longue que la colonne : les lignes autour du club.
	if lignes.size() > LIGNES_MAX:
		var ici := 0
		for i in lignes.size():
			if bool(lignes[i].get("mine", false)): ici = i
		var debut := clampi(ici - LIGNES_MAX / 2, 0, lignes.size() - LIGNES_MAX)
		lignes = lignes.slice(debut, debut + LIGNES_MAX)
	var h := clampf(546.0 / maxf(1.0, lignes.size()), 33.0, 46.0)
	var y := 78.0
	for l: Dictionary in lignes:
		var nous := bool(l.get("mine", false))
		var club: Dictionary = l.get("club", {}) if l.get("club") is Dictionary else {}
		if nous:
			var fond := o.aplat(b, -16, y, COTE - 48, h, Charte.SELECTION, 6)
			fond.name = "RecapSoireeNous"
		var encre := Charte.CREME if nous else Charte.GRIS_VERT
		var cy := y + h * 0.5
		var t := 26.0 if nous else 24.0
		o.texte(b, str(Outils.ent(l.get("rank"))), Outils.BARLOW, t, encre, 0, _cy(cy, Outils.BARLOW, t), 40)
		o.ecusson(b, 46, cy - 15, 30, club)
		o.texte(b, str(club.get("name", "")), Outils.BARLOW if nous else Outils.BARLOW_GRAS, t, encre, 92, _cy(cy, Outils.BARLOW, t), 410)
		o.texte(b, "%d-%d-%d" % [Outils.ent(l.get("won")), Outils.ent(l.get("drawn")), Outils.ent(l.get("lost"))], Outils.BARLOW_GRAS, t, encre, 500, _cy(cy, Outils.BARLOW, t), 150, HORIZONTAL_ALIGNMENT_RIGHT)
		o.texte(b, Outils.signe(Outils.ent(l.get("diff"))), Outils.BARLOW_GRAS, t, encre, 660, _cy(cy, Outils.BARLOW, t), 100, HORIZONTAL_ALIGNMENT_RIGHT)
		o.texte(b, str(Outils.ent(l.get("points"))), Outils.BARLOW, t + 2.0, Charte.CREME, 780, _cy(cy, Outils.BARLOW, t + 2.0), 100, HORIZONTAL_ALIGNMENT_RIGHT)
		y += h
	return y + 18.0

func _objectifs(d: Control, y: float) -> float:
	var liste: Array = _a(_d("board"), "objectives")
	var cap: Dictionary = _d("soiree").get("cap") if _d("soiree").get("cap") is Dictionary else {}
	if liste.is_empty() and cap.is_empty(): return y
	o.filet(d, 40, y, COTE - 80)
	var b := o.boite(d, 40, y + 12, COTE - 80, 240, "RecapSoireeObjectifs")
	o.texte(b, "OBJECTIFS DU CONSEIL", Outils.BARLOW, 26, Charte.OR, 0, 0)
	var w := (COTE - 80.0 - 16.0) * 0.5
	var yb := 42.0
	for i in liste.size():
		var ob: Dictionary = liste[i]
		var statut := str(ob.get("status", ""))
		var teinte := Charte.GAIN if statut == "met" else (Charte.PERTE if statut == "missed" else Charte.GRIS_VERT)
		var c := o.aplat(b, (i % 2) * (w + 16.0), yb + int(i / 2) * 58.0, w, 50, Charte.PANNEAU_2, 6)
		o.icone(c, "check" if statut == "met" else ("fermer" if statut == "missed" else "egal"), 14, 12, 26, teinte, 2.6)
		var valeur := _objectif_valeur(ob)
		var wv := o.largeur(valeur, Outils.BARLOW, 30) + 20.0
		o.texte(c, _objectif_nom(ob), Outils.BARLOW_GRAS, 26, Charte.CREME, 54, _cy(25, Outils.BARLOW_GRAS, 26), w - 66 - wv)
		o.texte(c, valeur, Outils.BARLOW, 30, teinte, w - wv - 6, _cy(25, Outils.BARLOW, 30), wv - 8, HORIZONTAL_ALIGNMENT_RIGHT)
	yb += ceilf(liste.size() / 2.0) * 58.0
	if not cap.is_empty():
		_cap(b, cap, yb)
		yb += 40.0
	return y + 12.0 + yb + 10.0

## Cap du président sur trois saisons (cap-president.cjs), sous les objectifs de la saison.
func _cap(b: Control, cap: Dictionary, y: float) -> void:
	var tenu: bool = cap.get("tenu") == true
	var rate := not tenu and Outils.ent(cap.get("restantes"), 2) <= 1
	var teinte := Charte.GAIN if tenu else (Charte.PERTE if rate else Charte.GRIS_VERT)
	o.icone(b, "check" if tenu else ("fermer" if rate else "haut"), 14, y + 4, 26, teinte, 2.6)
	var l := o.texte(b, "Cap %d · %s" % [int(cap.get("annee", 0)), str(cap.get("court", ""))], Outils.BARLOW_GRAS, 26, Charte.CREME, 54, y, COTE - 80 - 54)
	l.name = "RecapSoireeCap"

func _objectif_nom(ob: Dictionary) -> String:
	var cible := int(ob.get("target", 0)) if Outils.est_nombre(ob.get("target")) else 0
	match str(ob.get("type", "")):
		"rank": return "Titre" if cible == 1 else "Top %d" % cible
		"wins": return Outils.accord(cible, "victoire")
		"points": return "%d points" % cible
		"cash": return "Trésorerie " + Outils.euros(cible)
	return str(ob.get("label", ""))

func _objectif_valeur(ob: Dictionary) -> String:
	var n: Variant = ob.get("achieved")
	if not Outils.est_nombre(n): return ""
	match str(ob.get("type", "")):
		"rank": return Outils.rang(n)
		"cash": return Outils.euros(n)
	return str(int(n))

## Saison suivante : effectif et salaires, avec leur période.
func _suivante(p: Dictionary, parent: Node = null) -> Control:
	var b := Control.new()
	if parent != null: parent.add_child(b)
	b.name = "RecapSoireeSuivante"
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.size = Vector2(o.pf(COTE - 80), o.pf(84))
	o.texte(b, "SAISON", Outils.BARLOW_GRAS, 22, Charte.OR, 0, 0)
	o.texte(b, str(p.get("label", "")), Outils.BARLOW, 42, Charte.CREME, 0, 24)
	if Outils.est_nombre(p.get("effectif")):
		o.texte(b, "EFFECTIF", Outils.BARLOW_GRAS, 22, Charte.GRIS_VERT, 230, 0)
		o.texte(b, Outils.accord(p.effectif, "joueur"), Outils.BARLOW, 42, Charte.CREME, 230, 24)
	if Outils.est_nombre(p.get("masse")) and float(p.masse) > 0.0:
		o.texte(b, LF.intitule("salaires_joueurs").to_upper(), Outils.BARLOW_GRAS, 22, Charte.GRIS_VERT, 450, 0)
		o.texte(b, Outils.euros(float(p.masse) * SalaryDisplay.factor()), Outils.BARLOW, 42, Charte.CREME, 450, 24)
	return b

## « Ce qui t'attend » : trois lignes au plus, écrites par le moteur (ce-qui-attend.cjs) ; celles qui tiennent.
func _attend(d: Control, y: float) -> void:
	var lignes := _a(_d("soiree"), "attend")
	if lignes.is_empty(): return
	var b := o.boite(d, 40, y + 6, COTE - 80, 1226 - y, "RecapSoireeAttend")
	b.clip_contents = true
	var yb := 0.0
	for l_v: Variant in lignes.slice(0, 3):
		var l: Dictionary = l_v
		var t := o.paragraphe(b, str(l.get("texte", "")), Outils.DM, 24, Charte.CREME, 54, yb, COTE - 80 - 54, 2)
		t.name = "RecapSoireeAttend_" + str(l.get("genre", ""))
		var h := t.size.y / o.k
		if yb + h > b.size.y / o.k:
			t.free()
			break
		o.icone(b, str(ICONES_ATTEND.get(str(l.get("genre", "")), "droite")), 8, yb + 2, 30, Charte.OR, 2.0)
		yb += h + 12.0
