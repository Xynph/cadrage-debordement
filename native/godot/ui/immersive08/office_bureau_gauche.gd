extends "res://ui/immersive08/office_bureau_socle.gd"
## Bureau C2, colonne de gauche : MESSAGES essentiels (à répondre d'abord ; le total mène à la Réception),
## ACTUALITÉS (la revue de presse du jeu), BUDGET (caisse, enveloppe de transferts, salaires de la semaine).

const LF = preload("res://ui/libelles_finance.gd")
const SalaryDisplay = preload("res://ui/salary_display.gd")
const Revue = preload("res://ui/immersive08/revue_de_presse_donnees.gd")
const Actus = preload("res://ui/immersive08/dans_le_monde_actus.gd")

# ---------------------------------------------------------------------------------------------------------
# Messages
# ---------------------------------------------------------------------------------------------------------

static func pas_message() -> float:
	return atteinte(maxf(74.0, lh(16, 600) + lh(20, 800) + 18.0))

static func _messages(card: Panel, app: Control, w: float, h: float, donnees: Dictionary) -> void:
	var reception: Script = load("res://ui/immersive08/reception_canvas.gd")
	var Messages: Script = load("res://ui/immersive08/reception_messages.gd")
	var liste: Array = donnees.get("liste", [])
	var y := tete_h()
	if liste.is_empty():
		_t(card, 24, y + 40, TIRET, 22, Charte.IVOIRE_3)
		return
	var pas_m := pas_message()
	var nombre := mini(liste.size(), int((h - y - 6.0) / pas_m))
	var a_faire: Array = donnees.get("a_faire", [])
	var Bas: Script = load("res://ui/immersive08/office_rangee_basse.gd")
	for i in nombre:
		var m: Dictionary = liste[i]
		var rang := str(i + 1)
		var titre := str(m.get("subject", m.get("pack_subject", _objet(reception, str(m.get("text", "")), w - 116.0 - (lw(str(m.get("hour", "")).substr(0, 5), 15, 600) + 4.0)))))
		var service := str(reception._service(m))
		var expediteur := str(reception._sender(app, m))
		var teinte: Color = Messages.couleur(service) if Messages != null else Charte.IVOIRE_2
		var urgent := a_faire.has(m)
		var ry := y + i * pas_m
		if i > 0: D.line(card, Vector2(16, ry), Vector2(w - 16, ry), Color(Charte.FILET, .7))
		_ligne(card, Rect2(8, ry + 1, w - 16, pas_m - 2), open_message.bind(app, str(m.id)), "OfficeJournalMessage" + rang, expediteur + " · " + titre)
		if urgent: D.rect(card, Rect2(10, ry + 8, 4, pas_m - 16), ROUGE, 2).name = "OfficeJournalAFaire" + rang
		var cote := minf(46.0, pas_m - 18.0)
		_expediteur(card, app, m, Rect2(24, ry + (pas_m - cote) / 2.0, cote, cote), teinte, service)
		var x := 24.0 + cote + 12.0
		var droite := w - 24.0
		# Lettre « XV de la journée / de la saison » : sa vignette cliquable ouvre le XV type ; le texte lui laisse sa place.
		var vw := minf(96.0, (pas_m - 14.0) * 1.5)
		var vignette: Button = Bas._vignette_xv(app, str(m.get("text", "")), Rect2(w - 16.0 - vw, ry + 7.0, vw, pas_m - 14.0)) if Bas != null else null
		if vignette != null:
			card.add_child(vignette)
			droite = w - 16.0 - vw - 10.0
		var heure := str(m.get("hour", ""))
		if heure.length() > 5: heure = heure.substr(0, 5)
		var heure_w := lw(heure, 15, 600) + 4.0 if not heure.is_empty() else 0.0
		var haut := ry + (pas_m - lh(16, 600) - lh(20, 800)) / 2.0
		var b1 := haut + asc(16, 600)
		var b2 := haut + lh(16, 600) + asc(20, 800)
		if not heure.is_empty(): _t(card, droite, b1, heure, 15, Charte.IVOIRE_3, 600, heure_w, HORIZONTAL_ALIGNMENT_RIGHT)
		# Objet trop long pour une ligne : il prend les deux lignes (l'expéditeur reste sur son visage et dans l'infobulle),
		# jamais coupé ; au-delà de deux lignes seulement, la coupe de secours.
		if lw(titre, 20, 800) > droite - x and lignes_titre(titre, 18, droite - heure_w - 10.0 - x) <= 2:
			var long := _t(card, x, ry + (pas_m - 2.0 * lh(18)) / 2.0 + asc(18), titre, 18, Charte.IVOIRE, 700, 0.0)
			long.name = "OfficeJournalTitre" + rang
			long.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			long.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			long.max_lines_visible = 2
			long.size = Vector2(C.px(droite - heure_w - 10.0 - x), long.get_theme_font("font").get_height(long.get_theme_font_size("font_size")) * 2.0)
			continue
		var pastille := "À répondre" if urgent else service
		var pastille_w := R.largeur(pastille, 14) + 24.0
		var nom_w := lw(expediteur, 16, 600) + 4.0
		var place := droite - heure_w - 10.0 - x
		var avec_pastille := not pastille.is_empty() and U.fold(pastille) != U.fold(expediteur) and nom_w + 10.0 + pastille_w <= place
		_t(card, x, b1, expediteur, 16, Charte.IVOIRE_2, 600, minf(nom_w, place))
		if avec_pastille: R.pastille(card, x + nom_w + 10.0, b1, pastille, ROUGE if urgent else teinte, "", "OfficeJournalCategory" + rang, 14)
		var objet := _t(card, x, b2, titre, 20, Charte.IVOIRE, 800, droite - x)
		objet.name = "OfficeJournalTitre" + rang

