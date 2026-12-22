extends "res://ui/immersive08/office_socle.gd"
## Écran Bureau, bloc SAISON (refonte du 30/11/2026) : bilan en jauges colorées doublées d'un chiffre, toutes tirées du
## moteur (objectif du conseil et rang, confiance du conseil, trésorerie, salaires de la semaine) ; rien d'inventé : une
## donnée absente ne fait pas de jauge. Compact (une rangée, au-dessus de Gabi) ou 2 × 2 quand le bloc est seul.
const Groupe = preload("res://ui/immersive08/office_priorites_groupe.gd")

## Dessine le titre, le lien du carnet et les jauges dans `parent` (unités de page, origine en haut à gauche) ;
## renvoie le bas du contenu.
static func _saison(parent: Control, app: Control, w: float, h: float, compacte: bool) -> float:
	_titre(parent, "SAISON")
	# Carnet de carrière (notes du manager) : même lien qu'avant au Bureau (demande de Léo, 29/11/2026).
	_lien(parent, w - 20, 14, "Mon carnet →", func(): preload("res://ui/coach_notes_view.gd").open(app, "career"), "OpenCoachNotebook", 20, true)
	var jauges := _jauges(app.model)
	if jauges.is_empty(): return 70.0
	var pad := 24.0
	var ecart := 16.0
	if compacte or h < 260.0:
		var largeur := (w - pad * 2 - ecart * (jauges.size() - 1)) / jauges.size()
		# Petite fenêtre : les jauges de finances (salaires, puis trésorerie) s'effacent plutôt qu'un libellé coupé.
		while jauges.size() > 2 and jauges.any(func(j: Dictionary): return _largeur(str(j.libelle), 15, C.font(700)) > largeur):
			jauges.pop_back()
			largeur = (w - pad * 2 - ecart * (jauges.size() - 1)) / jauges.size()
		for i in jauges.size(): _jauge(parent, app, jauges[i], Rect2(pad + i * (largeur + ecart), 66, largeur, 86), jauges.size() > 3)
		return 156.0
	var colonnes := 2
	var lignes := ceili(jauges.size() / 2.0)
	var largeur2 := (w - pad * 2 - ecart) / colonnes
	var haut := minf(120.0, (h - 76 - 16 - ecart * (lignes - 1)) / lignes)
	for i in jauges.size():
		_jauge(parent, app, jauges[i], Rect2(pad + (i % colonnes) * (largeur2 + ecart), 72 + (i / colonnes) * (haut + ecart), largeur2, haut), false)
	return 72 + lignes * (haut + ecart)

## Jauges disponibles : {id, libelle, valeur, suffixe, part (0-1 ou -1 sans jauge), couleur, repere (0-1 ou -1), aide, route}.
static func _jauges(model: Dictionary) -> Array:
	var sortie: Array = []
	var rows: Array = []
	for league: Dictionary in model.get("leagues", []):
		if league.get("id") == model.get("meta", {}).get("leagueId"): rows = league.get("rows", [])
	var objectif := Groupe.objective_status(model, rows)
	if not objectif.is_empty():
		var taille := maxi(rows.size(), int(objectif.target))
		var ton := str(objectif.get("tone", "muted"))
		var couleur: Color = {"good": Charte.GAIN, "warn": Charte.INTENSIF, "bad": Charte.PERTE}.get(ton, Charte.IVOIRE_3)
		var rang: Variant = objectif.get("rank")
		var part := -1.0
		var repere := -1.0
		if rang != null and taille > 1:
			part = clampf(float(taille - int(rang) + 1) / taille, 0.0, 1.0)
			repere = clampf(float(taille - int(objectif.target) + 1) / taille, 0.0, 1.0)
		# Verdict définitif (Atteint, Manqué, Non vérifié) : dans le libellé comme dans l'infobulle.
		var libelle := "Objectif · %s" % str(objectif.trend) if str(objectif.trend) in ["Atteint", "Manqué", "Non vérifié"] else "OBJECTIF DU CONSEIL"
		sortie.append({"id": "OfficeSeasonObjective", "libelle": libelle, "valeur": str(objectif.label), "suffixe": ("· " + G.n(rang) + ("er" if G.n(rang) == "1" else "e")) if rang != null else "",
			"part": part, "repere": repere, "couleur": couleur, "aide": "Objectif du conseil : %s · %s" % [objectif.label, objectif.trend], "route": "Club"})
	var meta: Dictionary = model.get("meta", {})
	if meta.get("trust") is float or meta.get("trust") is int:
		var confiance := clampf(float(meta.trust), 0.0, 100.0)
		sortie.append({"id": "OfficeSeasonTrust", "libelle": "CONSEIL", "valeur": G.n(roundi(confiance)), "suffixe": "/ 100", "part": confiance / 100.0, "repere": -1.0,
			"couleur": Charte.CONFIANCE, "aide": "Confiance du conseil", "route": "Club"})
	var strategie: Variant = model.get("clubLife", {}).get("clubStrategy", {})
	var finance: Dictionary = preload("res://ui/immersive08/projection.gd").finance_affichee(model, strategie.get("finance", {}) if strategie is Dictionary and strategie.get("finance") is Dictionary else {})
	var caisse: Variant = model.get("club", {}).get("cash", finance.get("cash"))
	if caisse is float or caisse is int:
		sortie.append({"id": "OfficeSeasonCash", "libelle": "TRÉSORERIE", "valeur": _court(float(caisse)), "suffixe": "", "part": -1.0, "repere": -1.0,
			"couleur": Charte.GAIN if float(caisse) >= 0.0 else Charte.PERTE, "aide": "Trésorerie : " + G.euros(caisse), "route": "Finances"})
	var salaires: Variant = finance.get("weeklyWages")
	if not (salaires is float or salaires is int):
		var paie := P.payroll(model)
		salaires = paie.charge_weekly if float(paie.charge_weekly) > 0.0 else null
	if salaires is float or salaires is int:
		var revenus: Variant = finance.get("weeklyIncome")
		var part := -1.0
		var couleur := Charte.INTENSIF
		var aide := "Salaires de la semaine : " + G.euros(salaires)
		if (revenus is float or revenus is int) and float(revenus) > 0.0:
			var ratio := float(salaires) / float(revenus)
			part = clampf(ratio, 0.0, 1.0)
			couleur = Charte.GAIN if ratio <= .7 else Charte.INTENSIF if ratio <= 1.0 else Charte.PERTE
			aide += " · revenus : " + G.euros(revenus)
		sortie.append({"id": "OfficeSeasonPayroll", "libelle": preload("res://ui/libelles_finance.gd").intitule_hebdo("masse_totale" if finance.has("budget") else "salaires_joueurs").to_upper(), "valeur": _court(float(salaires)), "suffixe": "", "part": part, "repere": -1.0,
			"couleur": couleur, "aide": aide, "route": "Finances"})
	return sortie

