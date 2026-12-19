extends "res://ui/immersive08/office_precedemment.gd"
## Bande « Reprise » du Bureau : prolonge la ligne « Précédemment » (même place, même coque, mêmes composants : panneau du Bureau,
## pastilles V/N/D, écussons, visages en cercle, lignes cliquables vers leur écran). Trois structures proposées :
##   A « tuiles »  : quatre tuiles chiffres (classement, forme, moral, caisse) + trois faits (dernier, prochain, à décider) ;
##   B « frise »   : les sept jours à venir en colonnes, le match sur son jour ; dernier résultat et à décider de part et d'autre ;
##   C « liste »   : « ce qui a bougé » en lignes à pastille de catégorie, écusson ou visages, flèche vers l'écran.
## Aucune phrase : noms, chiffres, pastilles. Aucun aplat doré (le doré du Bureau reste « Préparation »). Rien n'est écrit.
## Données : carte_reprise.gd (`resume`). Variante choisie par CD_REPRISE_BANDE (proposition) ; absente = ligne « Précédemment ».
const Carte = preload("res://ui/immersive08/carte_reprise.gd")
const Visage = preload("res://ui/immersive08/office_priorites_groupe.gd")
const LETTRES := {"victoire": "V", "nul": "N", "defaite": "D"}

static func variante() -> String:
	var v := OS.get_environment("CD_REPRISE_BANDE")
	return v if v in ["tuiles", "frise", "liste"] else ""

static func hauteur(r: Dictionary) -> float:
	match variante():
		"tuiles": return atteinte(maxf(200.0, lh(44) + lh(19) * 2.0 + 120.0))
		"frise": return atteinte(maxf(176.0, lh(26) * 2.0 + lh(19) + 100.0))
		_: return atteinte(float(_rangees(r)) * pas_ligne() + 62.0)

## Deux colonnes : jamais plus de trois rangées (la bande reste basse, le Bureau garde ses blocs aux petites tailles).
static func _rangees(r: Dictionary) -> int:
	return mini(3, ceili(float(_lignes(r).size()) / 2.0)) if _lignes(r).size() > 3 else _lignes(r).size()

static func pas_ligne() -> float:
	return atteinte(maxf(42.0, lh(22) + 14.0))

static func _couleur(issue: String) -> Color:
	return Charte.GAIN if issue == "victoire" else Charte.PERTE if issue == "defaite" else Charte.INTENSIF

static func _voile(issue: String) -> Color:
	return Charte.VOILE_VERT if issue == "victoire" else VOILE_D if issue == "defaite" else VOILE_N

