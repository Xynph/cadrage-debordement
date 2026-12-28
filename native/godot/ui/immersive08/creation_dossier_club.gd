extends RefCounted
## Repères du club choisi dans le dossier de création Monde.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Entry = preload("res://ui/entry_screens.gd")
const GameSkin = preload("res://ui/game_skin.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Visuel = preload("res://ui/selections_visuel.gd")

static func localisation(club: Dictionary) -> PackedStringArray:
	var city: Variant = club.get("city")
	if city is String and not city.strip_edges().is_empty():
		return PackedStringArray(["Ville", city.strip_edges()])
	var territoire := club.duplicate()
	territoire.erase("city")
	var valeur := Entry._territory(territoire)
	var region := str(club.get("region", ""))
	var pays := str(club.get("country", ""))
	var est_region := (pays == "JP" and valeur != "Japon") or (region.begins_with("nat-") and valeur != "France")
	return PackedStringArray(["Région" if est_region else "Pays", valeur])

static func rangs(parent: VBoxContainer, club: Dictionary) -> void:
	var roster: Variant = club.get("startingRoster")
	if not roster is Dictionary: return
	var comparaison := GridContainer.new()
	comparaison.name = "CreationComparison"
	comparaison.columns = 3
	comparaison.add_theme_constant_override("h_separation", C.px(8))
	comparaison.add_theme_constant_override("v_separation", C.px(2))
	comparaison.add_child(C.fill(Control.new()))
	for role: String in ["Titulaires", "Remplaçants"]:
		var entete := C.label(role, 16, C.MUTED, true, 700)
		entete.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		comparaison.add_child(entete)
	_poste(comparaison, roster, "strengths", "strengthDetail", "Atout actuel", "Atout", Charte.CONDITION)
	_poste(comparaison, roster, "needs", "weaknessDetail", "Marge de progression", "Marge", Charte.INTENSIF)
	if comparaison.get_child_count() == comparaison.columns:
		comparaison.free()
	else:
		parent.add_child(comparaison)

static func _poste(parent: GridContainer, roster: Dictionary, poste: String, cle: String, titre: String, id: String, teinte: Color) -> void:
	var detail: Variant = roster.get(cle)
	if not detail is Dictionary: return
	var total := int(detail.get("clubs", 0))
	if total <= 0: return
	var titulaires := _texte_rang(detail.get("starters"), total)
	var remplacants := _texte_rang(detail.get("reserves"), total)
	if titulaires.is_empty() and remplacants.is_empty(): return
	var colonne := C.v(0)
	colonne.add_child(C.wrap(titre, 18, C.IVORY, true, 700))
	var position := str(roster.get(poste, "")).strip_edges()
	if not position.is_empty():
		colonne.add_child(C.wrap(position, 16, C.MUTED, true))
	parent.add_child(C.fill(colonne))
	parent.add_child(_pastille_rang(titulaires, id + "Titulaires", teinte))
	parent.add_child(_pastille_rang(remplacants, id + "Remplacants", teinte))

static func _texte_rang(ligne: Variant, total: int) -> String:
	if not ligne is Dictionary: return ""
	var rang := int(ligne.get("rank", 0))
	if rang < 1 or rang > total: return ""
	var ordinal := "%d%s" % [rang, "er" if rang == 1 else "e"]
	var ex_aequo := " ex æquo" if bool(ligne.get("tied", false)) else ""
	return "%s%s / %d clubs" % [ordinal, ex_aequo, total]

static func _pastille_rang(texte: String, id: String, teinte: Color) -> Control:
	if texte.is_empty(): return Control.new()
	var pastille := Visuel._puce(texte, teinte, "", 18)
	pastille.set_meta("immersive_style_applied", true)
	pastille.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ligne := pastille.get_child(0) as HBoxContainer
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(ligne.get_child(0) as Label).name = "CreationRang" + id
	return pastille

static func palmares(app: Control, page: Control, parent: VBoxContainer, club: Dictionary, compacte: bool) -> void:
	var history: Variant = club.get("history")
	if not history is Dictionary: return
	var donnees: Variant = history.get("results")
	if not donnees is Array: return
	var resultats: Array = []
	for resultat: Variant in donnees:
		# Une finale gagnée est déjà dans les titres : même règle que la fiche du club, pas de ligne « Finaliste ».
		if resultat is Dictionary and not str(resultat.get("competition", "")).is_empty() and resultat.get("wonFinal") != true:
			resultats.append(resultat)
	if resultats.is_empty(): return
	var liste := C.v(3)
	liste.name = "CreationPalmaresListe"
	liste.add_child(C.label("PALMARÈS", 16, C.MUTED, true, 700))
	liste.add_child(_lignes_palmares(app, resultats))
	parent.add_child(liste)
	liste.visible = not compacte
	var total := 0
	var competition := ""
	for resultat: Dictionary in resultats:
		var titres := int(resultat.get("titles", 0))
		total += titres
		if titres > 0 and competition.is_empty(): competition = str(resultat.competition)
	var texte := "Palmarès · %d titre%s  →" % [total, "s" if total > 1 else ""] if total > 0 else "Palmarès  →"
	var ouvrir := func(): _ouvrir_palmares(app, page, parent.get_node("CreationPalmaresBouton") as Button, resultats)
	var bouton := Visuel._pilule(texte, Charte.IVOIRE_2, ouvrir, "CreationPalmaresBouton", "", 18)
	if total > 0: bouton.icon = Entry._trophy_texture(competition)
	bouton.add_theme_constant_override("icon_max_width", maxi(18, C.px(24)))
	bouton.set_meta("immersive_style_applied", true)
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(bouton)
	bouton.visible = compacte

static func _lignes_palmares(app: Control, resultats: Array) -> VBoxContainer:
	var lignes := C.v(3)
	lignes.name = "CreationHonours"
	for i in resultats.size():
		var resultat: Dictionary = resultats[i]
		var competition := str(resultat.competition)
		var titres := int(resultat.get("titles", 0))
		var panneau := PanelContainer.new()
		panneau.set_meta("immersive_style_applied", true)
		panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panneau.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU_2 if i % 2 == 0 else Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PETIT, 2))
		lignes.add_child(panneau)
		var ligne := C.h(8)
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panneau.add_child(ligne)
		var picto := TextureRect.new()
		picto.name = "CreationTrophy_" + competition
		picto.texture = Entry._trophy_texture(competition) if titres > 0 else C.icon_texture("flag", C.MUTED)
		picto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picto.custom_minimum_size = Vector2.ONE * maxi(20, C.px(28))
		picto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.add_child(picto)
		var annee := int(resultat.get("year", 0))
		var bilan := Entry._history_placement(resultat)
		if titres > 0:
			bilan = "%d titre%s" % [titres, "s" if titres > 1 else ""]
			if annee > 0: bilan += " · %d" % annee
		var nom := Entry._history_competition(app, competition)
		var texte := C.wrap(nom, 17, C.IVORY, true, 700)
		texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ligne.add_child(C.fill(texte))
		var resultat_texte := C.label(bilan, 17, C.IVORY if titres > 0 else C.MUTED, true, 700)
		resultat_texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ligne.add_child(resultat_texte)
	return lignes

