extends AcceptDialog
## « Mon carnet » à deux volets (maquette A choisie par Léo) : les notes à gauche, la page à droite.
## Texte personnel brut ; seul le reçu exact du moteur vaut enregistrement.
const Habillage = preload("res://ui/game_skin.gd")
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Dialogs = preload("res://ui/immersive08/dialogs.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")

const VERT := Color("5fdc8c")
const ORANGE := Color("ffab2e")
const ROUGE := Color("ff6a5c")
const FOND_PAGE := Color("0f1d1c")
const FOND := Color("13211f")
const FILTRES := ["Toutes", "Mon club", "Ailleurs", "Carrière"]
const CANDIDATS_MAX := 40

## Noms cités dans la page, en doré : `spans[ligne]` = [[début, fin, cible]].
class Noms extends SyntaxHighlighter:
	var spans: Dictionary = {}
	func _get_line_syntax_highlighting(line: int) -> Dictionary:
		var sortie := {}
		for s: Array in spans.get(line, []):
			sortie[int(s[0])] = {"color": Charte.DORE}
			if not sortie.has(int(s[1])): sortie[int(s[1])] = {"color": Charte.IVOIRE}
		return sortie

var _app: Control
var _data: Dictionary = {}
var _target := "career"
var _source := ""
var _pending: Dictionary = {}
var _filtre := 0
var _ajout := false
var _k := 1.0
var _etroit := false
var _taille := Vector2i(1420, 800)
var _voile: ColorRect
var _volets: HBoxContainer
var _noms := Noms.new()
var _aiguilles: Dictionary = {}
var _compte: Label
var _recherche: LineEdit
var _ajouter: Button
var _filtres: Array[Button] = []
var _liste: VBoxContainer
var _tete: HBoxContainer
var _editor: TextEdit
var _jauge: ProgressBar
var _counter: Label
var _status: Label
var _modifiee: Label
var _save_button: Button
var _cancel_button: Button
var _remove_button: Button

static func open(app: Control, target: String = "career") -> AcceptDialog:
	var existing: Node = app.get_node_or_null("CoachNotebook")
	if existing != null and not existing.is_queued_for_deletion():
		existing._request_target(target)
		Dialogs.show_centered(existing, existing._taille)
		return existing
	app._clear_dialogs()
	var popup: AcceptDialog = load("res://ui/coach_notes_view.gd").new()
	popup._setup(app, target)
	app.add_child(popup)
	Dialogs.show_centered(popup, popup._taille)
	popup._editor.grab_focus.call_deferred()
	# Ouverture en fondu (composant commun fenetre_douce.gd : voile, contenu et fond du cadre).
	preload("res://ui/fenetre_douce.gd").entrer(popup, popup._applicateur)
	return popup

func _px(n: float) -> int:
	return int(round(n * _k))

func _setup(app: Control, target: String) -> void:
	_app = app
	_target = target
	_data = app.model.get("clubLife", {}).get("coachNotebook", {})
	_mesurer()
	name = "CoachNotebook"
	title = "Mon carnet"
	app._prepare_dialog(self, _taille.x)
	# Branché avant le recadrage des fenêtres (Dialogs) : il doit lire la mesure neuve, pas celle de l'ouverture.
	app.get_viewport().size_changed.connect(_retailler, CONNECT_DEFERRED)
	# Non exclusive : le voile reçoit le clic « à côté » et rend la main au carnet.
	exclusive = false
	borderless = true
	add_theme_constant_override("buttons_separation", 0)
	get_ok_button().visible = false
	# Échap passe par _touche : un brouillon ne se perd pas en fermant.
	dialog_close_on_escape = false
	window_input.connect(_touche)
	confirmed.connect(_sortir)
	canceled.connect(_sortir)

	_voile = ColorRect.new()
	_voile.name = "CoachNoteVeil"
	_voile.color = Color(0, 0, 0, .62)
	_voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	app.add_child(_voile)
	# Un clic sur le voile rend la main au carnet (sinon Échap et la frappe ne répondent plus).
	_voile.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			grab_focus()
			_editor.grab_focus())
	tree_exiting.connect(func(): if is_instance_valid(_voile): _voile.queue_free())

	_construire()
	_indexer_noms()
	_load_target(target)
	app.bridge.model_changed.connect(_on_model)
	app.bridge.command_failed.connect(_on_failure)

