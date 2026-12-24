extends RefCounted
## Personnalisation (choix de Léo du 07/12/2026 : « Deux affiches pleine hauteur ») : le jeu de base à gauche,
## l'import (ou le fichier installé) à droite, un clic sur l'affiche choisit. La même page sert dans les paramètres.
const G = preload("res://ui/carnet_skin.gd")
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Editorial = preload("res://ui/entry_editorial.gd")
const PastillesClub = preload("res://ui/immersive08/pastilles_club.gd")
const ETAPES := [["Ouvrir", "folder"], ["Vérifier", "search"], ["Installer", "check"]]

## Zone d'import en pointillés : une archive et son extension.
class ZoneDepot extends Control:
	var teinte := Color.WHITE
	func _draw() -> void:
		var r := Rect2(Vector2(2, 2), size - Vector2(4, 4))
		if r.size.x < 40 or r.size.y < 40: return
		var rayon := minf(C.px(28), r.size.y / 4.0)
		draw_rect(r.grow(-rayon / 2.0), Color(teinte, .06))
		var bord := Color(teinte, .6)
		var epais := maxf(2.0, C.px(4))
		var a := r.position
		var b := r.end
		draw_dashed_line(Vector2(a.x + rayon, a.y), Vector2(b.x - rayon, a.y), bord, epais, 10.0)
		draw_dashed_line(Vector2(a.x + rayon, b.y), Vector2(b.x - rayon, b.y), bord, epais, 10.0)
		draw_dashed_line(Vector2(a.x, a.y + rayon), Vector2(a.x, b.y - rayon), bord, epais, 10.0)
		draw_dashed_line(Vector2(b.x, a.y + rayon), Vector2(b.x, b.y - rayon), bord, epais, 10.0)
		for coin in [[Vector2(a.x + rayon, a.y + rayon), PI], [Vector2(b.x - rayon, a.y + rayon), PI * 1.5], [Vector2(b.x - rayon, b.y - rayon), 0.0], [Vector2(a.x + rayon, b.y - rayon), PI * .5]]:
			draw_arc(coin[0], rayon, coin[1], coin[1] + PI / 2.0, 12, bord, epais, true)
		var haut := minf(C.px(92), r.size.y * .45)
		var large := haut * .76
		var o := Vector2((size.x - large) / 2.0, size.y * .4 - haut / 2.0)
		var pli := large * .3
		draw_polyline(PackedVector2Array([o, o + Vector2(large - pli, 0), o + Vector2(large, pli), o + Vector2(large, haut), o + Vector2(0, haut), o]), teinte, epais, true)
		for cran in 4:
			var x := large * (.34 if cran % 2 == 0 else .5)
			draw_rect(Rect2(o + Vector2(x, haut * (.1 + cran * .13)), Vector2(large * .16, haut * .08)), teinte)
		draw_rect(Rect2(o + Vector2(large * .32, haut * .66), Vector2(large * .36, haut * .2)), teinte, false, epais)

static func _action(button: Button, primary: bool = false, height: int = 42) -> void:
	Editorial.action(button, primary, false, height)
	# Même police condensée que les titres de la page (« Personnalisation », « Jeu de base »).
	button.add_theme_font_override("font", C.BOLD)

