extends "res://ui/immersive08/squad_socle.gd"
## Écran Effectif : puces de filtre, recherche, menus Poste et « Filtres & tri » (découpe de squad_canvas.gd, sans changement).

# ---------------------------------------------------------------- puces, recherche, menus

## Retrait du mot dans une puce (px de coque) : resserré quand la rangée est trop juste.
var _retrait_puce := 17

func _compte_puce(id: String) -> int:
	var saison := int(app.model.get("meta", {}).get("season", 1))
	var n := 0
	for p: Variant in app.model.get("squad", []):
		if not p is Dictionary: continue
		match id:
			"tous": n += 1
			"avants": n += 1 if float(p.get("fam", 0)) <= 3 else 0
			"arrieres": n += 1 if float(p.get("fam", 0)) > 3 else 0
			"indisponibles": n += 0 if U.indisponibilite(p).is_empty() else 1
			"aptes": n += 1 if U.indisponibilite(p).is_empty() else 0
			"fin": n += 1 if p.get("contractEnd") != null and int(p.contractEnd) <= saison else 0
			"surveiller": n += 0 if U.watch_reason(p).is_empty() else 1
			"sous65", "sous85": n += 1 if U.indisponibilite(p) != "blesse" and float(p.get("condition", 100)) < (65.0 if id == "sous65" else 85.0) else 0
	return n

func _puce_active(id: String) -> bool:
	var famille := str(state.family)
	if id == "fin": return str(state.contract) == "Fin de saison"
	if id == "tous": return famille == "Tous" and str(state.contract) == "Tous"
	if str(state.contract) != "Tous": return false
	return famille == {"avants": "Avants", "arrieres": "Arrières", "indisponibles": "Indisponibles", "aptes": "Aptes", "surveiller": U.WATCH_FILTER, "sous65": "Sous 65", "sous85": "Sous 85"}.get(id, "?")

func _appliquer_puce(id: String) -> void:
	var etait_surveillance: bool = state.family == U.WATCH_FILTER
	state.family = "Tous"
	state.contract = "Tous"
	if id != "fin": state.family = {"avants": "Avants", "arrieres": "Arrières", "indisponibles": "Indisponibles", "aptes": "Aptes", "surveiller": U.WATCH_FILTER, "sous65": "Sous 65", "sous85": "Sous 85"}.get(id, "Tous")
	else: state.contract = "Fin de saison"
	app.roster_filter = state.family
	state.scroll = 0
	# Onglet sans tableau (Contrats, Planificateur) : retour à la liste, le filtre posé (comme la tuile « Niveau »).
	if rows == null:
		state.immersive_tab = 0
		state.focus = {"aptes": "EffectifTuileAptes", "indisponibles": "EffectifTuileIndisponibles", "fin": "EffectifTuileContrats"}.get(id, "")
		app._render(false)
		return
	if etait_surveillance != (state.family == U.WATCH_FILTER):
		state.focus = "RosterChip_" + id
		app._render(false)
	else:
		_refresh(false)
		_styler_puces()

func _styler_puces() -> void:
	for action: String in _marques_tuiles:
		(_marques_tuiles[action] as Node2D).visible = _tuile_active(action)
	for id: String in _puces:
		var puce: Button = _puces[id].bouton
		var active := _puce_active(id)
		# Charte §7.1 : puce de filtre en pilule ; active = aplat crème, texte PANNEAU ; inactive = contour FILET.
		var fond := _plat(Charte.IVOIRE if active else Color.TRANSPARENT, Color.TRANSPARENT if active else Charte.FILET, 0 if active else 1, Charte.RAYON_PILULE)
		fond.content_margin_left = C.px(_retrait_puce)
		puce.add_theme_stylebox_override("normal", fond)
		var survol := _plat(Charte.IVOIRE if active else Charte.PANNEAU_2, Color.TRANSPARENT if active else Charte.IVOIRE_3, 0 if active else 1, Charte.RAYON_PILULE)
		survol.content_margin_left = C.px(_retrait_puce)
		puce.add_theme_stylebox_override("hover", survol)
		var appui := _plat(Charte.IVOIRE if active else Charte.PANNEAU_3, Color.TRANSPARENT if active else Charte.FILET, 0 if active else 1, Charte.RAYON_PILULE)
		appui.content_margin_left = C.px(_retrait_puce)
		puce.add_theme_stylebox_override("pressed", appui)
		var focus := _plat(Color.TRANSPARENT, Charte.IVOIRE, 2, Charte.RAYON_PILULE)
		focus.set_expand_margin_all(2)
		puce.add_theme_stylebox_override("focus", focus)
		for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: puce.add_theme_color_override(cle, Charte.PANNEAU if active else Charte.IVOIRE_2)
		(_puces[id].compte as Label).add_theme_color_override("font_color", Charte.PANNEAU if active else C.MUTED)
		_puces[id].marque.visible = false
		puce.accessibility_name = "%s, %d%s" % [_puces[id].texte, _puces[id].nombre, " · actif" if active else ""]