# ------------------------------------------------------------------ à la mesure de la fenêtre du jeu

func _mesurer() -> void:
	var vue := _app.get_viewport_rect().size
	_k = clampf(vue.y / 1080.0, .74, 1.35)
	_etroit = vue.x < 1500.0
	_taille = Vector2i(int(minf(1420.0 * _k, vue.x - 40.0)), int(minf(800.0 * _k, vue.y - 80.0)))
	if _etroit: _taille.x = int(vue.x - 60.0)

## Les deux volets à l'échelle courante. La page et la recherche sont reprises telles quelles si elles existent :
## la saisie, le curseur et l'annulation survivent à un changement de taille.
func _construire() -> void:
	_style_cadre = _boite(FOND, 22, 0, Color(Charte.IVOIRE, .16))
	add_theme_stylebox_override("panel", _style_cadre)
	_filtres.clear()
	_volets = HBoxContainer.new()
	_volets.set_meta("immersive_style_applied", true)
	_volets.add_theme_constant_override("separation", 0)
	add_child(_volets)
	_volet_notes(_volets)
	var trait_vertical := ColorRect.new()
	trait_vertical.color = Color(Charte.IVOIRE, .12)
	trait_vertical.custom_minimum_size.x = 1
	_volets.add_child(trait_vertical)
	_volet_page(_volets)

## La fenêtre du jeu change de taille : le carnet reprend la taille d'une ouverture neuve, au milieu.
func _retailler() -> void:
	if not is_inside_tree() or is_queued_for_deletion(): return
	var avant := [_k, _etroit, _taille]
	_mesurer()
	if avant != [_k, _etroit, _taille]:
		var focus := gui_get_focus_owner()
		var statut := _status.text
		var teinte := _status.get_theme_color("font_color")
		for garde: Control in [_editor, _recherche]: garde.get_parent().remove_child(garde)
		remove_child(_volets)
		_volets.queue_free()
		_construire()
		_fill_head()
		_fill_list()
		_changed()
		_status.text = statut
		_status.add_theme_color_override("font_color", teinte)
		if focus == _editor or focus == _recherche: focus.grab_focus()
		# Le recadrage des fenêtres (Dialogs) lit ces mesures pour placer le carnet au milieu.
		set_meta("immersive_dialog_minimum", Vector2i(_taille.x, 0))
		set_meta("immersive_dialog_size", _taille)
		min_size = Vector2i(_taille.x, 0)
		size = _taille
	var confirmation := get_node_or_null("CoachNoteDeleteConfirm") as Window
	if confirmation != null: _centrer(confirmation)

# ------------------------------------------------------------------ briques

func _boite(fond: Color, rayon: float, marge: float, bord: Color = Color.TRANSPARENT, epais: int = 1) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fond
	b.set_corner_radius_all(_px(rayon))
	b.set_content_margin_all(_px(marge))
	if bord.a > 0.0:
		b.border_color = bord
		b.set_border_width_all(epais)
	return b

func _texte(texte: String, taille: float, couleur: Color = Charte.IVOIRE, gras: bool = false) -> Label:
	var l := Label.new()
	l.text = texte
	l.add_theme_font_override("font", C.BOLD if gras else C.BODY)
	l.add_theme_font_size_override("font_size", maxi(12, _px(taille)))
	l.add_theme_color_override("font_color", couleur)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Pilule : à contour, ou pleine (`plein`) ; texte de la couleur du contour.
func _pilule(texte: String, action: Callable, id: String, teinte: Color = Charte.IVOIRE, plein: bool = false, taille: float = 17) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", C.BOLD)
	b.add_theme_font_size_override("font_size", maxi(12, _px(taille)))
	_habiller(b, teinte, plein)
	b.pressed.connect(action)
	return b

func _habiller(b: Button, teinte: Color, plein: bool) -> void:
	var normal := _boite(teinte if plein else Color.TRANSPARENT, 99, 0, Color(teinte, .55))
	var survol := _boite(teinte.lightened(.1) if plein else Color(teinte, .14), 99, 0, teinte)
	var eteint := _boite(Color.TRANSPARENT, 99, 0, Color(Charte.IVOIRE, .14))
	for s: StyleBoxFlat in [normal, survol, eteint]:
		s.content_margin_left = _px(12)
		s.content_margin_right = _px(12)
		s.content_margin_top = _px(4)
		s.content_margin_bottom = _px(4)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", survol)
	b.add_theme_stylebox_override("disabled", eteint)
	b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, 99, 0, Charte.IVOIRE, 2))
	var encre := Charte.PANNEAU if plein else teinte
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, encre)
	b.add_theme_color_override("font_disabled_color", Color(Charte.IVOIRE, .35))

