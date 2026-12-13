extends "res://ui/immersive08/recruitment_entete.gd"
## Écran Recrutement : recherche, menus de filtre, liens d'action, pastilles de poste (découpe de recruitment_canvas.gd, sans changement).
## Recherches gardées (recherches_gardees.gd) : « Garder » à côté des actions, puis leur rangée sous les postes.
const Gardees = preload("res://ui/immersive08/recherches_gardees.gd")
## Recherches gardées par rangée (au-delà, une deuxième rangée) et pas entre rangées.
const GARDEES_PAR_RANGEE := 4
const GARDEES_PAS := 48.0
var _garder: Button
var _gardee_active := -2

func _filters(positions: Array) -> void:
	var recherche := LineEdit.new()
	recherche.name = "MarketSearch"
	recherche.placeholder_text = "Rechercher…" if C.dense() else "Rechercher une piste…"
	recherche.text = str(state.get("search", ""))
	recherche.clear_button_enabled = true
	recherche.accessibility_name = "Rechercher une piste par nom ou poste"
	recherche.add_theme_font_override("font", Charte.TEXTE)
	recherche.add_theme_font_size_override("font_size", maxi(12, C.px(18)))
	recherche.add_theme_color_override("font_color", Charte.IVOIRE)
	recherche.add_theme_color_override("font_placeholder_color", Charte.IVOIRE_3)
	recherche.add_theme_stylebox_override("normal", C.box(Charte.PANNEAU_3, Charte.IVOIRE_3, Charte.RAYON_PILULE, 10))
	var focus := C.box(Charte.PANNEAU_3, Charte.IVOIRE, Charte.RAYON_PILULE, 10)
	focus.set_border_width_all(2)
	recherche.add_theme_stylebox_override("focus", focus)
	add_child(recherche)
	var l_rech := 230.0 if C.density < .75 else 330.0
	D.place(recherche, Rect2(Bandeau.MARGE, Y_FILTRES, l_rech, 38))
	recherche.text_changed.connect(func(value: String):
		state.search = value
		state.navigation_id = ""
		_filter_changed())
	# Barre des rapports (onglet Rapports) : les filtres de la liste n'y servent pas, une pastille vers les missions.
	if tab == 3:
		recherche.visible = false
		_pastille(self, Bandeau.MARGE, Y_FILTRES + 2, "Missions", "calendar", "OpenRecruitmentMissions", Charte.IVOIRE_2, func(): _recherche())
	else:
		# Filtres en pastilles (charte du 21/11, plus de listes déroulantes) : valeurs lisibles d'un coup d'œil, un clic
		# applique, un clic sur la pastille active la retire ; pastille active = aplat crème avec coche.
		var x := l_rech + 24.0 + Bandeau.MARGE
		var groupes: Array = [
			["MarketAge", "age_filter", "Tous", "calendar", ["≤ 22 ans", "23–28 ans", "≥ 29 ans"], ["≤ 22 ans", "23–28", "≥ 29"]],
			["MarketBudget", "budget_filter", "Toutes", "money", ["≤ 100 k€", "≤ 400 k€", "≤ 1 M€"], ["≤ 100 k€", "≤ 400 k€", "≤ 1 M€"]],
			["MarketAvailability", "available", "Tous", "check", ["Disponibles", "Indisponibles"], ["Disponibles", "Bloqués"]],
			["MarketObservation", "observation", "Toutes", "search", ["Observées", "Non observées"], ["Observées", "Non observées"]],
		]
		# Relève (D7, accord de Léo via le directeur, 30/11) : l'indemnité cède la place à l'origine, aux besoins du club et à
		# la liste suivie (archives comprises) ; mêmes pastilles, un clic applique, un clic sur l'active la retire.
		if _releve():
			var r := Releve.donnees(app)
			var suivis := "Suivis %d/%d" % [(r.get("shortlist", []) as Array).size(), int(r.get("shortlistLimit", 30))]
			groupes.remove_at(1)
			groupes.append_array([
				["ReleveOrigine", "releve_origine", "Toutes", "school", Releve.ORIGINES, ["Centres", "Petits clubs"]],
				["ReleveBesoins", "releve_besoins", "Tous", "target", ["Besoins"], ["Besoins"]],
				["ReleveSuivis", "releve_suivis", "Tous", "star", ["Suivis"], [suivis]],
			])
		var actifs := 0
		# « Poste » fusionné avec les pastilles de groupe : un poste précis (venu d'un besoin du club) est une pastille
		# active ; un clic revient à tous les postes (les groupes de poste sont sur la rangée suivante).
		var poste := str(state.get("position", "Tous"))
		if poste != "Tous":
			actifs += 1
			var p := _pastille(self, x, Y_FILTRES + 2, poste, "", "MarketPosition", Charte.IVOIRE, func():
				state.position = "Tous"
				state.position_libre = true
				state.page = 0
				state.scroll = 0
				state.focus = "PostePastille_tous"
				app._render(false), true)
			p.tooltip_text = "Poste : %s" % poste
			x += p.size.x / C.density + 24.0
		for groupe: Array in groupes:
			var cle := str(groupe[1])
			var courant := str(state.get(cle, groupe[2]))
			if courant != str(groupe[2]): actifs += 1
			# Icône de la famille de filtre devant ses valeurs (pas d'étiquette rédigée).
			var famille := C.icon(str(groupe[3]), 20, Charte.IVOIRE_3)
			famille.name = str(groupe[0])
			famille.tooltip_text = {"MarketAge": "Âge", "MarketBudget": "Indemnité", "MarketAvailability": "Offres", "MarketObservation": "Observation", "ReleveOrigine": "Origine", "ReleveBesoins": "Besoins du club", "ReleveSuivis": "Liste suivie"}.get(str(groupe[0]), "")
			famille.mouse_filter = Control.MOUSE_FILTER_STOP
			add_child(famille)
			D.place(famille, Rect2(x, Y_FILTRES + 9, 20, 20))
			x += 28.0
			for i in (groupe[4] as Array).size():
				var valeur: String = groupe[4][i]
				var actif := courant == valeur
				var defaut: String = groupe[2]
				var nom_pastille := "%s_%d" % [groupe[0], i]
				var b := _pastille(self, x, Y_FILTRES + 2, str(groupe[5][i]), "", nom_pastille, Charte.IVOIRE, func():
					state[cle] = defaut if str(state.get(cle, defaut)) == valeur else valeur
					state.page = 0
					state.scroll = 0
					state.focus = nom_pastille
					app._render(false), actif)
				b.tooltip_text = "%s : %s" % [famille.tooltip_text, valeur]
				b.set_meta("filtre", [cle, valeur])
				x += b.size.x / C.density + 6.0
			x += 18.0
		var reset := _pastille(self, x, Y_FILTRES + 2, "Réinitialiser", "renew", "MarketReset", Charte.IVOIRE_2, func():
			var source_gardee := str(state.get("source", ""))
			app.management_ui.market = U.defaults()
			app.management_ui.market.source = source_gardee
			app.management_ui.market.immersive_tab = tab
			app.management_ui.market.followed = tab == 2
			app.management_ui.market.focus = "MarketReset"
			app._render(false))
		reset.accessibility_name = "Réinitialiser les filtres · %d actifs" % actifs
		# Compteur de filtres actifs, collé à « Réinitialiser » : pastille d'état neutre (pas l'apparence d'un bouton, aucun
		# clic), le nombre et l'icône ; le détail en infobulle.
		if actifs > 0:
			Pieces.pastille(self, x + reset.size.x / C.density + 6.0, Y_FILTRES + 2, str(actifs), "settings", "MarketFiltresActifs", P.plural(actifs, "filtre actif", "filtres actifs"), Charte.IVOIRE_2, Color.TRANSPARENT)
	# Pastilles d'action, de droite à gauche sur la rangée des postes : « Comparer », « Recherche ciblée », puis celles de
	# la ligne des onglets qui n'y tenaient pas.
	var y_actions := Y_FILTRES + (2.0 if tab == 3 else 49.0)
	var droite := float(WIDTH) - Bandeau.MARGE
	var comparer := _pastille(self, droite, y_actions, "Comparer", "rating", "CompareMarket", Charte.IVOIRE_2, func(): _compare(), false, true)
	comparer.accessibility_name = "Comparer deux pistes de recrutement"
	droite -= comparer.size.x / C.density + 8.0
	# Recherche ciblée du recruteur (revue FM27, idée 26).
	var ciblee := _pastille(self, droite, y_actions, "Ciblée", "target", "RechercheCibleeOuvrir", Charte.IVOIRE_2, func(): _recherche(), false, true)
	ciblee.tooltip_text = "Recherche ciblée du recruteur"
	ciblee.accessibility_name = "Recherche ciblée du recruteur"
	droite -= ciblee.size.x / C.density + 8.0
	if tab != 3:
		var pleine := Gardees.liste(app).size() >= Gardees.MAX
		_garder = _pastille(self, droite, y_actions, "Garder %d/%d" % [Gardees.MAX, Gardees.MAX] if pleine else "Garder", "save", "MarketSaveSearch", Charte.IVOIRE_2, func():
			Gardees.garder(app, state)
			state.focus = "SavedSearch_%d" % (Gardees.liste(app).size() - 1)
			app._render(false), false, true)
		_garder.accessibility_name = "Garder cette recherche"
		droite -= _garder.size.x / C.density + 8.0
	for lien: Array in _liens_filtre:
		var bouton := _pastille(self, droite, y_actions, str(lien[1]), str(lien[4]), str(lien[0]), lien[5], lien[2], false, true)
		bouton.tooltip_text = str(lien[6])
		droite -= bouton.size.x / C.density + 8.0
	# Relève : le vivier (chiffres clés) et, pour une ancienne carrière, l'activation du renouvellement (clic direct).
	if _releve(): droite = Releve.pastilles_vivier(self, droite, y_actions)

