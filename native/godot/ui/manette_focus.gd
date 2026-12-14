extends Node
## Manette : la croix et le stick gauche déplacent le focus d'un élément à l'autre, sur tous les écrans. Le premier appui,
## sans focus, en donne un à un élément logique (sans le déplacer aussitôt) ; ensuite chaque appui (et sa répétition quand
## on tient) va à l'élément le plus proche dans la direction. La navigation est celle d'ici, pas celle du moteur : le moteur
## laissait des éléments inatteignables et ne faisait pas défiler les listes.
## Rien ne change à la souris ni au clavier : le cadre n'apparaît qu'après un geste de manette et disparaît au premier geste
## de souris ou de clavier (hors les touches rejouées par A et B, voir manette_valider.gd). Cadre : contour OR de la charte,
## sans aplat ; les boutons qui portent déjà leur cadre OR ou IVOIRE gardent le leur.

const Charte = preload("res://ui/charte.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const SEUIL := 0.5
## Les touches rejouées par A/B arrivent juste après l'événement de manette : elles ne comptent pas comme du clavier.
const REJEU_MS := 150
const ATTENTE_MS := 350
const REPETE_MS := 120
const RECENSEMENT_MS := 300
const MARGE_CADRE := 3
const ACTIONS := {Vector2.UP: &"ui_up", Vector2.DOWN: &"ui_down", Vector2.LEFT: &"ui_left", Vector2.RIGHT: &"ui_right"}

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
var tenue: Dictionary = {}
var prochain_ms := 0
var prochain_recensement_ms := 0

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
	get_tree().root.gui_focus_changed.connect(_focus)

## `_input` passe avant l'interface : un appui pris ici n'arrive pas aux contrôles (ce que `window_input` ne permet pas).
func _input(event: InputEvent) -> void:
	var maintenant := Time.get_ticks_msec()
	if event is InputEventJoypadButton:
		var b := event as InputEventJoypadButton
		dernier_joy_ms = maintenant
		var d := _croix(b.button_index)
		if d == Vector2.ZERO:
			if b.pressed: _activer()
		else:
			_direction(d, b.pressed)
	elif event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if m.axis == JOY_AXIS_LEFT_X:
			if absf(m.axis_value) >= SEUIL: dernier_joy_ms = maintenant
			_direction(Vector2.RIGHT, m.axis_value >= SEUIL)
			_direction(Vector2.LEFT, m.axis_value <= -SEUIL)
		elif m.axis == JOY_AXIS_LEFT_Y:
			if absf(m.axis_value) >= SEUIL: dernier_joy_ms = maintenant
			_direction(Vector2.DOWN, m.axis_value >= SEUIL)
			_direction(Vector2.UP, m.axis_value <= -SEUIL)
	elif event is InputEventMouseButton or event is InputEventMouseMotion or event is InputEventScreenTouch:
		_quitter()
	elif event is InputEventKey and maintenant - dernier_joy_ms > REJEU_MS:
		_quitter()

static func _croix(index: int) -> Vector2:
	match index:
		JOY_BUTTON_DPAD_UP: return Vector2.UP
		JOY_BUTTON_DPAD_DOWN: return Vector2.DOWN
		JOY_BUTTON_DPAD_LEFT: return Vector2.LEFT
		JOY_BUTTON_DPAD_RIGHT: return Vector2.RIGHT
	return Vector2.ZERO

func _direction(d: Vector2, appui: bool) -> void:
	if not appui:
		if tenue.has(d):
			tenue.erase(d)
			get_viewport().set_input_as_handled()
		return
	if tenue.has(d):
		get_viewport().set_input_as_handled()
		return
	if _fenetre_native() or _attente():
		return
	_activer()
	var f := _focus_actuel()
	# Un curseur, une liste, des onglets gardent la direction qui leur sert.
	if f != null and _proprietaire(f, d): return
	tenue[d] = true
	prochain_ms = Time.get_ticks_msec() + ATTENTE_MS
	_deplacer(d)
	get_viewport().set_input_as_handled()

func _deplacer(d: Vector2) -> void:
	var f := _focus_actuel()
	# Sans focus : un élément logique le prend, sans bouger plus loin.
	var cible: Control = _choisir() if f == null else voisin(f, d)
	if cible != null and cible != f: cible.grab_focus()

func _activer() -> void:
	if actif: return
	actif = true
	_ouvrir_boutons()

func _quitter() -> void:
	tenue.clear()
	if not actif: return
	actif = false
	cadre.visible = false
	for noeud in get_tree().root.find_children("*", "BaseButton", true, false):
		if noeud.has_meta("manette_avant"):
			(noeud as Control).focus_mode = Control.FOCUS_NONE
			noeud.remove_meta("manette_avant")

## Les boutons qui ne prennent pas le focus (pastilles, filtres) le prennent le temps du jeu à la manette ; à la souris
## ils redeviennent comme avant (pas de cadre au clic). Rejoué toutes les 300 ms : les écrans se reconstruisent.
func _ouvrir_boutons() -> void:
	var vue := get_viewport().get_visible_rect()
	for noeud in get_tree().root.find_children("*", "BaseButton", true, false):
		var b := noeud as BaseButton
		if b.focus_mode == Control.FOCUS_NONE and _peut_prendre_focus(b, vue):
			b.focus_mode = Control.FOCUS_ALL
			b.set_meta("manette_avant", true)

func _peut_prendre_focus(b: BaseButton, vue: Rect2) -> bool:
	if b.disabled or not b.is_visible_in_tree() or b.mouse_filter == Control.MOUSE_FILTER_IGNORE: return false
	if str(b.name).begins_with("ColonnePoignee") or _est_voile(b, vue): return false
	return b.size.x >= 10.0 and b.size.y >= 10.0

## Un voile (bouton plein écran derrière une fenêtre) ferme au clic : il ne se visite pas.
func _est_voile(c: Control, vue: Rect2) -> bool:
	var r := _rect(c)
	if r.size.x >= vue.size.x * .9 and r.size.y >= vue.size.y * .9: return true
	# Le voile d'une petite fenêtre couvre son calque (pas tout l'écran : il suit la zone de travail).
	var parent := c.get_parent() as Control
	if parent != null and parent.is_in_group(PetiteFenetre.GROUPE):
		var rp := _rect(parent)
		return r.size.x >= rp.size.x * .9 and r.size.y >= rp.size.y * .9
	return false

func _fenetre_native() -> bool:
	for fenetre in get_tree().root.find_children("*", "Window", true, false):
		if (fenetre as Window).visible: return true
	return false

func _attente() -> bool:
	for noeud in get_tree().root.get_children():
		var voile: Variant = noeud.get("command_wait_overlay")
		if voile != null and is_instance_valid(voile) and voile.blocks_input(): return true
	return false

## Petite fenêtre ouverte (légende, fiche, confirmation intégrée) : le focus reste dedans.
func _modal() -> Node:
	return PetiteFenetre.ouverte(get_tree())

func _focus_actuel() -> Control:
	var f := get_viewport().gui_get_focus_owner()
	if f == null or not f.is_visible_in_tree() or f.focus_mode == Control.FOCUS_NONE: return null
	var modal := _modal()
	if modal != null and f != modal and not modal.is_ancestor_of(f): return null
	return f

func _sans_focus() -> bool:
	return _focus_actuel() == null

func _focus(controle: Control) -> void:
	if not actif or controle == null: return
	var modal := _modal()
	if modal != null and controle != modal and not modal.is_ancestor_of(controle):
		var dedans := _choisir()
		if dedans != null: dedans.grab_focus.call_deferred()
		return
	dernier_centre = _rect(controle).get_center()
	a_memoire = true
	var parent := controle.get_parent()
	while parent != null:
		if parent is ScrollContainer: (parent as ScrollContainer).ensure_control_visible.call_deferred(controle)
		parent = parent.get_parent()

func _rect(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)

## Le contrôle garde-t-il cette direction pour lui (curseur, liste, onglets) ?
func _proprietaire(f: Control, d: Vector2) -> bool:
	var horizontal := d.x != 0.0
	if f is HSlider or f is TabBar: return horizontal
	if f is VSlider: return not horizontal
	if f is ItemList and not horizontal:
		var liste := f as ItemList
		var choisis := liste.get_selected_items()
		if liste.item_count == 0: return false
		if choisis.is_empty(): return true
		return choisis[0] < liste.item_count - 1 if d.y > 0.0 else choisis[0] > 0
	if f is Tree and not horizontal:
		var arbre := f as Tree
		var courant := arbre.get_selected()
		if courant == null: return arbre.get_root() != null
		return (courant.get_next_in_tree() != null) if d.y > 0.0 else (courant.get_prev_in_tree() != null)
	return false

## Éléments qui peuvent prendre le focus : visibles, à l'écran ou dans une zone qui défile ; dans la petite fenêtre
## ouverte s'il y en a une.
func _candidats() -> Array[Control]:
	var base: Node = _modal()
	if base == null: base = get_tree().root
	var vue := get_viewport().get_visible_rect()
	var liste: Array[Control] = []
	for noeud in base.find_children("*", "Control", true, false):
		var c := noeud as Control
		if c.focus_mode != Control.FOCUS_ALL or not c.is_visible_in_tree() or c.size.x < 4.0 or c.size.y < 4.0: continue
		if _est_voile(c, vue) or not _atteignable(c, vue): continue
		liste.append(c)
	return liste

func _atteignable(c: Control, vue: Rect2) -> bool:
	if vue.has_point(_rect(c).get_center()): return true
	var parent := c.get_parent()
	while parent != null:
		if parent is ScrollContainer and (parent as Control).is_visible_in_tree() and vue.intersects(_rect(parent as Control)): return true
		parent = parent.get_parent()
	return false

## Voisin dans la direction `d` : celui dont le centre est au-delà et le plus proche, en pénalisant le décalage de côté.
func voisin(f: Control, d: Vector2, liste: Array[Control] = []) -> Control:
	if liste.is_empty(): liste = _candidats()
	var rf := _rect(f)
	var cf := rf.get_center()
	var vertical := d.y != 0.0
	var meilleur: Control = null
	var score := INF
	for c in liste:
		if c == f: continue
		var rc := _rect(c)
		var cc := rc.get_center()
		var devant := ((cc.y - cf.y) * d.y) if vertical else ((cc.x - cf.x) * d.x)
		if devant <= 1.0: continue
		# Un grand cadre qui contient l'élément de départ n'est pas « devant » lui.
		if rc.has_point(cf) and rc.get_area() > rf.get_area(): continue
		var vide := _vide(rf.position.x, rf.end.x, rc.position.x, rc.end.x) if vertical else _vide(rf.position.y, rf.end.y, rc.position.y, rc.end.y)
		var decale := absf(cc.x - cf.x) if vertical else absf(cc.y - cf.y)
		var s := devant + 4.0 * vide + .25 * decale
		if s < score:
			score = s
			meilleur = c
	return meilleur

static func _vide(a0: float, a1: float, b0: float, b1: float) -> float:
	return maxf(0.0, maxf(a0, b0) - minf(a1, b1))

## Élément logique : là où la manette s'est arrêtée (le plus proche, après un changement d'écran), sinon le premier de
## la zone de travail de la page, dans l'ordre de lecture ; à défaut, le premier de l'écran. Dans une petite fenêtre :
## son premier élément.
func _choisir() -> Control:
	_ouvrir_boutons()
	var modal := _modal()
	var coque: Node = modal
	if coque == null:
		coque = get_tree().root.find_child("ImmersiveShell", true, false)
	if coque == null: coque = get_tree().root
	var vue := get_viewport().get_visible_rect()
	var tous: Array[Control] = []
	for noeud in coque.find_children("*", "Control", true, false):
		var c := noeud as Control
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not _est_voile(c, vue) and _a_l_ecran(c): tous.append(c)
	if tous.is_empty(): return null
	if modal != null: return _premier(tous)
	if a_memoire:
		var meilleur: Control = null
		var distance := INF
		for c in tous:
			var dist := _rect(c).get_center().distance_squared_to(dernier_centre)
			if dist < distance:
				distance = dist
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
	var maintenant := Time.get_ticks_msec()
	# Un appui tenu se répète ; un relâchement manqué (fenêtre quittée) ne coince pas la croix.
	for d: Vector2 in tenue.keys():
		if not Input.is_action_pressed(ACTIONS[d]): tenue.erase(d)
	if not tenue.is_empty() and maintenant >= prochain_ms:
		prochain_ms = maintenant + REPETE_MS
		for d: Vector2 in tenue.keys(): _deplacer(d)
	if maintenant >= prochain_recensement_ms:
		prochain_recensement_ms = maintenant + RECENSEMENT_MS
		_ouvrir_boutons()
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
