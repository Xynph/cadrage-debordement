extends "res://ui/contract_review_aides.gd"
const LF = preload("res://ui/libelles_finance.gd")
## Échéances des contrats : construction de l'écran, rafraîchissement, bandeau haut (découpe sans changement).
## Chaîne d'héritage : socle ← aides ← corps ← ce fichier public (contract_review.gd).
var _echeances: VBoxContainer

func _build() -> void:
	name = "ContractReview"
	add_theme_constant_override("separation", 8)
	if not app.management_ui.roster.has("contract_review"):
		app.management_ui.roster.contract_review = {"season":0,"status":"Tous","precision":"Toutes","position":"Tous","search":"","scroll":0,"focus":""}
	state = app.management_ui.roster.contract_review
	_ctx = contexte(app.model)
	if not state.has("tranche"): state.tranche = ""
	if not state.has("conseil"): state.conseil = ""
	if not state.has("sort"): state.sort = "contractEnd"
	if not state.has("descending"): state.descending = false
	var squad: Array = app.model.get("squad", [])
	var columns := BoxContainer.new()
	_columns = columns
	columns.add_theme_constant_override("separation", C.px(Commun.GOUTTIERE))
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(columns)
	_cote = VBoxContainer.new()
	_cote.name = "ContractReviewCote"
	_cote.add_theme_constant_override("separation", C.px(12))
	columns.add_child(_cote)
	_cartes(squad)
	var main := VBoxContainer.new()
	main.name = "ContractReviewTable"
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", C.px(Bandeau.ECART_LIGNES))
	columns.add_child(main)
	columns.set_meta("tableau", main)
	# Bande verte commune : filtres et en-têtes de colonnes dans le même panneau.
	var bandeau := PanelContainer.new()
	bandeau.name = "BandeauFiltres"
	bandeau.add_theme_stylebox_override("panel", Bandeau.style(0))
	main.add_child(bandeau)
	var bloc := VBoxContainer.new()
	bloc.add_theme_constant_override("separation", 0)
	bandeau.add_child(bloc)
	var marge := MarginContainer.new()
	for cote: String in ["left", "right"]: marge.add_theme_constant_override("margin_" + cote, C.px(12))
	for cote: String in ["top", "bottom"]: marge.add_theme_constant_override("margin_" + cote, C.px(8))
	bloc.add_child(marge)
	# Petite fenêtre : la rangée passe à la ligne au lieu de sortir de l'écran.
	var filters := HFlowContainer.new()
	filters.add_theme_constant_override("h_separation", 8)
	filters.add_theme_constant_override("v_separation", 6)
	marge.add_child(filters)
	var search := LineEdit.new()
	search.name = "ContractReviewSearch"
	search.placeholder_text = "Nom ou poste…"
	search.text = str(state.search)
	search.custom_minimum_size = Vector2(150, _haut_filtre())
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Commun.habiller_champ(search, 18.0, 12.0)
	search.add_theme_font_size_override("font_size", corps())
	filters.add_child(search)
	search.text_changed.connect(func(value): state.search = value; state.scroll = 0; _refresh())
	_tranches(filters)
	_season = _choice(filters, "ContractReviewSeason", "Années", func(index): state.season = int(_season.get_item_metadata(index)); state.scroll = 0; _refresh())
	_season.set_item_metadata(0, 0)
	var years: Array[int] = []
	for player: Dictionary in squad:
		var end := horizon(player)
		if end >= 0 and not end in years: years.append(end)
	years.sort()
	for year in years:
		_season.add_item("Fin " + G.contract_year(year))
		_season.set_item_metadata(_season.item_count - 1, year)
		if year == int(state.season): _season.select(_season.item_count - 1)
	var status := _choice(filters, "ContractReviewStatus", "Contrats", func(index): state.status = STATUS_OPTIONS[index]; state.scroll = 0; _refresh())
	_status_choice = status
	_fill_choice(status, STATUS_OPTIONS.slice(1), str(state.status))
	var precision := _choice(filters, "ContractReviewPrecision", "Échéances", func(index): state.precision = ["Toutes","Échéance connue","Non renseignée"][index]; state.scroll = 0; _refresh())
	_precision_choice = precision
	_fill_choice(precision, ["Échéance connue", "Non renseignée"], str(state.precision))
	_position = _choice(filters, "ContractReviewPosition", "Postes", func(index): state.position = "Tous" if index == 0 else _position.get_item_text(index); state.scroll = 0; _refresh())
	var positions: Array = []
	var previous_matches: Array = []
	for player: Dictionary in squad:
		var caption := position_caption(player)
		if caption.strip_edges().is_empty() or caption == "—": continue
		if not caption in positions: positions.append(caption)
		if str(player.get("pos", "")) == str(state.position) and not caption in previous_matches: previous_matches.append(caption)
	# Preserve an unambiguous remembered legacy filter; never rewrite player.pos.
	if str(state.position) != "Tous" and not str(state.position) in positions:
		state.position = previous_matches[0] if previous_matches.size() == 1 else "Tous"
	positions.sort()
	_fill_choice(_position, positions, str(state.position))
	var vider := _button("Réinitialiser", "ContractReviewReset", _reset)
	Commun.habiller_puce(vider, false)
	vider.add_theme_font_size_override("font_size", maxi(16, C.px(Commun.CORPS_ONGLET)))
	vider.custom_minimum_size = Vector2(Commun.largeur("Réinitialiser") * C.density + 34.0, _haut_filtre())
	filters.add_child(vider)
	_count = _label("", corps(), C.MUTED)
	_count.autowrap_mode = TextServer.AUTOWRAP_OFF
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_count.name = "ContractReviewCount"
	filters.add_child(_count)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", COL_GAP)
	var inset := Control.new()
	inset.custom_minimum_size.x = 8
	header.add_child(inset)
	var entetes: Array = [["JOUEUR",0,"name"],["POSTE",0,"pos"],["NIV.",0,"rating"],["ÂGE",0,"age"],["SAL. " + G.salary_period(true).to_upper(),0,"salary"],["% SAL.",0,"share"],["RÔLE · TEMPS DE JEU",0,"playtime"],["ÉCHÉANCE",0,"contractEnd"],["CONSEIL DU STAFF",0,"conseil"],["",0,""]]
	for column in entetes:
		if str(column[2]).is_empty():
			header.add_child(_fit(_cell(column[0], 0, C.MUTED, corps()), "actions"))
			continue
		var key := str(column[2])
		var sort := _button(str(column[0]), "ContractSort_" + key, func(): _sort(key))
		sort.custom_minimum_size.y = maxi(25, C.px(Commun.HAUT_ENTETE))
		_fit(sort, key)
		sort.add_theme_font_size_override("font_size", maxi(16, C.px(Commun.CORPS_ENTETE)))
		sort.alignment = HORIZONTAL_ALIGNMENT_CENTER if key == "rating" else HORIZONTAL_ALIGNMENT_LEFT
		sort.clip_text = true
		sort.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		for mode in ["normal","hover","pressed"]:
			sort.add_theme_stylebox_override(mode, C.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0))
		sort.set_meta("caption", str(column[0]))
		sort.set_meta("tip", {"rating": "NIVEAU", "contractEnd": "FIN DE CONTRAT", "share": "PART DE LA MASSE SALARIALE", "playtime": "TEMPS DE JEU", "conseil": "CONSEIL DU STAFF"}.get(key, str(column[0])))
		header.add_child(sort)
		_headers[key] = sort
	var outset := Control.new()
	outset.custom_minimum_size.x = 8
	_bout_entete = outset
	header.add_child(outset)
	# En-têtes de colonnes : bande de la même famille que le bandeau des filtres.
	var bande := PanelContainer.new()
	bande.name = "BandeauEntete"
	var style_bande := Bandeau.style_entete(Charte.RAYON_PETIT)
	style_bande.corner_radius_bottom_left = style_bande.corner_radius_top_left
	style_bande.corner_radius_bottom_right = style_bande.corner_radius_top_right
	style_bande.set_content_margin_all(0)
	bande.add_theme_stylebox_override("panel", style_bande)
	bloc.add_child(bande)
	bande.add_child(header)
	_scroll = ScrollContainer.new()
	_scroll.name = "ContractReviewScroll"
	_scroll.follow_focus = true
	_scroll.mouse_force_pass_scroll_events = false
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# La liste rogne ce qui défile : le fond et son ombre sont sur le panneau qui la porte.
	var fond := PanelContainer.new()
	fond.name = "ContractReviewFondListe"
	fond.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fond.custom_minimum_size.y = 300
	fond.add_theme_stylebox_override("panel", Commun.style_liste())
	main.add_child(fond)
	fond.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.name = "ContractReviewRows"
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 2)
	_scroll.add_child(_rows)
	_scroll.get_v_scroll_bar().value_changed.connect(func(value): state.scroll = value)
	_scroll.get_v_scroll_bar().visibility_changed.connect(_aligner_entete)
	resized.connect(_adapt)
	var host := get_parent_control()
	if host != null: host.resized.connect(_adapt)
	_adapt()
	_refresh()
	call_deferred("_restore_focus")

