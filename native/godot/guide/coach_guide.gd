extends Control
## Floating guide. Only the balloon and its explicit controls receive mouse input.
signal reserved_height_changed(height: float)
const Content = preload("res://guide/guide_content.gd")
const Profile = preload("res://guide/guide_profile.gd")
const Speech = preload("res://guide/guide_speech.gd")
const Portrait = preload("res://guide/coach_portrait.gd")
const Balloon = preload("res://guide/coach_bubble.gd")
const Moments = preload("res://guide/gabi_moments.gd")
const Palette = preload("res://ui/charte.gd")
const Echelle = preload("res://ui/echelle_ecran.gd")
const Ferme = preload("res://ui/ferme.gd")
const Recherche = preload("res://ui/recherche_noeuds.gd")
const AccueilPages = preload("res://ui/immersive08/accueil_pages.gd")
const INK := Palette.CREME
const GOLD := Palette.GRIS_VERT
var app: Control
var profile = Profile.new()
var speech: Node
var portrait: TextureRect
var bubble: Label
var expanded := false
var mode := "screen"
var current_id := "bienvenue"
var fragment_index := 0
var fragment_id := ""
var _body: Control
var _balloon: Control
var _settings_panel: PanelContainer
var _error_panel: PanelContainer
var _corner_left := false
var _avoid_elapsed := 0.0
var _avoid_scroll := Vector2i.ZERO
var _last_key := ""
var _compact: HBoxContainer
var _expanded: VBoxContainer
var _title: Label
var _notice: Label
var _error: Label
var _invitation: Label
var _voice_state: Label
var _progress: Label
var _voice: OptionButton
var _speed: OptionButton
var _navigate: Button
var _previous: Button
var _next: Button
var _mute: Button
var _safe := true
var _options: VBoxContainer
var _settings_open := false
var _context_page := ""
var _context_route := ""
var _context_fragment: Dictionary = {}
var _pending_event: Dictionary = {}
var _placement_key := ""
var _placed_x := -1.0
var _placed_y := -1.0
var _deferred_context: Dictionary = {}
## Invitation « Gabi · conseil » cliquée : le conseil s'ouvre même sans place libre, comme toute aide demandée.
var _invitation_demandee := false
var _dock: Control
## Calque mis à l'échelle (ui/echelle_ecran.gd) : tout ce que Gabi dessine y est placé en coordonnées de la mise en page de base.
var _echelle_noeud: Control
var _k_eff := 1.0
var _voice_enabled := true

func setup(application: Control, voice_enabled: bool = true) -> void:
	app = application
	_voice_enabled = voice_enabled
	name = "CoachGuide"
	var directory: String = str(app.model.get("meta", {}).get("dataDir", app._profile_path()))
	# Same explicit normalization as native/engine/worker.cjs, even before its first snapshot.
	if directory.replace("\\", "/").trim_suffix("/").get_file() != "PrototypeGodot": directory = directory.path_join("PrototypeGodot")
	profile.load_profile(directory)
	speech = Speech.new(); add_child(speech)
	speech.setup(profile.data.voice, profile.data.rate, profile.data.muted, _voice_enabled)
	_build()
	speech.status_changed.connect(_status)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(func(): queue_redraw())
	# Changement de taille de la fenêtre (4K comprise) : la bulle reprend l'échelle de la coque.
	app.get_viewport().size_changed.connect(func(): call_deferred("_layout"))
	z_index = 10
	current_id = profile.data.step
	visible = profile.data.enabled
	_status(); _layout(); refresh()

func _button(parent: Node, text: String, id: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = id; button.text = text
	button.custom_minimum_size.y = 32
	button.add_theme_font_size_override("font_size", 14)
	_habiller(button, false)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

## Pilule de la charte (aucune bordure) : repos = PANNEAU_3 (lisible sur le voile, le panneau noir et la bulle ; `fond` pour un autre appui), actif = aplat crème, texte
## panneau. Jamais de doré : le seul aplat doré d'un écran est « Continuer ».
func _habiller(button: Button, actif: bool, fond: Color = Palette.PANNEAU_3) -> void:
	button.set_meta("actif", actif)
	var repos := Palette.CREME if actif else fond
	var survol := Palette.CREME.lightened(.12) if actif else (Palette.FILET.lightened(.1) if fond == Palette.PANNEAU else fond.lightened(.12))
	var presse := Palette.CREME.darkened(.12) if actif else survol.lightened(.08)
	button.add_theme_stylebox_override("normal", _pilule(repos))
	button.add_theme_stylebox_override("hover", _pilule(survol))
	button.add_theme_stylebox_override("pressed", _pilule(presse))
	button.add_theme_stylebox_override("disabled", _pilule(Color(fond, .55) if not actif else Color(repos, .45)))
	var anneau := _pilule(Color.TRANSPARENT)
	anneau.border_color = Palette.OR
	anneau.set_border_width_all(2)
	anneau.set_expand_margin_all(2)
	button.add_theme_stylebox_override("focus", anneau)
	var encre := Palette.PANNEAU if actif else Palette.CREME
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, encre)
	button.add_theme_color_override("font_disabled_color", Palette.IVOIRE_3)

func _pilule(fond: Color) -> StyleBoxFlat:
	return Palette.style_pilule(fond, Color.TRANSPARENT, 9, 3)