## Texte posé à mi-hauteur de `cy`.
static func _tc(card: Control, x: float, cy: float, texte: String, u: float, couleur: Color = Charte.IVOIRE, poids: int = 700, largeur: float = 0.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return _t(card, x, cy - lh(u, poids) / 2.0 + asc(u, poids) - decal(u), texte, u, couleur, poids, largeur, align)

static func _pil(card: Control, x: float, cy: float, texte: String, couleur: Color, voile: Color, u: float = 19.0) -> float:
	var w := lw(texte, u, 800) + 24.0
	var h := lh(u) + 10.0
	D.rect(card, Rect2(x, cy - h / 2.0, w, h), voile, 999)
	_tc(card, x + w / 2.0, cy, texte, u, couleur, 800, w, HORIZONTAL_ALIGNMENT_CENTER)
	return w

static func _ecusson(card: Control, club: Dictionary, x: float, cy: float, cote: float) -> void:
	if club.is_empty(): return
	var image := G.crest(club, C.px(cote), 9999.0)
	card.add_child(image)
	D.place(image, Rect2(x, cy - cote / 2.0, cote, cote))

static func _clic(card: Control, app: Control, rect: Rect2, page: String, id: String, aide: String) -> void:
	_ligne(card, rect, func(): app._navigate(page), id, aide).tooltip_text = ""

## Les lignes de la liste C (et les faits des autres) : [clé, catégorie, couleur, texte, page, club, joueurs].
static func _lignes(r: Dictionary) -> Array:
	var l: Array = []
	if not r.dernier.is_empty():
		l.append(["dernier", "RÉSULTAT", _couleur(str(r.dernier.issue)), Carte.dernier_texte(r.dernier), "Calendrier", r.get("dernier_club", {}), []])
	if not r.prochain.is_empty():
		l.append(["prochain", "MATCH", Charte.IVOIRE_2, Carte.prochain_texte(r.prochain), "Calendrier", r.get("adversaire_club", {}), []])
	for x: Dictionary in r.attente:
		var cle := str(x.cle)
		var texte := "%d %s" % [int(x.n), x.un if int(x.n) == 1 else x.plusieurs]
		if cle == "courrier": l.append([cle, "COURRIER", Charte.DORE, texte, "Réception", {}, []])
		elif cle == "offre": l.append([cle, "OFFRE", Charte.DORE, texte, "Transferts", {}, []])
		else: l.append([cle, "INFIRMERIE", Charte.PERTE, texte, "Effectif", {}, r.get("blesses", [])])
	if not r.defi.is_empty(): l.append(["defi", "DÉFI", Charte.CONFIANCE, str(r.defi.titre), "Bureau", {}, []])
	return l

static func bande(page: Control, app: Control, rect: Rect2, r: Dictionary) -> void:
	var card := Panel.new()
	card.name = "OfficeReprise"
	card.set_meta("variante", variante())
	card.add_theme_stylebox_override("panel", Charte.style_panneau(PANNEAU_BUREAU, maxi(3, C.px(20)), 0))
	page.add_child(card)
	D.place(card, rect)
	match variante():
		"tuiles": _tuiles(card, app, rect.size, r)
		"frise": _frise(card, app, rect.size, r)
		_: _liste(card, app, rect.size, r)

# ---------------------------------------------------------------------------------------------------------
# A : tuiles chiffres + trois faits
# ---------------------------------------------------------------------------------------------------------
static func _tuiles(card: Control, app: Control, taille: Vector2, r: Dictionary) -> void:
	var marge := 22.0
	var gauche := taille.x * .52
	var th := taille.y - 36.0
	var tuiles: Array = []
	if not r.classement.is_empty(): tuiles.append(["CLASSEMENT", "%de" % int(r.classement.rang) if int(r.classement.rang) > 1 else "1er", ("/ %d" % int(r.classement.equipes)) if int(r.classement.equipes) > 0 else "", Charte.IVOIRE, "Classements", "OfficeRepriseTuileClassement"])
	if not r.get("forme", []).is_empty(): tuiles.append(["FORME", "", "", Charte.IVOIRE, "Calendrier", "OfficeRepriseTuileForme"])
	if r.get("moral") != null: tuiles.append(["MORAL", str(roundi(float(r.moral))), "/ 100", Charte.MORAL, "Vestiaire", "OfficeRepriseTuileMoral"])
	var finance: Array = load("res://ui/immersive08/office_bureau_gauche.gd").lignes_budget(app.model)
	if not finance.is_empty(): tuiles.append(["CAISSE", str(finance[0][1]), "", finance[0][2], "Finances", "OfficeRepriseTuileCaisse"])
	var tw := (gauche - marge * 2.0 - float(maxi(0, tuiles.size() - 1)) * 14.0) / float(maxi(1, tuiles.size()))
	var x := marge
	for t: Array in tuiles:
		var rect := Rect2(x, 18, tw, th)
		D.rect(card, rect, Charte.PANNEAU_2, maxi(3, C.px(14)))
		_tc(card, x + 16, 18 + lh(19) / 2.0 + 14, str(t[0]), 19, Charte.IVOIRE_2, 800, tw - 24)
		if str(t[0]) == "FORME":
			var px := x + 16.0
			var d := minf(40.0, (tw - 32.0 - 4.0 * 8.0) / 5.0)
			for i in (r.forme as Array).size():
				var issue := str(r.forme[i])
				var cy := 18 + th * .64
				D.rect(card, Rect2(px, cy - d / 2.0, d, d), _voile(issue), 999)
				_tc(card, px + d / 2.0, cy, LETTRES[issue], 20, _couleur(issue), 800, d, HORIZONTAL_ALIGNMENT_CENTER)
				px += d + 8.0
		else:
			var cy := 18 + th * .62
			var grand := lw(str(t[1]), 44, 800)
			_tc(card, x + 16, cy, str(t[1]), 44, t[3], 800, tw - 24)
			if not str(t[2]).is_empty(): _tc(card, x + 16 + grand + 8, cy + 8, str(t[2]), 22, Charte.IVOIRE_2, 700, tw - grand - 40)
		_clic(card, app, rect, str(t[4]), str(t[5]), str(t[0]))
		x += tw + 14.0
	# Trois faits à droite.
	var fx := gauche + 18.0
	var fw := taille.x - fx - marge
	var faits: Array = []
	for l: Array in _lignes(r):
		if l[0] in ["dernier", "prochain"]: faits.append(l)
	var attente := _attente(r)
	var rangees := faits.size() + (1 if not attente.is_empty() else 0)
	if rangees == 0: return
	var pas := (taille.y - 28.0) / float(rangees)
	for i in faits.size():
		var l: Array = faits[i]
		var cy := 14.0 + pas * (float(i) + .5)
		var px := fx
		px += _pil(card, px, cy, str(l[1]), l[2], Charte.PANNEAU_3) + 14.0
		_ecusson(card, l[5], px, cy, minf(pas - 10.0, 40.0))
		px += minf(pas - 10.0, 40.0) + 12.0
		_tc(card, px, cy, str(l[3]), 22, Charte.IVOIRE, 700, taille.x - px - marge)
		_clic(card, app, Rect2(fx, cy - pas / 2.0, fw, pas), str(l[4]), "OfficeReprise_" + str(l[0]), str(l[1]))
	if not attente.is_empty():
		var cy := 14.0 + pas * (float(faits.size()) + .5)
		var px := fx
		px += _pil(card, px, cy, "À DÉCIDER", Charte.DORE, Charte.VOILE_DORE) + 14.0
		for a: Array in attente:
			var w := lw(str(a[0]), 21, 800) + 24.0
			D.rect(card, Rect2(px, cy - (lh(21) + 10.0) / 2.0, w, lh(21) + 10.0), Charte.PANNEAU_3, 999)
			_tc(card, px + w / 2.0, cy, str(a[0]), 21, a[1], 800, w, HORIZONTAL_ALIGNMENT_CENTER)
			_clic(card, app, Rect2(px, cy - pas / 2.0, w, pas), str(a[2]), "OfficeRepriseAttente_" + str(a[3]), str(a[0]))
			px += w + 10.0

## [texte, couleur, page, clé] par compteur à décider.
static func _attente(r: Dictionary) -> Array:
	var a: Array = []
	for x: Dictionary in r.attente:
		var texte := "%d %s" % [int(x.n), x.un if int(x.n) == 1 else x.plusieurs]
		match str(x.cle):
			"courrier": a.append([texte, Charte.DORE, "Réception", "courrier"])
			"offre": a.append([texte, Charte.DORE, "Transferts", "offre"])
			_: a.append([texte, Charte.PERTE, "Effectif", "blessure"])
	return a

# ---------------------------------------------------------------------------------------------------------
# B : frise des sept jours
# ---------------------------------------------------------------------------------------------------------
static func _frise(card: Control, app: Control, taille: Vector2, r: Dictionary) -> void:
	var marge := 22.0
	var cy_haut := 18.0 + (lh(22) + 12.0) / 2.0
	var px := marge
	if not r.dernier.is_empty():
		px += _pil(card, px, cy_haut, str(r.dernier.resultat), _couleur(str(r.dernier.issue)), _voile(str(r.dernier.issue)), 20) + 12.0
		_ecusson(card, r.get("dernier_club", {}), px, cy_haut, 34.0)
		if not (r.get("dernier_club", {}) as Dictionary).is_empty(): px += 44.0
		var txt := "%s · %s" % [str(r.dernier.score), str(r.dernier.adversaire)]
		_tc(card, px, cy_haut, txt, 22, Charte.IVOIRE, 700, taille.x * .5 - px)
		_clic(card, app, Rect2(marge, cy_haut - 22, taille.x * .5 - marge, 44), "Calendrier", "OfficeReprise_dernier", "Dernier match")
	var droite := taille.x - marge
	var attente := _attente(r)
	attente.reverse()
	for a: Array in attente:
		var w := lw(str(a[0]), 21, 800) + 24.0
		droite -= w
		D.rect(card, Rect2(droite, cy_haut - (lh(21) + 10.0) / 2.0, w, lh(21) + 10.0), Charte.PANNEAU_3, 999)
		_tc(card, droite + w / 2.0, cy_haut, str(a[0]), 21, a[1], 800, w, HORIZONTAL_ALIGNMENT_CENTER)
		_clic(card, app, Rect2(droite, cy_haut - 22, w, 44), str(a[2]), "OfficeRepriseAttente_" + str(a[3]), str(a[0]))
		droite -= 10.0
	var jours: Array = _sept_jours(app.model)
	var top := 18.0 + lh(22) + 24.0
	var h := taille.y - top - 16.0
	var cw := (taille.x - marge * 2.0 - 6.0 * 10.0) / 7.0
	for i in jours.size():
		var j: Dictionary = jours[i]
		var x := marge + float(i) * (cw + 10.0)
		var rect := Rect2(x, top, cw, h)
		D.rect(card, rect, Charte.IVOIRE if i == 0 else Charte.PANNEAU_2, maxi(3, C.px(14)))
		var encre := Charte.ENCRE if i == 0 else Charte.IVOIRE
		_tc(card, x + 14, top + lh(19) / 2.0 + 10, "%s %d" % [str(j.nom).to_upper(), int(j.numero)], 19, Charte.ENCRE if i == 0 else Charte.IVOIRE_2, 800, cw - 20)
		var cy := top + h * .66
		if j.get("match") is Dictionary and not (j.match as Dictionary).is_empty():
			var m: Dictionary = j.match
			_ecusson(card, m.club, x + 14, cy, 40.0)
			_tc(card, x + 62, cy - lh(20) / 2.0 + 2, str(m.nom), 20, encre, 800, cw - 74)
			_tc(card, x + 62, cy + lh(19) / 2.0 + 2, "dom." if m.domicile else "ext.", 19, Charte.IVOIRE_2 if i > 0 else Charte.ENCRE, 600, cw - 74)
			_clic(card, app, rect, "Calendrier", "OfficeRepriseJour%d" % i, str(m.nom))
		else:
			D.rect(card, Rect2(x + 14, cy - 3, 24, 6), Charte.IVOIRE_3 if i > 0 else Charte.ENCRE, 999)

## Les sept jours à partir d'aujourd'hui, avec les matchs du club qui tombent dessus.
static func _sept_jours(model: Dictionary) -> Array:
	var iso := str(model.get("meta", {}).get("calendarToday", ""))
	var base := Time.get_unix_time_from_datetime_string(iso.substr(0, 10) + "T12:00:00") if iso.length() >= 10 else 0
	var club: Dictionary = model.get("club", {})
	var rencontres: Array = []
	for f: Variant in model.get("calendar", []):
		if f is Dictionary and not f.get("played", false): rencontres.append(f)
	var amical: Dictionary = Amicaux.prochain(model)
	if not amical.is_empty(): rencontres.append(amical)
	var sortie: Array = []
	for i in 7:
		var t := int(base) + i * 86400
		var d := Time.get_datetime_dict_from_unix_time(t)
		var cle := "%04d-%02d-%02d" % [d.year, d.month, d.day]
		var jour := {"nom": JOURS_COURTS_MIN[int(d.weekday)], "numero": d.day, "match": {}}
		for f: Dictionary in rencontres:
			if str(f.get("date", "")).substr(0, 10) != cle or not f.get("home") is Dictionary or not f.get("away") is Dictionary: continue
			var dom: bool = f.home.get("id") == club.get("id")
			if not dom and f.away.get("id") != club.get("id"): continue
			var adv: Dictionary = f.away if dom else f.home
			jour.match = {"club": adv, "nom": str(adv.get("abbr", adv.get("name", ""))) if str(adv.get("name", "")).length() > 14 else str(adv.get("name", "")), "domicile": dom}
			break
		sortie.append(jour)
	return sortie

# ---------------------------------------------------------------------------------------------------------
# C : liste « ce qui a bougé »
# ---------------------------------------------------------------------------------------------------------
static func _liste(card: Control, app: Control, taille: Vector2, r: Dictionary) -> void:
	var marge := 22.0
	_tc(card, marge, 18.0 + lh(19) / 2.0, "REPRISE", 19, Charte.IVOIRE_2, 800, 300)
	var lignes := _lignes(r)
	var rangees := _rangees(r)
	var colonnes := 2 if lignes.size() > 3 else 1
	var pas := pas_ligne()
	var top := 18.0 + lh(19) + 10.0
	var cw := (taille.x - marge * 2.0 - 28.0 * float(colonnes - 1)) / float(colonnes)
	for i in lignes.size():
		var l: Array = lignes[i]
		var col := i / rangees
		var rang := i % rangees
		var x0 := marge + float(col) * (cw + 28.0)
		var cy := top + pas * (float(rang) + .5)
		if rang > 0: D.rect(card, Rect2(x0, cy - pas / 2.0, cw, 1), Color(Charte.IVOIRE, .08))
		var px := x0
		var wcat := 150.0
		D.rect(card, Rect2(px, cy - (lh(19) + 10.0) / 2.0, wcat, lh(19) + 10.0), Charte.PANNEAU_3, 999)
		_tc(card, px + wcat / 2.0, cy, str(l[1]), 19, l[2], 800, wcat, HORIZONTAL_ALIGNMENT_CENTER)
		px += wcat + 18.0
		var cote := minf(pas - 8.0, 36.0)
		if not (l[6] as Array).is_empty():
			for p: Dictionary in l[6]:
				Visage._portrait_cercle(card, Rect2(px, cy - cote / 2.0, cote, cote), p)
				px += cote * .78
			px += cote * .22 + 10.0
		elif not (l[5] as Dictionary).is_empty():
			_ecusson(card, l[5], px, cy, cote)
			px += cote + 12.0
		_tc(card, px, cy, str(l[3]), 22, Charte.IVOIRE, 700, x0 + cw - px - 40.0)
		_tc(card, x0 + cw - 24.0, cy, "→", 22, Charte.IVOIRE_2, 700, 30.0, HORIZONTAL_ALIGNMENT_RIGHT)
		_clic(card, app, Rect2(x0, cy - pas / 2.0, cw, pas), str(l[4]), "OfficeReprise_" + str(l[0]), str(l[1]))
