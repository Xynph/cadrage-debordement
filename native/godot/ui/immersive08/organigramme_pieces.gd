extends RefCounted
## Pièces dessinées de l'organigramme : portrait rond à anneau, nœud cliquable, toile des cercles, jauges.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")

## Barres de signal : crans estimés pleins.
class Crans extends Control:
	var n := 0
	var couleur := Charte.IVOIRE
	func _draw() -> void:
		var l := size.x / 5.0
		for i in 5:
			var h := size.y * (0.36 + 0.16 * i)
			draw_rect(Rect2(i * l + l * .14, size.y - h, l * .72, h), couleur if i < n else Charte.FILET)

class Barre extends Control:
	var part := 0.0
	var couleur := Charte.IVOIRE
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Charte.PANNEAU_3)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(part, 0.0, 1.0), size.y)), couleur)

## Disque du portrait : fond rond, visage découpé en rond, anneau à la couleur du service.
class Anneau extends Control:
	var couleur := Charte.IVOIRE
	var epais := 3.0
	var choisi := false
	func _draw() -> void:
		var r := minf(size.x, size.y) / 2.0
		draw_arc(size / 2.0, r - epais / 2.0, 0, TAU, 64, couleur, epais, true)
		if choisi: draw_arc(size / 2.0, r + epais, 0, TAU, 64, Charte.IVOIRE, maxf(1.5, epais * .8), true)

## Un visage de la carte : le bouton couvre le visage et ses mots.
class Noeud extends Button:
	var couleur := Charte.IVOIRE
	var anneau: Anneau
	var carte: Control
	var service := ""
	var membre := ""
	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var rien := StyleBoxEmpty.new()
		for etat in ["normal", "hover", "pressed", "hover_pressed"]: add_theme_stylebox_override(etat, rien)
		var focus := C.box(Color.TRANSPARENT, Charte.OR, 8, 0)
		focus.set_border_width_all(1)
		add_theme_stylebox_override("focus", focus)
		pivot_offset = size / 2.0
		mouse_entered.connect(func(): if carte != null: carte.survoler(self))
		mouse_exited.connect(func(): if carte != null: carte.survoler(null))
		focus_entered.connect(func(): if carte != null: carte.survoler(self))
		focus_exited.connect(func(): if carte != null: carte.survoler(null))

## Toile de la carte : cercles des services, liens vers « Toi », et survol commun à tous les visages.
class Carte extends Control:
	var liens: Array = []      # [de, vers, couleur, service]
	var guides: Array = []     # [centre, rayon x, rayon y, couleur, service]
	var noeuds: Array = []
	var actif: Noeud = null
	var service_actif := ""
	func survoler(n: Noeud) -> void:
		actif = n
		service_actif = ""
		_appliquer()
	func surligner(service: String) -> void:
		actif = null
		service_actif = service
		_appliquer()
	func choisir(membre: String) -> void:
		for n: Noeud in noeuds:
			if n.anneau != null:
				n.anneau.choisi = not membre.is_empty() and n.membre == membre
				n.anneau.queue_redraw()
	func _appliquer() -> void:
		for n: Noeud in noeuds:
			if not is_instance_valid(n): continue
			var vif: bool = (actif == null and service_actif.is_empty()) or n == actif or (not service_actif.is_empty() and n.service == service_actif)
			n.modulate = Color(1, 1, 1, 1.0 if vif else .32)
			n.scale = Vector2.ONE * (1.1 if n == actif else 1.0)
			n.z_index = 2 if n == actif else 0
	func _draw() -> void:
		var k := C.density
		for l: Array in liens: draw_line(l[0] * k, l[1] * k, Color(l[2], .5), 3.0 * k, true)
		for g: Array in guides:
			var pts := PackedVector2Array()
			for i in 97: pts.append((g[0] + Vector2(cos(TAU * i / 96.0) * g[1], sin(TAU * i / 96.0) * g[2])) * k)
			# Fond opaque sous le cercle : le lien s'arrête à son bord.
			draw_colored_polygon(pts, Charte.PANNEAU.lerp(g[3], .09))
			draw_polyline(pts, g[3], 2.0 * k, true)

static func disque(parent: Control, zone: Rect2, p: Dictionary, couleur: Color, epais: float = 4.0) -> Anneau:
	var fond := Panel.new()
	fond.name = "Disque"
	var style := StyleBoxFlat.new()
	style.bg_color = Charte.PANNEAU_3
	style.set_corner_radius_all(int(zone.size.x * C.density))
	fond.add_theme_stylebox_override("panel", style)
	fond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fond)
	D.place(fond, zone)
	var visage := p.duplicate(true)
	visage.portraitRole = "staff"
	var portrait := G.portrait_lazy(0, C.px(zone.size.x), visage)
	portrait.custom_minimum_size = Vector2.ZERO
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.tooltip_text = ""
	fond.add_child(portrait)
	D.place(portrait, Rect2(Vector2(0, zone.size.y * .04), zone.size))
	var a := Anneau.new()
	a.couleur = couleur
	a.epais = epais * C.density
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(a)
	D.place(a, zone)
	return a