# ---------------------------------------------------------------------------------------------------------
# Actualités (revue de presse du jeu)
# ---------------------------------------------------------------------------------------------------------

static func articles(model: Dictionary) -> Array:
	if not Revue.disponible(model): return []
	var numero: Dictionary = Revue.numero(model)
	return numero.get("ordre", []) if numero.get("ordre") is Array else []

static func pas_actu() -> float:
	return atteinte(maxf(62.0, maxf(lh(19, 700) + lh(15, 500), 2.0 * lh(19, 700)) + 12.0))

## Objet d'un courrier sans objet propre : l'objet de la Réception, sauf s'il est coupé à 70 signes par « … » ; la première
## phrase entière le remplace alors (deux lignes dans le Bureau), et la coupe de secours ne vient qu'au-delà.
static func _objet(reception: Variant, texte: String, place: float) -> String:
	var objet := str(reception._subject(texte))
	if not objet.ends_with("…"): return objet
	var fin := texte.find(". ")
	var phrase := (texte.left(fin) if fin > 0 else texte).strip_edges().trim_suffix(".")
	# Phrase trop longue même sur deux lignes (petite fenêtre) : elle s'arrête à sa dernière articulation qui tient.
	while lignes_titre(phrase, 18, place) > 2:
		var coupe := maxi(phrase.rfind(", "), phrase.rfind(" : "))
		if coupe < 8: coupe = phrase.rfind(" pour ")
		if coupe < 8: return objet
		phrase = phrase.left(coupe)
	return phrase

## Nombre de lignes d'un titre au corps `u` dans `largeur` (unités), coupé aux mots.
static func lignes_titre(texte: String, u: float, largeur: float) -> int:
	var paragraphe := TextParagraph.new()
	paragraphe.add_string(texte, C.font(700), maxi(C.plancher, C.px(u)))
	paragraphe.width = C.px(largeur)
	paragraphe.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	return paragraphe.get_line_count()

static func ouvrir_revue(app: Control) -> void:
	load("res://ui/immersive08/revue_de_presse.gd").preparer_arrivee(app, [])
	app._navigate("Classements")

