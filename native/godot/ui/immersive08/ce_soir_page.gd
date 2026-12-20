extends "res://ui/immersive08/office_canvas.gd"
## « Ce soir » : fin de journée après un match, DANS la coque du jeu (barre latérale, barre haute, CONTINUER = seul doré).
## Prolonge le Bureau : mêmes blocs titrés (`_bloc`), mêmes composants (classement, prochain adversaire, meilleurs joueurs,
## écussons, portraits, pastilles V/N/D). Contenu : `model.ceSoir` (native/engine/ce-soir.cjs). Aucun mot écrit ici.
## Mise en page choisie par Léo (19/12/2026) : « Effectif de la soirée » (score, Gabi, tableau des joueurs ; à droite ensuite et calendrier).

const PORTRAIT_GABI = preload("res://guide/coach_portrait.gd")

static func donnees(app: Control) -> Dictionary:
	var ce: Variant = app.model.get("ceSoir")
	return ce if ce is Dictionary and bool(ce.get("afficher", false)) else {}

static func build(app: Control) -> Control:
	var page := Control.new()
	page.name = "CeSoir"
	C.fill(page, true)
	var place := _place_estimee(app)
	_composer_soir(page, app, place)
	var scroll: Variant = app.get("body_scroll")
	if scroll is ScrollContainer:
		var page_faible: WeakRef = weakref(page)
		var ajuster := func():
			var cible := page_faible.get_ref() as Control
			if cible == null or cible.get_meta("place_mesuree", false) or not is_instance_valid(scroll): return
			var mesure := Vector2(scroll.size) / maxf(.1, C.density)
			if mesure.y < 200.0: return
			cible.set_meta("place_mesuree", true)
			_PLACES[_cle_place(app)] = mesure.y
			if mesure.y < place.y - 1.0 or mesure.y > place.y + 24.0:
				for enfant in cible.get_children():
					cible.remove_child(enfant)
					enfant.queue_free()
				_composer_soir(cible, app, mesure)
		scroll.resized.connect(ajuster, CONNECT_DEFERRED)
		page.tree_exiting.connect(func(): if is_instance_valid(scroll) and scroll.resized.is_connected(ajuster): scroll.resized.disconnect(ajuster))
	return page

# ── Lecture ────────────────────────────────────────────────────────────────────────────────────────

static func _dernier_match(model: Dictionary, ce: Dictionary) -> Dictionary:
	var date := str(ce.get("resultat", {}).get("date", ""))
	var calendrier: Array = model.get("calendar", [])
	for i in range(calendrier.size() - 1, -1, -1):
		var f: Variant = calendrier[i]
		if f is Dictionary and bool(f.get("played", false)) and str(f.get("date", "")) == date and f.get("home") is Dictionary and f.get("away") is Dictionary:
			var id: Variant = model.get("club", {}).get("id")
			if f.home.get("id") == id or f.away.get("id") == id: return f
	return {}

static func _lettre_ce(ce: Dictionary) -> String:
	return {"victoire": "V", "nul": "N", "defaite": "D"}.get(str(ce.get("resultat", {}).get("issue", "")), "N")

static func _club_adverse(model: Dictionary, f: Dictionary) -> Dictionary:
	var id: Variant = model.get("club", {}).get("id")
	return f.away if f.get("home", {}).get("id") == id else f.home

static func _etapes(f: Dictionary) -> String:
	return str(f.get("label", "")).replace(" · ", " · ")

# ── Blocs propres à « Ce soir » ─────────────────────────────────────────────────────────────────────