## Liste déroulante en pilule (plus de contrôle natif) : même repos que les pilules du panneau d'options, menu en carte.
func _habiller_menu(menu: OptionButton) -> void:
	for state in ["normal", "disabled"]: menu.add_theme_stylebox_override(state, _pilule(Palette.PANNEAU_3))
	menu.add_theme_stylebox_override("hover", _pilule(Palette.PANNEAU_3.lightened(.12)))
	menu.add_theme_stylebox_override("pressed", _pilule(Palette.PANNEAU_3.lightened(.2)))
	var anneau := _pilule(Color.TRANSPARENT)
	anneau.border_color = Palette.OR
	anneau.set_border_width_all(2)
	anneau.set_expand_margin_all(2)
	menu.add_theme_stylebox_override("focus", anneau)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: menu.add_theme_color_override(state, Palette.CREME)
	menu.add_theme_color_override("font_disabled_color", Palette.IVOIRE_3)
	menu.custom_minimum_size.y = 32
	var liste := menu.get_popup()
	liste.add_theme_stylebox_override("panel", Palette.style_panneau(Palette.PANNEAU_3, Palette.RAYON_CARTE, 6))
	liste.add_theme_stylebox_override("hover", Palette.style_pilule(Palette.SELECTION, Color.TRANSPARENT, 10, 4))
	liste.add_theme_color_override("font_color", Palette.CREME)
	liste.add_theme_color_override("font_hover_color", Palette.CREME)
	liste.add_theme_font_size_override("font_size", 14)

func _label(parent: Node, text: String, size: int = 13) -> Label:
	var label := Label.new(); label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", INK)
	parent.add_child(label)
	return label

func _primary(button: Button, active: bool) -> void:
	_habiller(button, active)

func _portrait_extent(short_layout: bool) -> Vector2:
	return Vector2(104,104) if short_layout else Vector2(136,136)

func _allows_automatic_speech() -> bool:
	return true

func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_echelle_noeud = Control.new(); _echelle_noeud.name = "GuideEchelle"; _echelle_noeud.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_echelle_noeud)
	_compact = HBoxContainer.new(); _compact.mouse_filter = Control.MOUSE_FILTER_IGNORE; _echelle_noeud.add_child(_compact)
	_compact.add_theme_constant_override("separation",4)
	_invitation = _label(_compact, "", 13); _invitation.hide()
	var help := _button(_compact, "Gabi · ?", "GuideHelp", _open_invitation)
	help.tooltip_text = "Gaston Darroux · Aide de cet écran"
	help.custom_minimum_size.x = 56; help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.clip_text = true; help.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# Pied de page (compact) : posées sur l'ardoise, les pilules y sont noires.
	_habiller(help, false, Palette.PANNEAU)
	var visite := _button(_compact, "Visite", "GuideTour", open_tour)
	visite.tooltip_text = "Visite guidée du club"
	_habiller(visite, false, Palette.PANNEAU)
	_expanded = VBoxContainer.new(); _expanded.mouse_filter = Control.MOUSE_FILTER_IGNORE; _echelle_noeud.add_child(_expanded)
	# Aide ou visite en grand (visible seulement ouverte) : 1 à 9 et Espace muets sur l'écran derrière.
	preload("res://ui/petite_fenetre.gd").rendre_muet(_expanded, self)
	_expanded.add_theme_constant_override("separation", 2)
	var top := HBoxContainer.new(); top.mouse_filter = Control.MOUSE_FILTER_IGNORE; _expanded.add_child(top)
	_title = _label(top, "GABI", 14); _title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.add_theme_stylebox_override("normal", Palette.style_pilule(Palette.PANNEAU_3, Color.TRANSPARENT, 12, 3))
	_progress = _label(top, "", 13)
	# Commandes carrées : 32 px de côté au moins (cible de 24 px réels dès 1280 × 720).
	var coin := _button(top, "↔", "GuideMove", func(): _corner_left = not _corner_left; _layout())
	coin.tooltip_text = "Changer de coin"; coin.custom_minimum_size.x = 36
	var fermer := _button(top, "×", "GuideClose", close)
	fermer.tooltip_text = "Réduire Gabi"; fermer.custom_minimum_size.x = 36
	_body = Control.new(); _body.custom_minimum_size = Vector2(492, 150); _body.mouse_filter = Control.MOUSE_FILTER_IGNORE; _expanded.add_child(_body)
	portrait = Portrait.new(); portrait.position = Vector2(356, 16); portrait.size = Vector2(136,136); _body.add_child(portrait)
	_balloon = Balloon.new(); _balloon.speaker = portrait; _balloon.size = Vector2(354,132); _body.add_child(_balloon)
	var scroll := ScrollContainer.new(); scroll.name = "GuideTextScroll"
	scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.get_v_scroll_bar().mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Jamais de barre : elle rétrécirait le texte d'une ligne de plus. La bulle suit la hauteur réelle du libellé.
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_balloon.add_child(scroll)
	bubble = _label(scroll, "", 15); bubble.name = "GuideBubble"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_theme_color_override("font_color", Palette.ENCRE)
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.minimum_size_changed.connect(func():
		if expanded: call_deferred("_layout")
	)
	var actions := HBoxContainer.new(); actions.mouse_filter = Control.MOUSE_FILTER_IGNORE; actions.add_theme_constant_override("separation", 4); _expanded.add_child(actions)
	_previous = _button(actions, "‹", "GuidePrevious", func(): _step(-1)); _previous.tooltip_text = "Bulle précédente"; _previous.custom_minimum_size.x = 32
	_next = _button(actions, "Suite ›", "GuideNext", func(): _step(1))
	_navigate = _button(actions, "Ouvrir", "GuideNavigate", _go)
	if _voice_enabled:
		var rejouer := _button(actions, "↻", "GuideReplay", replay)
		rejouer.tooltip_text = "Réécouter cette bulle"; rejouer.custom_minimum_size.x = 32
		var arreter := _button(actions, "■", "GuideStop", func(): speech.stop())
		arreter.tooltip_text = "Arrêter la voix"; arreter.custom_minimum_size.x = 32
	var options_bouton := _button(actions, "···", "GuideOptions", func(): _settings_open = not _settings_open; _layout())
	options_bouton.tooltip_text = "Voix et options" if _voice_enabled else "Options du guide"; options_bouton.custom_minimum_size.x = 32
	_settings_panel = PanelContainer.new(); _settings_panel.name = "GuideSettingsPanel"
	_settings_panel.size = Vector2(492,154); _echelle_noeud.add_child(_settings_panel)
	_settings_panel.add_theme_stylebox_override("panel", Palette.style_panneau(Palette.PANNEAU, Palette.RAYON_PANNEAU, 14))
	_settings_panel.minimum_size_changed.connect(func():
		if _settings_panel.visible: call_deferred("_layout")
	)
	_options = VBoxContainer.new(); _options.add_theme_constant_override("separation", 4); _settings_panel.add_child(_options)
	_voice_state = _label(_options, "", 13)
	_voice_state.visible = _voice_enabled
	var options := HBoxContainer.new(); _options.add_child(options)
	options.visible = _voice_enabled
	_voice = OptionButton.new(); _voice.name = "GuideVoice"; _voice.custom_minimum_size.x = 200
	_voice.add_theme_font_size_override("font_size", 14); _voice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for voice in speech.voices:
		_voice.add_item(str(voice.name))
		if str(voice.id) == speech.voice_id: _voice.select(_voice.item_count - 1)
	if speech.voices.is_empty(): _voice.add_item("Aucune voix système française"); _voice.disabled = true
	_voice.item_selected.connect(func(index: int):
		speech.configure(str(speech.voices[index].id), speech.rate)
		profile.data.voice = speech.voice_id; _save()
	)
	_habiller_menu(_voice)
	options.add_child(_voice)
	_speed = OptionButton.new(); _speed.name = "GuideSpeed"; _speed.add_theme_font_size_override("font_size", 14)
	for speed in [0.75, 1.0, 1.25, 1.5]: _speed.add_item("Débit ×" + str(speed))
	_speed.select([0.75, 1.0, 1.25, 1.5].find(float(profile.data.rate)) if float(profile.data.rate) in [0.75, 1.0, 1.25, 1.5] else 1)
	_speed.item_selected.connect(func(index: int):
		speech.configure(speech.voice_id, [0.75, 1.0, 1.25, 1.5][index]); profile.data.rate = speech.rate; _save()
	)
	_habiller_menu(_speed)
	options.add_child(_speed)
	var controls := HBoxContainer.new(); _options.add_child(controls)
	_mute = _button(controls, "Muet", "GuideMute", _toggle_mute)
	_mute.visible = _voice_enabled
	_button(controls, "Passer l'étape", "GuideSkip", func(): _step(1, true))
	_button(controls, "Désactiver", "GuideDisable", disable)

	_notice = _label(_options, "", 13); _notice.name = "GuideStatus"; _notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_panel = PanelContainer.new(); _error_panel.size = Vector2(492,96); _echelle_noeud.add_child(_error_panel)
	_error_panel.add_theme_stylebox_override("panel", Palette.style_panneau(Palette.PANNEAU, Palette.RAYON_PANNEAU, 14))
	_error_panel.minimum_size_changed.connect(func():
		if _error_panel.visible: call_deferred("_layout")
	)
	_error = _label(_error_panel, "", 13); _error.name = "GuideError"
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error.add_theme_color_override("font_color", Palette.ROUGE)