func _filtres() -> void:
	var y := Y_FILTRES
	var recherche := LineEdit.new()
	recherche.name = "RosterSearch"
	recherche.placeholder_text = "Rechercher un joueur…"
	recherche.text = str(state.search)
	recherche.clear_button_enabled = true
	recherche.accessibility_name = "Rechercher un joueur par nom ou poste"
	recherche.add_theme_font_override("font", C.BODY)
	recherche.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(19)))
	recherche.add_theme_constant_override("minimum_character_width", 1)  # la place est comptée par la rangée, jamais agrandie par le corps du texte
	recherche.add_theme_color_override("font_color", Charte.IVOIRE)
	recherche.add_theme_color_override("font_placeholder_color", Charte.IVOIRE_2)
	var champ := _plat(Charte.PANNEAU_2, Charte.FILET, 1, Charte.RAYON_PILULE)
	champ.content_margin_left = C.px(46)
	champ.content_margin_right = C.px(60)
	recherche.add_theme_stylebox_override("normal", champ)
	var champ_actif := _plat(Charte.PANNEAU_3, Charte.IVOIRE, 1, Charte.RAYON_PILULE)
	champ_actif.content_margin_left = C.px(46)
	champ_actif.content_margin_right = C.px(60)
	recherche.add_theme_stylebox_override("focus", champ_actif)
	add_child(recherche)
	# Colonne de panneaux dépliée : la rangée tient dans la largeur restante (recherche et menu Poste plus étroits).
	var l_rech := 440.0 if _lt > 2000.0 else 300.0
	var l_poste := 330.0 if _lt > 2000.0 else 250.0
	var definitions := [["tous", "Tous"], ["avants", "Avants"], ["arrieres", "Arrières"], ["indisponibles", "Indisponibles"], ["fin", "Fin de contrat"], ["surveiller", "À surveiller"]]
	if str(state.family) == "Aptes": definitions.append(["aptes", "Aptes"])
	if str(state.family) in U.SEUILS_FORME: definitions.append([str(state.family).replace(" ", "").to_lower(), str(state.family)])
	# Petite fenêtre (1366 × 768) : les puces gardent leur largeur, la recherche et le menu Poste rétrécissent pour ne rien chevaucher.
	var l_filtres := _largeur("Filtres & tri", 19) + 22.0 + 40.0
	var l_mots := 0.0
	for definition: Array in definitions: l_mots += _largeur(str(definition[1]), 19) + _largeur(str(_compte_puce(str(definition[0]))), 19)
	var hors_puces := _lt - 2.0 * Bandeau.MARGE - l_filtres - 20.0 - 24.0 - 12.0
	var libre := hors_puces - l_mots - definitions.size() * (34.0 + 12.0) - (definitions.size() - 1) * 8.0
	# Rangée trop juste pour écrire en entier (12 px réels en 1280 × 720) : puces et marges resserrées, sans la touche
	# « / » (le pied d'écran donne le raccourci) ni « … un joueur ».
	var serre := libre < _largeur("Rechercher un joueur…", 19) + 110.0 + _largeur("Poste : Tous", 19) + 80.0
	_retrait_puce = 12 if serre else 17
	var ecart_nombre := 6.0 if serre else 12.0
	# Puces serrées : 7 unités (3 px réels au moins en 1280 × 720), reprises sur l'écart après la recherche.
	var ecart_puces := 7.0 if serre else 8.0
	var ecart_recherche := 14.0 if serre else 24.0
	var marge_champ := 12 if serre else 18
	if serre:
		libre = hors_puces + 24.0 - ecart_recherche - l_mots - definitions.size() * (2.0 * _retrait_puce + ecart_nombre) - (definitions.size() - 1) * ecart_puces
		recherche.placeholder_text = "Rechercher"
		for etat: StyleBoxFlat in [champ, champ_actif]:
			etat.content_margin_left = C.px(40)
			etat.content_margin_right = C.px(12)
		l_rech = _largeur("Rechercher", 19) + 40.0 + 14.0 + 6.0
		l_poste = maxf(_largeur("Poste : Tous", 19) + 2.0 * marge_champ + 44.0, libre - l_rech)
	elif l_rech + l_poste > libre:
		var reduction := maxf(libre, 330.0) / (l_rech + l_poste)
		l_rech = maxf(170.0, floorf(l_rech * reduction))
		l_poste = maxf(150.0, floorf(l_poste * reduction))
	D.place(recherche, C.reach_rect(Rect2(_x0 + Bandeau.MARGE, y, l_rech, 42)))
	var loupe := C.icon("search", 21, Charte.IVOIRE_2)
	loupe.name = "RosterSearchGlyph"
	recherche.add_child(loupe)
	D.place(loupe, Rect2(14, 10, 21, 21))
	if not serre:
		var touche := D.text(recherche, l_rech - 26.0, 28, "/", 19, C.MUTED, 700, 28, HORIZONTAL_ALIGNMENT_RIGHT)
		touche.name = "RosterSearchKey"
	recherche.text_changed.connect(func(valeur: String): state.search = valeur; state.scroll = 0; _refresh(false))
	var x := _x0 + Bandeau.MARGE + l_rech + ecart_recherche
	for definition: Array in definitions:
		var id: String = definition[0]
		var texte: String = definition[1]
		var nombre := _compte_puce(id)
		var l_texte := _largeur(texte, 19)
		var l_nombre := _largeur(str(nombre), 19)
		var largeur := 2.0 * _retrait_puce + l_texte + ecart_nombre + l_nombre
		var bouton := _lien(self, Rect2(x, y, largeur, 42), texte, _appliquer_puce.bind(id), "RosterChip_" + id, Charte.IVOIRE_2, 19.0)
		bouton.tooltip_text = ""
		var compte := D.text(bouton, _retrait_puce + l_texte + ecart_nombre, 28, str(nombre), 19, C.MUTED, 600, l_nombre + 4)
		compte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var marque := _marqueur(bouton, Rect2(0, 0, 5, 42))
		_puces[id] = {"bouton": bouton, "marque": marque, "compte": compte, "texte": texte, "nombre": nombre}
		x += largeur + ecart_puces
	_styler_puces()
	# À droite : menu Poste et Filtres & tri (menus déroulants, pas de fenêtre).
	var largeur_filtres := l_filtres
	var filtres := MenuButton.new()
	filtres.name = "RosterMoreFilters"
	filtres.text = "Filtres & tri"
	filtres.flat = false
	filtres.focus_mode = Control.FOCUS_ALL
	filtres.icon = C.icon_texture("settings", Charte.IVOIRE)
	filtres.expand_icon = true
	C.style_bouton_lien(filtres, 19)
	filtres.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	filtres.add_theme_constant_override("icon_max_width", C.px(22))
	filtres.add_theme_constant_override("h_separation", C.px(8))
	add_child(filtres)
	D.place(filtres, C.reach_rect(Rect2(LARGEUR - Bandeau.MARGE - largeur_filtres, y, largeur_filtres, 42)))
	var menu := filtres.get_popup()
	menu.name = "RosterFiltersMenu"
	menu.about_to_popup.connect(_remplir_menu.bind(menu))
	menu.id_pressed.connect(_choix_menu)
	var poste := OptionButton.new()
	poste.name = "RosterPosition"
	poste.fit_to_longest_item = false
	poste.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	poste.tooltip_text = "Filtrer par poste"
	poste.add_theme_font_override("font", C.BODY)
	poste.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(19)))
	for nom: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		poste.add_theme_color_override(nom, Charte.IVOIRE)
	poste.add_theme_stylebox_override("normal", _champ(Charte.PANNEAU_2, Charte.FILET))
	poste.add_theme_stylebox_override("hover", _champ(Charte.PANNEAU_3, Charte.IVOIRE_3))
	poste.add_theme_stylebox_override("pressed", _champ(Charte.PANNEAU_3, Charte.IVOIRE_3))
	poste.add_theme_stylebox_override("focus", _champ(Charte.PANNEAU_2, Charte.IVOIRE))
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var boite := poste.get_theme_stylebox(etat) as StyleBoxFlat
		boite.content_margin_left = C.px(marge_champ)
		boite.content_margin_right = C.px(marge_champ)
	var valeurs: Array = app.SquadViews._positions(app.model.get("squad", []))
	for valeur in valeurs: poste.add_item("Poste : " + str(valeur))
	poste.select(maxi(0, valeurs.find(str(state.position))))
	poste.item_selected.connect(func(index: int): state.position = str(valeurs[index]); _refresh(false))
	add_child(poste)
	D.place(poste, C.reach_rect(Rect2(LARGEUR - Bandeau.MARGE - largeur_filtres - 20 - l_poste, y, l_poste, 42)))