func _marge(contenu: Control, gauche: float, haut: float) -> MarginContainer:
	var m := MarginContainer.new()
	for c in ["margin_left", "margin_right"]: m.add_theme_constant_override(c, _px(gauche))
	for c in ["margin_top", "margin_bottom"]: m.add_theme_constant_override(c, _px(haut))
	m.add_child(contenu)
	return m

func _rangee(separation: float) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", _px(separation))
	return h

func _colonne(separation: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", _px(separation))
	return v

## Visage du joueur de l'effectif ; initiales pour un dossier hors du club ; fanion pour l'intention de carrière.
func _vignette(cible: String, nom: String, cote: float) -> Control:
	var cadre := PanelContainer.new()
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.custom_minimum_size = Vector2(_px(cote), _px(cote))
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var carriere := cible == "career"
	# Découpe réservée au visage : sous un fond translucide, le fanion hériterait de sa transparence.
	if not carriere: cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cadre.add_theme_stylebox_override("panel", _boite(Color(Charte.DORE, .18) if carriere else Color("2b3d3a"), 12 if carriere else cote / 2.0, 0))
	var p := Selection.player(_app.model, cible)
	if not carriere and not p.is_empty():
		var image: TextureRect = Habillage.portrait_lazy(int(p.get("portraitIndex", 0)), _px(cote), p)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.custom_minimum_size = Vector2.ZERO
		cadre.add_child(image)
		return cadre
	var initiales := ""
	for mot: String in nom.split(" ", false):
		if initiales.length() < 2: initiales += mot.left(1).to_upper()
	var l := _texte("⚑" if carriere else initiales, cote * (.5 if carriere else .36), Charte.DORE if carriere else Charte.IVOIRE, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cadre.add_child(l)
	return cadre

# ------------------------------------------------------------------ volet gauche

func _volet_notes(parent: HBoxContainer) -> void:
	var colonne := _colonne(8)
	var marge := _marge(colonne, 16, 18)
	marge.custom_minimum_size.x = _px(360 if _etroit else 470)
	parent.add_child(marge)
	var tete := _rangee(12)
	colonne.add_child(tete)
	var titre := _texte("MON CARNET", 28, Charte.IVOIRE, true)
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tete.add_child(titre)
	_compte = _texte("", 15, Charte.DORE, true)
	_compte.name = "CoachNoteTotal"
	tete.add_child(_compte)
	var barre := _rangee(8)
	colonne.add_child(barre)
	if _recherche == null:
		_recherche = LineEdit.new()
		_recherche.name = "CoachNoteSearch"
		_recherche.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_recherche.clear_button_enabled = true
		_recherche.text_changed.connect(func(_t: String): _fill_list())
	_recherche.add_theme_font_override("font", C.BODY)
	_recherche.add_theme_font_size_override("font_size", maxi(12, _px(15)))
	_recherche.add_theme_color_override("font_color", Charte.IVOIRE)
	var champ := _boite(Charte.PANNEAU_3, 99, 0)
	champ.content_margin_left = _px(16)
	champ.content_margin_right = _px(12)
	champ.content_margin_top = _px(6)
	champ.content_margin_bottom = _px(6)
	_recherche.add_theme_stylebox_override("normal", champ)
	_recherche.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, 99, 0, Charte.DORE))
	barre.add_child(_recherche)
	_ajouter = _pilule("+ Joueur", func():
		_ajout = not _ajout
		_recherche.text = ""
		_fill_list()
		if _ajout: _recherche.grab_focus(), "CoachNoteAdd", Charte.DORE, true)
	barre.add_child(_ajouter)
	var filtres := _rangee(6)
	colonne.add_child(filtres)
	for i in FILTRES.size():
		var index := i
		var b := _pilule(FILTRES[i], func():
			_filtre = index
			_ajout = false
			_fill_list(), "CoachNoteFilter%d" % i, Charte.IVOIRE, false, 14)
		_filtres.append(b)
		filtres.add_child(b)
	var defile := ScrollContainer.new()
	defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.follow_focus = true
	colonne.add_child(defile)
	_liste = _colonne(4)
	_liste.name = "CoachNoteList"
	_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(_liste)

