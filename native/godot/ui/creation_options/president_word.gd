extends RefCounted
## Création de carrière · le président : portrait rond (photo ou silhouette) de la ligne « Le président » et
## montants en millions (creation_lignes.gd, creation_canvas.gd).
const Editorial = preload("res://ui/entry_editorial.gd")

static func millions(value: float) -> String:
	var text := String.num(value, 1).replace(".", ",").trim_suffix(",0")
	return text + " M€"

## Portrait rond cerclé d'or (photo découpée en disque).
class PhotoDisc extends Control:
	var disc := Control.new()
	var image := TextureRect.new()
	func _init() -> void:
		disc.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disc.draw.connect(func() -> void: disc.draw_circle(disc.size / 2.0, minf(disc.size.x, disc.size.y) / 2.0, Color.WHITE))
		add_child(disc)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disc.add_child(image)
		resized.connect(_fit)
	func show_texture(texture: Texture2D) -> void:
		image.texture = texture
	func _fit() -> void:
		var gap := maxf(2.0, size.x * .05)
		disc.position = Vector2(gap, gap)
		disc.size = size - Vector2(gap, gap) * 2.0
		image.position = Vector2.ZERO
		image.size = disc.size
		disc.queue_redraw()
		queue_redraw()
	func _draw() -> void:
		var center := size / 2.0
		var radius := minf(size.x, size.y) / 2.0
		draw_circle(center, radius, Color("0f2a20"))
		draw_arc(center, radius - 1.5, 0, TAU, 64, Editorial.RAIL_GOLD, maxf(2.0, radius * .06), true)

## Silhouette du président (aucun portrait disponible) : buste stylisé dans un disque cerclé d'or.
class Silhouette extends Control:
	func _draw() -> void:
		var center := size / 2.0
		var radius := minf(size.x, size.y) / 2.0
		draw_circle(center, radius, Color("0f2a20"))
		var ink := Color(0.95, 0.93, 0.86, .78)
		draw_circle(center + Vector2(0, -radius * .2), radius * .3, ink)
		var shoulders := PackedVector2Array()
		for i in 25:
			var angle := PI + PI * i / 24.0
			shoulders.append(center + Vector2(cos(angle) * radius * .62, radius * .75 + sin(angle) * radius * .5))
		draw_colored_polygon(shoulders, ink)
		draw_arc(center, radius - 1.5, 0, TAU, 64, Editorial.RAIL_GOLD, maxf(2.0, radius * .06), true)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED: queue_redraw()