## Bannière du score : écussons, score en Anton, pastille V/N/D, compétition.
static func _score(card: Panel, app: Control, w: float, y: float, h: float, ce: Dictionary, f: Dictionary, grand: bool = true) -> void:
	var nous: Dictionary = app.model.get("club", {})
	var eux := _club_adverse(app.model, f)
	var domicile: bool = f.get("home", {}).get("id") == nous.get("id")
	var ec := clampf(h * .42, 104.0, 140.0) if grand else 64.0
	var cy := y + 12.0
	var s: Dictionary = ce.get("resultat", {})
	var score := "%d – %d" % [int(s.get("pour", 0)), int(s.get("contre", 0))]
	var taille := roundi(ec * .95) if grand else 72
	var largeur_score := lw(score, taille, 800) + 24.0
	var cx := w / 2.0
	var xn := cx - largeur_score / 2.0 - 20.0 - ec
	var xe := cx + largeur_score / 2.0 + 20.0
	_ecusson_nu(card, nous, Rect2(xn, cy, ec, ec))
	_ecusson_nu(card, eux, Rect2(xe, cy, ec, ec))
	var a := _anton(card, cx, cy + ec * .86, score, taille, Charte.IVOIRE, largeur_score + 40, HORIZONTAL_ALIGNMENT_CENTER)
	a.name = "CeSoirScore"
	var bas := cy + ec + 14.0
	var nom_a := G.club_name(nous)
	var nom_b := G.club_name(eux)
	var nw_n := minf(lw(nom_a, 20, 800) + 12.0, w / 2.0 - 16.0)
	var nw_e := minf(lw(nom_b, 20, 800) + 12.0, w / 2.0 - 16.0)
	var cn := clampf(xn + ec / 2.0, nw_n / 2.0 + 10.0, w / 2.0 - nw_n / 2.0 - 6.0)
	var ce_x := clampf(xe + ec / 2.0, w / 2.0 + nw_e / 2.0 + 6.0, w - nw_e / 2.0 - 10.0)
	_t(card, cn, bas + asc(20, 800), nom_a, 20, Charte.IVOIRE, 800, nw_n, HORIZONTAL_ALIGNMENT_CENTER)
	_t(card, ce_x, bas + asc(20, 800), nom_b, 20, Charte.IVOIRE, 800, nw_e, HORIZONTAL_ALIGNMENT_CENTER)
	bas += lh(20, 800) + 8.0
	_pastille_pleine(card, cx - 15.0, bas, _lettre_ce(ce), 30.0)
	var etape := _etapes(f)
	if not etape.is_empty():
		var ew := minf(600.0, w - 24.0)
		_t(card, cx, bas + 30.0 + asc(16, 600) + 2.0, etape + " · " + (str(ce.get("libelles", {}).get("domicile", "")) if domicile else str(ce.get("libelles", {}).get("exterieur", ""))), 16, Charte.IVOIRE_3, 600, ew, HORIZONTAL_ALIGNMENT_CENTER)
	_ligne(card, Rect2(10, y, w - 20, h), func(): ouvrir_match(app, f), "CeSoirScoreAction", "Rencontre · " + score)

## Gabi : portrait rond, une ligne (sa voix), jamais un titre.
static func _gabi(card: Panel, w: float, y: float, ce: Dictionary, grand: bool = false) -> float:
	var d := 64.0 if grand else 52.0
	var rond := D.rect(card, Rect2(20, y, d, d), Charte.PANNEAU_2, 999)
	rond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var portrait := PORTRAIT_GABI.new()
	portrait.framing = "visage"
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.add_child(portrait)
	D.place(portrait, Rect2(0, 0, d, d))
	var texte := str(ce.get("gabi", {}).get("texte", ""))
	_t(card, 20.0 + d + 16.0, y + d / 2.0 + asc(24, 800) * .5, texte, 26 if grand else 22, Charte.IVOIRE, 800, w - 60.0 - d)
	return d

