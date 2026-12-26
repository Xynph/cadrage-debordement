extends AcceptDialog
## Copies de sécurité : les huit places à gauche, la copie choisie comparée à la carrière en cours à droite.
## Only a matching engine receipt confirms a restoration or deletion.
const G = preload("res://ui/carnet_skin.gd")
const Ferme = preload("res://ui/ferme.gd")
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Legacy = preload("res://ui/immersive08/legacy_style.gd")
const Dialogs = preload("res://ui/immersive08/dialogs.gd")
const CONFIRM_SIZE := Vector2i(1080, 480)
const REASONS := {"import":"Avant un import", "nouvelle-carriere":"Avant une nouvelle carrière", "restauration":"Avant une restauration", "adaptation-reprise":"Avant adaptation à la reprise"}
## Origine sur la ligne : libellé court et couleur franche (toujours avec le mot).
const ORIGINS := {"import":["Avant un import", Charte.INTENSIF], "nouvelle-carriere":["Avant nouvelle carrière", Charte.CONFIANCE], "restauration":["Avant restauration", Color("d9c75a")], "adaptation-reprise":["Avant adaptation", Charte.MORAL]}
const SURFACE := Color("13211f")
## Repli seulement : la limite vient du moteur (profile-safety.cjs, LIMITS.bytes, envoyée dans maxBytes).
const DEFAULT_MAX_BYTES := 512 * 1024 * 1024
var _app: Control
var _root: PanelContainer
var _voile: ColorRect
var _status: Label
var _status_text := ""
var _status_alert := false
var _pending: Dictionary = {}
var _selected := ""
## Poids de la copie qu'une reprise ferait d'abord de la carrière ouverte (mesuré par le moteur ; 0 : inconnu).
var _next_bytes := 0.0
var _next_reused := false
var _measured := false
var _confirmation: ConfirmationDialog
## Facteur d'échelle de la maquette (1 à 1280 et 1920, 1,33 à 2560).
var _k := 1.0
var _compact := false

static func open(app: Control) -> AcceptDialog:
	var existing: Node = app.get_node_or_null("ProfileSafety")
	if existing != null and not existing.is_queued_for_deletion():
		existing._place()
		return existing
	app._clear_dialogs()
	var popup: AcceptDialog = load("res://ui/profile_safety_view.gd").new()
	popup._setup(app)
	app.add_child(popup)
	popup._place()
	popup._measure()
	return popup

func _setup(app: Control) -> void:
	_app = app
	name = "ProfileSafety"
	title = "Copies de sécurité"
	theme = Legacy.theme(app.accent)
	borderless = true
	transparent = true
	transparent_bg = true
	unresizable = true
	wrap_controls = false
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_theme_constant_override("buttons_separation", 0)
	add_theme_constant_override("buttons_min_height", 0)
	add_theme_constant_override("buttons_min_width", 0)
	get_ok_button().visible = false
	get_label().visible = false
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	focus_entered.connect(_return_focus)
	_voile = ColorRect.new()
	_voile.name = "ProfileSafetyVoile"
	_voile.color = Color(0, 0, 0, .62)
	_voile.z_index = 100
	app.add_child(_voile)
	_voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tree_exiting.connect(func():
		if is_instance_valid(_voile): _voile.queue_free()
		if is_instance_valid(_app): _app.call_deferred("_refresh_coach"))
	app.get_window().size_changed.connect(_on_resize)
	app.bridge.model_changed.connect(_on_model)
	app.bridge.command_failed.connect(_on_failure)

func _on_resize() -> void:
	if is_inside_tree() and visible: _place.call_deferred()

## Taille et centre la fenêtre dans l'application, puis reconstruit à la bonne échelle.
func _place() -> void:
	if not is_inside_tree(): return
	var screen := Vector2i(_app.get_viewport_rect().size)
	_k = clampf(minf(screen.x / 1920.0, screen.y / 1080.0), 1.0, 1.5)
	_compact = screen.x < 1600 or screen.y < 800
	var wanted := Vector2i(mini(_px(1340), screen.x - 40), mini(_px(760), screen.y - 20))
	min_size = Vector2i.ZERO
	if visible: size = wanted
	else: popup(Rect2i((screen - wanted) / 2, wanted))
	position = (screen - wanted) / 2
	_render()
	_settle_size.call_deferred(wanted)

func _settle_size(wanted: Vector2i) -> void:
	if not is_inside_tree() or not visible: return
	size = wanted
	position = (Vector2i(_app.get_viewport_rect().size) - wanted) / 2
	if gui_get_focus_owner() == null: _focus_default()

func _px(value: float) -> int:
	return roundi(value * _k)