func _status() -> void:
	if not is_instance_valid(_notice): return
	_notice.text = speech.status_text
	_notice.add_theme_color_override("font_color", GOLD)
	_error.visible = not profile.last_error.is_empty()
	_error_panel.visible = _error.visible
	_error.text = profile.last_error
	if _error.visible:
		_error.text += "\nLes choix du guide restent actifs pour cette session, mais ne sont pas enregistrés." if profile.data.enabled else "\nCoach désactivé pour cette session. Ce choix n'est pas enregistré : il pourra revenir au prochain démarrage."
	_mute.text = "Activer la voix" if speech.muted else "Muet"
	_voice.visible = not speech.has_complete_recordings()
	_voice_state.text = "Voix muette" if speech.muted else ("Voix de Gabi enregistrée" if speech.has_complete_recordings() else ("Voix locale · repli système provisoire pour les nouveaux textes" if not speech.clips.is_empty() else ("Mode texte" if speech.voices.is_empty() else "Voix système provisoire")))
	_invitation.text = "LE COACH · Désactivé pour cette session" if not profile.data.enabled else "LE COACH · Un coup de main ?"
	_invitation.tooltip_text = profile.last_error
	var help: Button = find_child("GuideHelp",true,false)
	if is_instance_valid(help):
		help.text = "Gabi · conseil" if not _deferred_context.is_empty() else "Gabi · ?"
		help.tooltip_text = "Un conseil attend de la place · Ouvrir" if not _deferred_context.is_empty() else "Gaston Darroux · Aide de cet écran"

func _open_invitation() -> void:
	if _blocked(): return
	var route := _route_aide()
	_close_stale_context(route)
	if not _deferred_context.is_empty() and _deferred_context.route == route:
		if app.connection_error or not str(app.last_error).is_empty() or app.model.get("meta",{}).get("saveError",false): return
		var pending: Dictionary = _deferred_context.duplicate(true)
		_invitation_demandee = true
		_deliver_context(pending.page,pending.fragment,pending.visit,pending.event)
		_invitation_demandee = false
	else: open_help()

func _save() -> bool:
	var saved: bool = profile.save_profile(profile.data)
	_status()
	_layout()
	return saved

func _blocked() -> bool:
	# La mesure de la machine (lecture seule, écran libre) ne retient pas une aide demandée par le joueur ; les bulles
	# spontanées vérifient elles-mêmes app.waiting.
	if not is_instance_valid(app) or app.closing or (app.waiting and app.last_command != "league_benchmark"): return true
	# Intro à l'écran : rien ne s'ouvre dessous (le « bienvenue » serait vu nulle part et son premier affichage
	# coûterait une image figée en pleine animation) ; main.gd réexamine le contexte à la fin de l'intro.
	if intro_on_screen(app): return true
	var live: Dictionary = app._live()
	if not live.is_empty() and not live.get("paused", false) and not live.get("finished", false): return true
	return _has_dialog(app)