static func ajouter_photo(parent: VBoxContainer, club: Dictionary, densifier: bool) -> bool:
	var image := GameSkin.club_picture(club, "city", false, false)
	if not bool(image.get_meta("has_photo", false)):
		image.free()
		return false
	image.name = "CreationPhotoVille"
	# La photo prend l'espace libre au-dessus du lien, avec une place garantie lors du calcul de l'encombrement.
	image.custom_minimum_size.y = C.px(194 if densifier else 160)
	image.mouse_filter = Control.MOUSE_FILTER_PASS
	var texture := image.get_child(0) as TextureRect
	texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(C.fill(image, true))
	return true

## S’il manque de la place, dans l’ordre : le bandeau se resserre, la photo de ville cède de la hauteur (elle reste entière),
## les interlignes se resserrent, le titre « PALMARÈS » s’efface, le palmarès se replie en bouton, puis « Fondé en », la localisation et la saison passée s’effacent.
static func ajuster(lower: ScrollContainer, more: VBoxContainer, banner: Control, facts: GridContainer) -> void:
	if lower.size.y <= 0 or more.size.x <= 0 or banner == null: return
	var hauteur := banner.custom_minimum_size.y
	# Attend le réagencement avant de calculer le gain restant.
	if banner.size.y > hauteur + 0.5: return
	var manque := more.get_combined_minimum_size().y - lower.size.y
	if manque <= 0.5: return
	var plancher := (banner.get_child(2) as Control).get_combined_minimum_size().y + C.px(8)
	var cible := maxf(plancher, hauteur - ceilf(manque))
	if cible < hauteur:
		banner.custom_minimum_size.y = cible
		return
	var photo := more.get_node_or_null("CreationPhotoVille") as Control
	if photo != null and photo.visible:
		# Entier : la hauteur relue est en simple précision, un plancher à virgule figerait la boucle sur la photo.
		var minimum := ceilf(maxf(64.0, photo.size.x * .18)) + 1.0
		if photo.custom_minimum_size.y > minimum:
			photo.custom_minimum_size.y = maxf(minimum, photo.custom_minimum_size.y - ceilf(manque))
			return
	var liste := more.get_node_or_null("CreationPalmaresListe") as Control
	if liste != null and liste.visible:
		# D’abord les interlignes : quelques pixels suffisent souvent à garder le palmarès en lignes.
		var ecart := more.get_theme_constant("separation")
		var plancher_ecart := C.px(3)
		if ecart > plancher_ecart:
			var intervalles := more.get_children().filter(func(n: Node) -> bool: return n is Control and (n as Control).visible).size() - 1
			more.add_theme_constant_override("separation", maxi(plancher_ecart, ecart - ceili(manque / maxf(1.0, intervalles))))
			return
		# Puis le titre « PALMARÈS » : les trophées se reconnaissent sans lui, et les lignes restent.
		var titre := liste.get_child(0) as Control if liste.get_child_count() > 1 else null
		if titre != null and titre.visible:
			titre.hide()
			return
		liste.hide()
		(more.get_node("CreationPalmaresBouton") as Button).show()
		return
	if facts == null: return
	for nom: String in ["CreationFondation", "CreationLocalisation", "CreationSaisonPassee"]:
		var cle := facts.get_node_or_null(nom) as Label
		if cle != null and cle.visible:
			cle.hide()
			(facts.get_child(cle.get_index() + 1) as Control).hide()
			return