func _entry(target: String) -> Dictionary:
	for entry: Dictionary in _data.get("entries", []):
		if entry.target == target: return entry
	return {}

func _choix(target: String) -> Dictionary:
	for row: Dictionary in _data.get("targets", []):
		if row.target == target: return row
	return {}

func _nom(target: String) -> String:
	if target == "career": return "Intention de carrière"
	var source := _entry(target)
	if source.is_empty(): source = _choix(target)
	return str(source.name) if source.get("name") != null else "Dossier indisponible"

func _au_club(target: String) -> bool:
	return target != "career" and not Selection.player(_app.model, target).is_empty()

static func _date(entry: Dictionary) -> String:
	return "S%d · sem. %d" % [int(entry.season), int(entry.week) + 1]

func _passe(target: String) -> bool:
	if _filtre == 1: return _au_club(target)
	if _filtre == 2: return target != "career" and not _au_club(target)
	if _filtre == 3: return target == "career"
	return true

## Cibles montrées à gauche : l'intention en tête, puis la page ouverte si elle est neuve, puis les notes récentes.
func _cibles_notes() -> Array[String]:
	var entrees: Array = _data.get("entries", []).duplicate()
	entrees.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.season) * 1000 + int(a.week) > int(b.season) * 1000 + int(b.week))
	var sortie: Array[String] = ["career"]
	if _target != "career" and _entry(_target).is_empty(): sortie.append(_target)
	for e: Dictionary in entrees:
		if str(e.target) != "career": sortie.append(str(e.target))
	return sortie

func _fill_list() -> void:
	for enfant in _liste.get_children():
		_liste.remove_child(enfant)
		enfant.queue_free()
	var entrees: Array = _data.get("entries", [])
	_compte.text = "%d / %d" % [entrees.size(), int(_data.get("capacity", 100))]
	var comptes := [entrees.size(), 0, 0, 0]
	for e: Dictionary in entrees:
		var t := str(e.target)
		comptes[3 if t == "career" else (1 if _au_club(t) else 2)] += 1
	for i in _filtres.size():
		_filtres[i].text = "%s %d" % [FILTRES[i], comptes[i]]
		var actif := i == _filtre and not _ajout
		var s := _boite(Charte.IVOIRE if actif else Color.TRANSPARENT, 99, 0, Color(Charte.IVOIRE, .5))
		s.content_margin_left = _px(12)
		s.content_margin_right = _px(12)
		s.content_margin_top = _px(2)
		s.content_margin_bottom = _px(2)
		_filtres[i].add_theme_stylebox_override("normal", s)
		for c in ["font_color", "font_focus_color", "font_hover_color"]:
			_filtres[i].add_theme_color_override(c, Charte.PANNEAU if actif else Charte.IVOIRE)
	_ajouter.text = "× Fermer" if _ajout else "+ Joueur"
	_recherche.placeholder_text = "Nom du joueur…" if _ajout else "Chercher une note…"
	var cherche := _recherche.text.strip_edges().to_lower()
	var cibles: Array[String] = []
	if _ajout:
		var ailleurs: Array[String] = []
		for row: Dictionary in _data.get("targets", []):
			var t := str(row.target)
			if t == "career" or not (cherche.is_empty() or str(row.name).to_lower().contains(cherche)): continue
			if _au_club(t): cibles.append(t)
			elif not cherche.is_empty() and ailleurs.size() < CANDIDATS_MAX: ailleurs.append(t)
			if cibles.size() >= CANDIDATS_MAX: break
		cibles.append_array(ailleurs)
		cibles = cibles.slice(0, CANDIDATS_MAX)
	else:
		for t in _cibles_notes():
			if not _passe(t): continue
			if not cherche.is_empty() and not (_nom(t) + " " + str(_entry(t).get("text", ""))).to_lower().contains(cherche): continue
			cibles.append(t)
	for i in cibles.size(): _liste.add_child(_ligne(cibles[i], i))