## « Ensuite » : écusson de l'adversaire, nom, date, ce qui charge le match (étiquettes), sortie douce.
static func _ensuite(card: Panel, app: Control, w: float, h: float, ce: Dictionary, sortie: bool = true) -> void:
	var p: Dictionary = ce.get("prochain", {}) if ce.get("prochain") is Dictionary else {}
	var y := tete_h() + 8.0
	if p.is_empty():
		_t(card, 20, y + 30.0, TIRET, 24, Charte.IVOIRE_3)
		return
	var next := prochain_match(app.model)
	var adv := adversaire_de(app.model, next) if not next.is_empty() else {}
	var ec := 68.0
	if not adv.is_empty():
		_blason_couleurs(card, adv, Rect2(20, y, ec, ec)).name = "CeSoirEcusson"
		_ligne(card, Rect2(10, y, w - 20, ec), func(): ouvrir_club(app, adv), "CeSoirAdversaire", str(p.get("adversaire", "")))
	var x := 20.0 + ec + 16.0
	_t(card, x, y + 8.0 + asc(30, 800), str(p.get("adversaire", "")), 30, Charte.IVOIRE, 800, w - x - 20.0)
	_t(card, x, y + 8.0 + lh(30, 800) + asc(18, 600) + 4.0, str(p.get("jour", "")) + " · " + (str(ce.get("libelles", {}).get("domicile", "")) if bool(p.get("domicile", true)) else str(ce.get("libelles", {}).get("exterieur", ""))), 18, Charte.IVOIRE_2, 600, w - x - 20.0)
	y += ec + 14.0
	var cx := 20.0
	for tag: Variant in p.get("charge", []):
		var mot := str(p.get("etiquettes", [])[p.charge.find(tag)]) if p.get("etiquettes") is Array and p.charge.find(tag) < p.etiquettes.size() else str(tag)
		if str(tag) == "derby":
			D.derby_chip(card, Rect2(cx, y, 110, 34)).mouse_filter = Control.MOUSE_FILTER_IGNORE
			cx += 122.0
		elif p.charge.find(tag) < 2:
			var chip := R.pastille(card, cx, y + 26.0, mot.to_upper(), Charte.DORE, "", "CeSoirEtiquette", 17)
			cx += chip.size.x + 10.0
	y += 46.0
	if sortie:
		var bh := 52.0
		var b := Button.new()
		b.name = "CeSoirArreter"
		b.text = str(ce.get("libelles", {}).get("arreter", "")).to_upper()
		b.flat = false
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", Charte.TITRE_GRAS)
		b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(20)))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(c, Charte.IVOIRE)
		b.add_theme_stylebox_override("normal", Charte.style_pilule(Color.TRANSPARENT, Color(Charte.IVOIRE, .5), 24, 8))
		b.add_theme_stylebox_override("hover", Charte.style_pilule(Charte.PANNEAU_2, Charte.IVOIRE, 24, 8))
		b.add_theme_stylebox_override("pressed", Charte.style_pilule(Charte.PANNEAU_3, Charte.IVOIRE, 24, 8))
		b.add_theme_stylebox_override("focus", Charte.style_pilule(Color.TRANSPARENT, Charte.DORE, 24, 8))
		card.add_child(b)
		D.place(b, Rect2(20, h - bh - 18.0, w - 40.0, bh))
		b.pressed.connect(func(): app._navigate("Accueil"))

