extends Control
## Menu pause « Carte de pause » (maquette A choisie par Léo, 08/12/2026) : à gauche la carte de la carrière (club,
## saison, rang, V-N-D, objectif, dernière sauvegarde), à droite les actions en lignes. Une donnée absente ne fait pas
## de tuile ni de pastille. La fenêtre et le routage des actions restent dans main_dialogues.gd (custom_action) ; le
## bouton OK de la fenêtre devient la ligne « Retour au jeu ».
## Dimensions écrites en pixels de la maquette à 1920 ; elles ne descendent jamais dessous (1280 : même carte).
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Ferme = preload("res://ui/ferme.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Barre = preload("res://ui/immersive08/shell_barre.gd")
const Groupe = preload("res://ui/immersive08/office_priorites_groupe.gd")
const Selections = preload("res://ui/international_view.gd")
const BASE := Vector2(980, 470)
const LEFT := 420.0

var _dialog: AcceptDialog
var _app: Control
var _k := 1.0
var _save: Button
var _save_as: Button
var _save_line: Label
var _save_icon: TextureRect
var _save_auto: Panel
var _error: Label

static func scale_for(screen: Vector2) -> float:
	return maxf(1.0, clampf(minf(screen.y / 1440.0, screen.x / 2560.0), .5, 1.0) / .75)

static func size_for(screen: Vector2) -> Vector2i:
	return Vector2i((BASE * scale_for(screen)).round())

func setup(dialog: AcceptDialog, app: Control) -> void:
	_dialog = dialog
	_app = app
	name = "PauseCard"
	set_meta("immersive_style_applied", true)
	_k = scale_for(app.get_viewport_rect().size)
	dialog.borderless = true
	dialog.transparent = true
	dialog.transparent_bg = true
	dialog.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	dialog.add_theme_constant_override("buttons_separation", 0)
	dialog.add_theme_constant_override("buttons_min_height", 0)
	dialog.add_theme_constant_override("buttons_min_width", 0)
	var ok := dialog.get_ok_button()
	ok.get_parent().remove_child(ok)
	dialog.add_child(self)
	_build()
	# Habillage de la fenêtre (dialogs.gd) rejoué à chaque affichage : le nôtre passe après.
	dialog.visibility_changed.connect(func():
		if dialog.visible: _dress_resume())
	dialog.window_input.connect(_on_key)
	app.get_viewport().size_changed.connect(_on_resize)
	var timer := Timer.new()
	timer.wait_time = .15
	timer.autostart = true
	timer.timeout.connect(refresh)
	add_child(timer)

func _on_resize() -> void:
	if not is_inside_tree() or _dialog.is_queued_for_deletion(): return
	var k := scale_for(_app.get_viewport_rect().size)
	if is_equal_approx(k, _k): return
	_k = k
	var focused := _dialog.gui_get_focus_owner()
	var keep := str(focused.name) if focused != null else ""
	_build()
	_dialog.set_meta("immersive_dialog_minimum", Vector2i(size_for(_app.get_viewport_rect().size).x, 0))
	_dialog.set_meta("immersive_dialog_size", size_for(_app.get_viewport_rect().size))
	_dialog.min_size = Vector2i(size_for(_app.get_viewport_rect().size).x, 0)
	_dialog.size = size_for(_app.get_viewport_rect().size)
	var again := _dialog.find_child(keep, true, false) as Control if not keep.is_empty() else null
	(again if again != null else _dialog.get_ok_button() as Control).grab_focus()

## Ctrl S : le même geste que le menu de gauche, jamais en match. Aucune autre touche n'agit sous la fenêtre.
func _on_key(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_S or not key.ctrl_pressed or key.alt_pressed: return
	_dialog.set_input_as_handled()
	if _save != null and not _save.disabled: _press_save()

func _press_save() -> void:
	if not _can_save(): return
	Barre.save_now(_app)
	refresh()

## Une carrière n'est jamais enregistrée en plein match (reprise avant le match).
func _can_save() -> bool:
	return _app._has_career() and not _app.match_in_progress() and not _app.waiting and not _app.closing and not _app.connection_error

func refresh() -> void:
	if not is_instance_valid(_save): return
	Ferme.si(_save, _app._has_career() and _app.match_in_progress(), "match")
	Ferme.occupe(_save, not _can_save())
	Ferme.si(_save_as, _app._has_career() and _app.match_in_progress(), "match")
	Ferme.occupe(_save_as, not _can_save())
	var state: Array = Barre.save_caption(_app)
	_save_line.text = str(state[0]).trim_suffix(" · Réessayer")
	_save_line.tooltip_text = str(state[3])
	_save_line.add_theme_color_override("font_color", state[1])
	_save_icon.texture = C.icon_texture("check" if state[2] == "coche" else ("warning" if state[2] == "alerte" else "save"), state[1])
	var info: Variant = _app.model.get("meta", {}).get("autosave")
	_save_auto.visible = state[2] == "coche" and info is Dictionary and str(info.get("policy", "")) in ["jour", "semaine", "mois"]
	_save_auto.position.x = _save_line.position.x + minf(_save_line.size.x, _width(C.BOLD, _save_line.text, 15)) + _u(12)
	_error.text = str(_app._settled_status_text()) if _app._status_has_error() else ""
	_error.tooltip_text = _error.text
	_error.visible = not _error.text.is_empty()

# --- Construction -----------------------------------------------------------

func _build() -> void:
	var ok := _dialog.get_ok_button()
	if ok.get_parent() != null: ok.get_parent().remove_child(ok)
	for child in get_children():
		if child is Timer: continue
		remove_child(child)
		child.queue_free()
	custom_minimum_size = (BASE * _k).round()
	var back := _box(self, Rect2(Vector2.ZERO, BASE), Charte.BANDEAU_ENTETE, 18, Charte.BANDEAU_BORD)
	back.name = "PauseCardBackground"
	_actions(ok)
	_career()
	_dress_resume()
	refresh()

func _career() -> void:
	var model: Dictionary = _app.model
	var club: Dictionary = model.get("club") if model.get("club") is Dictionary else {}
	var national: bool = Selections.nation_only(model)
	var nation: Dictionary = Selections.managed_team(model) if national else {}
	var gradient := Gradient.new()
	gradient.set_color(0, Color(_app.accent).darkened(.45))
	gradient.set_color(1, Charte.BANDEAU)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(.35, 1)
	var clip := _box(self, Rect2(1, 1, LEFT, BASE.y - 2), Charte.BANDEAU, 17)
	clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var wash := TextureRect.new()
	wash.texture = texture
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(wash)
	_place(wash, Rect2(0, 0, LEFT + 18, BASE.y - 2))

	var has_crest := not club.is_empty() or national
	if has_crest:
		var crest: Control = Selections.nation_badge(nation, _u(72)) if national else G.crest(club, _u(72))
		crest.name = "PauseCrest"
		add_child(crest)
		_place(crest, Rect2(24, 28, 74, 90))
		for node in [crest] + crest.find_children("*", "Control", true, false): (node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var x := 116.0 if has_crest else 24.0
	var room := LEFT - x - 20.0
	_text(self, Rect2(x, 24, room, 20), "TA CARRIÈRE", 14, Charte.DORE, C.BOLD)
	var identity := Selections.nom_poste(model) if national else (G.club_name(club) if not club.is_empty() else "Profil de jeu")
	# Nom : une ligne en grand, sinon deux lignes plus petites ; au-delà « … », nom entier en infobulle.
	var title_font: Font = Charte.TITRE_EXTRA_ITALIQUE
	var size := 36
	while size > 30 and _width(title_font, identity.to_upper(), size) > _u(room): size -= 2
	var two := _width(title_font, identity.to_upper(), size) > _u(room)
	if two: size = 25
	var title := _text(self, Rect2(x, 44, room, 62 if two else 44), identity.to_upper(), size, Charte.CREME, title_font)
	title.name = "PauseClubName"
	title.tooltip_text = identity
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	if two:
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.max_lines_visible = 2
		title.add_theme_constant_override("line_spacing", -_u(4))
		_place(title, Rect2(x, 44, room, 62))
	var league := "Sélection nationale" if national else (P.league_name(model) if not club.is_empty() else "")
	var sub := _text(self, Rect2(x, 108 if two else 90, room, 20), league, 15, Charte.GRIS_VERT, C.BODY)
	sub.name = "PauseLeague"
	sub.tooltip_text = league
	sub.mouse_filter = Control.MOUSE_FILTER_PASS

	var tiles := _tiles(model, club, national)
	for i in tiles.size():
		var tile: Array = tiles[i]
		var rect := Rect2(24 + (i % 2) * 190, 140 + (i / 2) * 80, 180, 70)
		var panel := _box(self, rect, Color(0, 0, 0, .22), 10)
		panel.name = "PauseTile_" + str(tile[0])
		var value := str(tile[1])
		var value_size := 27
		while value_size > 16 and _width(C.EXTRA_BOLD, value, value_size) > _u(154): value_size -= 1
		var figure := _text(panel, Rect2(12, 8, 154, 34), value, value_size, tile[3], C.EXTRA_BOLD)
		figure.name = "PauseTileValue"
		figure.tooltip_text = value
		var caption := str(tile[2])
		var legend := _text(panel, Rect2(12, 45, 154, 16), caption, 12, Charte.GRIS_VERT, C.BOLD)
		legend.name = "PauseTileCaption"

	_error = _text(self, Rect2(24, 302, LEFT - 48, 72), "", 14, Charte.PERTE, C.BODY)
	_error.name = "PauseError"
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error.max_lines_visible = 4
	_error.mouse_filter = Control.MOUSE_FILTER_PASS
	_place(_error, Rect2(24, 302, LEFT - 48, 72))

	_save_icon = TextureRect.new()
	_save_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_save_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_save_icon)
	_place(_save_icon, Rect2(24, 386, 18, 18))
	_save_line = _text(self, Rect2(52, 384, 290, 22), "", 15, Charte.CREME, C.BOLD)
	_save_line.name = "PauseSaveLine"
	_save_line.mouse_filter = Control.MOUSE_FILTER_PASS
	_save_auto = _pill(self, Vector2(250, 385), "AUTO", Charte.V)
	_save_auto.name = "PauseAutoPill"

	var live: Dictionary = _app._live()
	if _app.match_in_progress() and not live.get("finished", false) and live.get("paused", false):
		_pill(self, Vector2(24, 428), "MATCH EN PAUSE", Charte.INTENSIF).name = "PauseMatchPill"
	var notebook: Variant = model.get("clubLife", {}).get("coachNotebook")
	if not national and not _app.match_in_progress() and notebook is Dictionary and not notebook.is_empty():
		var link := _button("PauseNotebook", "Mon carnet →", 15, Charte.DORE, Color.TRANSPARENT, 6)
		link.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		add_child(link)
		_place(link, Rect2(LEFT - 140, 424, 120, 28))
		link.pressed.connect(func():
			var app := _app
			_dialog.hide()
			_dialog.queue_free()
			preload("res://ui/coach_notes_view.gd").open(app, "career"))

## [identifiant, valeur, légende, couleur] ; seules les données connues du modèle.
func _tiles(model: Dictionary, club: Dictionary, national: bool) -> Array:
	var out: Array = []
	var meta: Dictionary = model.get("meta", {})
	if meta.get("season") != null:
		var round_label := str(meta.get("roundLabel", ""))
		if round_label.begins_with("Journée "): round_label = "J" + round_label.trim_prefix("Journée ").get_slice(" ", 0)
		var caption := "SAISON"
		if not round_label.is_empty() and _width(C.BOLD, "SAISON · " + round_label.to_upper(), 12) <= _u(154): caption += " · " + round_label.to_upper()
		out.append(["Season", G.season_label(meta.season), caption, Charte.CREME])
	if national or club.is_empty(): return out
	var rows: Array = []
	for league: Dictionary in model.get("leagues", []):
		if league.get("id") == meta.get("leagueId"): rows = league.get("rows", [])
	var rank := P.rank_ordinal(club)
	if rank != "—": out.append(["Rank", rank, "CLASSEMENT", Charte.INTENSIF])
	for row: Variant in rows:
		if row is Dictionary and row.get("id") == club.get("id") and row.has("won") and row.has("drawn") and row.has("lost"):
			out.append(["Record", "%s-%s-%s" % [G.n(row.won), G.n(row.drawn), G.n(row.lost)], "V-N-D", Charte.CREME])
			break
	var objective: Dictionary = Groupe.objective_status(model, rows)
	if not objective.is_empty(): out.append(["Objective", str(objective.label), "OBJECTIF", Charte.DORE])
	return out

func _actions(resume: Button) -> void:
	var x := LEFT + 22.0
	var width := BASE.x - x - 22.0
	var half := (width - 10.0) / 2.0
	resume.name = "PauseResume"
	resume.text = "Retour au jeu"
	add_child(resume)
	_place(resume, Rect2(x, 22, width, 50))
	_icon(resume, "play", Charte.ENCRE)
	_key(resume, width, "Échap", Charte.ENCRE)
	_save = _row("PauseSave", "Sauvegarder", "download", Rect2(x, 78, half, 50))
	_key(_save, half, "Ctrl S", Charte.GRIS_VERT)
	_save.pressed.connect(_press_save)
	_save_as = _action("PauseSaveAs", "Sauvegarder sous", "save", "save_as", Rect2(x + half + 10, 78, half, 50))
	_rule(x, 140, width)
	var careers := _action("PauseCareers", "Mes carrières", "folder", "career_slots", Rect2(x, 153, width, 50))
	var slots: Dictionary = _app.bridge.career_slots
	if not slots.is_empty():
		# La liste reçue peut dater d'avant le premier enregistrement : la carrière ouverte compte quand même.
		var ouverte: bool = slots.get("active") is Dictionary or str(_app.route) != "Accueil"
		var count: int = (1 if ouverte else 0) + (slots.get("saved", []) as Array).size()
		_badge(careers, str(count), Charte.REPOS)
	var copies := _action("ProfileSafetyOpen", "Copies de sécurité", "shield", "profile_safety", Rect2(x, 209, width, 50))
	var safety: Variant = _app.model.get("meta", {}).get("profileSafety")
	if safety is Dictionary and str(safety.get("error", "")).is_empty() and safety.has("quotaEntries") and int(safety.get("maxEntries", 0)) > 0:
		_badge(copies, "%d / %d" % [int(safety.quotaEntries), int(safety.maxEntries)], Charte.CONFIANCE)
	_action("PauseExport", "Exporter", "download", "export", Rect2(x, 265, half, 50))
	_action("PauseImport", "Importer", "folder", "import", Rect2(x + half + 10, 265, half, 50))
	_rule(x, 328, width)
	_action("PauseSettings", "Paramètres" if str(_app.route) == "Accueil" else "Réglages", "settings", "settings", Rect2(x, 342, width, 50))
	_action("PauseHome", "Accueil", "screen", "home", Rect2(x, 398, half, 50))
	var quit := _action("PauseQuit", "Quitter", "exit", "quit", Rect2(x + half + 10, 398, half, 50), Charte.PERTE)
	_key(quit, half, "Alt F4", Charte.GRIS_VERT)

func _row(id: String, caption: String, icon_id: String, rect: Rect2, color: Color = Charte.CREME) -> Button:
	var button := _button(id, caption, 20, color, Color.TRANSPARENT, 10)
	add_child(button)
	_place(button, rect)
	_icon(button, icon_id, Charte.DORE if color == Charte.CREME else color)
	return button

func _action(id: String, caption: String, icon_id: String, action: String, rect: Rect2, color: Color = Charte.CREME) -> Button:
	var button := _row(id, caption, icon_id, rect, color)
	var dialog := _dialog
	button.pressed.connect(func(): dialog.custom_action.emit(StringName(action)))
	return button

func _dress_resume() -> void:
	var ok := _dialog.get_ok_button()
	_style_button(ok, 20, Charte.ENCRE, Charte.DORE, 10, Charte.OR_VIF, Charte.CREME)
	ok.custom_minimum_size = Vector2.ZERO
	_place(ok, Rect2(LEFT + 22, 22, BASE.x - LEFT - 44, 50))

# --- Briques ----------------------------------------------------------------

func _u(value: float) -> int:
	return roundi(value * _k)

func _width(font: Font, text: String, size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _u(size)).x

func _place(control: Control, rect: Rect2) -> void:
	control.position = (rect.position * _k).round()
	control.size = (rect.size * _k).round()

func _flat(color: Color, radius: int, border: Color = Color.TRANSPARENT, border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.draw_center = color.a > 0.0
	style.set_corner_radius_all(_u(radius))
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(border_width)
	return style

func _box(parent: Control, rect: Rect2, color: Color, radius: int, border: Color = Color.TRANSPARENT) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_meta("immersive_style_applied", true)
	panel.add_theme_stylebox_override("panel", _flat(color, radius, border))
	parent.add_child(panel)
	_place(panel, rect)
	return panel

func _text(parent: Control, rect: Rect2, text: String, size: int, color: Color, font: Font) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", _u(size))
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	_place(label, rect)
	return label

func _style_button(button: Button, size: int, color: Color, fill: Color, radius: int, hover: Color, ring: Color) -> void:
	button.set_meta("immersive_style_applied", true)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.add_theme_font_override("font", C.BOLD)
	button.add_theme_font_size_override("font_size", _u(size))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: button.add_theme_color_override(state, color)
	button.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	var fills := {"normal": fill, "hover": hover, "pressed": hover, "hover_pressed": hover, "disabled": Color.TRANSPARENT}
	var margin := _u(52) if size >= 20 else 0
	for state: String in fills:
		var style := _flat(fills[state], radius)
		style.content_margin_left = margin
		button.add_theme_stylebox_override(state, style)
	var focus := _flat(Color.TRANSPARENT, radius, ring, 2)
	focus.content_margin_left = margin
	focus.set_expand_margin_all(2)
	button.add_theme_stylebox_override("focus", focus)

func _button(id: String, caption: String, size: int, color: Color, fill: Color, radius: int) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.accessibility_name = caption
	_style_button(button, size, color, fill, radius, Color(Charte.CREME, .07), Charte.DORE)
	return button

func _icon(button: Button, id: String, color: Color) -> void:
	var old := button.get_node_or_null("PauseIcon")
	if old != null:
		button.remove_child(old)
		old.queue_free()
	var image := TextureRect.new()
	image.name = "PauseIcon"
	image.texture = C.icon_texture(id, color)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(image)
	_place(image, Rect2(17, 16, 18, 18))

func _key(button: Button, row_width: float, text: String, color: Color) -> void:
	var old := button.get_node_or_null("PauseKey")
	if old != null:
		button.remove_child(old)
		old.queue_free()
	var width := _width(C.BOLD, text, 13) / _k + 14.0
	var chip := _box(button, Rect2(row_width - width - 12, 14, width, 22), Color.TRANSPARENT, 5, Color(color, .35))
	chip.name = "PauseKey"
	var label := _text(chip, Rect2(0, 0, width, 22), text, 13, color, C.BOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _pill(parent: Control, at: Vector2, text: String, color: Color) -> Panel:
	var width := _width(C.BOLD, text, 12) / _k + 18.0
	var chip := _box(parent, Rect2(at, Vector2(width, 20)), Color(color, .16), 6)
	var label := _text(chip, Rect2(0, 0, width, 20), text, 12, color, C.BOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return chip

func _badge(button: Button, text: String, color: Color) -> void:
	var x := 52.0 + _width(C.BOLD, button.text, 20) / _k + 16.0
	_pill(button, Vector2(x, 15), text, color).name = "PauseBadge"

func _rule(x: float, y: float, width: float) -> void:
	_box(self, Rect2(x, y, width, 1), Color(Charte.CREME, .12), 0).size.y = 1