func _remplir_menu(menu: PopupMenu) -> void:
	menu.clear()
	menu.add_separator("Disponibilité")
	var i := 0
	for valeur: String in ["Tous", "Disponibles", "Blessés"]:
		menu.add_radio_check_item(valeur, 100 + i)
		menu.set_item_checked(menu.get_item_index(100 + i), str(state.available) == valeur)
		i += 1
	menu.add_separator("Contrat")
	i = 0
	for valeur: String in ["Tous", "Fin de saison", "Sans contrat"]:
		menu.add_radio_check_item(valeur, 200 + i)
		menu.set_item_checked(menu.get_item_index(200 + i), str(state.contract) == valeur)
		i += 1
	menu.add_separator("Groupe")
	menu.add_radio_check_item("Hors groupe seulement", 300)
	menu.set_item_checked(menu.get_item_index(300), str(state.family) == "Hors groupe")
	menu.add_separator("Trier par")
	i = 0
	for valeur: String in TRIS:
		menu.add_radio_check_item(valeur, 400 + i)
		menu.set_item_checked(menu.get_item_index(400 + i), str(state.sort) == valeur)
		i += 1
	menu.add_separator()
	menu.add_item("Changer le sens du tri", 500)
	menu.add_item("Réinitialiser les filtres", 600)