## Tableau des joueurs du match (portrait, nom, poste, note), lignes cliquables.
static func _joueurs_soir(card: Panel, app: Control, w: float, h: float, ce: Dictionary) -> void:
	var liste: Array = _notes_soir(app)
	var pas := maxf(48.0, lh(18, 800) + 14.0)
	var y := tete_h()
	_t(card, 20, y + asc(14, 600) + 6.0, str(ce.get("libelles", {}).get("col_joueur", "")).to_upper(), 14, Charte.IVOIRE_3, 600, 200)
	_t(card, w * .55, y + asc(14, 600) + 6.0, str(ce.get("libelles", {}).get("col_poste", "")).to_upper(), 14, Charte.IVOIRE_3, 600, 200)
	_t(card, w - 20, y + asc(14, 600) + 6.0, str(ce.get("libelles", {}).get("col_note", "")).to_upper(), 14, Charte.IVOIRE_3, 600, 120, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 32.0
	var n := mini(liste.size(), int((h - y - 6.0) / pas))
	for i in n:
		var p: Dictionary = liste[i].p
		var ry := y + i * pas
		if i > 0: D.line(card, Vector2(16, ry), Vector2(w - 16, ry), Color(Charte.FILET, .7))
		_ligne(card, Rect2(10, ry + 1, w - 20, pas - 2), func(): ouvrir_joueur(app, str(p.id)), "CeSoirJoueur%d" % (i + 1), str(p.get("name", "")))
		var cote := minf(40.0, pas - 8.0)
		_portrait_cercle(card, Rect2(20, ry + (pas - cote) / 2.0, cote, cote), p)
		_t(card, 20.0 + cote + 14.0, ry + (pas - lh(18, 800)) / 2.0 + asc(18, 800), str(p.get("name", "")), 18, Charte.IVOIRE, 800, w * .55 - 90.0 - cote)
		_t(card, w * .55, ry + (pas - lh(16, 600)) / 2.0 + asc(16, 600), _poste_joueur(p, false), 16, Charte.IVOIRE_2, 600, w * .3)
		_note_match(card, Rect2(w - 20 - 60, ry + (pas - 32.0) / 2.0, 60, 32), float(liste[i].note))

## Notes du match qui vient de finir : gardées par l'application au moment de la fin de match (le direct est fermé
## quand « Ce soir » s'ouvre) ; jamais les notes d'un match précédent.
static func _notes_soir(app: Control) -> Array:
	var liste: Array = []
	var direct: Variant = app.get_meta("ce_soir_notes", {})
	for p: Variant in app.model.get("squad", []):
		if not p is Dictionary or not direct is Dictionary: continue
		var id := str(p.get("id", ""))
		if direct.get(id) is Dictionary and _num(direct[id].get("note")):
			liste.append({"p": p, "note": float(direct[id].note)})
	liste.sort_custom(func(a: Dictionary, b: Dictionary): return a.note > b.note)
	return liste

# ── Composition ────────────────────────────────────────────────────────────────────────────────────

static func _composer_soir(page: Control, app: Control, place: Vector2) -> void:
	var largeur := minf(PAGE_WIDTH, place.x)
	var hauteur := floorf(place.y)
	var layout: Control = app.root_content.get_node_or_null("ImmersiveLayout") if is_instance_valid(app.get("root_content")) else null
	Socle.echelle = (layout.scale.y if layout != null and layout.scale.y > 0.0 else 1.0) * .9736
	var plancher_avant := C.plancher
	C.plancher = maxi(12, ceili(12.0 / Socle.echelle - .02))
	var ce := donnees(app)
	if not ce.is_empty():
		_structure_c(page, app, largeur, hauteur, ce)
	C.plancher = plancher_avant
	page.custom_minimum_size = Vector2(largeur, hauteur) * C.density

static func _bloc_ce_soir(page: Control, app: Control, r: Rect2, ce: Dictionary) -> Panel:
	return _bloc(page, r, str(ce.get("libelles", {}).get("bloc_match", "")), "CeSoirBloc", "Calendrier", func(): app._navigate("Calendrier"), str(ce.get("sauvegarde", "")), Charte.V)

static func _bloc_resultat(page: Control, app: Control, r: Rect2, ce: Dictionary) -> void:
	var f := _dernier_match(app.model, ce)
	var card := _bloc_ce_soir(page, app, r, ce)
	var bandeau := r.size.y - tete_h() - 84.0
	if not f.is_empty(): _score(card, app, r.size.x, tete_h(), bandeau, ce, f, false)
	_gabi(card, r.size.x, minf(tete_h() + bandeau + 4.0, r.size.y - 76.0), ce, false)

## Hauteur juste du bloc « Ensuite » : tête, adversaire, étiquettes éventuelles, rang/forme, sortie.
static func _h_ensuite(app: Control, ce: Dictionary) -> float:
	var p: Dictionary = ce.get("prochain", {}) if ce.get("prochain") is Dictionary else {}
	var h := tete_h() + 8.0 + 68.0 + 14.0 + 46.0 + 52.0 + 18.0 + 6.0
	if p.is_empty(): return 200.0
	if p.get("charge", []).is_empty(): h -= 46.0
	return h

static func _structure_c(page: Control, app: Control, largeur: float, hauteur: float, ce: Dictionary) -> void:
	var wg := floorf((largeur - GAP) * .62)
	var wd := largeur - wg - GAP
	var haut := 330.0
	_bloc_resultat(page, app, Rect2(0, 0, wg, haut), ce)
	var th := hauteur - haut - GAP
	_joueurs_soir(_bloc(page, Rect2(0, haut + GAP, wg, th), str(ce.get("libelles", {}).get("bloc_joueurs", "")), "CeSoirJoueurs", "Effectif", func(): app._navigate("Effectif")), app, wg, th, ce)
	var he := _h_ensuite(app, ce)
	_ensuite(_bloc(page, Rect2(wg + GAP, 0, wd, he), str(ce.get("libelles", {}).get("bloc_ensuite", "")), "CeSoirEnsuite", "Calendrier", func(): app._navigate("Calendrier")), app, wd, he, ce)
	var ch := hauteur - he - GAP
	_calendrier(_bloc(page, Rect2(wg + GAP, he + GAP, wd, ch), str(ce.get("libelles", {}).get("bloc_calendrier", "")), "OfficeCalendar", "Saison", func(): app._navigate("Calendrier")), app, wd, ch)
