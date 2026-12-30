extends RefCounted
## Barre « Qui mène le match ? » (maquette prepa-C choisie par Léo le 10/12/2026), au bas de la Préparation et de
## l'avant-match : la date, « Je dirige » ou « Le staff s'en charge » (visage de Gabi). Un clic enregistre le choix de la
## rencontre (choix_match.gd) sans rien envoyer au moteur. Tailles en unités du gabarit de la coque.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Choix = preload("res://ui/choix_match.gd")
const Delegue = preload("res://ui/immersive08/avant_match_delegation.gd")
const Socle = preload("res://ui/immersive08/match_avant_socle.gd")

const HAUTEUR := 76.0
const BOUTON := Vector2(396, 60)
const VISAGE := 46.0

## `apres(qui)` : l'écran se met à jour après un clic. `lien` : lien facultatif au bout droit de la barre.
static func creer(app: Control, next: Dictionary, apres: Callable = Callable(), lien: Control = null) -> PanelContainer:
	var barre := PanelContainer.new()
	barre.name = "QuiMeneBarre"
	barre.set_meta("immersive_style_applied", true)
	var style := Charte.style_pilule(Charte.PANNEAU, Charte.OR, C.px(34), C.px(6))
	style.set_border_width_all(2)
	barre.add_theme_stylebox_override("panel", style)
	barre.custom_minimum_size.y = C.px(HAUTEUR)
	var ligne := HBoxContainer.new()
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_theme_constant_override("separation", C.px(16))
	barre.add_child(ligne)
	var gauche := _cote()
	ligne.add_child(gauche)
	gauche.add_theme_constant_override("separation", C.px(32))
	var titre := _texte("QUI MÈNE LE MATCH ?", 31, Charte.IVOIRE, Charte.TITRE_EXTRA)
	titre.name = "QuiMeneTitre"
	gauche.add_child(titre)
	var date := _texte(_quand(next), 21, Charte.IVOIRE_2, C.BODY)
	date.name = "QuiMeneDate"
	date.clip_text = true
	date.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	date.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gauche.add_child(date)
	var moi := _bouton(app, "QuiMeneMoi", "Je dirige", false)
	var staff := _bouton(app, "QuiMeneStaff", "Le staff s’en charge", true)
	ligne.add_child(moi)
	ligne.add_child(staff)
	var droite := _cote()
	droite.name = "QuiMeneDroite"
	droite.alignment = BoxContainer.ALIGNMENT_END
	ligne.add_child(droite)
	if lien != null:
		lien.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		droite.add_child(lien)
	var peindre := func():
		var choisi := Choix.qui(app)
		_peindre(moi, choisi == "moi")
		_peindre(staff, choisi == "staff")
	peindre.call()
	for paire: Array in [[moi, "moi"], [staff, "staff"]]:
		(paire[0] as Button).pressed.connect(func():
			Choix.choisir(app, str(paire[1]))
			peindre.call()
			# Le bouton principal (« SIMULER » si le staff mène) suit le choix aussitôt.
			if app.has_method("_update_live_bar"): app._update_live_bar()
			if apres.is_valid(): apres.call(str(paire[1])))
	return barre

## Lien du bout droit : la présélection se règle dans Club › Staff › Responsabilités. Nul si l'onglet n'existe pas.
static func lien_reglages(app: Control) -> Button:
	var projection: Variant = app.model.get("clubLife", {}).get("responsabilites")
	if not (projection is Dictionary and projection.get("available", false) == true): return null
	var lien := Button.new()
	lien.name = "QuiMeneReglages"
	lien.text = "Réglages du staff →"
	lien.set_meta("immersive_style_applied", true)
	lien.flat = true
	lien.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	lien.custom_minimum_size.y = maxf(26.0, C.px(52))
	lien.add_theme_font_override("font", C.BODY)
	lien.add_theme_font_size_override("font_size", C.font_px(19))
	lien.add_theme_color_override("font_color", Charte.IVOIRE_2)
	lien.add_theme_color_override("font_hover_color", Charte.OR)
	lien.pressed.connect(func(): load("res://ui/immersive08/staff_responsabilites.gd").ouvrir(app))
	return lien