## Demande une fois au moteur le poids de la prochaine copie ; repoussé tant qu'une autre commande est en cours.
func _measure() -> void:
	if _measured or not is_inside_tree() or _entries().is_empty() or _current().is_empty(): return
	var known: Variant = _app.model.get("meta", {}).get("checkpointRoom")
	if known is Dictionary:
		_take_room(known)
		_render()
	elif not _app.waiting and _app._command("measure_checkpoint"):
		_render()

func _take_room(room: Dictionary) -> void:
	_measured = true
	_next_bytes = float(room.get("bytes", 0))
	_next_reused = bool(room.get("reused", false))

## Copies de ce poids encore acceptées : la règle du moteur, en nombre ET en place disque.
func _free_copies() -> int:
	var data := _data()
	var free := maxi(0, int(data.get("maxEntries", 8)) - int(data.get("quotaEntries", _entries().size())))
	if _next_bytes <= 0: return free
	var left := float(data.get("maxBytes", DEFAULT_MAX_BYTES)) - float(data.get("quotaBytes", data.get("usedBytes", 0)))
	return clampi(floori(left / _next_bytes), 0, free)

## La carrière ouverte peut-elle être mise à l'abri avant une reprise ?
func _can_restore() -> bool:
	return _current().is_empty() or _next_reused or _free_copies() > 0

func _data() -> Dictionary:
	return _app.model.get("meta", {}).get("profileSafety", {})

func _entries() -> Array:
	return _data().get("entries", [])

func _recovery() -> bool:
	return bool(_app.model.get("meta", {}).get("recoveryRequired", false))

func _busy() -> bool:
	return _app.waiting or not _pending.is_empty()

func _entry(id: String) -> Dictionary:
	for entry: Dictionary in _entries():
		if str(entry.id) == id: return entry
	return {}

