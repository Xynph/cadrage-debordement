extends Control
## Récap de saison : calque de tracé (courbe de place, trésorerie, anneau de remplissage). Les écrans calculent les
## points (en px réels, repère local) et les textes ; ce calque ne fait que dessiner, dans l'ordre : bandes, grille,
## aires, tirets, traits, arcs, points.

var bandes: Array = []   ## [Rect2, Color]
var grille: Array = []   ## [Vector2 de, Vector2 à, Color, épaisseur]
var aires: Array = []    ## [PackedVector2Array, Color]
var tirets: Array = []   ## [Vector2 de, Vector2 à, Color, épaisseur, tiret]
var traits: Array = []   ## [PackedVector2Array, Color, épaisseur]
var arcs: Array = []     ## [Vector2 centre, rayon, angle début, angle fin, Color, épaisseur]
var points: Array = []   ## [Vector2, rayon, Color plein, Color bord, épaisseur du bord]

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	for b: Array in bandes: draw_rect(b[0], b[1])
	for g: Array in grille: draw_line(g[0], g[1], g[2], g[3])
	for a: Array in aires:
		if (a[0] as PackedVector2Array).size() >= 3: draw_colored_polygon(a[0], a[1])
	for t: Array in tirets: draw_dashed_line(t[0], t[1], t[2], t[3], t[4])
	for t: Array in traits:
		if (t[0] as PackedVector2Array).size() >= 2: draw_polyline(t[0], t[1], t[2], true)
	for a: Array in arcs: draw_arc(a[0], a[1], a[2], a[3], 96, a[4], a[5], true)
	for p: Array in points:
		if float(p[4]) > 0.0: draw_circle(p[0], float(p[1]) + float(p[4]), p[3])
		draw_circle(p[0], p[1], p[2])