## Une jauge : libellé coloré, chiffre en Anton, jauge (si une part existe) ; toute la zone ouvre l'écran concerné.
static func _jauge(parent: Control, app: Control, j: Dictionary, zone: Rect2, serree: bool) -> void:
	var couleur: Color = j.couleur
	var debut := parent.get_child_count()
	var x := zone.position.x
	var y := zone.position.y
	var l := zone.size.x
	D.text(parent, x, y + 16, str(j.libelle), 15 if serree else 16, couleur, 700, l)
	var taille := 34 if serree else 40
	var valeur := Label.new()
	valeur.text = str(j.valeur)
	valeur.add_theme_font_override("font", Charte.TITRE_FICHE)
	var pixels := maxi(C.plancher, C.px(taille))
	while pixels > 12 and Charte.TITRE_FICHE.get_string_size(valeur.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > C.px(l * (.62 if not str(j.suffixe).is_empty() else 1.0)): pixels -= 1
	valeur.add_theme_font_size_override("font_size", pixels)
	valeur.add_theme_color_override("font_color", Charte.IVOIRE)
	valeur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(valeur)
	var base := y + (56 if serree else 64)
	valeur.position = Vector2(C.px(x), C.px(base) - Charte.TITRE_FICHE.get_ascent(pixels))
	var large := Charte.TITRE_FICHE.get_string_size(valeur.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	valeur.size = Vector2(large + 2, Charte.TITRE_FICHE.get_height(pixels))
	# L'objectif du conseil garde son nom historique (lu par les tests et l'accessibilité) : il n'est plus qu'ici.
	valeur.name = "OfficeBoardObjective" if str(j.id) == "OfficeSeasonObjective" else str(j.id) + "Value"
	valeur.tooltip_text = str(j.aide)
	if not str(j.suffixe).is_empty():
		D.text(parent, x + large / C.density + 8, base - 2, str(j.suffixe), 17, Charte.IVOIRE_2, 700, maxf(20, l - large / C.density - 8))
	var part := float(j.part)
	if part >= 0.0:
		var rail := Rect2(x, base + 10, l, 8)
		D.bar(parent, rail, part * 100.0, couleur)
		var repere := float(j.repere)
		if repere >= 0.0: D.rect(parent, Rect2(x + l * repere - 1.5, base + 6, 3, 16), Charte.IVOIRE)
	var bouton := Link.styled_button(parent, Rect2(x - 6, y - 4, l + 12, zone.size.y + 4), "", 20, Charte.IVOIRE, str(j.id))
	bouton.tooltip_text = str(j.aide)
	bouton.accessibility_name = str(j.aide)
	var route := str(j.route)
	bouton.pressed.connect(func():
		if app.has_method("_navigate"): app._navigate(route))
	# Choix de Léo (02/12/2026) : quand la bulle ouverte de Gabi ne tient toujours pas (1280 × 720, message long), la
	# tuile s'efface pendant qu'il parle (coach_socle.gd) et revient à la fermeture ; le titre SAISON et « Mon carnet » restent.
	for i in range(debut, parent.get_child_count()): parent.get_child(i).set_meta("gabi_efface_saison", true)

## « 612 k€ », « 1,94 M€ » (montants de jeu, arrondis pour la jauge ; le détail est dans l'infobulle).
static func _court(v: float) -> String:
	var a := absf(v)
	var signe := "−" if v < 0.0 else ""
	if a >= 1000000.0: return signe + ("%s M€" % String.num(a / 1000000.0, 2).rstrip("0").rstrip(".")).replace(".", ",")
	if a >= 1000.0: return signe + "%d k€" % roundi(a / 1000.0)
	return signe + "%d €" % roundi(a)
