extends Node
## Manette : un premier appui sur la croix ou le stick gauche donne le focus à un élément logique de l'écran, puis le
## moteur circule seul (voisins géométriques). Rien ne change à la souris ni au clavier : le cadre n'apparaît qu'après
## un geste de manette et disparaît au premier geste de souris ou de clavier (hors les touches rejouées par A et B,
## voir manette_valider.gd). Cadre : contour OR de la charte, sans aplat ; les boutons qui portent déjà leur cadre OR
## ou IVOIRE gardent le leur.

const Charte = preload("res://ui/charte.gd")
const SEUIL := 0.5
## Les touches rejouées par A/B arrivent juste après l'événement de manette : elles ne comptent pas comme du clavier.
const REJEU_MS := 150
const CROIX := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
const MARGE_CADRE := 3

class Cadre extends Control:
	var style := StyleBoxFlat.new()
	func _init() -> void:
		name = "ManetteCadre"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		style.draw_center = false
		style.bg_color = Color.TRANSPARENT
		style.border_color = Charte.OR
		style.set_border_width_all(3)
		style.set_corner_radius_all(Charte.RAYON_PETIT)
		style.anti_aliasing = true
	func _draw() -> void:
		draw_style_box(style, Rect2(Vector2.ZERO, size))

var actif := false
var dernier_joy_ms := -1000000
var dernier_centre := Vector2.ZERO
var a_memoire := false
var cadre: Cadre
var couche: CanvasLayer

static func installer(arbre: SceneTree) -> void:
	if arbre.root.get_node_or_null("ManetteFocus") != null: return
	var noeud: Node = (load("res://ui/manette_focus.gd") as GDScript).new()
	noeud.name = "ManetteFocus"
	arbre.root.add_child.call_deferred(noeud)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	couche = CanvasLayer.new()
	couche.layer = 120
	cadre = Cadre.new()
	cadre.visible = false
	couche.add_child(cadre)
	add_child(couche)
	get_tree().root.window_input.connect(_entree)
	get_tree().root.gui_focus_changed.connect(_focus)

func _entree(event: InputEvent) -> void:
	var maintenant := Time.get_ticks_msec()
	if event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if m.axis == JOY_AXIS_LEFT_X or m.axis == JOY_AXIS_LEFT_Y:
			if absf(m.axis_value) >= SEUIL: _geste_manette(true)
		return
	if event is InputEventJoypadButton:
		var b := event as InputEventJoypadButton
		dernier_joy_ms = maintenant
		if b.pressed: _geste_manette(b.button_index in CROIX)
		return
	if event is InputEventMouseButton or event is InputEventMouseMotion or event is InputEventScreenTouch:
		_quitter()
	elif event is InputEventKey and maintenant - dernier_joy_ms > REJEU_MS:
		_quitter()

func _geste_manette(direction: bool) -> void:
	dernier_joy_ms = Time.get_ticks_msec()
	_activer()
	if not direction or not _sans_focus(): return
	var cible := _choisir()
	if cible == null: return
	cible.grab_focus()
	# Ce premier appui donne le focus ; il ne le déplace pas aussitôt.
	get_viewport().set_input_as_handled()

func _activer() -> void:
	if actif: return
	actif = true
	_ouvrir_boutons()

func _quitter() -> void:
	if not actif: return
	actif = false
	cadre.visible = false
	for noeud in get_tree().root.find_children("*", "BaseButton", true, false):
		if noeud.has_meta("manette_avant"):
			(noeud as Control).focus_mode = Control.FOCUS_NONE
			noeud.remove_meta("manette_avant")

## Les boutons qui ne prennent pas le focus (pastilles, filtres) le prennent le temps du jeu à la manette ; à la souris
## ils redeviennent comme avant (pas de cadre au clic).
func _ouvrir_boutons() -> void:
	for noeud in get_tree().root.find_children("*", "BaseButton", true, false):
		var b := noeud as BaseButton
		if b.focus_mode == Control.FOCUS_NONE and _peut_prendre_focus(b):
			b.focus_mode = Control.FOCUS_ALL
			b.set_meta("manette_avant", true)