func _ligne(cible: String, index: int) -> Button:
	var entry := _entry(cible)
	var choisie := cible == _target and not _ajout
	var b := Button.new()
	b.name = "CoachNoteRow_%d" % index
	b.set_meta("target", cible)
	b.set_meta("caption", _nom(cible))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = _px(66 if _etroit else 82)
	var normal := _boite(Color(Charte.DORE, .12) if choisie else Color.TRANSPARENT, 12, 0)
	if choisie:
		normal.border_color = Charte.DORE
		normal.border_width_left = _px(4)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", normal if choisie else _boite(Color(Charte.IVOIRE, .07), 12, 0))
	b.add_theme_stylebox_override("pressed", normal)
	b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, 12, 0, Charte.IVOIRE, 2))
	b.pressed.connect(func():
		_ajout = false
		_recherche.text = ""
		_request_target(cible))
	var contenu := _rangee(12)
	contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marge := _marge(contenu, 10, 6)
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(marge)
	contenu.add_child(_vignette(cible, _nom(cible), 44))
	var textes := _colonne(0)
	textes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	textes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textes.alignment = BoxContainer.ALIGNMENT_CENTER
	contenu.add_child(textes)
	textes.add_child(_coupe(_texte(_nom(cible), 19, Charte.IVOIRE, true)))
	var faits: Array[String] = []
	var source := entry if not entry.is_empty() else _choix(cible)
	if cible == "career": faits.append("Épinglée")
	elif source.get("pos") != null: faits.append(str(source.pos))
	if cible != "career": faits.append("Mon club" if _au_club(cible) else "Ailleurs")
	if not entry.is_empty(): faits.append(_date(entry))
	elif not _ajout and cible != "career": faits.append("Nouvelle")
	# Liste étroite : la date passe sur sa propre ligne, sinon « … · S1 · se… » au poste long.
	if _etroit and faits.size() > 2:
		b.custom_minimum_size.y = _px(80)
		textes.add_child(_coupe(_texte(" · ".join(faits.slice(0, 2)), 13, Charte.IVOIRE_2)))
		faits = faits.slice(2)
	textes.add_child(_coupe(_texte(" · ".join(faits), 13, Charte.IVOIRE_2)))
	if not _etroit and not entry.is_empty() and not _ajout:
		textes.add_child(_coupe(_texte(str(entry.text).replace("\n", " "), 14, Charte.IVOIRE_3)))
	return b

static func _coupe(l: Label) -> Label:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l

# ------------------------------------------------------------------ volet droit : la page

func _volet_page(parent: HBoxContainer) -> void:
	var colonne := _colonne(14)
	var marge := _marge(colonne, 28, 20)
	marge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(marge)
	_tete = _rangee(14)
	colonne.add_child(_tete)
	if _editor == null:
		_editor = TextEdit.new()
		_editor.name = "CoachNoteText"
		_editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		_editor.syntax_highlighter = _noms
		_editor.draw.connect(_lignes_de_page)
		_editor.text_changed.connect(_changed)
		_editor.gui_input.connect(_saisie)
	_editor.add_theme_font_override("font", C.BODY)
	_editor.add_theme_font_size_override("font_size", maxi(13, _px(18)))
	_editor.add_theme_constant_override("line_spacing", _px(8))
	_editor.add_theme_color_override("font_color", Charte.IVOIRE)
	_editor.add_theme_color_override("caret_color", Charte.DORE)
	var page := _boite(FOND_PAGE, 16, 22, Charte.DORE, 2)
	_editor.add_theme_stylebox_override("normal", page)
	_editor.add_theme_stylebox_override("read_only", page)
	_editor.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	colonne.add_child(_editor)
	var pied := _rangee(10)
	colonne.add_child(pied)
	_jauge = ProgressBar.new()
	_jauge.show_percentage = false
	_jauge.max_value = float(_data.get("limit", 2000))
	_jauge.custom_minimum_size = Vector2(_px(90 if _etroit else 220), _px(8))
	_jauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_jauge.add_theme_stylebox_override("background", _boite(Charte.PANNEAU_3, 99, 0))
	pied.add_child(_jauge)
	_counter = _texte("", 15, Charte.IVOIRE_2, true)
	_counter.name = "CoachNoteCount"
	pied.add_child(_counter)
	_status = _coupe(_texte("", 14, Charte.IVOIRE_2))
	_status.name = "CoachNoteStatus"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pied.add_child(_status)
	_save_button = _pilule("✓ Enregistrer", _save_note, "CoachNoteSave", VERT)
	pied.add_child(_save_button)
	_cancel_button = _pilule("← Annuler" if _etroit else "← Annuler la saisie", func(): _load_target(_target), "CoachNoteCancel")
	pied.add_child(_cancel_button)
	_remove_button = _pilule("Supprimer", _confirm_remove, "CoachNoteRemove", ROUGE)
	pied.add_child(_remove_button)