static func _actualites(card: Panel, app: Control, w: float, h: float, liste: Array) -> void:
	var y := tete_h()
	var pas_a := pas_actu()
	var largeur_titre := w - 48.0
	var lisibles: Array = liste.filter(func(a: Dictionary): return lignes_titre(str(a.get("titre", "")), 19, largeur_titre) <= 2)
	var nombre := mini(lisibles.size(), int((h - y - 4.0) / pas_a))
	for i in nombre:
		var a: Dictionary = lisibles[i]
		var ry := y + i * pas_a
		var titre := str(a.get("titre", ""))
		if i > 0: D.line(card, Vector2(16, ry), Vector2(w - 16, ry), Color(Charte.FILET, .7))
		_ligne(card, Rect2(8, ry + 1, w - 16, pas_a - 2), ouvrir_revue.bind(app), "OfficeActu%d" % (i + 1), titre)
		var x := 24.0
		var texture: Texture2D = Actus.texture(str(a.get("image", ""))) if a.has("image") else null
		var vh := minf(pas_a - 14.0, 56.0)
		var vw := vh * 1.55
		# Titre entier avant tout : la vignette s'efface s'il ne tient plus sur une ligne, puis le titre passe sur deux
		# lignes (sans sous-titre) ; jamais de titre coupé.
		var un_avec := lw(titre, 19) <= w - 24 - x - vw - 12.0
		var un_sans := lw(titre, 19) <= w - 24 - x
		if texture != null and un_avec and _vignette_photo(card, texture, Rect2(x, ry + (pas_a - vh) / 2.0, vw, vh)): x += vw + 12.0
		if not un_avec and not un_sans:
			var titre_l := _t(card, x, ry + (pas_a - 2.0 * lh(19)) / 2.0 + asc(19), titre, 19, Charte.IVOIRE, 700, 0.0)
			titre_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			titre_l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			titre_l.max_lines_visible = 2
			titre_l.size = Vector2(C.px(w - 24 - x), titre_l.get_theme_font("font").get_height(titre_l.get_theme_font_size("font_size")) * 2.0)
			continue
		var b1 := ry + (pas_a - lh(19) - lh(15, 500)) / 2.0 + asc(19)
		_t(card, x, b1, titre, 19, Charte.IVOIRE, 700, w - 24 - x)
		var rubrique := str(a.get("rubrique", "")).to_lower()
		if not rubrique.is_empty(): rubrique = rubrique.left(1).to_upper() + rubrique.substr(1)
		var sous := " · ".join([rubrique, Revue.date_courte(str(a.get("date", "")))].filter(func(t: String): return not t.is_empty()))
		_t(card, x, b1 - asc(19) + lh(19) + asc(15, 500), sous, 15, Charte.IVOIRE_3, 500, w - 24 - x)

# ---------------------------------------------------------------------------------------------------------
# Budget
# ---------------------------------------------------------------------------------------------------------

static func court(v: float) -> String:
	var a := absf(v)
	var signe := "−" if v < 0.0 else ""
	if a >= 1000000.0: return signe + ("%s M€" % String.num(a / 1000000.0, 2).rstrip("0").rstrip(".")).replace(".", ",")
	if a >= 1000.0: return signe + "%d k€" % roundi(a / 1000.0)
	return signe + "%d €" % roundi(a)

## [libellé, valeur, couleur] des lignes du budget (seulement ce que le moteur donne).
static func lignes_budget(model: Dictionary) -> Array:
	var sortie: Array = []
	var finance: Dictionary = model.get("finance", {}) if model.get("finance") is Dictionary else {}
	var caisse: Variant = finance.get("cash", model.get("club", {}).get("cash"))
	if _num(caisse): sortie.append([LF.libelle("tresorerie"), court(float(caisse)), VERT if float(caisse) >= 0.0 else ROUGE])
	var enveloppe: Variant = finance.get("transferBudget")
	if enveloppe is Dictionary and bool(enveloppe.get("actif", true)) and _num(enveloppe.get("disponible")):
		sortie.append([LF.libelle("budget_transferts"), court(float(enveloppe.disponible)), Charte.IVOIRE])
	var paie := P.payroll(model)
	if float(paie.paid_weekly) > 0.0: sortie.append([LF.intitule("salaires_joueurs"), court(LF.paie_periode(paie, "paid")), ORANGE])
	return sortie

static func pas_budget() -> float:
	return atteinte(maxf(36.0, lh(19) + 8.0))

static func _budget(card: Panel, app: Control, w: float, h: float, lignes: Array) -> void:
	var y := tete_h()
	var pas_b := pas_budget()
	var nombre := mini(lignes.size(), int((h - y - 4.0) / pas_b))
	for i in nombre:
		var l: Array = lignes[i]
		var ry := y + i * pas_b
		_ligne(card, Rect2(8, ry, w - 16, pas_b), func(): app._navigate("Finances"), "OfficeBudget%d" % (i + 1), "%s : %s" % [l[0], l[1]])
		var base := ry + (pas_b - lh(19)) / 2.0 + asc(19)
		var valeur_w := lw(str(l[1]), 20, 800) + 4.0
		_t(card, w - 24, base, str(l[1]), 20, l[2], 800, valeur_w, HORIZONTAL_ALIGNMENT_RIGHT)
		_t(card, 24, base, str(l[0]), 19, Charte.IVOIRE_2, 700, w - 50 - valeur_w)