func _box(color: Color, radius: float, border: Color = Color.TRANSPARENT, pad_x: float = 0.0, pad_y: float = 0.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(_px(radius))
	if border.a > 0:
		style.border_color = border
		style.set_border_width_all(1)
	for side in [SIDE_LEFT, SIDE_RIGHT]: style.set_content_margin(side, _px(pad_x))
	for side in [SIDE_TOP, SIDE_BOTTOM]: style.set_content_margin(side, _px(pad_y))
	return style

## `clip` : le texte cède la place (points de suspension) au lieu d'élargir la fenêtre (noms de club très longs).
func _text(parent: Node, value: String, font_size: float, color: Color = Charte.IVOIRE, font: Font = C.BOLD, clip: bool = false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", _px(font_size))
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if clip:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.tooltip_text = value
		label.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(label)
	return label

func _h(parent: Node, gap: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", _px(gap))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	return row

func _v(parent: Node, gap: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", _px(gap))
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(column)
	return column

func _pill(parent: Node, value: String, color: Color) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _box(Color(color, .17), 10, Color.TRANSPARENT, 9, 2))
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text(frame, value.to_upper(), 12, color)
	parent.add_child(frame)
	return frame

func _icon(parent: Node, id: String, width: float, color: Color) -> TextureRect:
	var image := TextureRect.new()
	image.texture = C.icon_texture(id, color)
	image.custom_minimum_size = Vector2(_px(width), _px(width))
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image

## Écusson du club de la copie s'il existe dans le monde en cours ; sinon un écu neutre (rien d'inventé).
func _crest(parent: Node, club_name: String, width: float) -> void:
	var found := _find_club(club_name)
	if found.is_empty():
		_icon(parent, "shield-plain", width, Charte.IVOIRE_3)
		return
	var crest := G.crest(found, _px(width))
	crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(crest)

func _find_club(club_name: String) -> Dictionary:
	if club_name.is_empty(): return {}
	var candidates: Array = [_app.model.get("club", {})]
	for league: Variant in _app.model.get("leagues", []):
		if league is Dictionary: candidates.append_array(league.get("rows", []))
	candidates.append_array(_app.catalogue)
	for club: Variant in candidates:
		if club is Dictionary and (str(club.get("name", "")) == club_name or G.club_name(club) == club_name): return club
	return {}

func _button(parent: Node, value: String, icon: String, color: Color, fill: Color, border: Color, height: float, font_size: float, callback: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.set_meta("immersive_style_applied", true)
	if not icon.is_empty():
		button.icon = C.icon_texture(icon, color)
		button.add_theme_constant_override("icon_max_width", _px(font_size))
		button.add_theme_constant_override("h_separation", _px(8))
	button.custom_minimum_size = Vector2(0, _px(height))
	button.add_theme_font_override("font", C.BOLD)
	button.add_theme_font_size_override("font_size", _px(font_size))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, color)
	button.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	button.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, .4))
	var radius := height / 2.0
	button.add_theme_stylebox_override("normal", _box(fill, radius, border, height * .35))
	button.add_theme_stylebox_override("hover", _box(fill.lightened(.08) if fill.a > 0 else Color(Charte.CREME, .08), radius, border, height * .35))
	button.add_theme_stylebox_override("pressed", _box(fill.darkened(.12) if fill.a > 0 else Color(Charte.CREME, .14), radius, border, height * .35))
	button.add_theme_stylebox_override("disabled", _box(Color(Charte.CREME, .05), radius, Charte.FILET, height * .35))
	button.add_theme_stylebox_override("focus", _focus_style(radius))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _focus_style(radius: float) -> StyleBoxFlat:
	var style := _box(Color.TRANSPARENT, radius)
	style.draw_center = false
	style.border_color = Charte.CREME
	style.set_border_width_all(2)
	return style

func _render() -> void:
	var focused := ""
	if is_inside_tree() and gui_get_focus_owner() != null: focused = str(gui_get_focus_owner().name)
	if is_instance_valid(_root):
		remove_child(_root)
		_root.queue_free()
	if _entry(_selected).is_empty():
		_selected = str(_entries()[0].id) if not _entries().is_empty() else ""
	_root = PanelContainer.new()
	_root.name = "ProfileSafetySurface"
	_root.set_meta("immersive_style_applied", true)
	_root.add_theme_stylebox_override("panel", _box(SURFACE, 20, Color(Charte.CREME, .16), 1, 1))
	_root.clip_contents = true
	add_child(_root)
	# AcceptDialog ne replace pas un contenu reconstruit tant que la fenêtre garde sa taille : ancré en plein cadre.
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var columns := _h(_root, 0)
	_render_places(columns)
	var line := ColorRect.new()
	line.color = Charte.FILET
	line.custom_minimum_size.x = 1
	columns.add_child(line)
	_render_comparison(columns)
	if not focused.is_empty() and is_inside_tree():
		var again := _root.find_child(focused, true, false) as Button
		if again != null and not again.disabled: again.grab_focus.call_deferred()
		else: _focus_default.call_deferred()

func _focus_default() -> void:
	if not is_instance_valid(_root) or not is_inside_tree(): return
	var target := _root.find_child("ProfileSafetySlot_" + _selected, true, false) as Button
	if target == null: target = _root.find_child("ProfileSafetyClose", true, false) as Button
	if target != null: target.grab_focus()

func _margins(parent: Node, horizontal: float, vertical: float) -> MarginContainer:
	var margins := MarginContainer.new()
	for edge in ["left", "right"]: margins.add_theme_constant_override("margin_" + edge, _px(horizontal))
	for edge in ["top", "bottom"]: margins.add_theme_constant_override("margin_" + edge, _px(vertical))
	parent.add_child(margins)
	return margins

# ----- Colonne de gauche : les huit places -----

func _render_places(columns: HBoxContainer) -> void:
	var data := _data()
	var entries := _entries()
	var margins := _margins(columns, 14 if _compact else 20, 12 if _compact else 22)
	margins.custom_minimum_size.x = _px(500 if _compact else 560)
	var column := _v(margins, 8 if _compact else 12)
	var heading := _h(column, 12)
	_icon(heading, "shield-plain", 28, Charte.DORE)
	_text(heading, "COPIES DE SÉCURITÉ", 28, Charte.IVOIRE, C.EXTRA_BOLD)
	var maximum := int(data.get("maxEntries", 8))
	var count := int(data.get("quotaEntries", entries.size()))
	var used := float(data.get("quotaBytes", data.get("usedBytes", 0))) / 1048576.0
	var limit := float(data.get("maxBytes", DEFAULT_MAX_BYTES)) / 1048576.0
	var gauges := _h(column, 10)
	var count_color: Color = Charte.ROUGE if count >= maximum else Charte.REPOS
	var bytes_color: Color = Charte.ROUGE if used * 1048576.0 + maxf(1.0, _next_bytes) > limit * 1048576.0 else Charte.CONFIANCE
	_gauge(gauges, count, maximum, count_color, 0)
	var quota := _text(gauges, "%d / %d" % [count, maximum], 17, count_color)
	quota.name = "ProfileSafetyQuota"
	_gauge(gauges, used, limit, bytes_color, 110)
	var weight := _text(gauges, "%d / %d Mio" % [ceili(used), roundi(limit)], 17, bytes_color)
	weight.name = "ProfileSafetyBytes"
	if not str(data.get("error", "")).is_empty():
		var error := _text(column, str(data.error), 14, Charte.ROUGE, C.BODY)
		error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		error.custom_minimum_size.x = _px(420)
	var surface := ScrollContainer.new()
	surface.name = "ProfileSafetyScroll"
	surface.set_meta("immersive_style_applied", true)
	surface.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	surface.follow_focus = true
	surface.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(surface)
	var list := _v(surface, 4 if _compact else 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var place := 0
	for entry: Dictionary in entries:
		# Les secours d'adaptation ont leur réserve : ils ne prennent aucune des huit places.
		var counted := str(entry.get("reason", "")) != "adaptation-reprise"
		if counted: place += 1
		_slot(list, entry, str(place) if counted else "+")
	# Les places que la place disque ne permet plus de remplir sont dites pleines, pas libres.
	var usable := _free_copies()
	for free in range(place + 1, maximum + 1):
		_free_slot(list, free, free - place <= usable)

func _gauge(parent: Node, value: float, maximum: float, color: Color, width: float) -> void:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxf(1.0, maximum)
	bar.value = value
	bar.custom_minimum_size = Vector2(_px(width), _px(6))
	if width <= 0: bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", _box(Charte.FILET, 3))
	bar.add_theme_stylebox_override("fill", _box(color, 3))
	parent.add_child(bar)

func _slot_height() -> int:
	return 64 if _compact else _px(66)

func _slot_row(parent: Control, number: String) -> HBoxContainer:
	var row := _h(parent, 10)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = _px(12)
	row.offset_right = -_px(10)
	var rank := _text(row, number, 15, Charte.IVOIRE_3)
	rank.custom_minimum_size.x = _px(18)
	if number == "+":
		rank.mouse_filter = Control.MOUSE_FILTER_PASS
		rank.tooltip_text = "Hors des huit places"
	return row

func _slot(list: VBoxContainer, entry: Dictionary, number: String) -> void:
	var id := str(entry.id)
	var chosen := id == _selected
	var card := Button.new()
	card.name = "ProfileSafetySlot_" + id
	card.set_meta("immersive_style_applied", true)
	card.custom_minimum_size.y = _slot_height()
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := _box(Color(Charte.DORE, .13) if chosen else Color(Charte.CREME, .035), 12)
	if chosen:
		normal.border_color = Charte.DORE
		normal.border_width_left = _px(4)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(Charte.DORE, .18) if chosen else Color(Charte.CREME, .09)
	card.add_theme_stylebox_override("normal", normal)
	card.add_theme_stylebox_override("hover", hover)
	card.add_theme_stylebox_override("pressed", hover)
	card.add_theme_stylebox_override("focus", _focus_style(12))
	var club := str(entry.get("club", "Copie indisponible"))
	card.accessibility_name = club
	card.pressed.connect(func(): _select(id))
	list.add_child(card)
	var row := _slot_row(card, number)
	_crest(row, club if entry.has("club") else "", 30)
	var names := _v(row, 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_text(names, club, 17, Charte.IVOIRE, C.BOLD, true).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var facts: Array[String] = []
	if entry.has("season"): facts.append(G.Base.season_label(entry.season))
	if entry.has("round"): facts.append("J%d" % (int(entry.round) + 1))
	var created := _local(str(entry.get("createdAt", "")))
	if not created.is_empty(): facts.append("%02d/%02d" % [created.day, created.month])
	_text(names, " · ".join(facts), 12, Charte.IVOIRE_2, C.BODY, true).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var origin: Array = ORIGINS.get(str(entry.get("reason", "")), ["Origine inconnue", Charte.IVOIRE_2])
	_pill(row, str(origin[0]), origin[1])
	var available := bool(entry.get("available", false))
	var state := _icon(row, "check" if available else "close", 18, Charte.CONDITION if available else Charte.ROUGE)
	state.name = "ProfileSafetyState_" + id
	state.mouse_filter = Control.MOUSE_FILTER_PASS
	state.tooltip_text = "Vérifiée" if available else "Illisible"
	var remove := _button(row, "", "trash", Charte.ROUGE, Color.TRANSPARENT, Charte.FILET, 30, 14, func(): _confirm_remove(entry))
	remove.name = "ProfileSafetyRemove_" + id
	remove.custom_minimum_size = Vector2(_px(30), _px(30))
	for style_name in ["normal", "hover", "pressed", "disabled"]:
		var style := remove.get_theme_stylebox(style_name).duplicate() as StyleBoxFlat
		style.set_content_margin_all(_px(6))
		remove.add_theme_stylebox_override(style_name, style)
	remove.expand_icon = true
	remove.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	remove.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	remove.tooltip_text = "Supprimer"
	remove.accessibility_name = "Supprimer la copie " + club
	remove.disabled = _busy()

func _free_slot(list: VBoxContainer, number: int, usable: bool) -> void:
	var frame := Control.new()
	frame.name = "ProfileSafetyFree_%d" % number
	frame.custom_minimum_size.y = _slot_height()
	list.add_child(frame)
	frame.draw.connect(func():
		var inset := Rect2(Vector2.ONE, frame.size - Vector2(2, 2))
		var color := Color(Charte.CREME, .16)
		var corners := [inset.position, Vector2(inset.end.x, inset.position.y), inset.end, Vector2(inset.position.x, inset.end.y)]
		for side in 4: frame.draw_dashed_line(corners[side], corners[(side + 1) % 4], color, 1.0, 5.0))
	var row := _slot_row(frame, str(number))
	_icon(row, "shield-plain", 28, Charte.CREME).modulate.a = .18
	_text(row, "Libre" if usable else "Plein", 15, Charte.IVOIRE_3 if usable else Charte.ROUGE, C.DISPLAY).name = "ProfileSafetyFreeState_%d" % number

func _select(id: String) -> void:
	if _selected == id: return
	_selected = id
	_status_text = ""
	_render()

# ----- Colonne de droite : la comparaison -----

## Date et heure locales d'un horodatage ISO (UTC) ; dictionnaire vide s'il manque.
func _local(iso: String) -> Dictionary:
	if iso.length() < 19: return {}
	return _local_unix(Time.get_unix_time_from_datetime_string(iso.substr(0, 19)))

func _local_unix(unix: int) -> Dictionary:
	if unix <= 0: return {}
	return Time.get_datetime_dict_from_unix_time(unix + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)

func _date_text(date: Dictionary) -> String:
	return "" if date.is_empty() else "%02d/%02d/%d · %02d:%02d" % [date.day, date.month, date.year, date.hour, date.minute]

func _file_size(path: String) -> String:
	if not FileAccess.file_exists(path): return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return ""
	return ("%.1f Mio" % (file.get_length() / 1048576.0)).replace(".", ",")

## Faits de la carrière en cours ; vide si aucune carrière lisible n'est chargée.
func _current() -> Dictionary:
	if _recovery() or not _app._has_career(): return {}
	var meta: Dictionary = _app.model.get("meta", {})
	var facts := {"club": G.club_name(_app.model.get("club", {}))}
	if meta.has("season"): facts.season = G.Base.season_label(meta.season)
	if meta.has("round"): facts.round = "J%d" % (int(meta.round) + 1)
	var folder := str(meta.get("dataDir", ""))
	if not folder.is_empty():
		var saved := 0
		for file in ["donnees.json", "journal-actions.jsonl"]:
			var path := folder.path_join(file)
			if FileAccess.file_exists(path): saved = maxi(saved, int(FileAccess.get_modified_time(path)))
		facts.date = _date_text(_local_unix(saved))
		facts.size = _file_size(folder.path_join("donnees.json"))
	var live: Dictionary = _app._live()
	facts.match = "En cours" if not live.is_empty() and not bool(live.get("finished", false)) else "—"
	return facts

## Faits de la copie ; la taille est celle de sa carrière, comparable à celle du profil en cours.
func _facts(entry: Dictionary) -> Dictionary:
	var facts := {}
	if entry.has("club"): facts.club = str(entry.club)
	if entry.has("season"): facts.season = G.Base.season_label(entry.season)
	if entry.has("round"): facts.round = "J%d" % (int(entry.round) + 1)
	var date := _date_text(_local(str(entry.get("createdAt", ""))))
	if not date.is_empty(): facts.date = date
	var folder := str(_app.model.get("meta", {}).get("dataDir", ""))
	if not folder.is_empty():
		var weight := _file_size(folder.path_join("Copies-securite").path_join(str(entry.id)).path_join("profil.json"))
		if weight.is_empty(): weight = _file_size(folder.path_join("donnees-avant-" + str(entry.id) + ".json"))
		if not weight.is_empty(): facts.size = weight
	if bool(entry.get("available", false)): facts.match = "Remis en pause"
	return facts

func _render_comparison(columns: HBoxContainer) -> void:
	var margins := _margins(columns, 18 if _compact else 26, 12 if _compact else 22)
	margins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := _v(margins, 10 if _compact else 16)
	var entry := _entry(_selected)
	var current := _current()
	var head := _h(column, 16)
	var facts := {} if entry.is_empty() else _facts(entry)
	if not entry.is_empty():
		_crest(head, str(entry.get("club", "")), 58)
		var names := _v(head, 2)
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var number := _number(str(entry.id))
		var overline := "Copie" if number == 0 else "Copie n° %d" % number
		overline += " · " + str(REASONS.get(str(entry.get("reason", "")), "Origine non vérifiable"))
		_text(names, overline.to_upper(), 14, Charte.DORE, C.BOLD, true)
		_text(names, str(entry.get("club", "Copie indisponible")), 34, Charte.IVOIRE, C.EXTRA_BOLD, true).name = "ProfileSafetyClub"
		var available := bool(entry.get("available", false))
		_pill(names, "✓ Vérifiée" if available else "✕ Illisible", Charte.CONDITION if available else Charte.ROUGE)
	else:
		var names := _h(head, 12)
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pill(names, "Aucune copie", Charte.IVOIRE_2).name = "ProfileSafetyEmpty"
	var close := _button(head, "", "close", Charte.IVOIRE, Color.TRANSPARENT, Charte.FILET, 38, 18, func(): queue_free())
	close.name = "ProfileSafetyClose"
	close.custom_minimum_size = Vector2(_px(38), _px(38))
	for style_name in ["normal", "hover", "pressed", "disabled"]:
		var style := close.get_theme_stylebox(style_name).duplicate() as StyleBoxFlat
		style.set_content_margin_all(_px(8))
		close.add_theme_stylebox_override(style_name, style)
	close.expand_icon = true
	close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close.accessibility_name = "Fermer"
	close.tooltip_text = "Fermer"

	var body := ScrollContainer.new()
	body.name = "ProfileSafetyDetail"
	body.set_meta("immersive_style_applied", true)
	body.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.follow_focus = true
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	var detail := _v(body, 10 if _compact else 14)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not entry.is_empty() and not bool(entry.get("available", false)):
		var error := _text(detail, str(entry.get("error", "Cette copie ne peut pas être reprise.")), 15, Charte.ROUGE, C.BODY)
		error.name = "ProfileSafetyError"
		error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_table(detail, entry, facts, current)
	# Rien n'est promis avant que le moteur ait pesé la carrière.
	if not current.is_empty() and not entry.is_empty() and _measured:
		var free := _free_copies()
		var possible := _can_restore()
		var guard := _h(detail, 10)
		guard.name = "ProfileSafetyGuard"
		_icon(guard, "shield-plain", 22, Charte.CONDITION if possible else Charte.ROUGE)
		_text(guard, "Carrière en cours", 16, Charte.IVOIRE, C.DISPLAY)
		if possible:
			_pill(guard, "Copiée avant reprise", Charte.CONDITION).name = "ProfileSafetyKept"
			if free > 0: _pill(guard, "Places libres : %d" % free, Charte.REPOS).name = "ProfileSafetyRoom"
		else:
			_pill(guard, "Aucune place libre", Charte.ROUGE).name = "ProfileSafetyFull"

	_status = _text(column, _status_text, 15, Charte.ROUGE if _status_alert else Charte.IVOIRE, C.BODY)
	_status.name = "ProfileSafetyStatus"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.visible = not _status_text.is_empty()

	var actions := _h(column, 12)
	var files := actions
	if not entry.is_empty():
		var id := str(entry.id)
		var caption := "Reprendre " + str(entry.club) if entry.has("club") else "Reprendre"
		var remove_caption := "Supprimer" if _compact else "Supprimer la copie"
		# Chaque bouton prend la largeur de son texte (icône, marges) ; la reprise cède seule quand le nom est trop long.
		var room := float(mini(_px(1340), int(_app.get_viewport_rect().size.x) - 40) - _px(500 if _compact else 560) - 2 * _px(18 if _compact else 26) - 1)
		var wanted := _width(caption, 22) + _px(22 + 8 + 38)
		var beside := _width(remove_caption, 18) + _px(18 + 8 + 38 + 12)
		var aside := _width("Exporter", 15) + _width("Importer", 15) + _px(2 * (15 + 8 + 26) + 2 * 12)
		# Nom de club long : exporter et importer montent d’une ligne pour que « Reprendre <club> » reste entier.
		var one_row := wanted + beside + aside <= room
		var restore := _button(actions, caption, "renew", Charte.ENCRE, Charte.DORE, Color.TRANSPARENT, 52, 22, func(): _confirm_restore(entry))
		restore.name = "ProfileSafetyRestore_" + id
		restore.clip_text = true
		restore.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		restore.custom_minimum_size.x = ceilf(minf(wanted, room - beside))
		restore.tooltip_text = caption
		Ferme.si(restore, not bool(entry.get("available", false)) or _recovery() or not _can_restore(), "indisponible" if not bool(entry.get("available", false)) else "recuperation" if _recovery() else "complet")
		Ferme.occupe(restore, _busy())
		var remove := _button(actions, remove_caption, "trash", Charte.ROUGE, Color.TRANSPARENT, Color(Charte.ROUGE, .55), 52, 18, func(): _confirm_remove(entry))
		remove.name = "ProfileSafetyDelete_" + id
		remove.disabled = _busy()
		if one_row:
			_spacer(actions)
		else:
			files = _h(column, 10)
			files.alignment = BoxContainer.ALIGNMENT_END
			column.move_child(files, actions.get_index())
	else:
		_spacer(actions)
	var export := _button(files, "Exporter", "save", Charte.IVOIRE, Color.TRANSPARENT, Charte.FILET, 34, 15, func(): _file(false))
	export.name = "ProfileSafetyExport"
	export.tooltip_text = "Exporter la carrière en cours"
	export.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	export.disabled = _busy() or current.is_empty()
	var incoming := _button(files, "Importer", "folder", Charte.IVOIRE, Color.TRANSPARENT, Charte.FILET, 34, 15, func(): _file(true))
	incoming.name = "ProfileSafetyImport"
	incoming.tooltip_text = "Importer une carrière"
	incoming.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	incoming.disabled = _busy()

func _width(value: String, font_size: float) -> float:
	return C.BOLD.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, _px(font_size)).x

func _spacer(row: HBoxContainer) -> void:
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)

## Place (1 à 8) d'une copie ordinaire ; 0 pour un secours d'adaptation, qui n'en prend pas.
func _number(id: String) -> int:
	var place := 0
	for entry: Dictionary in _entries():
		var counted := str(entry.get("reason", "")) != "adaptation-reprise"
		if counted: place += 1
		if str(entry.id) == id: return place if counted else 0
	return 0

## Une ligne n'existe que si la donnée existe ; « — » quand un seul côté la connaît.
func _table(parent: Node, entry: Dictionary, facts: Dictionary, current: Dictionary) -> void:
	if facts.is_empty() and current.is_empty(): return
	var frame := PanelContainer.new()
	frame.name = "ProfileSafetyTable"
	frame.add_theme_stylebox_override("panel", _box(Color(Charte.CREME, .035), 14))
	parent.add_child(frame)
	var rows := _v(frame, 0)
	var with_copy := not entry.is_empty()
	var with_current := not current.is_empty()
	var head := _table_row(rows, "", 38)
	if with_copy: _text(_cell(head), "CETTE COPIE", 12, Charte.DORE)
	if with_current: _text(_cell(head), "CARRIÈRE EN COURS", 12, Charte.IVOIRE_3)
	for spec: Array in [["club", "Club"], ["season", "Saison"], ["round", "Journée"], ["date", "Date"], ["size", "Taille"], ["match", "Matchs en cours"]]:
		var key: String = spec[0]
		var left := str(facts.get(key, ""))
		var right := str(current.get(key, ""))
		if with_copy and left.is_empty(): continue
		if not with_copy and right.is_empty(): continue
		var line := ColorRect.new()
		line.color = Charte.FILET
		line.custom_minimum_size.y = 1
		rows.add_child(line)
		var row := _table_row(rows, str(spec[1]), 40 if _compact else 46)
		row.get_parent().name = "ProfileSafetyRow_" + key
		if with_copy: _value(_cell(row), key, left, right, true)
		if with_current: _value(_cell(row), key, right, left, false)

func _table_row(rows: VBoxContainer, caption: String, height: float) -> HBoxContainer:
	var margins := _margins(rows, 14, 0)
	margins.custom_minimum_size.y = _px(height)
	var row := _h(margins, 10)
	var label := _text(row, caption.to_upper(), 12, Charte.IVOIRE_3)
	label.custom_minimum_size.x = _px(104 if _compact else 130)
	return row

## Les deux colonnes de valeurs ont toujours la même largeur.
func _cell(row: HBoxContainer) -> HBoxContainer:
	var cell := _h(row, 8)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.size_flags_stretch_ratio = 1.0
	cell.custom_minimum_size.x = _px(100)
	cell.clip_contents = true
	return cell

func _value(cell: HBoxContainer, key: String, value: String, other: String, copy: bool) -> void:
	if value.is_empty():
		_text(cell, "—", 20, Charte.IVOIRE_3)
		return
	if key == "club":
		_crest(cell, value, 22)
		_text(cell, value, 15, Charte.IVOIRE, C.BOLD, true)
		return
	if key == "match" and value != "—":
		_pill(cell, value, Charte.INTENSIF)
		return
	var differs := copy and key in ["season", "round"] and not other.is_empty() and value != other
	_text(cell, value, 18 if _compact else 20, Charte.DORE if differs else Charte.IVOIRE, C.BOLD, true)

# ----- Actions -----

## Exporter et importer passent par le sélecteur de fichiers du jeu : cette fenêtre se ferme d'abord.
func _file(importing: bool) -> void:
	if _busy(): return
	var app := _app
	hide()
	queue_free()
	app.call_deferred("open_file", importing)

func _confirm_restore(entry: Dictionary) -> void:
	_confirm("Reprendre cette copie ?", "La carrière actuelle sera conservée dans une nouvelle copie avant remplacement.\n\nTu reprendras %s, saison %s. Les matchs en cours seront remis en pause. Si les vérifications ou l'écriture échouent, ta carrière actuelle restera intacte." % [str(entry.get("club", "cette carrière")), G.Base.season_label(entry.get("season", 0))], "REPRENDRE", "restore_checkpoint", str(entry.id))

func _confirm_remove(entry: Dictionary) -> void:
	_confirm("Supprimer cette copie ?", "Seule la copie sélectionnée sera supprimée : %s.\n\nLa carrière actuelle et les autres copies seront conservées. Cette suppression est définitive." % str(entry.get("club", "copie indisponible")), "SUPPRIMER", "remove_checkpoint", str(entry.id))

func _confirm(caption: String, text: String, action: String, command: String, id: String) -> void:
	if _busy(): return
	var dialog := ConfirmationDialog.new()
	dialog.name = "ProfileSafetyConfirm"
	_app._prepare_dialog(dialog, CONFIRM_SIZE.x)
	dialog.title = caption
	dialog.dialog_text = text
	dialog.get_ok_button().text = action
	dialog.get_cancel_button().text = "ANNULER"
	# AcceptDialog remplace la taille minimale de ses boutons par celle du thème : c'est elle qui les garde amples.
	dialog.add_theme_constant_override("buttons_min_width", 220)
	dialog.add_theme_constant_override("buttons_min_height", 60)
	for button in [dialog.get_ok_button(), dialog.get_cancel_button()]:
		button.set_meta("immersive_style_applied", true)
		button.add_theme_font_size_override("font_size", 22)
		button.custom_minimum_size = Vector2(220, 60)
	add_child(dialog)
	_confirmation = dialog
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		_pending = {"command":command, "id":id}
		_status_text = "Vérification et reprise en cours…" if command == "restore_checkpoint" else "Suppression de la copie sélectionnée…"
		_status_alert = false
		_render()
		if not _app._command(command, {"id":id,"confirmed":true}, "Réception" if command == "restore_checkpoint" else ""):
			_on_failure("Commande non transmise ; aucune action confirmée."))
	Dialogs.show_centered(dialog, CONFIRM_SIZE)
	dialog.get_label().add_theme_font_size_override("font_size", 24)
	dialog.get_cancel_button().grab_focus()
	_align_confirmation(dialog)

