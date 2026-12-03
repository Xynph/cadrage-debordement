extends RefCounted
## Variantes locales du dossier de création Monde, pour la comparaison par captures.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Entry = preload("res://ui/entry_screens.gd")
const G = preload("res://ui/carnet_skin.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Visuel = preload("res://ui/selections_visuel.gd")

static func variante(ctx: Dictionary) -> String:
	if ctx.mode != "world-champ" or (ctx.selected as Dictionary).is_empty(): return ""
	var mode := OS.get_environment("CD_MAQUETTE_DOSSIER")
	return mode if mode in ["rangs", "ville"] else ""

static func ajouter(app: Control, dossier: VBoxContainer, club: Dictionary, compact: bool) -> void:
	var groupe: Variant = club.get("startingRoster")
	if groupe is Dictionary: _comparaison(dossier, groupe)
	var historique: Variant = club.get("history")
	if not historique is Dictionary: return
	var resultats: Array = historique.get("results", [])
	if not resultats.is_empty(): _palmares(app, dossier, resultats, compact)

static func _comparaison(dossier: VBoxContainer, groupe: Dictionary) -> void:
	var atout: Variant = groupe.get("strengthDetail")
	var marge: Variant = groupe.get("weaknessDetail")
	if not atout is Dictionary and not marge is Dictionary: return
	var table := GridContainer.new()
	table.name = "CreationComparison"
	table.columns = 3
	table.add_theme_constant_override("h_separation", C.px(10))
	table.add_theme_constant_override("v_separation", C.px(3))
	dossier.add_child(table)
	table.add_child(C.fill(Control.new()))
	for libelle: String in ["Titulaires", "Remplaçants"]:
		var entete := C.label(libelle, 16, C.MUTED, true, 700)
		entete.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		table.add_child(entete)
	_rangs(table, "Atout", "Atout actuel", str(groupe.get("strengths", "")), atout if atout is Dictionary else {}, Charte.CONDITION)
	_rangs(table, "Marge", "Marge de progression", str(groupe.get("needs", "")), marge if marge is Dictionary else {}, Charte.INTENSIF)

static func _rangs(table: GridContainer, cle: String, titre: String, poste: String, detail: Dictionary, couleur: Color) -> void:
	var intitule := C.v(0)
	table.add_child(intitule)
	intitule.add_child(C.label(titre, 18, C.IVORY, true, 700))
	if not poste.is_empty(): intitule.add_child(C.wrap(poste, 16, C.MUTED, true))
	_rang(table, "CreationRank_" + cle + "_Titulaires", detail.get("starters", {}), int(detail.get("clubs", 0)), couleur)
	_rang(table, "CreationRank_" + cle + "_Remplacants", detail.get("reserves", {}), int(detail.get("clubs", 0)), couleur)

static func _rang(table: GridContainer, nom: String, ligne: Dictionary, clubs: int, couleur: Color) -> void:
	var rang := int(ligne.get("rank", 0))
	var valeur := "—"
	if rang > 0 and clubs > 0:
		valeur = "%d%s%s / %d clubs" % [rang, "er" if rang == 1 else "e", " ex æquo" if ligne.get("tied", false) else "", clubs]
	var pastille := Visuel._puce(valeur, couleur if rang > 0 else C.MUTED, "", 18)
	pastille.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# La puce commune contient une ligne et son étiquette, sans pictogramme ici.
	var contenu := pastille.get_child(0) as HBoxContainer
	contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(contenu.get_child(0) as Label).name = nom
	table.add_child(pastille)

static func _palmares(app: Control, dossier: VBoxContainer, resultats: Array, compact: bool) -> void:
	var bloc := C.v(0)
	bloc.name = "CreationHonours"
	dossier.add_child(bloc)
	var detail := C.v(3)
	detail.name = "CreationHonoursInline"
	bloc.add_child(detail)
	detail.add_child(C.label("PALMARÈS", 16, C.MUTED, true, 700))
	_lignes_palmares(app, detail, resultats)
	var total := 0
	var competition := ""
	for resultat: Dictionary in resultats:
		var titres := int(resultat.get("titles", 0))
		total += titres
		if titres > 0 and competition.is_empty(): competition = str(resultat.competition)
	var texte := "Palmarès · %d titre%s  →" % [total, "s" if total > 1 else ""] if total > 0 else "Palmarès  →"
	var bouton := Visuel._pilule(texte, Charte.IVOIRE_2, func(): _ouvrir_palmares(app, bloc, resultats), "CreationHonoursButton", "", 18)
	if total > 0: bouton.icon = Entry._trophy_texture(competition)
	bouton.add_theme_constant_override("icon_max_width", maxi(18, C.px(24)))
	bouton.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bloc.add_child(bouton)
	detail.visible = not compact
	bouton.visible = compact

static func _lignes_palmares(app: Control, liste: VBoxContainer, resultats: Array) -> void:
	for i in resultats.size():
		var resultat: Dictionary = resultats[i]
		var competition := str(resultat.competition)
		var titres := int(resultat.get("titles", 0))
		var annee := int(resultat.get("year", 0))
		var panneau := PanelContainer.new()
		panneau.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU_2 if i % 2 == 0 else Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PETIT, 2))
		liste.add_child(panneau)
		var ligne := C.h(8)
		panneau.add_child(ligne)
		var trophee := TextureRect.new()
		trophee.name = "CreationTrophy_" + competition
		if titres > 0: trophee.texture = Entry._trophy_texture(competition)
		trophee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		trophee.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		trophee.custom_minimum_size = Vector2.ONE * maxi(20, C.px(28))
		trophee.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.add_child(trophee)
		ligne.add_child(C.fill(C.wrap(Entry._history_competition(app, competition), 17, C.IVORY, true, 700)))
		var bilan := Entry._history_placement(resultat)
		if titres > 0:
			bilan = "%d titre%s" % [titres, "s" if titres > 1 else ""]
			if annee > 0: bilan += " · %d" % annee
		ligne.add_child(C.label(bilan, 17, C.IVORY if titres > 0 else C.MUTED, true, 700))

