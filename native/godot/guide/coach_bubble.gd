extends MarginContainer
## A speech balloon, with its tail kept outside the text/scrolling area.
const Palette = preload("res://ui/charte.gd")
const PAPER := Palette.PAPIER
var speaker: Control
var _paper := StyleBoxFlat.new()

func _ready() -> void:
	name = "GuideSpeechBalloon"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("margin_left", 15)
	add_theme_constant_override("margin_right", 30)
	add_theme_constant_override("margin_top", 12)
	add_theme_constant_override("margin_bottom", 12)
	_paper.bg_color = PAPER
	_paper.set_corner_radius_all(Palette.RAYON_PANNEAU)
	_paper.anti_aliasing = true
	Palette.ombrer(_paper, Palette.RAYON_PANNEAU)
	resized.connect(queue_redraw)
	if is_instance_valid(speaker): speaker.item_rect_changed.connect(queue_redraw)

## Pointe [base, bout, base] : le bout à hauteur de la bouche de Gabi, à côté de son visage.
func get_tail_points() -> PackedVector2Array:
	var bout := Vector2(size.x, size.y * 0.45)
	if is_instance_valid(speaker):
		# Le guide peut être mis à l'échelle (4K) : la pointe se calcule dans les coordonnées de la bulle.
		var echelle := maxf(0.01, get_global_transform().get_scale().x)
		bout = (speaker.global_position + speaker.au_coin_de_la_bouche(-1.0) * echelle - global_position) / echelle
	var y := clampf(bout.y, 25.0, maxf(25.0, size.y - 25.0))
	return PackedVector2Array([Vector2(size.x - 22, y - 12), Vector2(maxf(size.x, bout.x), bout.y), Vector2(size.x - 22, y + 12)])

## Vraie bulle de BD (décision de Léo, 01/12) : panneau arrondi de la charte (sans bordure) et une seule pointe vers Gabi.
func _draw() -> void:
	if size.x <= 20 or size.y <= 0: return
	_paper.draw(get_canvas_item(), Rect2(Vector2.ZERO, Vector2(size.x - 20, size.y)))
	draw_colored_polygon(get_tail_points(), PAPER)