func _filter_changed() -> void:
	state.page = 0
	state.scroll = 0
	if table_scroll != null: table_scroll.scroll_vertical = 0
	_refresh()



# --- Pastilles de poste (choix de Léo du 21/11/2026) ------------------------------------------------------------

func _choisir_groupe(id: String) -> void:
	state.poste_groupe = id
	# Un groupe ou « Tous postes » remplace le poste précis venu d'un besoin du club.
	state.position = "Tous"
	state.position_libre = true
	state.scroll = 0
	state.focus = "PostePastille_" + (id if not id.is_empty() else "tous")
	app._render(false)

## Petite fenêtre (1280) : le champ « Rechercher… » ne touche ni la rangée des postes (agrandie à 24 px) ni le bord de sa
## pilule : il remonte au-dessus de « Tous postes » et son texte s'écarte de l'arrondi. Sans effet à 1920/2560.
func _degager_recherche(tous: Control) -> void:
	if not C.dense(): return
	var rech := get_node_or_null("MarketSearch") as LineEdit
	if rech == null or not rech.visible: return
	var bas_voulu := tous.position.y - float(C.px(4))
	if rech.position.y + rech.size.y > bas_voulu: rech.position.y = bas_voulu - rech.size.y
	for etat: String in ["normal", "focus"]:
		var style := rech.get_theme_stylebox(etat).duplicate() as StyleBox
		style.content_margin_left = maxf(style.get_margin(SIDE_LEFT), rech.size.y / 2.0)
		rech.add_theme_stylebox_override(etat, style)

