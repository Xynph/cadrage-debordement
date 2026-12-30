extends Control
## Visage de Gabi dans le bandeau du haut (shell.gd, zone « GabiBandeau ») : la tête de son image (coach_portrait.gd),
## découpée en disque ou en ovale. Un point or et un petit carnet signalent qu'il a quelque chose à dire.
## Le médaillon du coin bas droit (#684) est retiré : ce disque vit dans le bandeau, qui existait déjà.
signal pressed

## Couleurs de la charte (ui/charte.gd) : fond panneau, sans ombre ; dans la barre haute (ovale), cadre doré
## (charte §5 : médaillon cadre doré, 40 px, F1 écrit à côté).
const Charte = preload("res://ui/charte.gd")
const GOLD := Color("bdb4a2")
const GREEN := Color("201d19")
const DEEP := Color("171512")
const IVORY := Color("f6eedc")
const Portrait = preload("res://guide/coach_portrait.gd")

var indice := false:
	set(value):
		if value == indice: return
		indice = value
		_pulse = 0.0
		queue_redraw()
var reduced_motion := false
## Coque commune (charte §3B) : portrait découpé en ovale (rapport 1,5:1) et ovale tracé ivoire-2 en deux virgules qui
## s'affinent, sans disque ni pastille d'indice (l'attente d'un message : petite bulle à trois points posée par coach_bandeau.gd, infobulle et nom accessible).
var ovale := false
var _image: TextureRect
var _disque: Control
var _pulse := 0.0
var _hover := false

func _init() -> void:
	name = "GabiMedaillon"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_fit_portrait)

## Remet le disque et le visage à la taille actuelle du médaillon (à rappeler quand la zone a pris sa taille).
func ajuster() -> void:
	_fit_portrait()

func _fit_portrait() -> void:
	if _disque == null: return
	var gap := maxf(2.0, size.x * 0.045)
	_disque.position = Vector2(gap, gap)
	_disque.size = (size - Vector2(gap, gap) * 2.0).max(Vector2.ZERO)
	_image.size = _disque.size
	queue_redraw()

func set_hover(value: bool) -> void:
	_hover = value
	queue_redraw()

func _process(delta: float) -> void:
	if reduced_motion or not indice: return
	_pulse = fmod(_pulse + delta, 2.4)
	queue_redraw()

func _draw() -> void:
	if ovale: return
	var center := size / 2.0
	var radius := minf(size.x, size.y) / 2.0
	# Ombre portée douce, disque vert sombre derrière la tête, lumière chaude.
	draw_circle(center, radius, DEEP)
	draw_circle(center, radius - 2.0, GREEN)
	for i in 6:
		draw_circle(center + Vector2(0, -radius * 0.18), radius * (0.78 - i * 0.1), Color(GOLD, 0.035))

## Disque (ou ovale) qui découpe le visage : seul son canal alpha compte.
class Disque extends Control:
	var ovale := false
	func _init() -> void:
		name = "GabiDisque"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	func _draw() -> void:
		if ovale:
			var points := PackedVector2Array()
			for i in 48: points.append(size / 2.0 + Vector2(cos(TAU * i / 48.0) * size.x / 2.0, sin(TAU * i / 48.0) * size.y / 2.0))
			draw_colored_polygon(points, Color.WHITE)
			return
		draw_circle(size / 2.0, minf(size.x, size.y) / 2.0, Color.WHITE)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED: queue_redraw()

## Cadre et indice dessinés au-dessus du portrait (enfant ajouté après lui).
class Cadre extends Control:
	var owner_medaillon
	func _init() -> void:
		name = "GabiMedaillonCadre"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var m = owner_medaillon
		if m.ovale:
			_ovale_trace(m)
			return
		var center := size / 2.0
		var radius := minf(size.x, size.y) / 2.0
		var ring := maxf(1.5, radius * 0.07)
		var gold: Color = IVORY if m._hover else GOLD
		draw_arc(center, radius - ring / 2.0, 0, TAU, 96, gold, ring, true)
		draw_arc(center, radius - ring * 1.9, 0, TAU, 96, Color(GOLD, 0.35), 1.0, true)
		if not m.indice: return
		# Indice : point or (léger battement) et petit carnet sombre dessus, en haut à droite.
		var dot_r := maxf(4.5, radius * 0.2)
		var dot := center + Vector2(radius * 0.74, -radius * 0.70)
		var beat := 0.0 if m.reduced_motion else (sin(m._pulse / 2.4 * TAU) + 1.0) * 0.5
		draw_circle(dot, dot_r + 2.0 + beat * dot_r * 0.6, Color(GOLD, 0.28 * (1.0 - beat)))
		draw_circle(dot, dot_r + 1.5, DEEP)
		draw_circle(dot, dot_r, IVORY)
		var w := dot_r * 1.0
		var h := dot_r * 1.3
		var book := Rect2(dot - Vector2(w / 2.0, h / 2.0), Vector2(w, h))
		draw_rect(book, DEEP)
		for k in 2:
			var y := book.position.y + h * (0.38 + k * 0.26)
			draw_line(Vector2(book.position.x + w * 0.28, y), Vector2(book.end.x - w * 0.15, y), GOLD, maxf(1.0, h * 0.09))

	## Ovale tracé (logo) : deux virgules qui s'affinent, sans se fermer ; cadre doré, doré vif au survol.
	func _ovale_trace(m) -> void:
		var center := size / 2.0
		var radius := size / 2.0 - Vector2.ONE * 1.5
		var ink: Color = Charte.OR_VIF if m._hover else Charte.OR
		var widest := maxf(1.5, size.y * 0.06)
		for arc: Array in [[200.0, 340.0], [20.0, 160.0]]:
			var steps := 16
			for i in steps:
				var a0 := deg_to_rad(lerpf(arc[0], arc[1], float(i) / steps))
				var a1 := deg_to_rad(lerpf(arc[0], arc[1], float(i + 1) / steps))
				var p0 := center + Vector2(cos(a0) * radius.x, sin(a0) * radius.y)
				var p1 := center + Vector2(cos(a1) * radius.x, sin(a1) * radius.y)
				draw_line(p0, p1, ink, lerpf(widest, widest * 0.3, float(i) / steps), true)

var _cadre := Cadre.new()

func _ready() -> void:
	_disque = Disque.new()
	_disque.ovale = ovale
	add_child(_disque)
	_image = Portrait.new()
	_image.name = "GabiVisageImage"
	_image.framing = "visage"
	_disque.add_child(_image)
	_cadre.owner_medaillon = self
	add_child(_cadre)
	_cadre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fit_portrait()
	set_process(true)
	draw.connect(func(): _cadre.queue_redraw())