## Écran plein cadre (hors coque) : logo, titre, fil des étapes, place de Gabi, puis les deux affiches.
static func cadre(app: Control, page: Control) -> Control:
	var shell := PanelContainer.new()
	shell.name = "ImmersiveIdentityWorkspace"
	Editorial.surface(shell, C.BG, Color.TRANSPARENT, 0)
	var column := C.v(0)
	shell.add_child(column)
	var barre := PanelContainer.new()
	barre.name = "PacksTopbar"
	var style := C.box(C.PANEL, C.LINE, 0, 0)
	Charte.sans_ombre(style)
	style.set_border_width_all(0)
	style.border_width_bottom = 1
	style.content_margin_left = C.px(48)
	style.content_margin_right = C.px(48)
	barre.add_theme_stylebox_override("panel", style)
	barre.custom_minimum_size.y = C.px(110)
	barre.set_meta("immersive_style_applied", true)
	column.add_child(barre)
	var rang := C.h(34)
	barre.add_child(rang)
	var logo := TextureRect.new()
	logo.name = "EntryWordmark"
	logo.texture = load("res://branding/rugby-legacy-27-logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(C.px(220), C.px(90))
	var composite := ShaderMaterial.new()
	composite.shader = load("res://branding/black_key.gdshader")
	logo.material = composite
	logo.tooltip_text = "Rugby Legacy 27"
	logo.accessibility_name = "Rugby Legacy 27"
	logo.mouse_filter = Control.MOUSE_FILTER_PASS
	rang.add_child(logo)
	Editorial.divider(rang)
	var titre := C.label("Personnalisation", 48, C.IVORY, true, 700)
	titre.uppercase = true
	titre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rang.add_child(titre)
	# Le fil « Fichier › Club › Carrière » n'a de sens qu'avant la carrière.
	if app.pack_manager.scope == "creation":
		var fil := C.h(16)
		fil.name = "PacksSteps"
		fil.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rang.add_child(fil)
		for index in 3:
			if index > 0: fil.add_child(C.label("›", 26, C.FAINT, false))
			var actif := index == 0
			fil.add_child(_pastille("%d  %s" % [index + 1, ["Fichier", "Club", "Carrière"][index]], "", Charte.ENCRE if actif else C.MUTED, Charte.OR if actif else Color.TRANSPARENT, Color.TRANSPARENT, 26, 46))
	rang.add_child(C.fill(Control.new()))
	rang.add_child(_place_gabi())
	var body := C.margin(50)
	body.add_theme_constant_override("margin_top", C.px(34))
	body.add_theme_constant_override("margin_bottom", C.px(24))
	C.fill(body, true)
	column.add_child(body)
	body.add_child(page)
	return shell

static func _place_gabi() -> Control:
	var slot := Control.new()
	slot.name = "PacksGabiSlot"
	slot.custom_minimum_size = Vector2(150, 34)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return slot

static func page(app: Control, target_scope: String = "") -> Control:
	var window_size := app.get_window().size
	C.configure(window_size.y, window_size.x)
	C.plancher = 12  # hors coque, rien n'est réduit : le plancher relevé d'une carrière quittée ne reste pas
	var autonome := target_scope.is_empty()
	var page := C.v(18 if autonome else 10)
	page.name = "CarnetPacks"
	C.fill(page, true)
	var creation: bool = (app.pack_manager.scope if autonome else target_scope) == "creation"
	var edition := str({"world-champ":"MONDE", "world-nationale":"MONDE + FÉDÉRALE", "world-japan":"MONDE + JAPON", "world-pacific":"MONDE + PACIFIQUE", "world":"MONDE"}.get(app.pack_manager.mode(target_scope), "FRANCE 30"))
	var installed: Array = app.pack_manager.installed(target_scope)
	var preview: Dictionary = app.pack_manager.preview(target_scope)
	var compatible: bool = creation or app.model.get("meta", {}).get("database", {}).get("active", false)
	var packs: Dictionary = app.model.get("packs", {})
	var selected: String = app.pack_manager.selected_id(target_scope)
	if not compatible:
		page.add_child(C.wrap("Cette carrière ne prend pas en charge les fichiers personnalisés.", 24, C.ALERT))
	var stockage := str(packs.get("storageWarning", ""))
	if not stockage.is_empty(): page.add_child(C.wrap(stockage, 24, C.ALERT))
	if not app.last_error.is_empty(): page.add_child(C.wrap(app.last_error, 24, C.ALERT))

	var affiches := C.h(37 if autonome else 20)
	affiches.name = "PackAffiches"
	C.fill(affiches, true)
	page.add_child(affiches)
	_affiche_base(app, affiches, selected, compatible, target_scope)
	var inspected_id := str(preview.get("id", ""))
	var inspected_installed := installed.any(func(pack: Dictionary): return str(pack.id) == inspected_id)
	var analysing := not preview.is_empty() and not inspected_installed
	if not analysing and installed.is_empty():
		_affiche_import(app, affiches, not autonome)
	else:
		_affiche_fichiers(app, affiches, preview if analysing else {}, installed, selected, compatible, creation, inspected_id if inspected_installed else "", target_scope)

	var footer := C.h(16)
	footer.name = "PacksFooter"
	page.add_child(footer)
	if autonome:
		var back := C.button("← Retour", app.pack_manager.back)
		back.name = "PackBack"
		_action(back)
		footer.add_child(back)
		if not app._has_career() or app.pack_manager.return_route in ["Création", "Accueil"]:
			footer.add_child(_pastille("Échap", "", C.MUTED, Color.TRANSPARENT, C.LINE, 20, 32))
	var edition_label := C.label(("NOUVELLE CARRIÈRE" if creation else "CARRIÈRE EN COURS") + "  /  " + edition, 22, C.MUTED)
	edition_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(edition_label)
	var status := C.wrap("Analyse en cours…" if app.waiting else "", 22)
	C.fill(status)
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(status)
	if autonome: app.status = status
	# Packs abonnés sur le Steam Workshop : liste vide tant que Steamworks n'est pas configuré (steam/steam.json).
	var abonnes: Array = app.pack_manager.workshop_packs()
	for index in abonnes.size():
		var workshop_pack: Dictionary = abonnes[index]
		var subscribed := C.button("Workshop · fichier %d" % (index + 1), app.pack_manager.inspect.bind(str(workshop_pack.path)))
		subscribed.name = "PackWorkshop" + str(workshop_pack.item_id)
		_action(subscribed)
		subscribed.disabled = app.waiting
		footer.add_child(subscribed)
	# L'atelier crée une compétition à 14 clubs hors du Monde : recettes seulement (CD_MODES_HERITES=1).
	if app.model.get("meta", {}).get("legacyModes", false):
		var calendar := C.button("Atelier calendrier", func(): preload("res://ui/competition_editor_view.gd").open(app))
		calendar.name = "OpenCompetitionEditor"
		_action(calendar)
		calendar.disabled = app.waiting
		footer.add_child(calendar)
	# Dans les paramètres, la place de Gabi reste au pied de la page (l'écran plein cadre la porte en haut).
	if not autonome: footer.add_child(_place_gabi())
	return page

# ---------------------------------------------------------------------------------------------------------------
# Affiches

## Une affiche : photo plein cadre, voile, bouton couvrant toute la surface (sous le contenu), puis le contenu.
static func _affiche(parent: Container, art: String, voile: float, clic: Button, serre: bool) -> Dictionary:
	var frame := PanelContainer.new()
	frame.set_meta("immersive_style_applied", true)
	var fond := C.box(C.PANEL, Color.TRANSPARENT, C.px(32), 0)
	Charte.sans_ombre(fond)
	frame.add_theme_stylebox_override("panel", fond)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	C.fill(frame, true)
	parent.add_child(frame)
	frame.add_child(C.photo(art, Vector2.ZERO, true, .5))
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(Charte.ENCRE, .05), Color(Charte.ENCRE, .45), Color(Charte.ENCRE, .94)])
	gradient.offsets = PackedFloat32Array([0.0, voile * .55, voile])
	var image := GradientTexture2D.new()
	image.gradient = gradient
	image.fill_to = Vector2.DOWN
	var shade := TextureRect.new()
	shade.texture = image
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(shade)
	clic.set_meta("immersive_style_applied", true)
	clic.clip_text = true
	clic.add_theme_font_override("font", C.BOLD)
	# Le libellé sert au clavier et à la lecture d'écran ; l'affiche dit déjà la même chose.
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		clic.add_theme_color_override(state, Color.TRANSPARENT)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := C.box(Color(Charte.CREME, .06 if state == "hover" else .1 if state == "pressed" else 0.0), Charte.OR if state == "focus" else Color.TRANSPARENT, C.px(32), 0)
		Charte.sans_ombre(style)
		if state == "focus": style.set_border_width_all(maxi(2, C.px(4)))
		clic.add_theme_stylebox_override(state, style)
	clic.mouse_default_cursor_shape = Control.CURSOR_ARROW if clic.disabled else Control.CURSOR_POINTING_HAND
	frame.add_child(clic)
	var inset := C.margin(24 if serre else 44)
	inset.add_theme_constant_override("margin_top", C.px(18 if serre else 30))
	inset.add_theme_constant_override("margin_bottom", C.px(18 if serre else 34))
	frame.add_child(inset)
	var content := C.v(8 if serre else 14)
	inset.add_child(content)
	return {"frame":frame, "content":content}