static func _ouvrir_palmares(app: Control, origine: Control, resultats: Array) -> void:
	if app.get_node_or_null("CreationHonoursWindow") != null: return
	var calque := ColorRect.new()
	calque.name = "CreationHonoursWindow"
	calque.color = Color(Charte.NUIT, .65)
	app.add_child(calque)
	calque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fermer := func():
		calque.queue_free()
		if not is_instance_valid(origine): return
		var bouton := origine.get_node_or_null("CreationHonoursButton") as Button
		if bouton != null and bouton.is_visible_in_tree(): bouton.grab_focus()
	PetiteFenetre.enregistrer(calque, fermer)
	calque.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: fermer.call())
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calque.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panneau := PanelContainer.new()
	panneau.custom_minimum_size.x = maxi(380, C.px(500))
	var style: StyleBox = load("res://ui/contextual/match_menu_joueur.gd").style_satin(true)
	style.set_content_margin_all(maxi(12, C.px(20)))
	panneau.add_theme_stylebox_override("panel", style)
	centre.add_child(panneau)
	var corps := C.v(6)
	panneau.add_child(corps)
	var titre := C.h(10)
	corps.add_child(titre)
	titre.add_child(C.fill(C.label("PALMARÈS", 24, C.IVORY, true, 800)))
	var croix := Visuel._pilule("✕", Charte.IVOIRE_2, fermer, "CreationHonoursClose", "", 20)
	croix.accessibility_name = "Fermer le palmarès"
	titre.add_child(croix)
	_lignes_palmares(app, corps, resultats)
	croix.grab_focus()

static func ajuster(lower: ScrollContainer, more: Control, banner: Control) -> void:
	if not is_instance_valid(lower) or not lower.is_inside_tree() or lower.size.y <= 0: return
	# Le bandeau peut se resserrer, sans masquer le blason ni les renseignements du club.
	var manque := more.get_combined_minimum_size().y - lower.size.y
	var identite := banner.get_child(2) as Control
	var plancher := identite.get_combined_minimum_size().y + C.px(8)
	var hauteur := maxf(plancher, banner.custom_minimum_size.y - ceilf(maxf(0.0, manque)))
	if not is_equal_approx(hauteur, banner.custom_minimum_size.y):
		banner.custom_minimum_size.y = hauteur
		return
	if manque <= .5: return
	var detail := more.get_node_or_null("CreationHonours/CreationHonoursInline") as Control
	if detail != null and detail.visible:
		detail.hide()
		(detail.get_parent().get_node("CreationHonoursButton") as Control).show()

static func photo_ville(place: Control, club: Dictionary) -> void:
	var photo := G.club_picture(club, "city", false)
	photo.name = "CreationCity"
	photo.custom_minimum_size = Vector2.ZERO
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.hide()
	place.add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	place.resized.connect(func():
		photo.visible = bool(photo.get_meta("has_photo", false)) and place.size.y >= maxf(64.0, place.size.x * .18))