## L'en-tête finit où finissent les lignes, barre de défilement comprise.
func _aligner_entete() -> void:
	var barre := _scroll.get_v_scroll_bar()
	_bout_entete.custom_minimum_size.x = 8.0 + (barre.get_combined_minimum_size().x if barre.visible else 0.0)

static func _haut_filtre() -> int:
	return maxi(26, C.px(Commun.HAUT_FILTRE))

## Cartes de gauche : salaires et délégation, marché des transferts, échéances par année et couverture par poste.
func _cartes(squad: Array) -> void:
	var connus := 0.0
	var inconnus := 0
	for player: Dictionary in squad:
		var wage: Variant = player.get("salary")
		if wage is int or wage is float: connus += float(wage)
		else: inconnus += 1
	var pile := Commun.carte(_cote, "Salaires", "ContractReviewCarteSalaires")
	var masse := Commun.ligne_carte(pile, LF.intitule("salaires_joueurs") + (" · %d ?" % inconnus if inconnus > 0 else ""), LF.montant_somme(connus), BLEU, "ContractReviewStatWages", _open_wages)
	(masse.get_meta("valeur") as Label).name = "ContractReviewWage"
	var delegation: Variant = app.model.get("decisions", {}).get("delegation") if app.model.get("decisions") is Dictionary else null
	if delegation is Dictionary and delegation.has("contracts"): _delegation_staff(pile, delegation)
	# Marché des transferts (vente-joueurs.cjs) : joueurs proposés, offres reçues, ventes en attente.
	var sales := Sales.sales(app.model)
	var departures := (sales.get("pending", []) as Array).size()
	var ouvrir := func(): load("res://ui/immersive08/transfert_kit.gd").ouvrir_liste(app, "vente")
	pile = Commun.carte(_cote, "Transferts", "ContractReviewSalesSummary")
	if not sales.is_empty():
		for ligne: Array in [["Proposés", "listed", "ContractReviewSalesListed", BLEU], ["Offres", "offers", "ContractReviewOpenSales", VERT], ["Ventes", "pending", "ContractReviewSalesPending", ORANGE]]:
			var n := (sales.get(ligne[1], []) as Array).size()
			Commun.ligne_carte(pile, ligne[0], str(n), ligne[3] if n > 0 else Charte.GRIS_VERT, ligne[2], ouvrir)
	_decalee(pile).add_child(_chip_button("ContractReviewDepartures", "check" if departures == 0 else "warning", VERT if departures == 0 else ORANGE, "Aucun départ annoncé" if departures == 0 else "%d départ%s annoncé%s" % [departures, "s" if departures > 1 else "", "s" if departures > 1 else ""], "Ouvrir les offres et ventes (Recrutement)", ouvrir))
	_echeances = Commun.carte(_cote, "Échéances", "ContractReviewCarteEcheances")
	var postes := Commun.carte(_cote, "Par poste", "ContractReviewCartePostes")
	(postes.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	var defile := ScrollContainer.new()
	defile.name = "ContractReviewCouverture"
	defile.follow_focus = true
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defile.custom_minimum_size.y = 4 * C.px(C.reach(36.0))
	postes.add_child(defile)
	_coverage = VBoxContainer.new()
	_coverage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coverage.add_theme_constant_override("separation", 0)
	defile.add_child(_coverage)

func _choice(parent: Node, id: String, first: String, changed: Callable) -> OptionButton:
	var choice := OptionButton.new()
	choice.name = id
	# La recherche prend la place libre ; valeur trop longue coupée, complète dans la liste.
	choice.custom_minimum_size = Vector2(floorf(118 * corps() / 16.0), _haut_filtre())
	Commun.habiller_menu(choice, 9.0)
	choice.add_theme_font_size_override("font_size", corps())
	choice.add_item(first)
	choice.item_selected.connect(changed)
	parent.add_child(choice)
	return choice

func _fill_choice(choice: OptionButton, values: Array, selected: String) -> void:
	for value in values:
		choice.add_item(str(value))
		if str(value) == selected: choice.select(choice.item_count - 1)

func _reset() -> void:
	state.merge({"season":0,"status":"Tous","precision":"Toutes","position":"Tous","search":"","scroll":0,"focus":"ContractReviewReset","sort":"contractEnd","descending":false,"tranche":"","conseil":""}, true)
	app._render(false)

func _sort(key: String) -> void:
	state.descending = not bool(state.descending) if str(state.sort) == key else false
	state.sort = key
	state.scroll = 0
	state.focus = "ContractSort_" + key
	_refresh()
	_restore_focus()

func _refresh() -> void:
	for node in _rows.get_children(): _rows.remove_child(node); node.queue_free()
	for node in _echeances.get_children().slice(1): _echeances.remove_child(node); node.queue_free()
	for node in _coverage.get_children(): _coverage.remove_child(node); node.queue_free()
	var filters := state.duplicate(true)
	filters.live = not app._live().is_empty()
	filters.ctx = _ctx
	var players := filtered(app.model.get("squad", []), filters)
	_count.text = "%d / %d" % [players.size(), app.model.get("squad", []).size()]
	for key: String in _headers:
		var sort: Button = _headers[key]
		var selected := str(state.sort) == key
		sort.text = str(sort.get_meta("caption")) + (" ▼" if state.descending else " ▲") if selected else str(sort.get_meta("caption")) + " ↕"
		sort.tooltip_text = "Trier par " + str(sort.get_meta("tip")) + (" · ordre décroissant" if selected and state.descending else " · ordre croissant" if selected else "")
		sort.accessibility_name = sort.tooltip_text
	if players.is_empty(): _rows.add_child(_label("Aucun joueur ne correspond. Modifie les filtres ou réinitialise la recherche.", 18, C.MUTED))
	for player: Dictionary in players: call("_row", player)
	var year := int(state.season) if int(state.season) > 0 else int(app.model.get("meta", {}).get("season", 1))
	var horizons: Dictionary = {}
	for player: Dictionary in app.model.get("squad", []):
		var end := horizon(player)
		horizons[end] = int(horizons.get(end, 0)) + 1
	var seasons: Array = horizons.keys()
	seasons.sort()
	for end in seasons:
		_bar(_echeances, "Non renseignée" if int(end) < 0 else "Fin " + G.contract_year(end), int(horizons[end]), app.model.get("squad", []).size(), C.MUTED if int(end) < 0 else ORANGE if int(end) <= year else CITRON if int(end) == year + 1 else VERT, "ContractReviewBar_" + str(end), func(): _ouvrir_fenetre("Non renseignée" if int(end) < 0 else "Fin " + G.contract_year(end), {"season": 0, "precision": "Non renseignée"} if int(end) < 0 else {"season": int(end), "precision": "Toutes"}, C.MUTED if int(end) < 0 else ORANGE if int(end) <= year else CITRON if int(end) == year + 1 else VERT, "ContractReviewBar_" + str(end)))
	# Contrats qui finissent à l'horizon choisi sur le total du poste ; la barre montre ceux qui vont au-delà.
	for group: Dictionary in coverage(app.model.get("squad", []), year):
		var id := "ContractReviewCoverage_" + str(group.position).sha256_text().substr(0, 16)
		var ratio := float(group.remaining) / maxf(1.0, float(group.total))
		var tint := ROUGE if ratio < 0.5 else ORANGE if ratio < 0.75 else VERT
		var ligne := Commun.ligne_carte(_coverage, str(group.position), "%d / %d%s" % [group.ending, group.total, " · %d ?" % group.unknown if group.unknown > 0 else ""], tint, id, func():
			state.position = str(group.position)
			state.focus = id
			_select_text(_position, state.position, "Postes")
			_refresh()
			call_deferred("_restore_focus"), ratio)
		ligne.set_meta("au_dela", int(group.remaining))
		ligne.accessibility_name = "%s : %d fin%s de contrat sur %d, %d au-delà" % [group.position, group.ending, "s" if group.ending > 1 else "", group.total, group.remaining]
	_scroll.set_deferred("scroll_vertical", int(state.scroll))

func _cell(text: String, width: float, color: Color = C.IVORY, font_size: int = 18) -> Label:
	var label := _label(text, font_size, color, width)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.tooltip_text = text
	return label

func _reading_cell(content: Control, player: Dictionary, prefix: String, section: String = "") -> Button:
	var player_id := str(player.id)
	var control_id := action_id(prefix, player_id)
	var link := Button.new()
	link.name = control_id
	link.custom_minimum_size = content.get_combined_minimum_size()
	link.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	link.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	link.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, C.GOLD, 2, 0))
	link.set_meta("player_id", player_id)
	link.set_meta("entity_kind", "player")
	link.set_meta("entity_id", player_id)
	link.set_meta("entity_section", section)
	link.accessibility_name = ("Consulter le contrat · " if section == "contract" else "Consulter la fiche · ") + str(player.get("name", "Joueur"))
	link.tooltip_text = link.accessibility_name
	link.pressed.connect(func(): _open_profile(player_id, section, control_id))
	# Tout le contenu (pastille, barre, textes) laisse passer la souris au lien.
	_ignore_mouse(content)
	link.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return link