## Les textes et les boîtes laissent passer le clic jusqu'à l'affiche ; les vraies commandes le gardent.
static func _traversable(node: Node) -> void:
	if node is BaseButton or node is ScrollContainer: return
	if node is Control: (node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children(): _traversable(child)

static func _lisere(frame: Control, teinte: Color) -> void:
	var ring := Panel.new()
	ring.name = "PackActiveRing"
	ring.set_meta("immersive_style_applied", true)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := C.box(Color.TRANSPARENT, teinte, C.px(32), 0)
	Charte.sans_ombre(style)
	style.set_border_width_all(maxi(2, C.px(5)))
	ring.add_theme_stylebox_override("panel", style)
	frame.add_child(ring)

static func _pastille(text: String, icone: String, encre: Color, fond: Color, bord: Color, taille: int, hauteur: int) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.set_meta("immersive_style_applied", true)
	var style := C.box(fond, bord, Charte.RAYON_PILULE, 0)
	Charte.sans_ombre(style)
	style.set_border_width_all(maxi(1, C.px(2)) if bord.a > 0 else 0)
	style.content_margin_left = C.px(18)
	style.content_margin_right = C.px(18)
	pill.add_theme_stylebox_override("panel", style)
	pill.custom_minimum_size.y = C.px(hauteur)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := C.h(8)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	pill.add_child(line)
	if not icone.is_empty():
		var glyph := C.icon(icone, taille, encre)
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(glyph)
	var label := C.label(text, taille, encre, true, 700)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(label)
	return pill

static func _espace(parent: Container) -> void:
	var space := Control.new()
	C.fill(space, true)
	parent.add_child(space)

static func _grand_titre(text: String, taille: int) -> Label:
	var label := C.label(text, taille, C.IVORY, true, 800)
	label.uppercase = true
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label

static func _chiffre(parent: Container, value: Variant, caption: String, teinte: Color, taille: int, en_ligne: bool = false) -> void:
	var column: BoxContainer = C.h(8) if en_ligne else C.v(0)
	parent.add_child(column)
	column.add_child(C.label(G.n(value), taille, teinte, true, 800))
	var legende := C.label(caption, 22, C.MUTED, true, 700)
	legende.uppercase = true
	column.add_child(legende)

static func _affiche_base(app: Control, parent: Container, selected: String, compatible: bool, target_scope: String) -> void:
	var actif := selected == "base"
	var serre := not target_scope.is_empty()
	var clic := Button.new()
	clic.name = "PackUseBase"
	clic.text = "Choisir le jeu de base"
	clic.accessibility_name = clic.text
	clic.disabled = app.waiting or not compatible or actif
	clic.pressed.connect(func(): app.pack_manager.select("base", target_scope))
	var affiche := _affiche(parent, "stade-grand-interieur-plein-soir", .66, clic, serre)
	var content: VBoxContainer = affiche.content
	var haut := C.h(14)
	content.add_child(haut)
	haut.add_child(_pastille("Jeu de base", "star", Charte.OR, Charte.ENCRE, Charte.OR, 22, 42))
	# La règle reste derrière un « i » (aucune phrase d'aide à l'écran).
	var regle := PastillesClub.info("Le calendrier et les règles restent inchangés.", "i", "PackBaseInfo")
	regle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	(regle.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Charte.ENCRE
	haut.add_child(regle)
	haut.add_child(C.fill(Control.new()))
	if actif: haut.add_child(_pastille("Actif", "check", Charte.ENCRE, PastillesClub.VERT, Color.TRANSPARENT, 24, 50))
	elif not clic.disabled: haut.add_child(_pastille("Choisir", "arrow", C.IVORY, Charte.ENCRE, C.IVORY, 24, 50))
	_espace(content)
	content.add_child(_grand_titre("Jeu de base", 56 if serre else 92))
	var jouables: Array = app.pack_manager._catalogue_for(app.pack_manager.mode(target_scope)).filter(func(club: Dictionary): return club.get("playable", true))
	var entry: GDScript = load("res://ui/entry_screens.gd")
	var championnats := {}
	var pays := {}
	for club: Dictionary in jouables:
		if club.has("division"): championnats[str(club.division)] = true
		var groupe: String = entry._creation_country(club)
		pays[groupe] = int(pays.get(groupe, 0)) + 1
	var database: Dictionary = app.pack_manager.database(target_scope)
	var chiffres := C.h(48)
	content.add_child(chiffres)
	var taille := 60 if serre else 112
	_chiffre(chiffres, app.pack_manager.playable_club_count(target_scope), "Clubs jouables", PastillesClub.TURQUOISE, taille)
	_chiffre(chiffres, database.get("startingPlayerCount", database.get("playerCount", 0)), "Joueurs", PastillesClub.BLEU, taille)
	if not championnats.is_empty(): _chiffre(chiffres, championnats.size(), "Championnats", Charte.OR, taille)
	var drapeaux := HFlowContainer.new()
	drapeaux.name = "PackCountries"
	drapeaux.add_theme_constant_override("h_separation", C.px(12))
	drapeaux.add_theme_constant_override("v_separation", C.px(8))
	content.add_child(drapeaux)
	var teintes := [PastillesClub.BLEU, PastillesClub.ROUGE, Charte.CONFIANCE, PastillesClub.VERT]
	var rang := 0
	for groupe: String in entry.CREATION_COUNTRIES:
		if not pays.has(groupe): continue
		var info: Array = entry.CREATION_COUNTRIES[groupe]
		var puce := _pastille(str(info[0]), "" if info[1] != null else "globe", C.IVORY, Color(Charte.ENCRE, .75), Color.TRANSPARENT, 22 if serre else 24, 36 if serre else 44)
		var line := puce.get_child(0) as HBoxContainer
		if info[1] != null:
			var drapeau := TextureRect.new()
			drapeau.texture = info[1]
			drapeau.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			drapeau.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			drapeau.custom_minimum_size = Vector2(C.px(38), C.px(28))
			line.add_child(drapeau)
			line.move_child(drapeau, 0)
		line.add_child(C.label(int(pays[groupe]), 24, teintes[rang % teintes.size()], true, 800))
		drapeaux.add_child(puce)
		rang += 1
	_traversable(content.get_parent())
	if actif: _lisere(affiche.frame, PastillesClub.VERT)

static func _etapes(parent: Container, courante: int) -> void:
	var rang := C.h(12)
	rang.name = "PackSteps"
	parent.add_child(rang)
	for index in ETAPES.size():
		var colonne := C.v(8)
		colonne.name = "PackStep%02d" % (index + 1)
		C.fill(colonne)
		rang.add_child(colonne)
		var barre := Panel.new()
		barre.set_meta("immersive_style_applied", true)
		var style := C.box(PastillesClub.BLEU if index <= courante else Color(Charte.CREME, .12), Color.TRANSPARENT, Charte.RAYON_PILULE, 0)
		Charte.sans_ombre(style)
		barre.add_theme_stylebox_override("panel", style)
		barre.custom_minimum_size.y = maxi(5, C.px(12))
		colonne.add_child(barre)
		var legende := C.h(10)
		colonne.add_child(legende)
		var teinte: Color = PastillesClub.BLEU if index == courante else C.MUTED
		var glyph := C.icon(ETAPES[index][1], 28, teinte)
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		legende.add_child(glyph)
		legende.add_child(C.label(ETAPES[index][0], 25, teinte, true, 700))

## Aucun fichier : toute l'affiche ouvre le sélecteur.
static func _affiche_import(app: Control, parent: Container, serre: bool) -> void:
	var clic := Button.new()
	clic.name = "PackImportZip"
	clic.text = "Importer un fichier"
	clic.accessibility_name = clic.text
	clic.disabled = app.waiting
	clic.pressed.connect(app.pack_manager.choose_file)
	var affiche := _affiche(parent, "match-tunnel", .66, clic, serre)
	var content: VBoxContainer = affiche.content
	content.add_child(_pastille("Import local", "folder", PastillesClub.BLEU, Charte.ENCRE, PastillesClub.BLEU, 22, 42))
	_espace(content)
	content.add_child(_grand_titre("Importer un fichier", 56 if serre else 92))
	var zone := ZoneDepot.new()
	zone.name = "PackDropZone"
	zone.teinte = PastillesClub.BLEU
	zone.custom_minimum_size.y = C.px(130 if serre else 230)
	content.add_child(zone)
	var extension := _pastille(".zip", "", PastillesClub.BLEU, Color(PastillesClub.BLEU, .16), Color.TRANSPARENT, 24, 44)
	zone.add_child(extension)
	extension.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	extension.grow_horizontal = Control.GROW_DIRECTION_BOTH
	extension.grow_vertical = Control.GROW_DIRECTION_BEGIN
	extension.offset_top = -C.px(10 if serre else 22)
	extension.offset_bottom = extension.offset_top
	_etapes(content, 0)
	_traversable(content.get_parent())

## Un fichier analysé ou installé : sa fiche à la place de l'import, les autres fichiers en lignes dessous.
static func _affiche_fichiers(app: Control, parent: Container, preview: Dictionary, installed: Array, selected: String, compatible: bool, creation: bool, spotlight: String, target_scope: String) -> void:
	var featured: Dictionary = {}
	if preview.is_empty():
		# Après l'installation, le fichier qui vient d'arriver passe devant, même si un autre est actif.
		var spotlight_id := spotlight if not spotlight.is_empty() and app.last_command == "pack_install" else selected
		featured = installed[0]
		for pack: Dictionary in installed:
			if str(pack.id) == spotlight_id:
				featured = pack
				break
	var fiche: Dictionary = preview if not preview.is_empty() else featured
	var id := str(fiche.get("id", ""))
	var actif := preview.is_empty() and id == selected
	var serre := not target_scope.is_empty()
	var clic := Button.new()
	clic.name = "PackPosterUse"
	clic.accessibility_name = "Utiliser ce fichier"
	clic.focus_mode = Control.FOCUS_NONE
	clic.disabled = app.waiting or not compatible or actif or not preview.is_empty()
	if preview.is_empty(): clic.pressed.connect(func(): app.pack_manager.select(id, target_scope))
	var affiche := _affiche(parent, "tribune-pleine-jour", .5, clic, serre)
	var content: VBoxContainer = affiche.content
	content.add_theme_constant_override("separation", C.px(6 if serre else 10))
	var haut := C.h(14)
	content.add_child(haut)
	var etat := "Fichier personnalisé · prêt à installer" if not preview.is_empty() else "Fichier personnalisé · actif" if actif else "Fichier personnalisé · installé"
	haut.add_child(_pastille(etat, "check" if actif else "folder", Charte.ENCRE if actif else PastillesClub.BLEU, PastillesClub.VERT if actif else Charte.ENCRE, Color.TRANSPARENT if actif else PastillesClub.BLEU, 22, 42))
	haut.add_child(C.fill(Control.new()))
	var importer := C.button("Importer un fichier", app.pack_manager.choose_file)
	importer.name = "PackImportZip"
	_action(importer, false, maxi(26, C.px(46)))
	for state in ["normal", "disabled"]:
		(importer.get_theme_stylebox(state) as StyleBoxFlat).bg_color = Charte.ENCRE
	importer.disabled = app.waiting
	haut.add_child(importer)
	_espace(content)
	content.add_child(_grand_titre(titre_personnalisation(app, id, target_scope), 40 if serre else 64))
	_inventory(content, fiche, app.pack_manager.playable_club_count(target_scope), serre)
	if not preview.is_empty():
		if preview.get("rightsStatus", "") == "not-cleared-for-public-distribution":
			content.add_child(C.wrap("Droits de redistribution publique des photos et logos à vérifier séparément.", 20))
		var install := C.button("INSTALLER CE FICHIER", app.pack_manager.install.bind(target_scope), true)
		_action(install, true, maxi(28, C.px(58)))
		install.disabled = app.waiting
		install.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		content.add_child(install)
		if not serre: _etapes(content, 1)
	elif not actif or creation:
		_commandes(app, content, id, actif, compatible, creation, true, target_scope)
	var autres := installed.filter(func(pack: Dictionary): return str(pack.id) != str(featured.get("id", "")))
	if not autres.is_empty():
		content.add_child(C.rule())
		# Seule cette liste peut défiler, au-delà de deux autres fichiers. Le résumé passe sous le nom : entier à 1280.
		var defile := ScrollContainer.new()
		defile.name = "PackOthers"
		defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		defile.follow_focus = true
		content.add_child(defile)
		var liste := C.v(6)
		C.fill(liste)
		defile.add_child(liste)
		for pack: Dictionary in autres:
			var autre := str(pack.id)
			var line := C.h(12)
			liste.add_child(line)
			var counts: Dictionary = pack.get("counts", {})
			var identite := C.v(0)
			identite.alignment = BoxContainer.ALIGNMENT_CENTER
			line.add_child(C.fill(identite))
			identite.add_child(C.label(titre_personnalisation(app, autre, target_scope), 26, C.IVORY, true, 700))
			var resume := C.label("%s joueurs · %s blasons de clubs" % [G.n(counts.get("players", 0)), G.n(counts.get("logos", 0))], 21, C.MUTED, false)
			identite.add_child(resume)
			if autre != selected or creation: _commandes(app, line, autre, autre == selected, compatible, creation, false, target_scope)
		# Hauteur de deux lignes réelles, espacement compris : aucune ligne rognée.
		var ajuster := func():
			var vues := mini(liste.get_child_count(), 2)
			var hauteur := float(liste.get_theme_constant("separation") * (vues - 1))
			for index in vues: hauteur += (liste.get_child(index) as Control).get_combined_minimum_size().y
			defile.custom_minimum_size.y = ceilf(hauteur)
		liste.minimum_size_changed.connect(ajuster)
		ajuster.call()
	_traversable(content.get_parent())
	if actif: _lisere(affiche.frame, PastillesClub.VERT)

static func _commandes(app: Control, parent: Container, id: String, actif: bool, compatible: bool, creation: bool, featured: bool, target_scope: String) -> void:
	var actions := C.h(14)
	parent.add_child(actions)
	var hauteur := maxi(28 if featured else 26, C.px(58 if featured else 46))
	if not actif:
		var choice := C.button("UTILISER CE FICHIER  →", func(): app.pack_manager.select(id, target_scope), not creation)
		choice.disabled = app.waiting or not compatible
		_action(choice, not creation, hauteur)
		actions.add_child(choice)
	if creation:
		var start := C.button("Nouvelle carrière", _create_with_pack.bind(app, id), true)
		start.name = "PackNewCareer" if featured else "PackNewCareer_" + id
		start.disabled = app.waiting or app.model.get("meta", {}).get("recoveryRequired", false)
		start.tooltip_text = "Choisir un club avec ce fichier"
		_action(start, true, hauteur)
		actions.add_child(start)

## Le nom du fichier n’est jamais affiché en titre (demande de Léo, 03/12) : « Ma personnalisation », puis « 2 », « 3 »…
## dans l’ordre d’installation. Un fichier pas encore installé prend le numéro suivant.
static func titre_personnalisation(app: Control, id: String, target_scope: String) -> String:
	var fichiers: Array = app.pack_manager.installed(target_scope)
	var rang := fichiers.size()
	for index in fichiers.size():
		if str(fichiers[index].get("id", "")) == id:
			rang = index
			break
	return "Ma personnalisation" if rang == 0 else "Ma personnalisation %d" % (rang + 1)

static func _create_with_pack(app: Control, id: String) -> void:
	if app.waiting:
		app._refuse_action("Attends la fin du traitement avant de continuer.")
		return
	var pages = load("res://ui/immersive08/accueil_pages.gd")
	var entree = load("res://ui/entry_screens.gd")
	# Page ouverte depuis une création en cours : on la reprend. Sinon (Paramètres de l'accueil) : carrière neuve, qui
	# commence par le manager.
	var reprise: bool = pages.depuis_creation(app) or (app.route == "Packs" and app.pack_manager.return_route == "Création" and entree.creation_en_cours(app))
	if id == app.pack_manager.selected_id("creation"):
		if pages.depuis_creation(app): pages.fermer(app)
		elif reprise: app._navigate("Création")
		else: entree.begin_creation(app, true)
	else:
		if not reprise: entree.preparer_creation(app, true)
		app._command("pack_select", {"id":id, "scope":"creation", "mode":app.pack_manager.mode("creation")}, "Création")

static func _inventory(parent: VBoxContainer, pack: Dictionary, playable_clubs: int = -1, serre: bool = false) -> void:
	var counts: Dictionary = pack.get("counts", {})
	var chiffres := C.h(48)
	parent.add_child(chiffres)
	var taille := 36 if serre else 68
	_chiffre(chiffres, playable_clubs if playable_clubs > 0 else counts.get("clubs", 0), "Clubs jouables", PastillesClub.TURQUOISE, taille, serre)
	_chiffre(chiffres, counts.get("players", 0), "Joueurs", PastillesClub.BLEU, taille, serre)
	if counts.has("competitions"):
		_chiffre(chiffres, counts.competitions, "Compétitions", Charte.OR, taille, serre)
	else:
		_chiffre(chiffres, counts.get("logos", 0), "Blasons", Charte.OR, taille, serre)
	var media := [["Portraits", "%s portraits de joueurs" % G.n(int(counts.get("official", 0)) + int(counts.get("synthetic", 0)))]]
	var identities := "%s blasons de clubs" % G.n(counts.get("logos", 0))
	if counts.has("competitionLogos"):
		identities += " · %s logos de compétitions" % G.n(counts.competitionLogos)
	media.append(["Blasons et logos", identities])
	if counts.has("staff"):
		media.append(["Staff", "%s membres · %s portraits" % [G.n(counts.staff), G.n(int(counts.get("staffOfficial", 0)) + int(counts.get("staffSynthetic", 0)))]])
	if counts.has("cityPhotos") or counts.has("stadiumPhotos"):
		media.append(["Lieux", "%s villes en photo · %s stades en photo" % [G.n(counts.get("cityPhotos", 0)), G.n(counts.get("stadiumPhotos", 0))]])
	if counts.has("journalists") or counts.has("outlets"):
		media.append(["Presse", "%s journalistes · %s rédactions" % [G.n(counts.get("journalists", 0)), G.n(counts.get("outlets", 0))]])
	var grille := GridContainer.new()
	# Dans les paramètres, deux rubriques par ligne : la fiche complète tient sans défiler.
	grille.columns = 4 if serre else 2
	grille.add_theme_constant_override("h_separation", C.px(20))
	grille.add_theme_constant_override("v_separation", C.px(2))
	parent.add_child(grille)
	for item: Array in media:
		grille.add_child(C.label(item[0], 24, C.IVORY, true, 700))
		grille.add_child(C.fill(C.wrap(item[1], 20, C.MUTED)))
