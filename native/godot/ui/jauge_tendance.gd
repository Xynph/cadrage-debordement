extends Control
## Jauge à tendance : la valeur ACTUELLE en barre pleine (couleur de la donnée) et, à droite, la TENDANCE en flèche
## franche ▲/▼ colorée bon (Charte.GAIN) ou mauvais (Charte.PERTE), ou un tiret neutre. Aucune ampleur d'effet :
## rien ne prolonge ni n'estompe la barre (incertitude, choix de Léo du 03/12/2026). Variante « risque » : rail rayé
## rouge, sans valeur. Composant partagé (Infirmerie › décision de reprise).
## Exemple : `JaugeTendance.new(70, Charte.INTENSIF, 1, Charte.GAIN)` ; `JaugeTendance.new(-1, Charte.PERTE, 1, Charte.PERTE, true)`.
const Charte = preload("res://ui/charte.gd")

var valeur := -1.0          ## 0-100 ; négatif = rail vide
var teinte := Charte.GRIS_VERT
var sens := 0               ## 1 ▲, -1 ▼, 0 tiret
var teinte_sens := Charte.GRIS_VERT
var raye := false           ## rail rayé (risque) au lieu d'une valeur

func _init(p_valeur: float = -1.0, p_teinte: Color = Charte.GRIS_VERT, p_sens: int = 0, p_teinte_sens: Color = Charte.GRIS_VERT, p_raye: bool = false) -> void:
	valeur = p_valeur
	teinte = p_teinte
	sens = p_sens
	teinte_sens = p_teinte_sens
	raye = p_raye
	set_meta("semantic_role", "jauge_tendance")
	set_meta("style_charte", true)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	accessibility_name = ("▲" if sens > 0 else ("▼" if sens < 0 else "—")) + ("" if valeur < 0.0 else " %d" % roundi(valeur))

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED: queue_redraw()

func _draw() -> void:
	var h := size.y
	if h <= 0.0 or size.x <= h * 3.0: return
	var zone_sens := h * 1.5
	var rail := Rect2(0, 0, size.x - zone_sens - h * .4, h)
	var r := h / 2.0
	draw_style_box(_pilule(Charte.PANNEAU_3, r), rail)
	if raye:
		draw_style_box(_pilule(Color(Charte.PERTE, .35), r), rail)
		_rayures(rail, r)
	elif valeur > 0.0:
		var plein := Rect2(rail.position, Vector2(maxf(h, rail.size.x * clampf(valeur, 0.0, 100.0) / 100.0), h))
		draw_style_box(_pilule(teinte, r), plein)
	# Tendance : triangle plein, ou tiret neutre.
	var cx := size.x - zone_sens / 2.0
	var demi := h * .48
	if sens > 0:
		draw_colored_polygon(PackedVector2Array([Vector2(cx, h / 2.0 - demi), Vector2(cx + demi, h / 2.0 + demi * .8), Vector2(cx - demi, h / 2.0 + demi * .8)]), teinte_sens)
	elif sens < 0:
		draw_colored_polygon(PackedVector2Array([Vector2(cx, h / 2.0 + demi), Vector2(cx + demi, h / 2.0 - demi * .8), Vector2(cx - demi, h / 2.0 - demi * .8)]), teinte_sens)
	else:
		draw_line(Vector2(cx - demi * .8, h / 2.0), Vector2(cx + demi * .8, h / 2.0), teinte_sens, maxf(2.0, h * .14), true)

func _pilule(fond: Color, r: float) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = fond
	st.set_corner_radius_all(int(r))
	st.anti_aliasing = true
	return st

## Bandes obliques rouges, découpées à la forme arrondie du rail.
func _rayures(rail: Rect2, r: float) -> void:
	var contour := PackedVector2Array()
	for i in 9:
		var a := PI / 2.0 + PI * i / 8.0
		contour.append(Vector2(rail.position.x + r + cos(a) * r, r + sin(a) * r))
	for i in 9:
		var a := -PI / 2.0 + PI * i / 8.0
		contour.append(Vector2(rail.end.x - r + cos(a) * r, r + sin(a) * r))
	var h := rail.size.y
	var pas := h * 1.6
	var x := rail.position.x - h
	while x < rail.end.x:
		var bande := PackedVector2Array([Vector2(x + h * .7, 0), Vector2(x + h * .7 + pas * .5, 0), Vector2(x + pas * .5, h), Vector2(x, h)])
		for morceau: PackedVector2Array in Geometry2D.intersect_polygons(bande, contour):
			draw_colored_polygon(morceau, Charte.PERTE)
		x += pas