func _match_lance() -> bool:
	var live: Dictionary = app._live()
	return not live.is_empty() and not live.get("paused", false) and not live.get("finished", false)

static func intro_on_screen(application: Node) -> bool:
	for nom in ["IntroSequence", "AccueilGabi"]:
		var intro := application.get_node_or_null(nom)
		if intro != null and not intro.is_queued_for_deletion(): return true
	return false

func _has_dialog(node: Node) -> bool:
	# Relu à chaque image : la recherche des fenêtres est laissée au moteur (parcourir la page nœud par nœud d'ici prenait
	# jusqu'à plusieurs dizaines de millisecondes à l'ouverture d'un écran chargé).
	for child: Node in Recherche.fenetres_visibles(node):
		if is_ancestor_of(child): continue # Our voice/speed menus belong to the guide itself.
		# Infobulle native (PopupPanel « TooltipPanel » posée sous le contrôle survolé) : ce n'est pas une fenêtre ouverte.
		# Sans cela, l'infobulle de Gabi lui-même bloquait le clic sur Gabi quand la souris s'y était posée (02/12/2026).
		if not (child is PopupPanel and (child as PopupPanel).theme_type_variation == &"TooltipPanel"): return true
	return false

func _process(delta: float) -> void:
	_avoid_elapsed += delta
	# Une page qui défile (molette, focus clavier, ensure_control_visible) peut amener une commande
	# principale sous Gabi : on réévalue aussitôt, sans attendre le prochain quart de seconde.
	var scroll_now := _page_scroll()
	if _avoid_elapsed >= 0.25 or scroll_now != _avoid_scroll:
		_avoid_elapsed = 0.0; _avoid_scroll = scroll_now; _avoid_primary_controls()
	# Also guards the interval before the parent receives a new model.
	if is_instance_valid(app) and _blocked() == _safe: refresh()

## Défilement courant du corps de page (Vector2i(-1, -1) sans corps défilable).
func _page_scroll() -> Vector2i:
	if not is_instance_valid(app): return Vector2i(-1, -1)
	var scroll = app.get("body_scroll")
	if not is_instance_valid(scroll) or not (scroll is ScrollContainer): return Vector2i(-1, -1)
	return Vector2i(scroll.scroll_horizontal, scroll.scroll_vertical)

func _compact_dock() -> Control:
	if not is_instance_valid(app) or not is_instance_valid(app.root_content): return null
	var candidate: Control = app.root_content.find_child("CoachCompactDock",true,false)
	if not is_instance_valid(candidate):
		_dock = null
		return null
	if candidate != _dock:
		_dock = candidate
		_dock.item_rect_changed.connect(func(): call_deferred("_layout"))
	# Disabled guides release horizontal room. A non-persistent disable keeps
	# its explanation visible while the session controls remain available.
	candidate.visible = profile.data.enabled or _error.visible
	return candidate

func _dock_ready(dock: Control) -> bool:
	if not is_instance_valid(dock) or not dock.is_visible_in_tree(): return false
	var rect := dock.get_global_rect()
	# A rebuilt footer is initially at (0,0), or still at its unconstrained
	# minimum height. Use the floating fallback until container sorting ends.
	return rect.size.x >= 100 and rect.position.y >= app.size.y * .5 and Rect2(Vector2.ZERO,app.size).grow(1).encloses(rect)

func _footer_top() -> float:
	var dock := _compact_dock()
	if _dock_ready(dock): return dock.get_parent().get_global_rect().position.y
	# Sans emplacement dans le pied (écrans de carrière : Gabi vit dans le bandeau), la ligne d'état du pied
	# (dont « DERNIÈRE SAUVEGARDE IMPOSSIBLE ») reste lisible : rien de Gabi ne se peint dessus.
	var status: Variant = app.get("status")
	if is_instance_valid(status) and status is Control and status.is_visible_in_tree():
		var top: float = status.get_global_rect().position.y
		if top >= app.size.y * .5 and top < app.size.y: return top
	return app.size.y - 10.0

func _left_edge() -> float:
	if is_instance_valid(app.workspace_inset): return app.workspace_inset.get_global_rect().position.x + 12.0
	return 18.0 if app.route == "Création" else 208.0

