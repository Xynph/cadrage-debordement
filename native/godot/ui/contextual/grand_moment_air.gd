extends Control
## Ce qui vole devant la photo d'un grand moment : confettis ou pluie. Tout dépend du seul `temps` (aucun hasard à l'affichage :
## la même seconde donne la même image). Trois plans : loin, au milieu, tout près et flou.
var genre := "confettis"
var nombre := 120
var couleurs: Array[Color] = [Color.WHITE]
var temps := 0.0
## Instant où les confettis partent, et présence (0 à 1).
var depart := 0.0
var force := 1.0
## Zones des petites lignes : un confetti s'y efface, même derrière le texte il se lirait comme un signe.
var epargne: Array[Rect2] = []
var _grains: Array = []
var _flou: GradientTexture2D

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func semer(graine: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = graine
	_grains.clear()
	for i in nombre:
		var plan := 0 if i < nombre * 6 / 10 else (1 if i < nombre * 94 / 100 else 2)
		_grains.append([plan, r.randf(), r.randf(), r.randf_range(.8, 1.25), r.randf() * TAU, r.randf_range(2.2, 5.0), r.randi() % couleurs.size(), r.randf()])
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, .35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, .8), Color(1, 1, 1, .5), Color(1, 1, 1, 0)])
	_flou = GradientTexture2D.new()
	_flou.gradient = g
	_flou.width = 64
	_flou.height = 64
	_flou.fill = GradientTexture2D.FILL_RADIAL
	_flou.fill_from = Vector2(.5, .5)
	_flou.fill_to = Vector2(.5, 0)

func montrer(t: float, f: float) -> void:
	temps = t
	force = f
	visible = f > .003 and t > depart
	if visible: queue_redraw()

func _draw() -> void:
	if genre == "pluie": _pluie()
	else: _confettis()

func _confettis() -> void:
	var t := temps - depart
	var h := size.y
	for g: Array in _grains:
		var plan: int = g[0]
		var vitesse: float = [.16, .24, .42][plan] * g[3]
		# Une salve puis une chute régulière : chacun part à son tour.
		var chute: float = t - g[7] * 1.5
		if chute <= 0.0: continue
		var y := fposmod(-.06 + vitesse * chute + g[2] * (0.0 if chute * vitesse < 1.1 else .9), 1.16) - .06
		var x: float = g[1] + .018 * sin(t * g[5] * .45 + g[4]) + .012 * t
		var ou := Vector2(fposmod(x, 1.04) - .02, y) * size
		var c: Color = couleurs[g[6]]
		var vu := force * _presence(ou)
		if vu <= .003: continue
		if plan == 2:
			var d: float = h * .040 * g[3]
			draw_set_transform(ou, g[4], Vector2.ONE)
			draw_texture_rect(_flou, Rect2(-d, -d * .7, d * 2.0, d * 1.4), false, Color(c, .34 * vu))
			continue
		var tourne: float = t * g[5] + g[4]
		var l: float = h * [.0050, .0088][plan] * g[3]
		var face := cos(tourne)
		var eclat := .55 + .45 * absf(face)
		draw_set_transform(ou, g[4] + .6 * sin(t * g[5] * .5), Vector2(1.0, maxf(.12, absf(face))))
		draw_rect(Rect2(-l * .5, -l * .8, l, l * 1.6), Color(c.r * eclat, c.g * eclat, c.b * eclat, [.75, .95][plan] * vu))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _presence(ou: Vector2) -> float:
	var p := 1.0
	for z in epargne:
		p = minf(p, clampf(ou.distance_to(ou.clamp(z.position, z.end)) / (size.y * .03), 0.0, 1.0))
	return p

func _pluie() -> void:
	for g: Array in _grains:
		var plan: int = g[0]
		var y := fposmod(g[2] + temps * [.85, 1.25, 1.9][plan] * g[3], 1.2) - .1
		var ou := Vector2(fposmod(g[1] - y * .05, 1.0), y) * size
		var l: float = size.y * [.022, .038, .075][plan] * g[3]
		draw_line(ou, ou + Vector2(-l * .07, l), Color(couleurs[0], [.10, .16, .10][plan] * force), size.y * [.0008, .0012, .0026][plan], true)