static func _ouvrir_palmares(app: Control, page: Control, bouton: Button, resultats: Array) -> void:
	if page.has_node("CreationPalmaresCalque"): return
	var calque := CanvasLayer.new()
	calque.name = "CreationPalmaresCalque"
	calque.layer = 10
	page.add_child(calque)
	var fenetre := Control.new()
	fenetre.name = "CreationPalmaresFenetre"
	calque.add_child(fenetre)
	fenetre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fermer := func() -> void:
		fenetre.hide()
		calque.queue_free()
		if bouton.is_visible_in_tree(): bouton.grab_focus()
	PetiteFenetre.enregistrer(fenetre, fermer)
	var refermer := func() -> void: PetiteFenetre.fermer_derniere(page.get_tree())
	var voile := Button.new()
	voile.name = "CreationPalmaresVoile"
	voile.focus_mode = Control.FOCUS_NONE
	var fond_voile := StyleBoxFlat.new()
	fond_voile.bg_color = Color(Charte.NUIT, 0.45)
	for etat: String in ["normal", "hover", "pressed"]:
		voile.add_theme_stylebox_override(etat, fond_voile)
	voile.pressed.connect(refermer)
	fenetre.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fenetre.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cadre := PanelContainer.new()
	cadre.mouse_filter = Control.MOUSE_FILTER_STOP
	cadre.custom_minimum_size.x = C.px(540)
	cadre.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.PANNEAU, Charte.RAYON_PANNEAU, C.px(20)))
	centre.add_child(cadre)
	var contenu := C.v(8)
	cadre.add_child(contenu)
	var titre := C.h(6)
	contenu.add_child(titre)
	titre.add_child(C.fill(C.label("Palmarès", 24, C.IVORY, true, 700)))
	var croix := Button.new()
	croix.name = "CreationPalmaresFermer"
	croix.text = "✕"
	croix.accessibility_name = "Fermer"
	croix.set_meta("immersive_style_applied", true)
	C.style_bouton_lien(croix, 22)
	croix.focus_mode = Control.FOCUS_ALL
	croix.custom_minimum_size = Vector2.ONE * C.TARGET_MIN
	croix.focus_next = NodePath(".")
	croix.focus_previous = NodePath(".")
	croix.pressed.connect(refermer)
	titre.add_child(croix)
	var defilement := ScrollContainer.new()
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defilement.custom_minimum_size.y = minf(fenetre.get_viewport_rect().size.y * 0.55, C.px(48 * resultats.size()))
	contenu.add_child(defilement)
	defilement.add_child(C.fill(_lignes_palmares(app, resultats)))
	croix.grab_focus()