func _layout() -> void:
	if not is_instance_valid(_compact): return
	var dock := _compact_dock()
	var docked := _dock_ready(dock)
	_compact.visible = not expanded
	_expanded.visible = expanded
	_settings_panel.visible = expanded and _settings_open
	# Hauteur du panneau des options : celle de son contenu (plus de grand vide sous « Désactiver »).
	var settings_height := _settings_panel.get_combined_minimum_size().y
	var extra := settings_height + 8.0 if _settings_panel.visible else 0.0
	var error_height := maxf(96.0, _error.get_minimum_size().y + 16.0) if _error.visible else 0.0
	# Automatic advice is a short balloon; explicit help remains roomier on tall windows.
	var short_layout := mode == "context" or app.size.y <= 760
	var width := (404.0 if short_layout else 492.0) if expanded else (492.0 if _error.visible else 140.0)
	var balloon_width := 300.0 if short_layout else 354.0
	var portrait_extent := _portrait_extent(short_layout)
	var legacy_extent := Vector2(104,104) if short_layout else Vector2(136,136)
	var portrait_top := 24.0 if short_layout else 16.0
	if expanded: width += maxf(0.0, portrait_extent.x - legacy_extent.x)
	var text_height := bubble.get_theme_font("font").get_multiline_string_size(bubble.text,HORIZONTAL_ALIGNMENT_LEFT,balloon_width - 45.0,15,-1,TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y
	var line_count := ceili(text_height / bubble.get_theme_font("font").get_height(15))
	text_height += maxi(0,line_count - 1) * bubble.get_theme_constant("line_spacing")
	# L'estimation peut compter une ligne de moins que le libellé : posé à la bonne largeur, c'est lui qui fait foi.
	if absf(bubble.size.x - (balloon_width - 45.0)) < 1.0: text_height = bubble.get_combined_minimum_size().y
	# La bulle s'étend à la hauteur du texte (jamais de barre de défilement ni de phrase coupée).
	var balloon_height := maxf(114.0 if short_layout else 132.0,ceilf(text_height) + 24.0)
	if _settings_panel.visible: width = maxf(492.0, width)
	var body_height := balloon_height if short_layout else maxf(150.0,balloon_height + 18.0)
	if portrait_extent != legacy_extent: body_height = maxf(body_height, portrait_top + portrait_extent.y)
	var expanded_height := body_height + 70.0
	_body.custom_minimum_size = Vector2(width, body_height)
	_balloon.size = Vector2(balloon_width, balloon_height)
	portrait.position = Vector2(balloon_width - 2.0, portrait_top)
	portrait.size = portrait_extent
	var height := (expanded_height if expanded else 34.0) + extra + error_height
	custom_minimum_size = Vector2.ZERO
	# 4K : la bulle grandit comme le reste de l'interface. Posée dans le pied (compacte), elle garde la taille de son emplacement.
	_k_eff = 1.0 if (docked and not expanded) else Echelle.facteur(app.size)
	_echelle_noeud.scale = Vector2.ONE * _k_eff
	_echelle_noeud.position = Vector2.ZERO
	_echelle_noeud.size = Vector2(width, height)
	size = Vector2(width, height) * _k_eff
	anchor_left = 0.0 if _corner_left else 1.0; anchor_right = anchor_left
	offset_left = _left_edge() if _corner_left else -width * _k_eff - 18.0
	offset_right = offset_left + width * _k_eff
	var bottom_gap := 18.0 if docked else maxf(18.0, app.size.y - _footer_top() + 8.0)
	offset_top = -height * _k_eff - bottom_gap; offset_bottom = -bottom_gap
	_compact.position = Vector2(0, extra); _compact.size = Vector2(width,34)
	_expanded.position = Vector2(0,extra); _expanded.size = Vector2(width,expanded_height)
	_settings_panel.position = Vector2.ZERO; _settings_panel.size = Vector2(width,settings_height)
	_error_panel.position = Vector2(0,height - error_height); _error_panel.size = Vector2(width,error_height)
	if docked:
		var dock_rect := dock.get_global_rect()
		if not expanded and not _error.visible:
			size = dock_rect.size; global_position = dock_rect.position
			_compact.position = Vector2.ZERO; _compact.size = dock_rect.size
		else:
			# All painted speech/options/errors end above the existing footer.
			# Compact controls alone use the footer proxy; nothing is reparented.
			global_position.y = _footer_top() - 8.0 - height * _k_eff
			if not expanded:
				global_position.y = _footer_top() - 8.0 - error_height * _k_eff
				size.y = dock_rect.end.y - global_position.y
				_error_panel.position = Vector2.ZERO
				_compact.global_position = dock_rect.position; _compact.size = dock_rect.size
	reserved_height_changed.emit(0.0)
	call_deferred("_avoid_primary_controls")

func _priority_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if not is_instance_valid(app) or not is_instance_valid(app.root_content): return result
	for button in app.root_content.find_children("*", "Button", true, false):
		if not button.is_visible_in_tree() or button.disabled: continue
		# Protect the principal action, decisions and match controls. Filters and
		# player selectors must not force a passive balloon up into page headings.
		# The balloon itself lets their mouse input pass through.
		var label: String = button.text.to_lower()
		var principal: bool = str(button.name) in ["OfficePrimaryAction","PreparationMatch","DecisionFeedbackButton","CreationStart","CreationNext","ClubBoardRequest","OfferRecruitment"]
		for action in ["confirmer","valider","proposer","signer","recruter","prolonger","pause","reprendre","coup d’envoi","coup d'envoi","remplacer","terminer la"]:
			if label.contains(action): principal = true
		if button.text.is_empty() or not principal: continue
		var rect: Rect2 = button.get_global_rect().intersection(Rect2(Vector2.ZERO, app.size))
		var ancestor: Node = button.get_parent()
		while ancestor is Control:
			if ancestor.clip_contents: rect = rect.intersection(ancestor.get_global_rect())
			ancestor = ancestor.get_parent()
		if rect.has_area(): result.append(rect.grow(5))
	return result

func _painted_controls() -> Array[Control]:
	var controls: Array[Control] = []
	if expanded:
		controls.append_array([_balloon, portrait, _title])
	if _settings_panel.visible: controls.append(_settings_panel)
	if _error_panel.visible: controls.append(_error_panel)
	for button in find_children("*", "BaseButton", true, false):
		if button.is_visible_in_tree(): controls.append(button)
	return controls

func _covers_priority(rects: Array[Rect2]) -> bool:
	# Use the final bounding box, including transparent gaps. Container children
	# may still be sorting when a first context is considered in the same frame.
	for rect in rects:
		if get_global_rect().intersects(rect): return true
	return false

func _avoid_primary_controls() -> void:
	if not visible or not is_instance_valid(app): return
	var dock := _compact_dock()
	if not expanded and not _error.visible and _dock_ready(dock):
		global_position = dock.get_global_rect().position
		return
	# Voice settings are an explicitly opened popover. Keep it stable while
	# interacting with its menus; persistent write errors must remain readable.
	if (_settings_open or _error_panel.visible) and app.route != "Création": return
	var rects := _priority_rects()
	var left := _left_edge()
	var right := app.size.x - size.x - 18
	var bottom := minf(_footer_top() - 8.0, app.size.y - 18.0) - size.y
	var key := str(app.route) + ":" + str(app.size) + ":" + str(size) + ":" + str(_corner_left) + ":" + str(bottom) + ":" + str(app.root_content.get_instance_id() if is_instance_valid(app.root_content) else 0)
	# Reuse the chosen horizontal position through snapshots and layout refreshes.
	# Never climb into page titles merely to avoid a secondary command.
	if key == _placement_key and _placed_x >= 0:
		global_position = Vector2(_placed_x,_placed_y)
		if not _covers_priority(rects): return
	var candidates: Array = [left,right] if _corner_left else [right,left]
	for x in range(int(left),int(right) + 1,48): candidates.append(float(x))
	var rows: Array[float] = [bottom]
	# Only if the complete bottom row is blocked, try immediately above a
	# principal command. Stay in the lower 45%: never climb into page titles.
	var alternatives: Array[float] = []
	for rect in rects:
		var above := rect.position.y - size.y - 8.0
		if above >= app.size.y * .55 and above < bottom and above not in alternatives: alternatives.append(above)
	alternatives.sort(); alternatives.reverse(); rows.append_array(alternatives)
	# Le texte et les boutons de la page ne doivent pas être masqués : on prend la première place basse
	# qui ne couvre rien, sinon la meilleure place de l'écran (recouvrement minimal, jamais les titres).
	var content := _content_rects()
	var painted := _painted_offsets()
	var best := Vector2(-1.0,-1.0)
	var best_score := INF
	var scan_rows: Array[float] = rows.duplicate()
	var y_scan := bottom - 56.0
	while y_scan >= app.size.y * .2:
		scan_rows.append(y_scan); y_scan -= 56.0
	for y in scan_rows:
		for x_index in candidates.size():
			# Hors rangée basse : grille grossière (un pas sur deux), l'affinage ci-dessous précise la place.
			if y not in rows and x_index >= 2 and x_index % 2 == 1: continue
			var x: float = candidates[x_index]
			global_position = Vector2(x,y)
			if _covers_priority(rects): continue
			var overlap := _content_overlap(painted,Vector2(x,y),content)
			if overlap <= 0.0 and y in rows:
				_placement_key = key; _placed_x = x; _placed_y = y
				return
			var score := overlap * 1000.0 + (bottom - y) * 0.5 + absf(x - candidates[0]) * 0.1
			if score < best_score: best_score = score; best = Vector2(x,y)
	# Affinage local autour de la meilleure place de la grille grossière (pas de 8 px).
	if best.x >= 0.0 and best_score >= 1.0:
		var coarse := best
		for dy in range(-40,41,8):
			for dx in range(-40,41,8):
				var at := Vector2(clampf(coarse.x + dx,left,right),clampf(coarse.y + dy,app.size.y * .2,bottom))
				global_position = at
				if _covers_priority(rects): continue
				var fine := _content_overlap(painted,at,content) * 1000.0 + (bottom - at.y) * 0.5 + absf(at.x - candidates[0]) * 0.1
				if fine < best_score: best_score = fine; best = at
	# Conseil automatique : jamais au-dessus du contenu, l'invitation compacte reste disponible.
	var automatique := mode == "context" and not _invitation_demandee
	if best.x >= 0.0 and (not automatique or best_score < 1000.0):
		global_position = best
		_placement_key = key; _placed_x = best.x; _placed_y = best.y
		return
	# Écran dense sans place libre : le conseil automatique reste en invitation compacte, mais une aide demandée
	# (clic sur « Gabi · ? », F1) s'ouvre quand même, en petite fenêtre au centre de l'écran (Léo, 25/11/2026).
	if expanded and automatique: close()
	elif expanded:
		global_position = ((app.size - size) / 2.0).floor()
		_placement_key = key; _placed_x = global_position.x; _placed_y = global_position.y

## Rectangles de texte et de boutons de la page (globaux), au plus près de ce qui est peint : un libellé
## n'occupe que la largeur de son texte, un panneau sans texte ne compte pas.
func _content_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if not is_instance_valid(app) or not is_instance_valid(app.root_content): return result
	var screen := Rect2(Vector2.ZERO, app.size)
	for node in app.root_content.find_children("*", "Control", true, false):
		var control: Control = node
		if not control.is_visible_in_tree() or control.modulate.a < .05: continue
		var rect: Rect2 = control.get_global_rect()
		if control is Label:
			var label: Label = control
			if label.text.strip_edges().is_empty() or label.get_theme_color("font_color").a < .05: continue
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var font: Font = label.get_theme_font("font")
				var font_size: int = label.get_theme_font_size("font_size")
				var width := minf(rect.size.x, font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
				var height := minf(rect.size.y, font.get_height(font_size) * 1.4)
				var left_x := rect.position.x
				if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: left_x += (rect.size.x - width) / 2.0
				elif label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: left_x = rect.end.x - width
				rect = Rect2(left_x, rect.position.y, width, height)
		elif control is Button:
			if (control as Button).text.strip_edges().is_empty(): continue
		else:
			continue
		var ancestor: Node = control.get_parent()
		while ancestor is Control:
			if ancestor.clip_contents: rect = rect.intersection(ancestor.get_global_rect())
			ancestor = ancestor.get_parent()
		rect = rect.intersection(screen)
		if rect.has_area(): result.append(rect)
	return result

## Rectangles peints du guide, relatifs à sa position actuelle.
func _painted_offsets() -> Array[Rect2]:
	var result: Array[Rect2] = []
	var origin := global_position
	for control in _painted_controls():
		var rect := control.get_global_rect()
		if rect.has_area(): result.append(Rect2(rect.position - origin, rect.size * _k_eff))
	return result

func _content_overlap(painted: Array[Rect2], at: Vector2, content: Array[Rect2]) -> float:
	var total := 0.0
	for offset in painted:
		var rect := Rect2(offset.position + at, offset.size)
		for item in content:
			if rect.intersects(item): total += rect.intersection(item).get_area()
	return total

func refresh() -> void:
	if not is_instance_valid(app): return
	_close_stale_context(_route_aide())
	_safe = not _blocked()
	for id in ["GuideTour", "GuideHelp"]:
		var button: Button = find_child(id, true, false)
		# Match en direct non en pause : seule fermeture durable (l'écran du match la dit) ; le reste est passager.
		Ferme.si(button, not _safe and is_instance_valid(app) and not app.closing and _match_lance(), "match", "", Ferme.ECRAN)
		Ferme.occupe(button, not _safe)
	if not _safe:
		if expanded: close()
		return
	if expanded: _show_page(false)
	# Parent render can replace root_content: re-emit even if size did not change.
	_layout()

## Explicitly called by the parent after model/navigation refresh and dialog close.
## Observes UI projections only: no career command, random draw or career write.
func consider_context(route: String, model: Dictionary, command: String, response_ok: bool) -> void:
	if not is_instance_valid(app) or not is_instance_valid(bubble): return
	if route in ["Accueil", "Création"]: route = _route_aide()
	_close_stale_context(route)
	# Le conseil « choisis ton club » attend la page du club : pas sur « Qui es-tu ? » ni sur les options.
	if route == "Création" and "management_ui" in app and str(app.management_ui.get("creation_step", "club")) != "club": return
	if not response_ok or app.waiting or app.closing or not profile.data.enabled or expanded or not _deferred_context.is_empty(): return
	if app.connection_error or not str(app.last_error).is_empty(): return
	var id: String = Content.for_route(route, model)
	if id.is_empty(): return
	var meta: Dictionary = model.get("meta", {}) if model.get("meta") is Dictionary else {}
	if meta.is_empty() or meta.get("saveError", false): return
	# A signed response can arrive while main displays the player's answer.
	# Retain the fact only in this exact context, never open over the dialog.
	var context := _career_context(model)
	if not _pending_event.is_empty() and _pending_event.context != context: _pending_event.clear()
	if _pending_event.is_empty() and not context.is_empty():
		_pending_event = _important_event(model, command, context)
	if _blocked(): return
	var live: Dictionary = model.get("live", {}) if model.get("live") is Dictionary else {}
	if not live.is_empty() and not live.get("paused", false) and not live.get("finished", false): return
	if not _pending_event.is_empty():
		var event: Dictionary = _pending_event.duplicate(true)
		_pending_event.clear()
		if event.key not in profile.data.events:
			_deliver_context(event.page,Content.fragment(event.fragment),id,event.key)
			return
	if id in profile.data.seen: return
	# The launch screens can be visited without a career; all others need one.
	if route not in ["Accueil", "Création", "Packs"] and context.is_empty(): return
	_deliver_context(id,Content.fragments(id)[0],id,"")

func _deliver_context(id: String, fragment: Dictionary, visit: String, event: String) -> void:
	# Keep an explicit invitation if no bottom position is free. A hidden tip
	# consumes neither its first visit nor its decision key and requests no voice.
	_deferred_context = {"page":id,"fragment":fragment,"visit":visit,"event":event,"route":_route_aide(),"context":_career_context(app.model)}
	_show_context(id,fragment)
	if not expanded:
		_status(); _layout()
		return
	if not visit.is_empty() and visit not in profile.data.seen: profile.data.seen.append(visit)
	if not event.is_empty() and event not in profile.data.events:
		profile.data.events.append(event)
		while profile.data.events.size() > Profile.EVENT_LIMIT: profile.data.events.pop_front()
	_deferred_context.clear()
	_save()

func _close_stale_context(route: String) -> void:
	if not _deferred_context.is_empty() and (route != _deferred_context.route or _career_context(app.model) != _deferred_context.context):
		_deferred_context.clear(); _status()
	# Automatic advice belongs to the screen where it appeared, even when
	# its subject is another page (e.g. a finance warning from the office).
	# Close before refresh can request speech with a changed route key.
	if expanded and mode == "context" and route != _context_route: close()

func _career_context(model: Dictionary) -> String:
	var meta: Dictionary = model.get("meta", {}) if model.get("meta") is Dictionary else {}
	var club: Dictionary = model.get("club", {}) if model.get("club") is Dictionary else {}
	if not meta.get("hasCareer", false): return ""
	var fields := [club.get("id"), meta.get("season"), meta.get("week")]
	for index in fields.size():
		var value: Variant = fields[index]
		if not (value is int or value is float) or not is_finite(float(value)): return ""
		if float(value) != floorf(float(value)) or value < 0 or value > [9999, 999999, 9999][index]: return ""
	return "%d:%d:%d" % fields

func _important_event(model: Dictionary, command: String, context: String) -> Dictionary:
	var meta: Dictionary = model.meta
	var parts := context.split(":")
	if command in ["recruit", "extend_contract"] and meta.get("negotiation") is Dictionary:
		var offer: Dictionary = meta.negotiation
		var player: Variant = offer.get("playerId")
		if offer.get("status") == "signed" and player is String and not player.is_empty() and player.length() <= 512:
			return {"key":"signed:" + context + ":" + player.sha256_text().substr(0,16), "context":context, "page":"recrutement", "fragment":"decision-contrat"}
	if command == "next_season":
		return {"key":"season:" + parts[0] + ":" + parts[1] + ":0:", "context":context, "page":"bureau", "fragment":"decision-saison"}
	var finance: Dictionary = model.get("finance", {}) if model.get("finance") is Dictionary else {}
	var cash: Variant = finance.get("cash")
	if (cash is float or cash is int) and is_finite(float(cash)) and cash < 0:
		# One warning per club/season: an unchanged deficit is not weekly news.
		return {"key":"cash:" + parts[0] + ":" + parts[1] + ":0:", "context":context, "page":"finances", "fragment":"decision-tresorerie"}
	return {}

func _show_context(id: String, fragment: Dictionary) -> void:
	if fragment.is_empty(): return
	_context_page = id; _context_fragment = fragment; _context_route = _route_aide()
	mode = "context"; fragment_index = 0; current_id = id
	expanded = true; visible = true; _settings_open = false
	# Lay out before speech or a persistent visit mark: never speak a hidden tip.
	_show_page(false,false); _layout(); _avoid_primary_controls()
	if expanded: _show_page(false)

func open_tour() -> void:
	mode = "tour"
	fragment_index = 0
	_open()

## Aide de l'écran (F1) : les conseils de la page, puis le rappel des raccourcis (table de ui/raccourcis_clavier.gd).
func _fragments_aide(id: String) -> Array:
	var fragments: Array = Content.fragments(id).duplicate()
	if mode == "screen" and app._has_career():
		fragments.append({"id": id + "-raccourcis", "text": "Au clavier, tout va plus vite :\n" + "\n".join(preload("res://ui/raccourcis_clavier.gd").lignes_aide())})
	return fragments

func open_help() -> void:
	mode = "screen"
	fragment_index = 0
	_open()

func _open() -> void:
	if _blocked(): return
	_deferred_context.clear(); _status()
	profile.data.enabled = true; visible = true; expanded = true
	_show_page(true); _layout(); _save()

func toggle() -> void:
	if expanded: close()
	else: open_help()

func close() -> void:
	speech.stop(); expanded = false; _last_key = ""
	_layout()

func disable() -> void:
	_deferred_context.clear()
	close(); profile.data.enabled = false
	# If persistence fails, keep only the compact explanation visible. No modal spam.
	visible = not _save()
	_layout()

func _route_aide() -> String:
	if app.route in ["Accueil", "Création"]:
		var packs := app.get("pack_manager") as Node
		if is_instance_valid(packs) and packs.has_method("accueil_packs_visible") and packs.accueil_packs_visible(): return "Packs"
	return str(app.route)

func _accueil_sous_page() -> bool:
	return app.route == "Accueil" and not AccueilPages.courante(app).is_empty()

func _show_page(force: bool, request_speech: bool = true) -> void:
	var route := _route_aide()
	var id: String = _context_page if mode == "context" else (profile.data.step if mode == "tour" else Content.for_route(route, app.model))
	var page: Array = Content.page(id)
	if id != current_id: fragment_index = 0
	var fragments: Array = [_context_fragment] if mode == "context" else _fragments_aide(id)
	fragment_index = clampi(fragment_index, 0, fragments.size() - 1)
	fragment_id = str(fragments[fragment_index].id)
	var key := mode + ":" + id + ":" + str(fragment_index) + ":" + route
	current_id = id
	_title.text = "GABI · " + page[1]
	# La pose de Gabi suit le moment de la bulle (catégorie, voir gabi_moments.gd).
	portrait.set_moment(Moments.moment(id, fragment_id, app.model))
	_progress.text = "%d/%d" % [fragment_index + 1, fragments.size()]
	bubble.text = Content.accorder(app.model, str(fragments[fragment_index].text))
	_previous.visible = mode != "context"; _next.visible = true
	_navigate.visible = mode != "context"
	_progress.visible = mode != "context"
	_primary(_next, true); _primary(_navigate, mode == "screen")
	var skip: Button = find_child("GuideSkip", true, false); skip.visible = mode == "tour"
	_previous.disabled = fragment_index == 0 and (mode != "tour" or Content.TOUR.find(id) <= 0)
	_next.text = "Suite ›" if fragment_index < fragments.size() - 1 else ("Terminer" if mode != "tour" or id == Content.TOUR.back() else "Étape ›")
	var destination := str(page[0])
	var deja_affiche := destination == route and not (destination == "Accueil" and _accueil_sous_page())
	_navigate.text = "↗ Écran"
	_navigate.tooltip_text = "Ouvrir " + ("Personnalisation" if destination == "Packs" else destination)
	_navigate.disabled = deja_affiche or (destination not in ["Accueil", "Création", "Packs"] and not app._has_career())
	if request_speech and (force or key != _last_key):
		_last_key = key
		var scroll: ScrollContainer = find_child("GuideTextScroll", true, false); scroll.scroll_vertical = 0
		if _allows_automatic_speech() and not Content.voix(bubble.text).is_empty(): speech.speak(Content.voix(bubble.text))
		else: speech.stop()

func _step(direction: int, skip_page: bool = false) -> void:
	if _blocked(): return
	if mode == "context": close(); return
	var fragments: Array = _fragments_aide(current_id)
	if not skip_page and fragment_index + direction >= 0 and fragment_index + direction < fragments.size():
		fragment_index += direction; _show_page(true); _layout()
		return
	if mode != "tour": close(); return
	var index: int = Content.TOUR.find(profile.data.step)
	if direction > 0 and profile.data.step not in profile.data.completed: profile.data.completed.append(profile.data.step)
	if index == Content.TOUR.size() - 1 and direction > 0: _save(); close(); return
	profile.data.step = Content.TOUR[clampi(index + direction, 0, Content.TOUR.size() - 1)]
	fragment_index = Content.fragments(profile.data.step).size() - 1 if direction < 0 else 0
	current_id = profile.data.step
	_save(); _show_page(true); _layout()

func _go() -> void:
	if _blocked() or _navigate.disabled: return
	speech.stop()
	var destination := str(Content.page(current_id)[0])
	if destination == "Création" and AccueilPages.depuis_creation(app):
		AccueilPages.fermer(app)
	elif destination == "Création":
		load("res://ui/entry_screens.gd").ouvrir_creation(app)
	elif destination == "Accueil" and _accueil_sous_page():
		AccueilPages.fermer(app)
	else:
		app._navigate(destination)
	refresh()

func replay() -> void:
	if expanded and not _blocked() and not Content.voix(bubble.text).is_empty(): speech.speak(Content.voix(bubble.text))

func _toggle_mute() -> void:
	if not _voice_enabled: return
	speech.set_muted(not speech.muted)
	profile.data.muted = speech.muted; _save()
	# Même réglage que Paramètres : couper ou rétablir la voix ici se retrouve là-bas.
	if app != null and app.get("user_preferences") != null: app.user_preferences.set_value("gabi_voice", not speech.muted)

func destroy() -> void:
	if is_instance_valid(_dock): _dock.hide()
	speech.stop(); expanded = false; visible = false
	reserved_height_changed.emit(0.0)
	queue_free()