func _bar(parent: Node, caption: String, value: int, total: int, color: Color, id: String = "", action: Callable = Callable()) -> void:
	Commun.ligne_carte(parent, caption, str(value), color, id, action, float(value) / maxf(1.0, float(total)))

## Bouton d'action de ligne : largeur partagée, texte coupé plutôt que débordant, police de table.
func _compact(button: Button, ratio: float) -> void:
	button.custom_minimum_size.x = 40
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_stretch_ratio = ratio
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Commun.habiller_puce(button, false, C.IVORY, 8.0)
	button.add_theme_font_size_override("font_size", maxi(16, C.px(Commun.CORPS_TEXTE)))
	button.custom_minimum_size.y = hauteur_ligne() - 2
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _find(id: String) -> Dictionary:
	for player: Dictionary in app.model.get("squad", []):
		if str(player.id) == id: return player
	return {}

func _remember(id: String) -> void:
	state.focus = id
	state.scroll = _scroll.scroll_vertical

func _open_wages() -> void:
	app.management_ui["immersive08_finance_tab"] = "wages"
	app._navigate("Finances")

func _open_profile(id: String, section: String = "", control_id: String = "") -> void:
	if _find(id).is_empty(): return
	_remember(control_id if not control_id.is_empty() else action_id("ContractProfile", id))
	app.navigation_controller.open_entity({"kind":"player", "id":id, "section":section})