## Un second clic (double clic) tombe à côté de la confirmation et rend le focus à cette fenêtre : Échap ne
## fermait plus rien. La confirmation ouverte le reprend aussitôt.
func _return_focus() -> void:
	if is_instance_valid(_confirmation) and not _confirmation.is_queued_for_deletion() and _confirmation.visible:
		_confirmation.grab_focus.call_deferred()

func _readable_action(button: Button) -> void:
	button.add_theme_font_size_override("font_size", 22)
	# AcceptDialog lays out internal actions from intrinsic minimum sizes.
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := button.get_theme_stylebox(state).duplicate() as StyleBox
		style.content_margin_left = 80
		style.content_margin_right = 80
		style.content_margin_top = 16
		style.content_margin_bottom = 16
		button.add_theme_stylebox_override(state, style)

func _align_confirmation(dialog: ConfirmationDialog) -> void:
	# Embedded child windows use root coordinates; the generic fit helper uses
	# this parent window's width. Center the confirmation in the actual app.
	for frame in 4: await get_tree().process_frame
	if not is_instance_valid(dialog) or not dialog.visible: return
	dialog.position = (Vector2i(_app.get_viewport_rect().size) - dialog.size) / 2
	dialog.get_label().add_theme_font_size_override("font_size", 24)
	for button in [dialog.get_ok_button(), dialog.get_cancel_button()]: _readable_action(button)
	dialog.get_cancel_button().grab_focus()

func _on_model(model: Dictionary) -> void:
	if _pending.is_empty():
		var room: Variant = model.get("meta", {}).get("checkpointRoom")
		if not _measured and room is Dictionary:
			_take_room(room)
			_render.call_deferred()
		elif not _measured: _measure.call_deferred()
		return
	var receipt: Variant = model.get("meta", {}).get("profileSafetyReceipt")
	if not _app.bridge.last_response_ok or not receipt is Dictionary: return
	if receipt.get("command") != _pending.command or receipt.get("id") != _pending.id: return
	var restored: bool = _pending.command == "restore_checkpoint"
	_pending.clear()
	if restored:
		queue_free()
		return
	_status_text = "Copie supprimée. Ta carrière actuelle est conservée."
	_status_alert = false
	# Après le retour du moteur : l'application n'est plus en attente, les boutons se réactivent.
	_render.call_deferred()

func _on_failure(message: String) -> void:
	if _pending.is_empty(): return
	_pending.clear()
	_status_text = message
	_status_alert = true
	_render.call_deferred()