func _pastilles_postes() -> void:
	# Le bandeau des filtres finit au-dessus du tableau ; Rapports : filtres seuls, sans pastilles de poste.
	var bas := Y_FILTRES + 38.0 + 10.0
	if tab != 3: bas += 48.0
	var gardees := Gardees.liste(app).size()
	if tab != 3 and gardees > 0: bas += 48.0 + GARDEES_PAS * float((gardees - 1) / GARDEES_PAR_RANGEE)
	_dy = bas + Bandeau.ECART_LIGNES - TABLE_TOP
	Bandeau.poser(self, Rect2(0, Y_BANDEAU, WIDTH, bas - Y_BANDEAU))
	if tab == 3: return
	var marche: Array = Releve.lignes(app, state) if _releve() else app.model.get("market", [])
	# Pastilles propres au Recrutement (pastille commune `_pastille`, cible ≥ 24 px à 720p) ; celles de l'Effectif
	# (Listes.pastilles_postes) ne changent pas. « Tous postes » n'est allumé que si aucun poste ni groupe n'est filtré.
	var comptes := Listes.compter_groupes(marche)
	var groupe := str(state.get("poste_groupe", ""))
	var poste_libre := str(state.get("position", "Tous")) == "Tous"
	var definitions: Array = [["", "Tous postes", marche.size()]]
	for g: Array in Listes.GROUPES: definitions.append([g[0], g[1], comptes.get(g[0], 0)])
	var x := Bandeau.MARGE
	for d: Array in definitions:
		var id: String = d[0]
		var est := id == groupe and (not id.is_empty() or poste_libre)
		var b := _pastille(self, x, Y_FILTRES + 49.0, "%s %d" % [str(d[1]), int(d[2])], "", "PostePastille_" + (id if not id.is_empty() else "tous"), Charte.IVOIRE, func(): _choisir_groupe(id), est)
		b.accessibility_name = "%s, %d%s" % [str(d[1]), int(d[2]), " · actif" if est else ""]
		if id.is_empty(): _degager_recherche(b)
		x += b.size.x / C.density + 8.0


