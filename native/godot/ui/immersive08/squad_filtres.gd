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
		Commun.habiller_puce(puce, active, Charte.IVOIRE_2, _retrait_puce)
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
	Commun.habiller_champ(recherche, 46.0, 60.0)
	add_child(recherche)
	# Colonne de panneaux dépliée : la rangée tient dans la largeur restante (recherche et menu Poste plus étroits).
	var l_rech := 440.0 if _lt > 2000.0 else 300.0
	var l_poste := 330.0 if _lt > 2000.0 else 250.0
	var definitions := [["tous", "Tous"], ["avants", "Avants"], ["arrieres", "Arrières"], ["indisponibles", "Indisponibles"], ["fin", "Fin de contrat"], ["surveiller", "À surveiller"]]
	if str(state.family) == "Aptes": definitions.append(["aptes", "Aptes"])
	if str(state.family) in U.SEUILS_FORME: definitions.append([str(state.family).replace(" ", "").to_lower(), str(state.family)])
	# Petite fenêtre (1366 × 768) : les puces gardent leur largeur, la recherche et le menu Poste rétrécissent pour ne rien chevaucher.
	var l_filtres := _largeur("Filtres & tri", 19) + 22.0 + 40.0
	# « Colonnes » est dans la bande dès qu'il y a la place ; petite fenêtre : au pied du tableau.
	# « ▥ » vient d'une police du système : 22 pour lui et son espace, afin que la rangée soit la même sur tous les ordinateurs.
	var l_colonnes := 0.0 if _etroit() else _largeur("Colonnes", 18) + 22.0 + 48.0
	var l_mots := 0.0
	for definition: Array in definitions: l_mots += Commun.largeur(str(definition[1])) + Commun.largeur(str(_compte_puce(str(definition[0]))))
	var hors_puces := _lt - 2.0 * Bandeau.MARGE - l_filtres - l_colonnes - 20.0 - 24.0 - 12.0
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
		Commun.habiller_champ(recherche, 40.0, 12.0)
		# La place qui reste se partage entre la recherche et le menu Poste.
		l_rech = _largeur("Rechercher", 19) + 40.0 + 14.0 + 6.0
		l_poste = _largeur("Poste : Tous", 19) + 2.0 * marge_champ + 44.0
		var reste := maxf(0.0, libre - l_rech - l_poste)
		l_rech += floorf(reste / 2.0)
		l_poste += floorf(reste / 2.0)
	elif l_rech + l_poste > libre:
		var reduction := maxf(libre, 330.0) / (l_rech + l_poste)
		l_rech = maxf(170.0, floorf(l_rech * reduction))
		l_poste = maxf(150.0, floorf(l_poste * reduction))
	if not serre and l_rech < _largeur("Rechercher un joueur…", 19) + 110.0: recherche.placeholder_text = "Rechercher…"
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
		var l_texte := Commun.largeur(texte)
		var l_nombre := Commun.largeur(str(nombre))
		var largeur := 2.0 * _retrait_puce + l_texte + ecart_nombre + l_nombre
		var bouton := _lien(self, Rect2(x, y, largeur, 42), texte, _appliquer_puce.bind(id), "RosterChip_" + id, Charte.IVOIRE_2, 19.0)
		bouton.tooltip_text = ""
		var compte := D.text(bouton, _retrait_puce + l_texte + ecart_nombre, 29, str(nombre), Commun.CORPS_ONGLET, C.MUTED, 700, l_nombre + 4)
		compte.add_theme_font_override("font", Charte.TITRE_GRAS)
		compte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Le bouton peut être plus haut que prévu (cible minimale) : le compteur reste à la hauteur du mot.
		compte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var centrer := func(): compte.position.y = 0.0; compte.size.y = bouton.size.y
		bouton.resized.connect(centrer)
		centrer.call()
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
	menu.about_to_popup.connect(func():
		_remplir_menu(menu)
		preload("res://ui/immersive08/mouvement_effectif.gd").menu(app, menu))
	menu.popup_hide.connect(func(): preload("res://ui/fenetre_douce.gd").couper(menu))
	menu.id_pressed.connect(_choix_menu)
	if l_colonnes > 0.0: ColonnesVue.bouton(self, C.reach_rect(Rect2(LARGEUR - Bandeau.MARGE - largeur_filtres - l_colonnes, y, l_colonnes - 12.0, 42)), "RosterColumnsOpen", Callable(self, "_fenetre_colonnes"))
	var poste := OptionButton.new()
	poste.name = "RosterPosition"
	poste.accessibility_name = "Filtrer par poste"
	Commun.habiller_menu(poste, marge_champ)
	_remplir_postes(poste)
	poste.item_selected.connect(func(index: int): _choisir_poste(str(poste.get_item_metadata(index))))
	add_child(poste)
	D.place(poste, C.reach_rect(Rect2(LARGEUR - Bandeau.MARGE - largeur_filtres - l_colonnes - 20 - l_poste, y, l_poste, 42)))

## Menu « Poste » : tous, chaque poste, puis les groupes (1re ligne, charnière…) avec leur nombre. Un seul choix à la fois.
## Un poste gardé depuis « Équilibre par poste » (« poste:… ») s'y lit aussi ; « Tous » le retire.
func _remplir_postes(menu: OptionButton) -> void:
	var joueurs: Array = app.model.get("squad", [])
	var groupe := str(state.get("poste_groupe", ""))
	var choix := "groupe=" + groupe if not groupe.is_empty() else str(state.position)
	var entrees: Array = []
	for valeur: Variant in app.SquadViews._positions(joueurs): entrees.append([str(valeur), "Poste : " + str(valeur)])
	entrees.append([])
	for g: Array in Listes.GROUPES: entrees.append(["groupe=" + str(g[0]), "%s  %d" % [g[1], Listes.filtrer_groupe(joueurs, str(g[0])).size()]])
	if groupe.begins_with("poste:"): entrees.append([choix, "Poste : " + groupe.get_slice(":", 2)])
	for e: Array in entrees:
		if e.is_empty():
			menu.add_separator()
			continue
		menu.add_item(str(e[1]))
		menu.set_item_metadata(menu.item_count - 1, e[0])
		if str(e[0]) == choix: menu.select(menu.item_count - 1)
	if menu.selected < 0: menu.select(0)

func _choisir_poste(valeur: String) -> void:
	state.poste_groupe = valeur.trim_prefix("groupe=") if valeur.begins_with("groupe=") else ""
	state.position = "Tous" if valeur.begins_with("groupe=") else valeur
	state.scroll = 0
	_refresh(false)
	# Poste venu d'« Équilibre par poste » : retiré du menu dès qu'un autre choix est fait.
	var menu := find_child("RosterPosition", true, false) as OptionButton
	if menu == null: return
	for i in range(menu.item_count - 1, -1, -1):
		var entree := str(menu.get_item_metadata(i))
		if entree.begins_with("groupe=poste:") and entree != valeur: menu.remove_item(i)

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

## Petite fenêtre : les puces, agrandies à la cible minimale, débordent un peu ; la rangée gardée descend d'autant.
func _decalage_rangee() -> float:
	return 12.0 if _etroit() and not Gardees.liste(app, Gardees.EFFECTIF).is_empty() else 0.0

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
	GardeesRangee.poser(self, Gardees.EFFECTIF, "RosterSavedSearches", _x0 + Bandeau.MARGE, _x0 + _lt - Bandeau.MARGE, Y_RANGEE + _decalage_rangee(), active,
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