func _lignes_de_page() -> void:
	var pas := float(_editor.get_line_height())
	if pas <= 4.0: return
	var y := float(_px(22)) + pas
	while y < _editor.size.y - _px(14):
		_editor.draw_line(Vector2(_px(16), y), Vector2(_editor.size.x - _px(16), y), Color(Charte.IVOIRE, .06), 1.0)
		y += pas

func _fill_head() -> void:
	for enfant in _tete.get_children():
		_tete.remove_child(enfant)
		enfant.queue_free()
	var nom := _nom(_target)
	_tete.add_child(_vignette(_target, nom, 56))
	var textes := _colonne(0)
	textes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tete.add_child(textes)
	var source := _entry(_target)
	if source.is_empty(): source = _choix(_target)
	var surtitre := "ÉPINGLÉE EN TÊTE"
	if _target != "career":
		surtitre = ("%s · %s" % [str(source.get("pos", "")), "Mon club" if _au_club(_target) else "Ailleurs"]).to_upper() if source.get("name") != null else ""
	textes.add_child(_texte(surtitre, 13, Charte.DORE, true))
	var titre := _coupe(_texte(nom, 32, Charte.IVOIRE, true))
	titre.name = "CoachNoteTitle"
	textes.add_child(titre)
	_modifiee = _texte("MODIFIÉE · NON ENREGISTRÉE", 13, ORANGE, true)
	_modifiee.name = "CoachNoteDirty"
	_modifiee.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tete.add_child(_modifiee)
	if _fiche_possible(_target):
		var fiche := _pilule("Fiche →", func(): _ouvrir_fiche(_target), "CoachNoteProfile", Charte.IVOIRE, false, 15)
		fiche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_tete.add_child(fiche)
	var fermer := _pilule("✕", _fermer, "CoachNoteClose")
	fermer.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_tete.add_child(fermer)

# ------------------------------------------------------------------ noms cités et fiches

## Noms reconnus dans le texte : nom complet de tout dossier, nom de famille seul pour l'effectif (s'il est unique).
func _indexer_noms() -> void:
	_aiguilles = {}
	var familles := {}
	for row: Dictionary in _data.get("targets", []):
		var t := str(row.target)
		if t == "career" or row.get("name") == null: continue
		var nom := str(row.name)
		_aiguilles[nom] = t
		if _au_club(t) and nom.contains(" "):
			var famille := nom.substr(nom.find(" ") + 1)
			familles[famille] = "" if familles.has(famille) else t
	for famille: String in familles:
		if familles[famille] != "" and famille.length() > 2: _aiguilles[famille] = familles[famille]

static func _lettre(texte: String, i: int) -> bool:
	if i < 0 or i >= texte.length(): return false
	var c := texte.substr(i, 1)
	return c.to_lower() != c.to_upper()

func _reperer_noms() -> void:
	var spans := {}
	for ligne in _editor.get_line_count():
		var texte := _editor.get_line(ligne)
		if texte.length() < 3: continue
		var trouves: Array = []
		for nom: String in _aiguilles:
			var i := texte.find(nom)
			while i >= 0:
				var fin := i + nom.length()
				if not _lettre(texte, i - 1) and not _lettre(texte, fin): trouves.append([i, fin, _aiguilles[nom]])
				i = texte.find(nom, fin)
		if trouves.is_empty(): continue
		# Le plus long l'emporte : « Teo Varga » plutôt que « Varga ».
		trouves.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] > b[1]))
		var gardes: Array = []
		var fin_precedente := -1
		for s: Array in trouves:
			if s[0] >= fin_precedente:
				gardes.append(s)
				fin_precedente = s[1]
		spans[ligne] = gardes
	_noms.spans = spans
	_noms.clear_highlighting_cache()

## Nom sous le pointeur : cible du dossier, "" sinon.
func _nom_en(position_locale: Vector2) -> String:
	var lc := _editor.get_line_column_at_pos(Vector2i(position_locale), false, false)
	if lc.x < 0 or lc.y < 0: return ""
	for s: Array in _noms.spans.get(lc.y, []):
		if lc.x >= int(s[0]) and lc.x < int(s[1]): return str(s[2])
	return ""