func _choix_menu(id: int) -> void:
	if id >= 100 and id < 103:
		state.available = ["Tous", "Disponibles", "Blessés"][id - 100]
	elif id >= 200 and id < 203:
		state.contract = ["Tous", "Fin de saison", "Sans contrat"][id - 200]
	elif id == 300:
		state.family = "Tous" if str(state.family) == "Hors groupe" else "Hors groupe"
		app.roster_filter = state.family
	elif id >= 400 and id < 400 + TRIS.size():
		state.sort = TRIS[id - 400]
		app.roster_sort = state.sort
		state.descending = state.sort in ["Niveau", "Potentiel", "Condition", "Fatigue", "Minutes", "Moyenne", "Forme"]
	elif id == 500:
		state.descending = not state.descending
	elif id == 600:
		app.management_ui.roster = U.defaults(); app.roster_filter = "Tous"; app.roster_sort = "Poste"
		app._render()
		return
	state.scroll = 0
	_refresh(false)
	_styler_puces()


# ---------------------------------------------------------------- recherches gardées

## « Garder » : éteint sans rien à garder ou si c'est déjà fait ; la recherche gardée affichée est allumée. Appelé à chaque
## rafraîchissement de la liste (saisie, puces et tri ne reconstruisent pas l'écran).
func _maj_gardees() -> void:
	if _garder == null: return
	var recherches := Gardees.liste(app, Gardees.EFFECTIF)
	var courante := Gardees.criteres(state, Gardees.EFFECTIF)
	var active := recherches.find(courante)
	_garder.disabled = Gardees.vierge(courante, Gardees.EFFECTIF) or active >= 0 or recherches.size() >= Gardees.maximum(Gardees.EFFECTIF)
	if active == _gardee_active: return
	_gardee_active = active
	var ancienne := get_node_or_null("RosterSavedSearches")
	if ancienne != null:
		remove_child(ancienne)
		ancienne.queue_free()
	if recherches.is_empty(): return
	GardeesRangee.poser(self, Gardees.EFFECTIF, "RosterSavedSearches", _x0 + Bandeau.MARGE, _x0 + _lt - Bandeau.MARGE, Y_POSTES + 51.0, active,
		func(c: Dictionary, i: int):
			Gardees.appliquer(state, c, Gardees.EFFECTIF)
			app.roster_filter = state.family
			app.roster_sort = state.sort
			state.focus = "SavedSearch_%d" % i
			app._render(false),
		func(i: int):
			Gardees.supprimer(app, i, Gardees.EFFECTIF)
			state.focus = "RosterSearch"
			app._render(false),
		true)