## Hauteur libre de l'espace de travail au-delà des 1230 unités de la page (le Bureau descend jusque-là). Calculée avant
## la mise en page, avec les mesures de la coque (shell.gd) : barre du haut, rail, marges et pied de page.
static func place_en_plus(app: Control, base: float = 1230.0) -> float:
	var marge: Control = app.get("workspace_inset")
	if marge == null or not is_instance_valid(marge): return 0.0
	var scene := marge.get_parent() as Control
	var travail := scene.get_parent() as Control
	var coque := travail.get_parent() as Control
	var gabarit := coque.get_parent() as Control
	var dessus := 0.0
	for enfant: Control in travail.get_children():
		if enfant != scene and enfant.visible: dessus += enfant.get_combined_minimum_size().y
	var rail := 0.0
	for enfant: Control in coque.get_children():
		if enfant != travail and enfant.visible: rail += enfant.get_combined_minimum_size().x
	var facteur := minf(1.0, (gabarit.size.x - rail) / float(C.px(2312)))
	if facteur <= 0.0 or gabarit.scale.y <= 0.0: return 0.0
	var pied := maxf(C.px(44), 38.0 / gabarit.scale.y)
	var libre := (gabarit.size.y - dessus) / facteur - marge.get_theme_constant("margin_top") - marge.get_theme_constant("margin_bottom") - pied - C.px(16)
	# 4 unités de marge : les arrondis au pixel ne font jamais apparaître de barre de défilement (720p).
	return clampf(floorf(libre / C.density - base) - 4.0, 0.0, 200.0)

## « sam. 28 nov. · 14:30 ».
static func _quand(next: Dictionary) -> String:
	var morceaux := PackedStringArray()
	var date := str(next.get("date", ""))
	if not date.is_empty(): morceaux.append(Socle.date_courte(date).trim_suffix(" " + date.left(4)))
	if next.get("kickoffLocal") is String and not str(next.kickoffLocal).is_empty(): morceaux.append(str(next.kickoffLocal))
	return " · ".join(morceaux)

static func _cote() -> HBoxContainer:
	var cote := HBoxContainer.new()
	cote.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cote.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return cote

static func _texte(valeur: String, taille: int, couleur: Color, police: Font) -> Label:
	var label := Label.new()
	label.text = valeur
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_font_override("font", police)
	label.add_theme_font_size_override("font_size", C.font_px(taille))
	label.add_theme_color_override("font_color", couleur)
	return label

## Toute la pilule est le bouton ; son texte (transparent) est celui dessiné dedans, à côté du visage.
static func _bouton(app: Control, nom: String, libelle: String, gabi: bool) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.text = libelle
	bouton.clip_text = true
	bouton.set_meta("immersive_style_applied", true)
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.custom_minimum_size = Vector2(C.px(BOUTON.x), C.px(BOUTON.y))
	bouton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
		bouton.add_theme_color_override(cle, Color.TRANSPARENT)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bouton.add_child(centre)
	var ligne := HBoxContainer.new()
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_theme_constant_override("separation", C.px(16))
	centre.add_child(ligne)
	var disque := Delegue.Disque.new()
	disque.name = "Visage"
	disque.couleur = Charte.MORAL if gabi else Charte.OR
	disque.custom_minimum_size = Vector2(C.px(VISAGE), C.px(VISAGE))
	disque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(disque)
	if gabi: Delegue._visage_gabi(disque.fond, float(C.px(VISAGE)))
	else:
		var icone := TextureRect.new()
		icone.texture = C.icon_texture("person", Charte.IVOIRE)
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disque.fond.add_child(icone)
		icone.position = Vector2.ONE * (C.px(VISAGE) * .2)
		icone.size = Vector2.ONE * (C.px(VISAGE) * .6)
	var mot := _texte(libelle.to_upper(), 26, Charte.IVOIRE, Charte.TITRE_EXTRA)
	mot.name = "Mot"
	ligne.add_child(mot)
	return bouton

## Choisi : pilule crème et coche dans le nom accessible ; l'autre : contour discret.
static func _peindre(bouton: Button, choisi: bool) -> void:
	var fond := Charte.style_pilule(Charte.CREME if choisi else Charte.PANNEAU_2, Charte.CREME if choisi else Charte.FILET, 0, 0)
	var survol := Charte.style_pilule(Charte.CREME if choisi else Charte.PANNEAU_3, Charte.CREME if choisi else Charte.IVOIRE_3, 0, 0)
	for look in ["normal", "pressed", "disabled"]: bouton.add_theme_stylebox_override(look, fond)
	for look in ["hover", "hover_pressed"]: bouton.add_theme_stylebox_override(look, survol)
	var focus := Charte.style_pilule(Color.TRANSPARENT, Charte.IVOIRE, 0, 0)
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(maxf(2.0, C.px(4)))
	bouton.add_theme_stylebox_override("focus", focus)
	(bouton.find_child("Mot", true, false) as Label).add_theme_color_override("font_color", Charte.ENCRE if choisi else Charte.IVOIRE)
	bouton.set_meta("choisi", choisi)
	bouton.accessibility_name = "Qui mène le match : %s%s" % [bouton.text, " (choisi)" if choisi else ""]