func _open_quote(id: String) -> void:
	var player := _find(id)
	if player.is_empty() or not app._live().is_empty(): return
	_remember(action_id("ContractRenew", id))
	app.selected_player = id
	app.SquadViews.contract(app, player, false)
	var dialog := app.get_node_or_null("ContractOffer")
	if dialog != null: dialog.tree_exited.connect(func(): call_deferred("_restore_focus"), CONNECT_ONE_SHOT)

func _restore_focus() -> void:
	if not is_inside_tree(): return
	if str(state.get("focus", "")).is_empty(): return
	var control := find_child(str(state.get("focus", "")), true, false) as Control
	if control != null and control.is_visible_in_tree(): control.grab_focus()

## ---- Lignes et compteurs de « Contrats en un coup d'œil » ----

## Compteur ou pastille de filtre : un clic filtre le tableau, un second clic retire le filtre.
func _basculer(cle: String, valeur: String) -> void:
	state[cle] = "" if str(state.get(cle, "")) == valeur else valeur
	state.scroll = 0
	state.focus = ("ContractTranche_" if cle == "tranche" else "ContractConseilFiltre_") + valeur.replace("+", "p")
	app._render(false)

func _compter() -> Dictionary:
	var out := {"tranches": {}, "conseils": {}}
	for p: Dictionary in app.model.get("squad", []):
		var t := tranche(mois_restants(p, str(_ctx.today)))
		out.tranches[t] = int(out.tranches.get(t, 0)) + 1
		var c := conseil(p)
		out.conseils[c] = int(out.conseils.get(c, 0)) + 1
	return out