# --- Recherches gardées -----------------------------------------------------------------------------------------

## « Garder » : éteint sans rien à garder ou si c'est déjà fait ; la recherche gardée affichée est allumée. Appelé à chaque
## rafraîchissement de la liste (saisie et tri ne reconstruisent pas l'écran).
func _maj_gardees() -> void:
	if tab == 3 or _garder == null: return
	var recherches := Gardees.liste(app)
	var courante := Gardees.criteres(state)
	var active := recherches.find(courante) if str(state.get("navigation_id", "")).is_empty() else -1
	_garder.disabled = Gardees.vierge(courante) or active >= 0 or recherches.size() >= Gardees.MAX
	if active == _gardee_active: return
	_gardee_active = active
	var ancienne := get_node_or_null("MarketSavedSearches")
	if ancienne != null:
		remove_child(ancienne)
		ancienne.queue_free()
	if recherches.is_empty(): return
	var rangee := Control.new()
	rangee.name = "MarketSavedSearches"
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rangee)
	var y := Y_FILTRES + 97.0
	var x := Bandeau.MARGE
	var icone := C.icon("save", 20, Charte.IVOIRE_3)
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(icone)
	D.place(icone, Rect2(x, y + 7, 20, 20))
	x += 30.0
	var debut := x
	# Chaque recherche : sa pastille et sa croix ; quatre par rangée au plus (mots abrégés au besoin).
	var croix := _largeur_pastille("", true)
	var maximum := (float(WIDTH) - x - Bandeau.MARGE) / mini(recherches.size(), GARDEES_PAR_RANGEE) - croix - 16.0
	for i in recherches.size():
		if i > 0 and i % GARDEES_PAR_RANGEE == 0:
			x = debut
			y += GARDEES_PAS
		var c: Dictionary = recherches[i]
		var texte := Gardees.libelle(c)
		var entier := texte
		while texte.length() > 4 and _largeur_pastille(texte, true) > maximum: texte = texte.left(texte.length() - 2).strip_edges() + "…"
		var b := _pastille(rangee, x, y, texte, "search", "SavedSearch_%d" % i, Charte.IVOIRE, func():
			Gardees.appliquer(state, c)
			state.focus = "SavedSearch_%d" % i
			app._render(false), i == active)
		b.accessibility_name = entier + (" · actif" if i == active else "")
		x += b.size.x / C.density + 2.0
		var supprimer := _pastille(rangee, x, y, "", "close", "SavedSearchDelete_%d" % i, Charte.IVOIRE_2, func():
			Gardees.supprimer(app, i)
			state.focus = "MarketSearch"
			app._render(false))
		supprimer.accessibility_name = "Supprimer la recherche · " + entier
		x += supprimer.size.x / C.density + 14.0