func _saisie(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and event.is_command_or_control_pressed():
		_editor.accept_event()
		_save_note()
	elif event is InputEventMouseMotion:
		_editor.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _brouillon() and _fiche_possible(_nom_en(event.position)) else Control.CURSOR_IBEAM
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		# Un brouillon n'est jamais perdu : le nom ne s'ouvre qu'une page enregistrée.
		var cible := _nom_en(event.position)
		if not _brouillon() and not _editor.has_selection() and _fiche_possible(cible): _ouvrir_fiche.call_deferred(cible)

func _fiche_possible(cible: String) -> bool:
	if cible.is_empty() or cible == "career" or _choix(cible).is_empty(): return false
	var navigation: Variant = _app.get("navigation_controller")
	return navigation != null and is_instance_valid(navigation)

func _ouvrir_fiche(cible: String) -> void:
	if _brouillon():
		_retenir()
		return
	var navigation: Node = _app.get("navigation_controller")
	hide()
	queue_free()
	navigation.call_deferred("open_entity", {"kind": "player", "id": cible})

# ------------------------------------------------------------------ page ouverte et commandes

func _brouillon() -> bool:
	return _editor.text != _source

## Croix et Échap : un brouillon (ou un enregistrement en route) retient le carnet.
func _fermer() -> void:
	if not _pending.is_empty() or _brouillon():
		_retenir()
		return
	_sortir()

## Fermeture en fondu (70 ms) puis libération ; Échap ou un clic pendant le fondu le coupe net.
func _sortir() -> void:
	preload("res://ui/fenetre_douce.gd").sortir(self, queue_free)

var _style_cadre: StyleBoxFlat

## Fondu de la fenêtre système : voile, contenu et fond du cadre (le panneau devient opaque dès 50 %).
func _applicateur(visible: float) -> void:
	if is_instance_valid(_voile): _voile.modulate.a = visible
	var panneau := minf(1.0, 2.0 * visible)
	if is_instance_valid(_volets): _volets.modulate.a = panneau
	if _style_cadre != null:
		_style_cadre.bg_color.a = panneau
		_style_cadre.border_color.a = .16 * panneau

func _retenir() -> void:
	_status.text = "Enregistre ou annule d’abord."
	_status.add_theme_color_override("font_color", ORANGE)

func _touche(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"): return
	# Dans la recherche, Échap quitte la recherche, pas le carnet.
	if _recherche.has_focus() or _ajout:
		_ajout = false
		_recherche.text = ""
		_fill_list()
		_editor.grab_focus.call_deferred()
		return
	_fermer()

func _request_target(target: String) -> void:
	if target == _target:
		_fill_list()
		return
	if not _pending.is_empty() or _brouillon():
		_retenir()
		return
	_load_target(target)

func _load_target(target: String) -> void:
	_target = target
	var entry := _entry(target)
	_source = str(entry.get("text", ""))
	_editor.text = _source
	_status.text = "Dossier indisponible" if not entry.is_empty() and not entry.get("available", false) else ""
	_fill_head()
	_fill_list()
	_changed()

func _valid_text() -> bool:
	var text := _editor.text
	if text.length() < 1 or text.length() > 2000 or text.strip_edges().is_empty(): return false
	var visible_text := false
	for i in text.length():
		var n := text.unicode_at(i)
		if n != 9 and n != 10 and (n < 32 or n >= 127 and n <= 159 or n >= 0xd800 and n <= 0xdfff): return false
		if not (n in [9,10,32,0x00a0,0x1680,0x2028,0x2029,0x202f,0x205f,0x3000,0xfeff] or n >= 0x2000 and n <= 0x200a): visible_text = true
	return visible_text

func _changed() -> void:
	if _save_button == null or _modifiee == null: return
	var dirty := _brouillon()
	var available: bool = not _entry(_target).is_empty() or not _choix(_target).is_empty()
	var longueur := _editor.text.length()
	_counter.text = "%d / 2 000" % longueur
	_counter.add_theme_color_override("font_color", ROUGE if longueur > 2000 else Charte.IVOIRE_2)
	_jauge.value = longueur
	_jauge.add_theme_stylebox_override("fill", _boite(ROUGE if longueur > 2000 else VERT, 99, 0))
	_modifiee.visible = dirty
	if not dirty: _status.add_theme_color_override("font_color", Charte.IVOIRE_2)
	_save_button.disabled = not _pending.is_empty() or not dirty or not _valid_text() or not available
	_cancel_button.disabled = not _pending.is_empty() or not dirty
	_remove_button.disabled = not _pending.is_empty() or _entry(_target).is_empty()
	_editor.editable = _pending.is_empty()
	_reperer_noms()

func _save_note() -> void:
	if _save_button.disabled: return
	_send("coach_note_save", {"context":_data.context.duplicate(true),"target":_target,"text":_editor.text})

func _send(command: String, payload: Dictionary) -> void:
	if _app.waiting or _app.closing:
		_status.text = "Décision en cours · brouillon gardé."
		return
	_pending = {"command":command,"target":payload.target,"context":payload.context.duplicate(true),"text":payload.get("text", "")}
	_status.text = "Enregistrement…" if command == "coach_note_save" else "Suppression…"
	_changed()
	if not _app._command(command, payload) and not _pending.is_empty(): _on_failure("Commande non transmise.")

func _confirm_remove() -> void:
	if _remove_button.disabled: return
	var confirmation := ConfirmationDialog.new()
	confirmation.name = "CoachNoteDeleteConfirm"
	_app._prepare_dialog(confirmation, 520)
	confirmation.title = "Supprimer cette note ?"
	confirmation.dialog_text = "Supprimer la note « %s » ?" % _nom(_target)
	confirmation.borderless = true
	confirmation.add_theme_stylebox_override("panel", _boite(FOND, 18, 18, ROUGE, 2))
	var question := confirmation.get_label()
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.add_theme_font_override("font", C.BOLD)
	question.add_theme_font_size_override("font_size", maxi(14, _px(20)))
	question.add_theme_color_override("font_color", Charte.IVOIRE)
	confirmation.get_ok_button().text = "Supprimer"
	confirmation.get_cancel_button().text = "Annuler"
	add_child(confirmation)
	confirmation.canceled.connect(confirmation.queue_free)
	confirmation.confirmed.connect(func():
		confirmation.queue_free()
		_send("coach_note_remove", {"context":_data.context.duplicate(true),"target":_target,"confirmed":true}))
	Dialogs.show_centered(confirmation, Vector2i(520, 160))
	# Fenêtre dans la fenêtre : son centrage se compte depuis le carnet, pas depuis le coin de l’écran.
	_centrer(confirmation)

## Après le recadrage différé des fenêtres (Dialogs), qui prend le carnet pour l’écran ; quand la fenêtre du jeu
## change de taille, ce recadrage ne passe qu'une fois le carnet lui-même replacé.
func _centrer(fenetre: Window) -> void:
	for image in 10:
		if not is_inside_tree(): return
		await get_tree().process_frame
	if is_instance_valid(fenetre) and is_inside_tree(): fenetre.position = position + (size - fenetre.size) / 2

func _on_model(model: Dictionary) -> void:
	if _app.bridge.last_response_ok and _app.last_command in ["new_career", "import", "recover_profile", "restore_checkpoint"]:
		queue_free()
		return
	_data = model.get("clubLife", {}).get("coachNotebook", {})
	var receipt: Variant = model.get("meta", {}).get("coachNote")
	if not _pending.is_empty() and _app.bridge.last_response_ok and receipt is Dictionary:
		var matches: bool = receipt.get("command") == _pending.command and receipt.get("target") == _pending.target and receipt.get("context") == _pending.context
		if matches:
			var removed: bool = _pending.command == "coach_note_remove"
			if removed and not _entry(_target).is_empty() or not removed and _entry(_target).get("text") != _pending.text:
				# A stale model or another response must not settle this command.
				return
			_pending.clear()
			_load_target(_target)
			_status.text = "Note supprimée" if removed else "Enregistré"
			return
	_changed()

func _on_failure(message: String) -> void:
	if _pending.is_empty(): return
	_pending.clear()
	_status.text = "Non enregistré · " + message
	_changed()

func _exit_tree() -> void:
	if not is_instance_valid(_app) or not is_instance_valid(_app.bridge): return
	if _app.bridge.model_changed.is_connected(_on_model): _app.bridge.model_changed.disconnect(_on_model)
	if _app.bridge.command_failed.is_connected(_on_failure): _app.bridge.command_failed.disconnect(_on_failure)