## Compteurs d'échéance dans la bande : un clic filtre le tableau, un second retire le filtre.
func _tranches(filtres: Container) -> void:
	var n := _compter()
	for t: Array in TRANCHES:
		var id := str(t[0])
		var couleur: Color = t[2]
		var nombre := int(n.tranches.get(id, 0))
		var choisi := str(state.tranche) == id
		var ligne := HBoxContainer.new()
		ligne.add_theme_constant_override("separation", 8)
		var mot := _label(str(t[1]), maxi(16, C.px(Commun.CORPS_ONGLET)), Charte.PANNEAU if choisi else Charte.IVOIRE_2)
		mot.autowrap_mode = TextServer.AUTOWRAP_OFF
		mot.add_theme_font_override("font", Charte.TITRE_GRAS)
		ligne.add_child(mot)
		var chiffre := _label(str(nombre), maxi(16, C.px(Commun.CORPS_ONGLET)), Charte.PANNEAU if choisi else couleur if nombre > 0 else Charte.GRIS_VERT)
		chiffre.name = "ContractTrancheNombre_" + id.replace("+", "p")
		chiffre.autowrap_mode = TextServer.AUTOWRAP_OFF
		chiffre.add_theme_font_override("font", Charte.TITRE_GRAS)
		ligne.add_child(chiffre)
		var puce := _link_button("ContractTranche_" + id.replace("+", "p"), ligne, Charte.IVOIRE if choisi else Charte.PANNEAU, "Finit dans %s : %d" % [t[1], nombre], func(): _basculer("tranche", id), Charte.RAYON_PILULE, 14, 2)
		puce.custom_minimum_size.y = maxf(puce.custom_minimum_size.y, _haut_filtre())
		puce.set_meta("choisi", choisi)
		filtres.add_child(puce)