func _peut_prendre_focus(b: BaseButton) -> bool:
	if b.disabled or not b.is_visible_in_tree() or b.mouse_filter == Control.MOUSE_FILTER_IGNORE: return false
	if str(b.name).begins_with("ColonnePoignee"): return false
	return b.size.x >= 12.0 and b.size.y >= 12.0

func _sans_focus() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and f.is_visible_in_tree() and f.focus_mode != Control.FOCUS_NONE: return false
	# Une fenêtre ouverte (confirmation, menu) gère son propre focus.
	for fenetre in get_tree().root.find_children("*", "Window", true, false):
		if (fenetre as Window).visible: return false
	return true

func _focus(controle: Control) -> void:
	if not actif or controle == null: return
	dernier_centre = _rect(controle).get_center()
	a_memoire = true
	var parent := controle.get_parent()
	while parent != null:
		if parent is ScrollContainer: (parent as ScrollContainer).ensure_control_visible.call_deferred(controle)
		parent = parent.get_parent()

func _rect(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)

## Élément logique : là où la manette s'est arrêtée (le plus proche, après un changement d'écran), sinon le premier de
## la zone de travail de la page, dans l'ordre de lecture ; à défaut, le premier de l'écran.
func _choisir() -> Control:
	_ouvrir_boutons()
	var tous: Array[Control] = []
	# La coque (menu de gauche, barre haute, page) : ni bulle de Gabi ni fenêtre ne sont un point de départ.
	var coque: Node = get_tree().root.find_child("ImmersiveShell", true, false)
	if coque == null: coque = get_tree().root
	for noeud in coque.find_children("*", "Control", true, false):
		var c := noeud as Control
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and _a_l_ecran(c): tous.append(c)
	if tous.is_empty(): return null
	if a_memoire:
		var meilleur: Control = null
		var distance := INF
		for c in tous:
			var d := _rect(c).get_center().distance_squared_to(dernier_centre)
			if d < distance:
				distance = d
				meilleur = c
		return meilleur
	var travail := get_tree().root.find_child("CareerContent", true, false)
	var dans_page: Array[Control] = []
	if travail != null:
		for c in tous:
			if travail.is_ancestor_of(c): dans_page.append(c)
	return _premier(dans_page if not dans_page.is_empty() else tous)

func _premier(liste: Array[Control]) -> Control:
	var meilleur: Control = null
	var cle := INF
	for c in liste:
		var r := _rect(c)
		var k := roundf(r.position.y / 24.0) * 100000.0 + r.position.x
		if k < cle:
			cle = k
			meilleur = c
	return meilleur

## Au moins son centre visible : dans la fenêtre et dans chaque zone défilante qui le contient.
func _a_l_ecran(c: Control) -> bool:
	var centre := _rect(c).get_center()
	if not get_viewport().get_visible_rect().has_point(centre): return false
	var parent := c.get_parent()
	while parent != null:
		if parent is ScrollContainer and not _rect(parent as Control).has_point(centre): return false
		parent = parent.get_parent()
	return true

func _process(_delta: float) -> void:
	if not actif:
		return
	var f := get_viewport().gui_get_focus_owner()
	if f == null or not f.is_visible_in_tree() or _a_son_cadre(f):
		cadre.visible = false
		return
	var r := _rect(f).grow(MARGE_CADRE)
	if not cadre.visible or cadre.position != r.position or cadre.size != r.size:
		cadre.position = r.position
		cadre.size = r.size
		cadre.visible = true
		cadre.queue_redraw()

## Le contrôle dessine déjà un cadre de focus aux jetons de la charte (OR ou IVOIRE) : on n'en ajoute pas un second.
func _a_son_cadre(c: Control) -> bool:
	if not c.has_theme_stylebox("focus"): return false
	var style := c.get_theme_stylebox("focus")
	var plat := style as StyleBoxFlat
	if plat == null: return false
	if plat.border_width_left + plat.border_width_top <= 0 or plat.border_color.a < .5: return false
	var teinte := Color(plat.border_color, 1.0)
	return teinte.is_equal_approx(Charte.OR) or teinte.is_equal_approx(Charte.IVOIRE)
